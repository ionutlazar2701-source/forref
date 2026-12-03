import { LAW12_REPORT_CATALOGUE } from "../../utils/law12_report_catalogue.js";
import { options, root } from "./controlled_memory_fixture.js";

export const participant = { kind: "PARTICIPANT", id: "participant-a" };
export const official = { kind: "TEAM_OFFICIAL", id: "official-a" };

export const catalogue = {
  version: "fixture-2026-01",
  entries: [
    { code: "DISSENT", sanction: "YELLOW_CARD", subjectKinds: ["PARTICIPANT", "TEAM_OFFICIAL"] },
    { code: "RECKLESS", sanction: "YELLOW_CARD", subjectKinds: ["PARTICIPANT"] },
    { code: "VIOLENT_CONDUCT", sanction: "SEND_OFF", subjectKinds: ["PARTICIPANT", "TEAM_OFFICIAL"] },
  ],
};
export const dissent = { code: "DISSENT", catalogueVersion: catalogue.version };

export const commands = {
  match: { type: "MATCH_STARTED" },
  period: { type: "PERIOD_STARTED" },
  homeGoal: { type: "GOAL", teamId: root.homeTeamId },
  awayGoal: { type: "GOAL", teamId: root.awayTeamId },
  yellow: { type: "YELLOW_CARD", subject: participant, reason: null },
  direct: { type: "SEND_OFF", subject: official, pathway: "DIRECT", reason: null },
  observation: {
    type: "YELLOW_CARD", teamId: root.homeTeamId, subjectKind: "PARTICIPANT",
    labels: { subject: "shirt #10" }, temporalEvidence: { trust: "unverified", refs: ["fixture-display-witness"] },
    reason: dissent,
  },
};

export function captureOptions(dir, prefix = "fixture") {
  let index = 0;
  return {
    ...options(dir), exclusiveWriter: true, catalogue,
    allocateIntentId: () => prefix + "-" + (++index),
    fixtureRecordedAt: () => "2026-10-02T12:00:00.000Z",
  };
}

export function law12Reason(code) {
  return { code, catalogueVersion: LAW12_REPORT_CATALOGUE.version };
}

export function law12CaptureOptions(dir, prefix) {
  return { ...captureOptions(dir, prefix), catalogue: LAW12_REPORT_CATALOGUE };
}
