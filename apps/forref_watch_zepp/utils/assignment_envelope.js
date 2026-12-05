import { sha256Hex } from "./sha256_hex.js";

export const ASSIGNMENT_SCHEMA_V2 = "forref.assignment.v2";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const PHASES = ["NONE_REQUIRED", "ADDITIONAL_PLAYING_PHASE_REQUIRED", "UNRESOLVED"];

function idOk(value) {
  return typeof value === "string" && value.length > 0 && value.length <= 128 && value === value.trim() && !/[\u0000-\u001f]/.test(value);
}

function teamOk(value) {
  if (!value || typeof value !== "object" || Array.isArray(value)) return null;
  if (Object.keys(value).length !== 2 || !Object.prototype.hasOwnProperty.call(value, "teamId") || !Object.prototype.hasOwnProperty.call(value, "name")) {
    return null;
  }
  if (!idOk(value.teamId)) return null;
  const upper = value.teamId.toUpperCase();
  if (upper === "HOME" || upper === "AWAY") return null;
  if (typeof value.name !== "string" || value.name.length === 0 || value.name.length > 80 || value.name !== value.name.trim()) {
    return null;
  }
  return value;
}

export function canonicalAssignmentEnvelopeV2(document) {
  return JSON.stringify({
    schema: ASSIGNMENT_SCHEMA_V2,
    matchId: document.matchId,
    recipientInstallationId: document.recipientInstallationId,
    principalId: document.principalId,
    generation: 1,
    teams: {
      home: { teamId: document.homeTeamId, name: document.homeName },
      away: { teamId: document.awayTeamId, name: document.awayName },
    },
    participants: document.participants === null ? null : document.participants.map((participant) => ({
      participantId: participant.participantId,
      teamId: participant.teamId,
      name: participant.name,
      shirtNumber: participant.shirtNumber == null ? null : participant.shirtNumber,
      role: participant.role == null ? null : participant.role,
    })),
    clock: { halfDurationMs: document.halfDurationMs },
    competitionRules: document.competitionRules === null ? null : {
      rulesetId: document.competitionRules.rulesetId,
      additionalPlayingPhase: document.competitionRules.additionalPlayingPhase,
      penaltyShootOutAfterMatchEnd: document.competitionRules.penaltyShootOutAfterMatchEnd,
    },
  });
}

// Match Documents require exact, portable Header bytes. Standalone readers
// retain their original compatibility behavior.
export function parseAssignmentEnvelopeV2(raw, requirePortableCanonical = false) {
  if (requirePortableCanonical && typeof raw !== "string") {
    return { document: null, reason: "schema" };
  }
  let map;
  try {
    map = JSON.parse(raw);
  } catch (err) {
    return { document: null, reason: "schema" };
  }
  if (!map || typeof map !== "object" || Array.isArray(map)) {
    return { document: null, reason: "schema" };
  }
  const allowed = ["schema", "matchId", "recipientInstallationId", "principalId", "generation", "teams", "participants", "clock", "competitionRules"];
  const keys = Object.keys(map);
  if (keys.length !== allowed.length || allowed.some((key) => !Object.prototype.hasOwnProperty.call(map, key))) {
    return { document: null, reason: "schema" };
  }
  if (map.schema !== ASSIGNMENT_SCHEMA_V2) return { document: null, reason: "schema" };
  if (!idOk(map.matchId)) return { document: null, reason: "matchId" };
  if (typeof map.recipientInstallationId !== "string" || !UUID.test(map.recipientInstallationId)) {
    return { document: null, reason: "recipient" };
  }
  if (!idOk(map.principalId)) return { document: null, reason: "principalId" };
  if (map.generation !== 1) return { document: null, reason: "generation" };
  const teams = map.teams;
  if (!teams || typeof teams !== "object" || Array.isArray(teams) || Object.keys(teams).length !== 2) {
    return { document: null, reason: "teams" };
  }
  const home = teamOk(teams.home);
  const away = teamOk(teams.away);
  if (!home || !away || home.teamId === away.teamId) return { document: null, reason: "teamId" };
  const participants = readParticipants(map.participants, home.teamId, away.teamId, requirePortableCanonical);
  if (participants === undefined) return { document: null, reason: "participants" };
  const clock = map.clock;
  if (!clock || typeof clock !== "object" || Array.isArray(clock) || Object.keys(clock).length !== 1 || !Object.prototype.hasOwnProperty.call(clock, "halfDurationMs")) {
    return { document: null, reason: "clock" };
  }
  const half = clock.halfDurationMs;
  if (typeof half !== "number" || !Number.isInteger(half) || half <= 0 || half > 0x1fffffffffffff) {
    return { document: null, reason: "halfDurationMs" };
  }
  const rules = readRules(map.competitionRules);
  if (rules === undefined) return { document: null, reason: "competitionRules" };
  const document = {
    matchId: map.matchId,
    recipientInstallationId: map.recipientInstallationId,
    principalId: map.principalId,
    homeTeamId: home.teamId,
    homeName: home.name,
    awayTeamId: away.teamId,
    awayName: away.name,
    halfDurationMs: half,
    participants: participants,
    competitionRules: rules,
  };
  const canonical = canonicalAssignmentEnvelopeV2(document);
  if (requirePortableCanonical
    ? canonical !== raw || !portableHeaderStrings(map)
    : canonical !== String(raw).trim()) {
    return { document: null, reason: "canonical" };
  }
  document.canonical = canonical;
  document.contentHash = sha256Hex(document.canonical);
  return { document: document, reason: "" };
}

