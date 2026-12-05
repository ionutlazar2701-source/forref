import { JOURNAL_FILE } from "./capture_candidate.js";
import {
  CONTROLLED_CAPTURE_NAMESPACE,
  CONTROLLED_MATCH_NAMESPACE,
  CONTROLLED_START_NAMESPACE,
  CONTROLLED_UTC_SCORE_NAMESPACE,
} from "./controlled_match_memory.js";
import { pendingName, pendingNameV1 } from "./goal_capture.js";
import { GOAL_JOURNAL_FILE, goalJournalNameV1, goalJournalNameV2, manifestName } from "./goal_journal.js";
import { durablePath } from "./installation_continuity.js";
import { GOAL_CONTEXT_FILE } from "./local_test_score.js";
import { classifyStoredFile } from "./match_lifecycle.js";

// Older experimental namespace. The current controlled-match namespace is
// forref_watch_controlled_match_memory_v1. Both are sporting evidence.
const EXPERIMENTAL_MATCH_NAMESPACE = "forref_watch_controlled_match_v1.";

const DESIGNATION = "forref_watch_controlled_utc_score_designation_v1.txt";
const PREVIOUS_DESIGNATION = "forref_watch_controlled_designation_v1.txt";

function scoped(matchId, namespace, suffix) {
  return namespace + matchId + "." + suffix;
}

function sportingTargets(matchId) {
  const journals = [
    EXPERIMENTAL_MATCH_NAMESPACE,
    CONTROLLED_UTC_SCORE_NAMESPACE,
    CONTROLLED_MATCH_NAMESPACE,
    CONTROLLED_START_NAMESPACE,
    CONTROLLED_CAPTURE_NAMESPACE,
  ];
  const scopedNames = [];
  journals.forEach((namespace) => {
    scopedNames.push(scoped(matchId, namespace, "journal"));
    scopedNames.push(scoped(matchId, namespace, "witness"));
    scopedNames.push(scoped(matchId, namespace, "ledger"));
    scopedNames.push(scoped(matchId, namespace, "frontier"));
  });
  scopedNames.push("forref_watch_controlled_utc_score_declaration_v1." + matchId + ".txt");
  scopedNames.push("forref_watch_controlled_utc_score_draft_v1." + matchId + ".txt");
  const goalV1 = goalJournalNameV1(matchId);
  const goalV2 = goalJournalNameV2(matchId);
  const manifest = manifestName(matchId);
  const pendingV1 = pendingNameV1(matchId);
  const pendingV2 = pendingName(matchId);
  if (goalV1) scopedNames.push(goalV1);
  if (goalV2) scopedNames.push(goalV2);
  if (manifest) scopedNames.push(manifest);
  if (pendingV1) scopedNames.push(pendingV1);
  if (pendingV2) scopedNames.push(pendingV2);
  return {
    scoped: scopedNames,
    global: [
      GOAL_JOURNAL_FILE,
      GOAL_CONTEXT_FILE,
      JOURNAL_FILE,
      DESIGNATION,
      PREVIOUS_DESIGNATION,
    ],
  };
}

/**
 * Exact files a Pre-Game open has to account for.
 *
 * Scoped names belong to this matchId. Global names are read and block this
 * match only when their text names it, or when the file cannot be read.
 * The caller only reads. Nothing here writes or deletes.
 */
export function historicalTargets(matchId) {
  const targets = sportingTargets(matchId);
  targets.scoped.push(scoped(matchId, "forref_watch_lifecycle_v1.", "txt"));
  return targets;
}

function normalize(read) {
  if (typeof read === "string") return { status: read, text: "" };
  if (!read || typeof read !== "object") return { status: "unreadable", text: "" };
  return { status: read.status || "unreadable", text: read.text || "" };
}

function readOne(probe, name) {
  try {
    return normalize(probe(name));
  } catch (err) {
    return { status: "unreadable", text: "" };
  }
}

function ledgerFrame(text) {
  if (!text.endsWith("\n")) return false;
  const lines = text.split("\n");
  lines.pop();
  if (lines.length === 0) return false;
  return lines.every((line) => /^[0-9a-f]{64} /.test(line));
}

function frontierFrame(text) {
  return text.length > 0 && text.length % 64 === 0 && /^[0-9a-f]+$/.test(text);
}

function framedStatus(name, read) {
  if (read.status === "absent") return { status: "absent", text: "" };
  if (read.status === "empty") return { status: "empty", text: "" };
  if (read.status !== "ok") return { status: "unreadable", text: "" };
  const text = String(read.text);
  if (name.endsWith(".ledger") && !ledgerFrame(text)) return { status: "corrupt", text: text };
  if (name.endsWith(".frontier") && !frontierFrame(text)) return { status: "corrupt", text: text };
  return { status: "present", text: text };
}

/**
 * Read-first classification for one historical file.
 *
 * The lifecycle reader is used as-is: a successful read is trusted before
 * stat, an empty payload is empty, and a missing stat is absence only when
 * the read also says the file is gone. This function does not write.
 */
export function probeHistoricalFile(fs, name) {
  const primary = framedStatus(name, classifyStoredFile(fs, durablePath(name)));
  if (primary.status !== "absent") return primary;
  return framedStatus(name, classifyStoredFile(fs, name));
}

function blockedHistory(read, name) {
  if (read.status === "absent") return "absent";
  if (read.status === "empty") return { ok: false, reason: "history-empty", name: name };
  if (read.status === "corrupt") return { ok: false, reason: "history-corrupt", name: name };
  if (read.status !== "present") return { ok: false, reason: "history-unreadable", name: name };
  return null;
}

/**
 * Proven absence is `absent`. Empty, corrupt, and unreadable evidence are
 * distinct refusals. A readable match-scoped file is incompatible history.
 * Original bytes are not touched.
 */
function inspectTargets(matchId, probe, targets) {
  if (typeof probe !== "function") return { ok: false, reason: "history-unreadable", name: "" };
  for (let i = 0; i < targets.scoped.length; i += 1) {
    const name = targets.scoped[i];
    const read = readOne(probe, name);
    const blocked = blockedHistory(read, name);
    if (blocked === "absent") continue;
    if (blocked) return blocked;
    return { ok: false, reason: "incompatible-history", name: name };
  }
  for (let i = 0; i < targets.global.length; i += 1) {
    const name = targets.global[i];
    const read = readOne(probe, name);
    const blocked = blockedHistory(read, name);
    if (blocked === "absent") continue;
    if (blocked) return blocked;
    if (String(read.text).indexOf(matchId) >= 0) {
      return { ok: false, reason: "incompatible-history", name: name };
    }
  }
  return { ok: true, reason: "", name: "" };
}

export function inspectHistoricalEvidence(matchId, probe) {
  return inspectTargets(matchId, probe, historicalTargets(matchId));
}

/** Evaluates sporting evidence independently of the legacy clock checkpoint. */
export function inspectHistoricalSportingEvidence(matchId, probe) {
  return inspectTargets(matchId, probe, sportingTargets(matchId));
}
