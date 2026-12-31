import { set, cancel } from "@zos/alarm";
import { readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "@zos/fs";
import { activityPulse } from "./activity_haptic.js";
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { validVisualId } from "./visual_pair_wire.js";

// Disposable reminders only. The UTC segments in the match journal are the
// sole clock. No background tick, journal write or forced display wake.
const fs = { readFileSync, statSync, writeFileSync };
const prefix = "forref_period_alert.";
const path = id => "data://" + prefix + id;
const limit = 320;

function read(id) {
  try {
    const cue = JSON.parse(readExchangeFile(fs, path(id), limit).text);
    if (cue.matchId === id && Number.isSafeInteger(cue.at) && cue.at > 0 &&
        Number.isInteger(cue.period) && cue.period >= 1 && cue.period <= 4) return cue;
  } catch { /* No scheduled alert. */ }
  return null;
}

function stop(id, cue) {
  if (cue?.alarm > 0) {
    try { cancel(cue.alarm); } catch { /* A late alarm checks the file again. */ }
  }
  try { rmSync({ path: path(id) }); } catch { /* Best effort. */ }
}

export function periodDeadline(clock) {
  const closed = clock.periodSlot === 2 ? clock.secondHalfClosedMs : clock.firstHalfClosedMs;
  return clock.openStartUtc + clock.halfLimitMs - closed;
}

export function schedulePeriod(matchId, period, clock, stage, now) {
  if (!validVisualId(matchId)) return;
  const previous = read(matchId);
  if (stage !== "running" && stage !== "added") {
    if (previous) stop(matchId, previous);
    return;
  }
  const at = periodDeadline(clock);
  if (previous?.period === period && previous.at === at && (previous.alarm || previous.sent || at <= now)) return;
  if (previous) stop(matchId, previous);
  if (at <= now) return;
  let alarm = 0;
  try {
    const id = set({ url: "app-service/match_alarm", time: Math.ceil(at / 1000), store: false });
    if (Number.isSafeInteger(id) && id > 0) alarm = id;
  } catch { /* The active page still handles the threshold. */ }
  const cue = { matchId, period, at, alarm };
  if (!writeExchangeFile(fs, path(matchId), JSON.stringify(cue), limit)) stop(matchId, cue);
}

// The page and the one-shot alarm share a receipt. Do not buzz minutes
// after a sleeping watch wakes or when reopening an old match.
export function notifyPeriod(id, period, now, foreground) {
  const cue = validVisualId(id) && read(id);
  if (!cue || cue.period !== period) {
    if (foreground) activityPulse("period");
    return;
  }
  if (cue.sent || now < cue.at || now - cue.at >= 5000) return;
  const recorded = writeExchangeFile(fs, path(id), JSON.stringify({ ...cue, sent: true }), limit);
  if (recorded || foreground) activityPulse("period");
}

export function checkMatchAlerts(now) {
  let names;
  try { names = readdirSync({ path: "data://" }); } catch { return; }
  for (const name of names || []) {
    const leaf = name.split("/").pop();
    if (!leaf.startsWith(prefix)) continue;
    const id = leaf.slice(prefix.length);
    const cue = validVisualId(id) && read(id);
    if (cue && !cue.sent && now >= cue.at) notifyPeriod(id, cue.period, now, false);
  }
}
