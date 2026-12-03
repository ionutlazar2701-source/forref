import { controlledCanonical } from "./controlled_match_memory.js";
import { exactFields, validId } from "./controlled_match_record.js";
import { fixtureDiscipline, fixtureSubject } from "./controlled_capture_projection.js";
import { sha256Hex } from "./sha256_hex.js";

export function sanction(type) {
  return type === "YELLOW_CARD" || type === "SEND_OFF";
}

export function subjectKind(kind) {
  return kind === "PARTICIPANT" || kind === "TEAM_OFFICIAL";
}

export function teamIn(context, teamId) {
  return teamId === context.homeTeamId || teamId === context.awayTeamId;
}

export function validReason(reason, type, kind, catalogue, pathway) {
  return exactFields(reason, ["code", "catalogueVersion"]) && validId(reason.code) &&
    reason.catalogueVersion === catalogue.version && (type !== "SEND_OFF" || pathway === "DIRECT") &&
    catalogue.entries.some((row) => row.code === reason.code && row.sanction === type && row.subjectKinds.includes(kind));
}

export function observationProblem(observation, context, catalogue, bindings) {
  const fields = ["type", "teamId", "subjectKind", "labels", "temporalEvidence", "reason"];
  if (observation?.type === "SEND_OFF") fields.push("pathway");
  if (observation?.type === "SUBSTITUTION") fields.push("completion");
  if (observation?.type === "SUBSTITUTION" && Object.prototype.hasOwnProperty.call(observation, "knownParticipants")) {
    fields.push("knownParticipants");
  }
  if (sanction(observation?.type) && Object.prototype.hasOwnProperty.call(observation, "knownSubject")) {
    fields.push("knownSubject");
  }
  if (!exactFields(observation, fields) || !teamIn(context, observation.teamId)) return "observation-fields";
  const { type, labels, temporalEvidence, reason } = observation;
  if (!sanction(type) && type !== "SUBSTITUTION") return "observation-type";
  if (type === "SEND_OFF" && !["DIRECT", "SECOND_CAUTION", "unresolved"].includes(observation.pathway)) return "observation-pathway";
  if (type === "SUBSTITUTION" && !["prepared", "completed", "unresolved"].includes(observation.completion)) return "observation-completion";
  if (sanction(type) ? !subjectKind(observation.subjectKind) : observation.subjectKind !== "PARTICIPANT") {
    return "observation-subject";
  }
  if ("knownParticipants" in observation) {
    const known = observation.knownParticipants;
    if (!exactFields(known, ["outgoingId", "incomingId"]) || known.outgoingId === known.incomingId ||
        ![known.outgoingId, known.incomingId].every((id) =>
          id === null || validId(id) && fixtureSubject(bindings, context, {
            kind: "PARTICIPANT", id,
          }).teamId === observation.teamId)) return "observation-participant-binding";
  }
  if ("knownSubject" in observation) {
    const known = observation.knownSubject;
    if (!exactFields(known, ["kind", "id"]) || known.kind !== observation.subjectKind ||
        !validId(known.id) || fixtureSubject(bindings, context, known).teamId !== observation.teamId) {
      return "observation-subject-binding";
    }
  }
  const names = type === "SUBSTITUTION" ? ["outgoing", "incoming"] : ["subject"];
  if (!exactFields(labels, names) || !names.every((name) => {
    const label = labels[name];
    return typeof label === "string" && label.length <= 128 && !/[\u0000-\u001f]/.test(label) &&
      label.trim().length > 0;
  })) return "observation-labels";
  if (!exactFields(temporalEvidence, ["trust", "refs"]) ||
      !Array.isArray(temporalEvidence.refs) || !temporalEvidence.refs.every(validId) ||
      !(temporalEvidence.trust === "unavailable" && temporalEvidence.refs.length === 0 ||
        temporalEvidence.trust === "unverified" && temporalEvidence.refs.length > 0)) return "observation-time";
  if (reason !== null && !validReason(reason, type, observation.subjectKind, catalogue, observation.pathway)) return "reason-incompatible";
  return "";
}

