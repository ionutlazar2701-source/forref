import { controlledCanonical } from "./controlled_match_memory.js";
import { exactFields, validId, validRecordedAt } from "./controlled_match_record.js";
import { sha256Hex } from "./sha256_hex.js";

const clockPolicy = "domain-clock-v1";

function digest(value) {
  return sha256Hex(controlledCanonical(value));
}

export function validDeclaration(value, context) {
  if (!exactFields(value, ["intentId", "matchId", "contentHash", "anchor"]) ||
      !validId(value.intentId) || value.matchId !== context.matchId || value.contentHash !== context.contentHash) return false;
  const anchor = value.anchor;
  return exactFields(anchor, ["kind", "capturedAt", "continuityDomainId", "monotonicElapsedMs"]) &&
    anchor.kind === "START_GAME_DECLARATION" && validRecordedAt(anchor.capturedAt) &&
    validId(anchor.continuityDomainId) && Number.isSafeInteger(anchor.monotonicElapsedMs) && anchor.monotonicElapsedMs >= 0;
}

export function preparedRecords(context, declaration, scope) {
  const declarationHash = digest([scope, declaration]);
  const intentHash = digest([scope, declaration.intentId]);
  const anchor = { evidenceId: "declaration-" + declarationHash, ...declaration.anchor };
  const make = (sequence, semanticType, predecessor) => {
    const recordId = "watch-start-" + intentHash + "-" + sequence;
    const period = predecessor !== undefined;
    return {
      captureIntentId: "watch-intent-" + intentHash + "-" + sequence,
      record: {
        storageEncoding: "adapter-local-v1", recordKind: "temporalFact", schemaVersion: 1,
        recordId, matchId: context.matchId, recordedAt: anchor.capturedAt,
        originDeviceId: context.writerDeviceId, originSequence: sequence,
        temporalContext: period ? { evidenceIds: [anchor.evidenceId], domainClockPolicyVersion: clockPolicy } : null,
        authorityContext: {
          scope: "MAIN_REFEREE", principalId: context.principalId,
          activeCaptureDeviceId: context.writerDeviceId, generation: context.generation,
        },
        relationships: period ? [{ kind: "CAUSAL", targetRecordId: predecessor }] : [],
        payload: { type: "v1-temporal-transition", semanticType, ...(period ? { periodIndex: 1 } : {}) },
        integrity: { evidenceRefs: [recordId] },
      },
    };
  };
  const start = make(1, "MATCH_STARTED");
  return { anchor, entries: [start, make(2, "PERIOD_STARTED", start.record.recordId)] };
}

export function startAttachment(context, prepared) {
  return {
    matchId: context.matchId, contentHash: context.contentHash, principalId: context.principalId,
    writerDeviceId: context.writerDeviceId, generation: context.generation,
    matchStartedRecordId: prepared.entries[0].record.recordId,
    periodStartedRecordId: prepared.entries[1].record.recordId,
    periodIndex: 1, halfDurationMs: context.halfDurationMs, anchor: prepared.anchor,
    temporalTrust: "controlled-declaration-verified", continuity: "unassessed",
    domainClockPolicyVersion: clockPolicy, recovery: "verified",
  };
}
