import { controlledCanonical } from "./controlled_match_memory.js";

function subjectKey(subject) {
  return controlledCanonical([subject.kind, subject.id]);
}

// Append-only MATCH-scope subset of Dart caution awareness. Corrections,
// shootout and supersessions are outside the demonstrated record vocabulary.
export function fixtureDiscipline(entries) {
  const subjects = new Map();
  const sendOffs = [];
  for (const { record } of entries) {
    const p = record.payload;
    if (p.semanticType !== "YELLOW_CARD" && p.semanticType !== "SEND_OFF") continue;
    const subject = p.type === "v1-yellow-card"
      ? { kind: "PARTICIPANT", id: p.participantId }
      : { kind: p.subjectKind, id: p.subjectId };
    const key = subjectKey(subject);
    if (!subjects.has(key)) subjects.set(key, { subject, standingCautionRecordIds: [], activeCautionSurface: true });
    const row = subjects.get(key);
    if (p.semanticType === "YELLOW_CARD") {
      row.standingCautionRecordIds.push(record.recordId);
    } else {
      row.activeCautionSurface = false;
      sendOffs.push({
        subject, recordId: record.recordId, pathway: p.pathway,
        firstCautionRecordId: p.firstStandingCautionRecordId ?? null,
        secondCautionRecordId: p.secondCautionRecordId ?? null,
      });
    }
  }
  const standingCautions = [...subjects.values()].map((row) => {
    const [first, second] = row.standingCautionRecordIds;
    return {
      ...row,
      standingCount: row.standingCautionRecordIds.length,
      secondCautionSituation: second !== undefined,
      firstCautionRecordId: first ?? null,
      secondCautionRecordId: second ?? null,
      pendingSendOff: second !== undefined && row.activeCautionSurface,
    };
  });
  return { standingCautions, sendOffs };
}

export function fixtureSubject(bindings, context, subject) {
  const teams = new Set(bindings.filter((binding) =>
    binding.matchId === context.matchId &&
    binding.subjectKind === subject.kind && binding.subjectId === subject.id
  ).map((binding) => binding.teamId));
  if (teams.size !== 1) return { status: teams.size ? "ambiguous" : "unresolved" };
  const [teamId] = teams;
  return teamId === context.homeTeamId || teamId === context.awayTeamId
    ? { status: "bound", teamId }
    : { status: "unresolved" };
}
