import { readFileSync, rmSync, statSync, writeFileSync } from "@zos/fs";
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { trainingHash } from "./training_session.js";

// Sampled wall-clock continuity is deliberately bounded. A stored start
// alone is insufficient to reconstruct an unattended active interval.
const maxGapMs = 3500;
const fs = { readFileSync, statSync, writeFileSync };
const limit = 384;
const pathFor = (id) => "data://forref_training_checkpoint." + id + ".json";
let run;

export function beginTrainingTiming(execution, now) {
  run = { executionId: execution.executionId, observedAt: now };
  saveTrainingCheckpoint(execution, now);
}

export function observeTrainingTiming(execution, now) {
  if (run?.executionId !== execution.executionId) {
    const at = readCheckpoint(execution);
    return at === null ? { status: "unavailable" } : { status: "interrupted", at };
  }
  const last = run.observedAt;
  if (now < last || now - last > maxGapMs) return { status: "interrupted", at: last };
  run.observedAt = now;
  return { status: "observed", at: now };
}

const scope = (item) => trainingHash({
  executionId: item.executionId, planHash: item.planHash, startedAtUtc: item.startedAtUtc,
  pauses: item.pauses, confirms: item.confirms,
});
const encode = (body) => JSON.stringify({ ...body, digest: trainingHash(body) });

export function saveTrainingCheckpoint(item, at) {
  return writeExchangeFile(fs, pathFor(item.executionId), encode({
    scope: scope(item), at,
  }), limit);
}

function readCheckpoint(item) {
  const raw = readExchangeFile(fs, pathFor(item.executionId), limit);
  if (raw.status !== "read") return null;
  try {
    const body = JSON.parse(raw.text);
    if (body.scope === scope(item) && Number.isSafeInteger(body.at) &&
        body.at >= item.startedAtUtc && encode({ scope: body.scope, at: body.at }) === raw.text) return body.at;
  } catch { /* Leave unavailable timing explicit. */ }
  return null;
}

export function endTrainingTiming(id) {
  if (run?.executionId === id) run = null;
  try { rmSync({ path: pathFor(id) }); } catch { /* The closed record remains authoritative. */ }
}
