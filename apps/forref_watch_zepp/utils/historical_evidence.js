import { JOURNAL_FILE } from "./capture_candidate.js";
import {
  CONTROLLED_CAPTURE_NAMESPACE,
  CONTROLLED_MATCH_NAMESPACE,
  CONTROLLED_START_NAMESPACE,
  CONTROLLED_UTC_SCORE_NAMESPACE,
} from "./controlled_match_memory.js";
import { pendingName, pendingNameV1 } from "./goal_capture.js";
import { GOAL_JOURNAL_FILE, goalJournalNameV1, goalJournalNameV2, manifestName } from "./goal_journal.js";
import { GOAL_CONTEXT_FILE } from "./local_test_score.js";

// Older experimental namespace. The current controlled-match namespace is
// forref_watch_controlled_match_memory_v1. Both are sporting evidence.
const EXPERIMENTAL_MATCH_NAMESPACE = "forref_watch_controlled_match_v1.";

const DESIGNATION = "forref_watch_controlled_utc_score_designation_v1.txt";
const PREVIOUS_DESIGNATION = "forref_watch_controlled_designation_v1.txt";

function scoped(matchId, namespace, suffix) {
  return namespace + matchId + "." + suffix;
}

/**
 * Exact files a Pre-Game open has to account for.
 *
 * Scoped names belong to this matchId. Global names are read and block this
 * match only when their text names it, or when the file cannot be read.
 * The caller only reads. Nothing here writes or deletes.
 */
export function historicalTargets(matchId) {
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
  });
  scopedNames.push(scoped(matchId, CONTROLLED_CAPTURE_NAMESPACE, "ledger"));
  scopedNames.push(scoped(matchId, CONTROLLED_CAPTURE_NAMESPACE, "frontier"));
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
  scopedNames.push("forref_watch_lifecycle_v1." + matchId + ".txt");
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

/**
 * Proven absence is `absent`. Any other status on a match-scoped file, and
 * an unreadable global file, is not absence. Original bytes are not touched.
 */
export function inspectHistoricalEvidence(matchId, probe) {
  if (typeof probe !== "function") return { ok: false, reason: "history-unreadable", name: "" };
  const targets = historicalTargets(matchId);
  for (let i = 0; i < targets.scoped.length; i += 1) {
    const name = targets.scoped[i];
    const read = readOne(probe, name);
    if (read.status === "absent") continue;
    if (read.status !== "present") return { ok: false, reason: "history-unreadable", name: name };
    return { ok: false, reason: "incompatible-history", name: name };
  }
  for (let i = 0; i < targets.global.length; i += 1) {
    const name = targets.global[i];
    const read = readOne(probe, name);
    if (read.status === "absent") continue;
    if (read.status !== "present") return { ok: false, reason: "history-unreadable", name: name };
    if (String(read.text).indexOf(matchId) >= 0) {
      return { ok: false, reason: "incompatible-history", name: name };
    }
  }
  return { ok: true, reason: "", name: "" };
}