// Called only after byte equality with the typed v2 encoder; depth and types
// are bounded by that schema. Dart and JS trim U+0085 differently.
function portableHeaderStrings(value) {
  if (value && typeof value === "object") {
    return Object.keys(value).every((key) => portableHeaderStrings(value[key]));
  }
  if (typeof value !== "string") return true;
  if (value.startsWith("\u0085") || value.endsWith("\u0085")) return false;
  for (let i = 0; i < value.length; i += 1) {
    const unit = value.charCodeAt(i);
    if (unit >= 0xd800 && unit <= 0xdbff) {
      const next = value.charCodeAt(++i);
      if (!(next >= 0xdc00 && next <= 0xdfff)) return false;
    } else if (unit >= 0xdc00 && unit <= 0xdfff) {
      return false;
    }
  }
  return true;
}

function readParticipants(value, homeTeamId, awayTeamId, requirePortableCanonical) {
  if (value === null) return null;
  if (!Array.isArray(value)) return undefined;
  const participants = [];
  const seen = requirePortableCanonical ? Object.create(null) : {};
  for (let i = 0; i < value.length; i += 1) {
    const item = value[i];
    if (!item || typeof item !== "object" || Array.isArray(item)) return undefined;
    const keys = Object.keys(item);
    const expected = ["participantId", "teamId", "name", "shirtNumber", "role"];
    if (keys.length !== expected.length || expected.some((key) => !Object.prototype.hasOwnProperty.call(item, key))) {
      return undefined;
    }
    if (!idOk(item.participantId) || !idOk(item.teamId)) return undefined;
    if (item.teamId !== homeTeamId && item.teamId !== awayTeamId) return undefined;
    if (item.name !== null && (typeof item.name !== "string" || item.name.length === 0 || item.name.length > 80 || item.name !== item.name.trim())) {
      return undefined;
    }
    if (item.shirtNumber !== null && (typeof item.shirtNumber !== "number" || !Number.isInteger(item.shirtNumber) || item.shirtNumber < 1 || item.shirtNumber > 99)) {
      return undefined;
    }
    if (item.role !== null && item.role !== "starter" && item.role !== "substitute") return undefined;
    if (seen[item.participantId]) return undefined;
    seen[item.participantId] = true;
    participants.push({
      participantId: item.participantId,
      teamId: item.teamId,
      name: item.name,
      shirtNumber: item.shirtNumber,
      role: item.role,
    });
  }
  return participants;
}

function readRules(value) {
  if (value === null) return null;
  if (!value || typeof value !== "object" || Array.isArray(value)) return undefined;
  const keys = Object.keys(value);
  if (keys.length !== 3 || !Object.prototype.hasOwnProperty.call(value, "rulesetId") || !Object.prototype.hasOwnProperty.call(value, "additionalPlayingPhase") || !Object.prototype.hasOwnProperty.call(value, "penaltyShootOutAfterMatchEnd")) {
    return undefined;
  }
  if (!idOk(value.rulesetId) || PHASES.indexOf(value.additionalPlayingPhase) < 0 || typeof value.penaltyShootOutAfterMatchEnd !== "boolean") {
    return undefined;
  }
  return {
    rulesetId: value.rulesetId,
    additionalPlayingPhase: value.additionalPlayingPhase,
    penaltyShootOutAfterMatchEnd: value.penaltyShootOutAfterMatchEnd,
  };
}
