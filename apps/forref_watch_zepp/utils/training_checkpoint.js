import { readFileSync, statSync } from "@zos/fs";
import { readExchangeFile } from "./exchange_file.js";
import { trainingHash } from "./training_session.js";

const fs = { readFileSync, statSync };
export const limit = 384;
export const pathFor = (id) => "data://forref_training_utc." + id + ".json";

export function segmentStart(item) {
  return item.pauses[item.pauses.length - 1]?.resumedAtUtc ?? item.startedAtUtc;
}

export const scope = (item) => trainingHash({
  executionId: item.executionId, planHash: item.planHash, startedAtUtc: item.startedAtUtc, pauses: item.pauses,
});
export const encode = (body) => JSON.stringify({ ...body, digest: trainingHash(body) });

export function readCheckpoint(item, binding = scope(item)) {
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
