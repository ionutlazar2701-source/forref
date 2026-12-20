import { readFileSync, rmSync, statSync, writeFileSync } from "@zos/fs";
import { watchPhoneTime } from "./clock_device.js";
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { appGlobalData } from "./state.js";
import { trainingHash } from "./training_session.js";
import { utcSegmentFault } from "./utc_segment.js";

const fs = { readFileSync, statSync, writeFileSync };
const limit = 384;
const pathFor = (id) => "data://forref_training_utc." + id + ".json";

function clockState() {
  const app = appGlobalData();
  if (!app || typeof app.clockEpoch !== "string" || !/^[a-zA-Z0-9._-]{1,48}$/.test(app.clockEpoch)) return null;
  if (app.trainingClock?.epoch !== app.clockEpoch) app.trainingClock = { epoch: app.clockEpoch };
  return app.trainingClock;
}

function segmentStart(item) {
  return item.pauses[item.pauses.length - 1]?.resumedAtUtc ?? item.startedAtUtc;
}

const scope = (item) => trainingHash({
  executionId: item.executionId, planHash: item.planHash, startedAtUtc: item.startedAtUtc, pauses: item.pauses,
});
const encode = (body) => JSON.stringify({ ...body, digest: trainingHash(body) });

function write(id, body) {
  return writeExchangeFile(fs, pathFor(id), encode(body), limit);
}

function read(item, binding) {
  const raw = readExchangeFile(fs, pathFor(item.executionId), limit);
  if (raw.status !== "read") return null;
  try {
    const { scope, epoch: savedEpoch, at, fault } = JSON.parse(raw.text);
    const body = { scope, epoch: savedEpoch, at, fault };
    if (scope === binding && typeof savedEpoch === "string" && /^[a-zA-Z0-9._-]{1,48}$/.test(savedEpoch) && Number.isSafeInteger(at) && at >= segmentStart(item) &&
        (fault === null || typeof fault === "string") && encode(body) === raw.text) return body;
  } catch { /* Missing or unverifiable evidence never licenses a new anchor. */ }
  return null;
}

function faultClock(state, fault) {
  if (!state.evidence || state.evidence.fault) return;
  state.evidence.fault = fault;
  write(state.id, state.evidence);
}

function watchAdjustment(state) {
  if (!state.watching) {
    state.watching = watchPhoneTime(() => {
      const current = clockState();
      if (current) faultClock(current, "PHONE_TIME_SETTING");
    });
  }
}

// Prepare the anchored intent before W03 or Resume publishes a committed session.
export function beginTrainingTiming(item, at) {
  const state = clockState();
  if (!state || !Number.isSafeInteger(at) || at <= 0 || at !== segmentStart(item)) return false;
  watchAdjustment(state);
  const evidence = { scope: scope(item), epoch: state.epoch, at, fault: null };
  if (!write(item.executionId, evidence)) return false;
  state.evidence = evidence;
  state.id = item.executionId;
  return true;
}

export function observeTrainingTiming(item, utc) {
  const state = clockState();
  if (!state) return null;
  const binding = scope(item);
  if (state.evidence?.scope !== binding) {
    state.evidence = read(item, binding);
    state.id = item.executionId;
  }
  if (!state.evidence || state.evidence.fault !== null || !Number.isSafeInteger(utc) || utc <= 0) return null;
  watchAdjustment(state);
  // Long Training plans can cross the Match segment limit with fresh
  // observations. The same bound applies to each unobserved UTC interval.
  // Like Live Match, an app restart does not invalidate a saved UTC
  // segment. The execution, plan, start and pause chain must still match.
  const confirmed = item.confirms[item.confirms.length - 1]?.atUtc;
  const reason = utcSegmentFault(state.evidence.at, Math.max(state.evidence.at, confirmed ?? 0), utc);
  if (reason) {
    faultClock(state, reason);
    return null;
  }
  state.evidence.epoch = state.epoch;
  state.evidence.at = utc;
  return utc;
}

export function saveTrainingCheckpoint(item) {
  const state = clockState();
  return !!item && !item.end && state?.evidence?.scope === scope(item) && !state.evidence.fault && write(item.executionId, state.evidence);
}

export function endTrainingTiming(id) {
  const state = clockState();
  if (state?.id === id) state.evidence = null;
  try { rmSync({ path: pathFor(id) }); } catch { /* The closed record remains authoritative. */ }
}
