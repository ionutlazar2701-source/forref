import { readVerifiedAssignment } from "./assignment_store.js";
import { resolveSelectedMatch } from "./selected_match.js";

const INCOMPATIBLE_PREFIXES = [
  "forref_watch_controlled_utc_score_declaration_v1.",
  "forref_watch_controlled_utc_score_draft_v1.",
  "forref_watch_controlled_match_v1.",
  "forref_watch_controlled_capture_v1.",
  "forref_watch_controlled_match_memory_v1.",
  "forref_watch_controlled_start_v1.",
];

function refuse(reason) {
  return { ok: false, reason: reason, view: null };
}

function historyName(prefix, matchId) {
  return prefix + matchId + ".txt";
}

/**
 * Opens one verified match into Pre-Game from its own files.
 *
 * Eligibility is the verified assignment. This does not read the lifecycle
 * owner, send a phone message, or write an activation marker.
 */
export function openAssignedPreGame(deps) {
  const matchId = deps && typeof deps.matchId === "string" ? deps.matchId : "";
  if (typeof deps.probe !== "function") return refuse("history-unreadable");
  for (let i = 0; i < INCOMPATIBLE_PREFIXES.length; i += 1) {
    let probed;
    try {
      probed = deps.probe(historyName(INCOMPATIBLE_PREFIXES[i], matchId));
    } catch (err) {
      return refuse("history-unreadable");
    }
    if (!probed || probed.status === "unreadable") return refuse("history-unreadable");
    if (probed.status === "present") return refuse("incompatible-history");
  }
  const resolved = resolveSelectedMatch(deps);
  if (!resolved.ok) return refuse(resolved.reason || "unresolved");
  if (typeof deps.readAssignment !== "function") return refuse("assignment-unreadable");
  let assignment;
  try {
    assignment = readVerifiedAssignment({ read: deps.readAssignment }, matchId);
  } catch (err) {
    return refuse("assignment-unreadable");
  }
  const context = resolved.context;
  if (assignment.status === "corrupt" || assignment.status === "unreadable") {
    return refuse(assignment.reason || "assignment-corrupt");
  }
  let participants = null;
  let participantsSupplied = false;
  let competitionRules = null;
  let rulesSupplied = false;
  if (assignment.status === "ok") {
    const document = assignment.document;
    if (document.recipientInstallationId !== context.writerDeviceId) return refuse("recipient");
    if (document.matchId !== context.matchId || document.halfDurationMs !== context.halfDurationMs) {
      return refuse("conflict");
    }
    if (document.homeTeamId !== context.homeTeamId || document.awayTeamId !== context.awayTeamId || document.homeName !== context.homeName || document.awayName !== context.awayName) {
      return refuse("conflict");
    }
    participants = document.participants;
    participantsSupplied = document.participants !== null;
    competitionRules = document.competitionRules;
    rulesSupplied = document.competitionRules !== null;
  }
  return {
    ok: true,
    reason: "",
    view: {
      matchId: context.matchId,
      homeName: context.homeName,
      awayName: context.awayName,
      homeTeamId: context.homeTeamId,
      awayTeamId: context.awayTeamId,
      halfDurationMs: context.halfDurationMs,
      participants: participants,
      participantsSupplied: participantsSupplied,
      competitionRules: competitionRules,
      rulesSupplied: rulesSupplied,
      activated: false,
    },
  };
}