function sportingPayload(command, context, bindings, confirmed) {
  const { type, subject } = command;
  if (type === "GOAL") {
    return exactFields(command, ["type", "teamId"]) && teamIn(context, command.teamId)
      ? { type: "v1-goal", scoringTeamId: command.teamId } : null;
  }
  if (type === "SUBSTITUTION") {
    return exactFields(command, ["type", "teamId", "outgoingId", "incomingId"]) &&
      teamIn(context, command.teamId) && command.outgoingId !== command.incomingId &&
      [command.outgoingId, command.incomingId].every((id) =>
        validId(id) && fixtureSubject(bindings, context, { kind: "PARTICIPANT", id }).teamId === command.teamId)
      ? { type: "v1-substitution", teamId: command.teamId,
        outgoingParticipantId: command.outgoingId, incomingParticipantId: command.incomingId } : null;
  }
  if (!sanction(type) || !exactFields(subject, ["kind", "id"]) || !subjectKind(subject.kind) ||
      !validId(subject.id) || fixtureSubject(bindings, context, subject).status !== "bound") return null;
  const row = fixtureDiscipline(confirmed).standingCautions.find((candidate) =>
    candidate.subject.kind === subject.kind && candidate.subject.id === subject.id);
  if (row && !row.activeCautionSurface) return null;
  const discipline = { subjectKind: subject.kind, subjectId: subject.id, accountingScope: "MATCH" };
  if (type === "YELLOW_CARD" && exactFields(command, ["type", "subject", "reason"]) && !row?.pendingSendOff) {
    return { type: "v2-yellow-card", yellowSchemaVersion: 2, ...discipline };
  }
  if (type !== "SEND_OFF") return null;
  const base = ["type", "subject", "reason", "pathway"];
  if (command.pathway === "DIRECT" && exactFields(command, base)) {
    return { type: "v1-send-off", pathway: "DIRECT", ...discipline };
  }
  if (command.pathway === "SECOND_CAUTION" && exactFields(command, [...base, "firstCautionRecordId", "secondCautionRecordId"]) &&
      row?.pendingSendOff && command.firstCautionRecordId === row.firstCautionRecordId &&
      command.secondCautionRecordId === row.secondCautionRecordId) {
    return {
      type: "v1-send-off", pathway: "SECOND_CAUTION", ...discipline,
      firstStandingCautionRecordId: command.firstCautionRecordId, secondCautionRecordId: command.secondCautionRecordId,
    };
  }
  return null;
}

export function buildEntry(command, captureIntentId, context, bindings, confirmed, recordedAt, recordScope) {
  const temporal = command.type === "MATCH_STARTED" || command.type === "PERIOD_STARTED";
  let payload;
  let dependencies = [];
  if (temporal && exactFields(command, ["type"])) {
    payload = { type: "v1-temporal-transition" };
    if (command.type === "PERIOD_STARTED") {
      if (confirmed.length !== 1) return null;
      payload.periodIndex = 1;
      dependencies = [confirmed[0].record.recordId];
    }
  } else {
    payload = sportingPayload(command, context, bindings, confirmed);
    if (!payload) return null;
    payload.captureIntentId = captureIntentId;
    if (payload.pathway === "SECOND_CAUTION") {
      dependencies = [payload.firstStandingCautionRecordId, payload.secondCautionRecordId];
    }
  }
  const identity = [context.matchId, context.writerDeviceId, captureIntentId];
  if (recordScope !== undefined) identity.push(recordScope);
  const recordId = "watch-test-" + sha256Hex(controlledCanonical(identity));
  return {
    captureIntentId,
    record: {
      storageEncoding: "adapter-local-v1", recordId, matchId: context.matchId,
      recordKind: temporal ? "temporalFact" : "humanDetermination", schemaVersion: 1,
      recordedAt, originDeviceId: context.writerDeviceId, originSequence: confirmed.length + 1,
      temporalContext: null,
      authorityContext: {
        scope: "MAIN_REFEREE", principalId: context.principalId,
        activeCaptureDeviceId: context.writerDeviceId, generation: context.generation,
      },
      relationships: dependencies.map((targetRecordId) => ({ kind: "CAUSAL", targetRecordId })),
      payload: { ...payload, semanticType: command.type },
      integrity: { evidenceRefs: [recordId] },
    },
  };
}
