import { limit, pathFor, segmentStart, scope, encode, readCheckpoint } from "./training_checkpoint.js";
import { readFileSync, rmSync, statSync, writeFileSync } from "@zos/fs";
import { watchPhoneTime } from "./clock_device.js";
import { writeExchangeFile } from "./exchange_file.js";
import { appGlobalData } from "./state.js";
import { utcSegmentFault } from "./utc_segment.js";

const fs = { readFileSync, statSync, writeFileSync };

function clockState() {
  const app = appGlobalData();
  if (!app || typeof app.clockEpoch !== "string" || !/^[a-zA-Z0-9._-]{1,48}$/.test(app.clockEpoch)) return null;
  if (app.trainingClock?.epoch !== app.clockEpoch) app.trainingClock = { epoch: app.clockEpoch };
  return app.trainingClock;
}

function write(id, body) {
  return writeExchangeFile(fs, pathFor(id), encode(body), limit);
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
    state.evidence = readCheckpoint(item, binding);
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
