import { assignmentFileName } from "./assignment_store.js";

function matchIdOf(name) {
  const prefix = "forref_assignment_v2.";
  const suffix = ".txt";
  if (typeof name !== "string" || !name.startsWith(prefix) || !name.endsWith(suffix) || name.endsWith(".txt.tmp")) {
    return "";
  }
  return name.slice(prefix.length, name.length - suffix.length);
}

/**
 * Rebuilds the operational list from each match's own assignment.
 *
 * A malformed assignment is omitted. It does not hide another match.
 * Two matches that share an assignment digest, or the same matchId, are
 * both omitted. Nothing is merged and nothing is invented when a file is
 * missing. [open] is `openAssignedPreGame` for that matchId.
 */
export function readOperationalCatalogue(deps) {
  if (!deps || typeof deps.listNames !== "function" || typeof deps.open !== "function") {
    return { ok: false, reason: "catalogue-unreadable", matches: [] };
  }
  let names;
  try {
    names = deps.listNames();
  } catch (err) {
    return { ok: false, reason: "catalogue-unreadable", matches: [] };
  }
  if (names == null) return { ok: false, reason: "catalogue-unreadable", matches: [] };
  if (!Array.isArray(names)) return { ok: false, reason: "catalogue-unreadable", matches: [] };
  const rows = [];
  const seenId = Object.create(null);
  for (let i = 0; i < names.length; i += 1) {
    const matchId = matchIdOf(names[i]);
    if (!matchId || names[i] !== assignmentFileName(matchId)) continue;
    if (seenId[matchId]) {
      seenId[matchId] = "duplicate";
      continue;
    }
    seenId[matchId] = "once";
    let opened;
    try {
      opened = deps.open(matchId);
    } catch (err) {
      continue;
    }
    if (!opened || !opened.ok || !opened.view) continue;
    rows.push(opened.view);
  }
  const hashes = Object.create(null);
  const blocked = Object.create(null);
  for (let i = 0; i < rows.length; i += 1) {
    const hash = rows[i].assignmentHash;
    if (hashes[hash] || seenId[rows[i].matchId] === "duplicate") blocked[rows[i].matchId] = true;
    if (hashes[hash]) blocked[hashes[hash]] = true;
    hashes[hash] = rows[i].matchId;
  }
  const matches = [];
  for (let i = 0; i < rows.length; i += 1) {
    if (!blocked[rows[i].matchId]) matches.push(rows[i]);
  }
  return { ok: true, reason: "", matches: matches };
}
