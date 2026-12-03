// A controlled subset of the Dart adapter-local-v1 Match Record encoding.
// Capture intent for temporal facts lives in the enclosing test journal entry.
export function exactFields(value, fields) {
  return value !== null && typeof value === "object" && !Array.isArray(value) &&
    Object.keys(value).length === fields.length &&
    fields.every((key) => Object.prototype.hasOwnProperty.call(value, key));
}

export function validId(value) {
  return typeof value === "string" && value.length > 0 && value.length <= 128 &&
    value === value.trim() && !/[\u0000-\u001f]/.test(value);
}

export function validRecordedAt(value) {
  if (typeof value !== "string" ||
      !/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}(?:\d{3})?Z$/.test(value)) return false;
  const milliseconds = value.slice(0, 23) + "Z";
  const parsed = new Date(milliseconds);
  return Number.isFinite(parsed.getTime()) && parsed.toISOString() === milliseconds;
}

function isTeam(context, id) {
  return id === context.homeTeamId || id === context.awayTeamId;
}

const subjectKinds = ["PARTICIPANT", "TEAM_OFFICIAL"];
const situations = ["onField", "temporarilyOffField", "substitute", "substituted"];

function boundTeam(bindings, context, kind, id) {
  const teams = new Set(bindings.filter((binding) =>
    binding.matchId === context.matchId && binding.subjectKind === kind && binding.subjectId === id
  ).map((binding) => binding.teamId));
  if (teams.size !== 1) return null;
  const [team] = teams;
  return isTeam(context, team) ? team : null;
}

function sourceSubject(payload) {
  return payload.type === "v1-yellow-card"
    ? ["PARTICIPANT", payload.participantId]
    : [payload.subjectKind, payload.subjectId];
}

function validCautionLinks(payload, links, history) {
  if (payload.pathway === "DIRECT") return links.length === 0;
  if (payload.pathway !== "SECOND_CAUTION") return false;
  const first = payload.firstStandingCautionRecordId;
  const second = payload.secondCautionRecordId;
  if (!validId(first) || !validId(second) || first === second ||
      links.length !== 2 || !links.includes(first) || !links.includes(second)) return false;
  const cautions = [history.get(first), history.get(second)];
  return cautions.every((record) => {
    if (!record || record.payload.semanticType !== "YELLOW_CARD") return false;
    const [kind, id] = sourceSubject(record.payload);
    return kind === payload.subjectKind && id === payload.subjectId &&
      record.payload.accountingScope === payload.accountingScope;
  }) && cautions[0].originSequence < cautions[1].originSequence;
}

function validSportingPayload(payload, links, history, context, bindings) {
  const fields = ["type", "semanticType", "captureIntentId"];
  switch (payload.semanticType) {
    case "GOAL":
      return exactFields(payload, [...fields, "scoringTeamId"]) &&
        payload.type === "v1-goal" && isTeam(context, payload.scoringTeamId) && links.length === 0;
    case "YELLOW_CARD": {
      const [kind, id] = sourceSubject(payload);
      if (!subjectKinds.includes(kind) || !validId(id) ||
          !boundTeam(bindings, context, kind, id) || payload.accountingScope !== "MATCH" ||
          links.length !== 0) return false;
      fields.push("accountingScope");
      if ("situationAtDetermination" in payload) {
        if (kind !== "PARTICIPANT" || !situations.includes(payload.situationAtDetermination)) return false;
        fields.push("situationAtDetermination");
      }
      if (payload.type === "v1-yellow-card") return exactFields(payload, [...fields, "participantId"]);
      return payload.type === "v2-yellow-card" && payload.yellowSchemaVersion === 2 &&
        exactFields(payload, [...fields, "yellowSchemaVersion", "subjectKind", "subjectId"]);
    }
    case "SEND_OFF": {
      fields.push("subjectKind", "subjectId", "pathway", "accountingScope");
      if (payload.pathway === "SECOND_CAUTION") {
        fields.push("firstStandingCautionRecordId", "secondCautionRecordId");
      }
      return exactFields(payload, fields) && payload.type === "v1-send-off" &&
        payload.accountingScope === "MATCH" && subjectKinds.includes(payload.subjectKind) &&
        validId(payload.subjectId) && !!boundTeam(bindings, context, payload.subjectKind, payload.subjectId) &&
        validCautionLinks(payload, links, history);
    }
    case "SUBSTITUTION":
      return exactFields(payload, [...fields, "outgoingParticipantId", "incomingParticipantId", "teamId"]) &&
        payload.type === "v1-substitution" && links.length === 0 && isTeam(context, payload.teamId) &&
        payload.outgoingParticipantId !== payload.incomingParticipantId &&
        [payload.outgoingParticipantId, payload.incomingParticipantId].every((id) =>
          validId(id) && boundTeam(bindings, context, "PARTICIPANT", id) === payload.teamId);
    default:
      return false;
  }
}

