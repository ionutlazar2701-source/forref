import { assignmentDigestName, readVerifiedAssignment } from "./assignment_store.js";
import {
  inspectHistoricalEvidence, inspectHistoricalSportingEvidence,
} from "./historical_evidence.js";
import { readInstallationId } from "./installation_id.js";
import { transferAdmissionName, transferRootName } from "./match_registry.js";
import { createWatchProvisionAdmission, parseWatchProvisionV1 } from "./watch_provision.js";

const FIXTURE_TEAM_IDS = {
  "forref-pair-home": true,
  "forref-pair-away": true,
  "forref-enroll-home": true,
  "forref-enroll-away": true,
};

function refuse(reason) {
  return { ok: false, reason: reason, view: null };
}

function fixtureTeam(id) {
  return FIXTURE_TEAM_IDS[id] === true;
}

function loadVerifiedRoot(deps, matchId) {
  const rootName = transferRootName(matchId);
  const admissionName = transferAdmissionName(matchId);
  if (!rootName || !admissionName) return { ok: false, reason: "match-id" };
  if (!deps || typeof deps.openProvision !== "function") return { ok: false, reason: "root-missing" };
  let store;
  try {
    store = deps.openProvision(rootName, admissionName);
  } catch (err) {
    return { ok: false, reason: "root-unreadable" };
  }
  if (!store || typeof store.readRoot !== "function" || typeof store.readAdmission !== "function") {
    return { ok: false, reason: "root-missing" };
  }
  let root;
  try {
    root = store.readRoot();
  } catch (err) {
    return { ok: false, reason: "root-unreadable" };
  }
  if (!root || root.status === "absent") return { ok: false, reason: "root-missing" };
  if (root.status !== "ok" || typeof root.text !== "string") return { ok: false, reason: "root-unreadable" };
  const parsed = parseWatchProvisionV1(root.text);
  if (!parsed.document) return { ok: false, reason: "corrupt-root" };
  const document = parsed.document;
  if (document.matchId !== matchId) return { ok: false, reason: "match-id" };
  if (fixtureTeam(document.homeTeamId) || fixtureTeam(document.awayTeamId)) return { ok: false, reason: "fixture" };
  if (!deps.installation || typeof deps.installation.read !== "function") {
    return { ok: false, reason: "installation-missing" };
  }
  let installation;
  try {
    installation = readInstallationId(deps.installation);
  } catch (err) {
    return { ok: false, reason: "installation-unreadable" };
  }
  if (!installation || !installation.ok || !installation.id) {
    return { ok: false, reason: installation && installation.reason ? installation.reason : "installation-missing" };
  }
  if (document.writerDeviceId !== installation.id) return { ok: false, reason: "writer" };
  let loaded;
  try {
    loaded = createWatchProvisionAdmission(store).loadDurable(installation.id, false);
  } catch (err) {
    return { ok: false, reason: "admission-unreadable" };
  }
  const verifiedState = loaded && (loaded.state === "WATCH_CONFIG_VERIFIED" || String(loaded.state).endsWith("ACTIVATED"));
  if (!verifiedState) {
    return { ok: false, reason: "admission-invalid" };
  }
  if (loaded.contentHash !== document.contentHash || loaded.canonical !== document.canonical) {
    return { ok: false, reason: "hash" };
  }
  return { ok: true, reason: "", document: document, installationId: installation.id };
}

/**
 * Opens one verified match into Pre-Game from its own files.
 *
 * A verified v2 assignment is required. A historical v1 configuration is
 * reported as historical-v1 and is not opened. Missing, incomplete, corrupt,
 * and unreadable assignment evidence are distinct refusals. This does not
 * read the lifecycle owner, send a phone message, or write an activation marker.
 */
export function openAssignedPreGame(deps) {
  return readAssignedScope(deps, inspectHistoricalEvidence);
}

/** Reads the assigned identity for a sporting proof independently of the clock. */
export function readAssignedSportingScope(deps) {
  return readAssignedScope(deps, inspectHistoricalSportingEvidence);
}

function readAssignedScope(deps, inspectHistory) {
  const matchId = deps && typeof deps.matchId === "string" ? deps.matchId : "";
  if (typeof deps?.probe !== "function") return refuse("history-unreadable");
  const history = inspectHistory(matchId, deps.probe);
  if (!history.ok) return refuse(history.reason || "history-unreadable");
  const root = loadVerifiedRoot(deps, matchId);
  if (typeof deps.readAssignment !== "function") return refuse("assignment-unreadable");
  let assignment;
  try {
    assignment = readVerifiedAssignment({ read: deps.readAssignment }, matchId);
  } catch (err) {
    return refuse("assignment-unreadable");
  }
  if (!assignment || assignment.status === "unreadable") return refuse("assignment-unreadable");
  if (assignment.status === "absent") {
    if (root.ok) return refuse("historical-v1");
    if (root.reason === "root-missing") return refuse("assignment-missing");
    return refuse(root.reason || "assignment-missing");
  }
  if (assignment.status === "incomplete") return refuse("assignment-incomplete");
  if (assignment.status !== "ok" || !assignment.document) {
    return refuse(assignment.reason || "assignment-corrupt");
  }
  if (!root.ok) return refuse(root.reason || "unresolved");
  const document = assignment.document;
  const context = root.document;
  if (document.recipientInstallationId !== root.installationId || document.recipientInstallationId !== context.writerDeviceId) {
    return refuse("recipient");
  }
  if (document.principalId !== context.principalId) return refuse("conflict");
  if (document.matchId !== context.matchId || document.halfDurationMs !== context.halfDurationMs) {
    return refuse("conflict");
  }
  if (document.homeTeamId !== context.homeTeamId || document.awayTeamId !== context.awayTeamId || document.homeName !== context.homeName || document.awayName !== context.awayName) {
    return refuse("conflict");
  }
  let digest;
  try {
    digest = deps.readAssignment(assignmentDigestName(matchId));
  } catch (err) {
    return refuse("assignment-unreadable");
  }
  if (!digest || digest.status === "unreadable") return refuse("assignment-unreadable");
  if (digest.status !== "ok" || String(digest.text || "").trim() === "") return refuse("assignment-digest");
  if (String(digest.text).trim() !== document.contentHash) return refuse("conflict");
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
      principalId: document.principalId,
      recipientInstallationId: document.recipientInstallationId,
      assignmentHash: document.contentHash,
      generation: 1,
      participants: document.participants,
      participantsSupplied: document.participants !== null,
      competitionRules: document.competitionRules,
      rulesSupplied: document.competitionRules !== null,
      activated: false,
    },
  };
}
