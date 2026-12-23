import { LAW12_REPORT_CATALOGUE } from "./law12_report_catalogue.js";

// Practice-only reporting vocabulary. Never feed these entries to Match Memory.
export const REHEARSAL_LAW12_VERSION = "forref.rehearsal-law12.v1";
export const PARTICIPANT = "PARTICIPANT";
export const TEAM_OFFICIAL = "TEAM_OFFICIAL";
export const YELLOW = "YELLOW_CARD";
export const RED = "SEND_OFF";

export function disciplineReasons(sanction, kind) {
  if (kind !== PARTICIPANT && kind !== TEAM_OFFICIAL) return [];
  const codes = LAW12_REPORT_CATALOGUE.entries
    .filter((entry) => entry.sanction === sanction && entry.subjectKinds.includes(kind))
    .map((entry) => entry.code);
  // An explicit choice by the referee, not a red generated from counting yellows.
  if (sanction === RED) codes.push("SECOND_CAUTION");
  return codes;
}

export function teamParticipants(header, teamId) {
  return (header.participants || []).filter((entry) => entry.teamId === teamId);
}

export function validateDiscipline(header, teamId, value) {
  if (teamId !== header.homeTeamId && teamId !== header.awayTeamId) return null;
  if (!value || typeof value !== "object" || Array.isArray(value) || Object.keys(value).length !== 5) return null;
  const { sanction, kind, participantId, code, catalogueVersion } = value;
  if (sanction !== YELLOW && sanction !== RED) return null;
  const reasons = disciplineReasons(sanction, kind);
  if (catalogueVersion !== REHEARSAL_LAW12_VERSION || !reasons.length ||
      (code !== "UNSPECIFIED" && !reasons.includes(code))) return null;
  if (participantId !== null && (kind !== PARTICIPANT || typeof participantId !== "string" ||
      !teamParticipants(header, teamId).some((entry) => entry.participantId === participantId))) return null;
  return { sanction, kind, participantId, code, catalogueVersion };
}