export function recordProblem(entry, context, bindings, records, startMode = null) {
  if (!exactFields(entry, ["captureIntentId", "record"]) || !validId(entry.captureIntentId)) return "invalid-intent";
  const record = entry.record;
  if (!exactFields(record, [
    "storageEncoding", "recordId", "matchId", "recordKind", "schemaVersion", "recordedAt",
    "originDeviceId", "originSequence", "temporalContext", "authorityContext", "relationships",
    "payload", "integrity",
  ])) return "invalid-record";
  if (record.matchId !== context.matchId) return "cross-match";
  const authority = record.authorityContext;
  if (!exactFields(authority, ["scope", "principalId", "activeCaptureDeviceId", "generation"]) ||
      authority.scope !== "MAIN_REFEREE") return "invalid-authority";
  if (authority.principalId !== context.principalId || authority.generation !== context.generation ||
      authority.activeCaptureDeviceId !== context.writerDeviceId ||
      record.originDeviceId !== context.writerDeviceId) return "authority-conflict";
  const payload = record.payload;
  const refs = record.integrity && record.integrity.evidenceRefs;
  if (record.storageEncoding !== "adapter-local-v1" || record.schemaVersion !== 1 ||
      !validId(record.recordId) ||
      !validRecordedAt(record.recordedAt) ||
      !exactFields(record.integrity, ["evidenceRefs"]) || !Array.isArray(refs) ||
      refs.length === 0 || !refs.every(validId) ||
      !payload || typeof payload !== "object" || Array.isArray(payload) ||
      !Array.isArray(record.relationships)) return "invalid-record";
  const temporal = record.temporalContext;
  if (startMode === "anchored-start-only" && records.size >= 2) return "start-only";
  if (startMode && records.size === 1) {
    if (!exactFields(temporal, ["evidenceIds", "domainClockPolicyVersion"]) ||
        temporal.domainClockPolicyVersion !== "domain-clock-v1" ||
        !Array.isArray(temporal.evidenceIds) || temporal.evidenceIds.length !== 1 ||
        !validId(temporal.evidenceIds[0])) return "start-anchor-required";
  } else if (temporal !== null) {
    return "invalid-record";
  }
  if (Number.isSafeInteger(record.originSequence) &&
      record.originSequence > 0 && record.originSequence <= records.size) return "sequence-conflict";
  if (record.originSequence !== records.size + 1) return "sequence-gap";
  if (!record.relationships.every((link) =>
    exactFields(link, ["kind", "targetRecordId"]) && link.kind === "CAUSAL" &&
    records.has(link.targetRecordId))) return "dependency";
  const links = record.relationships.map((link) => link.targetRecordId);

  // The test stream begins with two prescribed prerequisites. This is a
  // narrower history witness than the Domain score proof requires.
  if (records.size < 2) {
    const first = records.size === 0;
    const fields = first ? ["type", "semanticType"] : ["type", "semanticType", "periodIndex"];
    const semantic = first ? "MATCH_STARTED" : "PERIOD_STARTED";
    const valid = exactFields(payload, fields) && payload.type === "v1-temporal-transition" &&
      payload.semanticType === semantic && record.recordKind === "temporalFact" &&
      (first ? links.length === 0 : payload.periodIndex === 1 && links.length === 1);
    return valid ? "" : "start-prerequisite";
  }
  return record.recordKind === "humanDetermination" && payload.captureIntentId === entry.captureIntentId &&
    validSportingPayload(payload, links, records, context, bindings) ? "" : "invalid-sporting-payload";
}
