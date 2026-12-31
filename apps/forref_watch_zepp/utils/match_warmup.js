import { readFileSync, rmSync, statSync, writeFileSync } from "@zos/fs";
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { parseTrainingPlan, trainingHash } from "./training_session.js";
import { warmupName } from "./training_wire.js";
import { validVisualId } from "./visual_pair_wire.js";

// A plan is pinned to one verified match. Neither its title nor a "warmup"
// block is evidence of an assignment. The normal Train catalogue is separate.
const fs = { readFileSync, statSync, writeFileSync };
const limit = 96 * 1024;
const path = id => "data://" + warmupName(id);
const ascii = value => JSON.stringify(value).replace(/[^\x00-\x7f]/g,
  c => "\\u" + ("000" + c.charCodeAt(0).toString(16)).slice(-4));

export function readWarmup(matchId, peer) {
  if (!validVisualId(matchId) || !peer) return null;
  const raw = readExchangeFile(fs, path(matchId), limit);
  if (raw.status === "absent") return { absent: true };
  try {
    const row = JSON.parse(raw.text);
    if (row.matchId !== matchId || row.phoneInstallationId !== peer.phoneInstallationId ||
        row.watchInstallationId !== peer.watchInstallationId) return null;
    const plan = parseTrainingPlan(row.plan);
    if (plan && trainingHash(plan) === row.planHash) return { ...row, plan };
  } catch { /* An unreadable assignment is not an unassigned match. */ }
  return null;
}

function remove(file) {
  try { rmSync({ path: file }); } catch { return false; }
  return readExchangeFile(fs, file, limit).status === "absent";
}

export function forgetWarmup(matchId, peer) {
  const prior = readWarmup(matchId, peer);
  return !!prior && (prior.absent || remove(path(matchId)));
}

export function storeWarmup(matchId, peer, plan, planHash) {
  if (!validVisualId(matchId) || !validVisualId(peer.phoneInstallationId) ||
      !validVisualId(peer.watchInstallationId) || trainingHash(plan) !== planHash) return false;
  const row = { matchId, phoneInstallationId: peer.phoneInstallationId,
    watchInstallationId: peer.watchInstallationId, planHash, plan };
  return writeExchangeFile(fs, path(matchId), ascii(row), limit);
}
