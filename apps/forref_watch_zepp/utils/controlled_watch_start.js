import { openCaptureLedger } from "./controlled_capture_ledger.js";
import { exactFields, validId, validRecordedAt } from "./controlled_match_record.js";
import {
  CONTROLLED_START_NAMESPACE, controlledCanonical, hasControlledFilePort, openControlledWatchMatchMemory,
} from "./controlled_match_memory.js";
import { resolveSelectedMatch } from "./selected_match.js";
import { sha256Hex } from "./sha256_hex.js";

export const CONTROLLED_START_VERSION = "forref.controlled-watch-start.v1";
const clockPolicy = "domain-clock-v1";
const unavailable = Object.freeze({ kind: "ScoreUnavailable" });
const writers = new Set();

function digest(value) {
  return sha256Hex(controlledCanonical(value));
}

function same(left, right) {
  return controlledCanonical(left) === controlledCanonical(right);
}

function validDeclaration(value, context) {
  if (!exactFields(value, ["intentId", "matchId", "contentHash", "anchor"]) ||
      !validId(value.intentId) || value.matchId !== context.matchId || value.contentHash !== context.contentHash) return false;
  const anchor = value.anchor;
  return exactFields(anchor, ["kind", "capturedAt", "continuityDomainId", "monotonicElapsedMs"]) &&
    anchor.kind === "START_GAME_DECLARATION" && validRecordedAt(anchor.capturedAt) &&
    validId(anchor.continuityDomainId) && Number.isSafeInteger(anchor.monotonicElapsedMs) && anchor.monotonicElapsedMs >= 0;
}

function preparedRecords(context, declaration, scope) {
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

/**
 * Controlled declaration/commit experiment. No live clock or official writer
 * is opened by this port. The host owns the exclusive writer precondition.
 */
export function openControlledWatchStart(options) {
  const matchId = options?.matchId;
  const config = { ...options, matchId, startFixture: true, subjectBindings: [] };
  const memory = openControlledWatchMatchMemory(config);

  function result(status, reason = "", state = {}) {
    const receiptCount = state.receiptCount ?? 0;
    const recordsVerified = state.verifiedCount ?? null;
    const ready = (status === "VerifiedStart" || status === "ValidReplay") &&
      receiptCount === 2 && recordsVerified === 2;
    const entries = state.prepared?.entries;
    const context = state.context;
    return {
      version: CONTROLLED_START_VERSION, matchId, status, reason,
      intentId: state.declaration?.intentId ?? null,
      receiptCount, recordsVerified,
      recovery: ready ? "verified" : ["IntentPending", "IncompleteStart"].includes(status) ? "resume-original" :
        status === "OutcomeUnknown" ? "inspect-original" : "none",
      score: ready ? state.sport.score : unavailable,
      attachment: ready ? {
        matchId, contentHash: context.contentHash, principalId: context.principalId,
        writerDeviceId: context.writerDeviceId, generation: context.generation,
        matchStartedRecordId: entries[0].record.recordId,
        periodStartedRecordId: entries[1].record.recordId,
        periodIndex: 1, halfDurationMs: context.halfDurationMs, anchor: state.prepared.anchor,
        temporalTrust: "controlled-declaration-verified", continuity: "unassessed",
        domainClockPolicyVersion: clockPolicy, recovery: "verified",
      } : null,
      captureStorageCertified: false, authoritativeCaptureAdmitted: false, officialFirstHalfAuthorized: false,
    };
  }

  function load() {
    if (config.controlled !== true || config.exclusiveWriter !== true || !hasControlledFilePort(config.fs)) {
      return { problem: "controlled-exclusive-writer-required", closed: true };
    }
    const selected = resolveSelectedMatch(config);
    if (!selected.ok || selected.context.admissionState !== "WATCH_ACTIVATED") {
      return { problem: selected.reason || "activation-required", closed: true };
    }
    const context = selected.context;
    const scope = digest([CONTROLLED_START_VERSION, context.contentHash]);
    try {
      const ledger = openCaptureLedger(config.fs, matchId, scope, CONTROLLED_START_NAMESPACE);
      const stored = ledger.read();
      const sport = memory.read();
      const receipts = stored.rows.slice(1);
      const state = { context, scope, ledger, stored, sport, receiptCount: receipts.length };
      if (stored.rows.length === 0) {
        return sport.status === "read" && sport.entries.length === 0
          ? { ...state, verifiedCount: 0 } : { ...state, problem: "unproven-start-history" };
      }
      const first = stored.rows[0];
      if (!exactFields(first, ["kind", "declaration", "prepared"]) || first.kind !== "start-intent" ||
          !validDeclaration(first.declaration, context)) return { ...state, problem: "declaration-evidence-invalid" };
      const declaration = first.declaration;
      const prepared = first.prepared;
      if (!same(prepared, preparedRecords(context, declaration, scope))) {
        return { ...state, declaration, problem: "declaration-evidence-conflict" };
      }
      if (receipts.length > 2 || !receipts.every((row, i) =>
        exactFields(row, ["kind", "recordId"]) && row.kind === "receipt" &&
        row.recordId === prepared.entries[i].record.recordId)) return { ...state, problem: "invalid-start-receipt" };
      Object.assign(state, { declaration, prepared });
      if (sport.status !== "read") {
        return receipts.length === 2 ? { ...state, problem: sport.reason } : state;
      }
      const verifiedCount = sport.entries.length;
      if (verifiedCount < receipts.length || verifiedCount > Math.min(receipts.length + 1, 2) ||
          !same(sport.entries, prepared.entries.slice(0, verifiedCount))) {
        return { ...state, problem: "start-frontier-mismatch" };
      }
      return { ...state, verifiedCount };
    } catch (error) {
      return { problem: "unverified-start-intent" };
    }
  }

  function view(state) {
    if (state.problem) return result(state.closed ? "Refused" : "OutcomeUnknown", state.problem, state);
    if (state.receiptCount === 2) return result("VerifiedStart", "", state);
    if (state.verifiedCount === undefined || state.verifiedCount === 2) {
      return result("OutcomeUnknown", state.sport.reason || "start-receipt-pending", state);
    }
    if (state.declaration) {
      return result(state.verifiedCount === 0 ? "IntentPending" : "IncompleteStart", "resume-original-declaration", state);
    }
    return result("NotStarted", "", state);
  }

  function advance(initial) {
    let state = initial;
    while (state.receiptCount < 2) {
      const expected = state.prepared.entries.slice(0, state.receiptCount + 1);
      const entry = expected[expected.length - 1];
      const write = state.sport.status === "read"
        ? memory.append(entry)
        : memory.recoverWitness(entry, expected.slice(0, -1));
      if (write.status !== "local-record-verified" && write.status !== "replay") {
        return result("OutcomeUnknown", write.reason, { ...state, verifiedCount: null });
      }
      if (!same(write.entries, expected)) return result("OutcomeUnknown", "start-frontier-mismatch", state);
      const progress = { ...state, verifiedCount: expected.length };
      const problem = state.ledger.append(state.stored, { kind: "receipt", recordId: entry.record.recordId });
      if (problem) return result("OutcomeUnknown", problem, progress);
      state = load();
      if (state.problem) return view(state);
      if (!state.declaration || !same(initial.declaration, state.declaration) ||
          state.receiptCount !== expected.length) return result("OutcomeUnknown", "start-frontier-mismatch", state);
    }
    return view(state);
  }

  function exclusive(run) {
    if (writers.has(matchId)) return result("Refused", "writer-busy");
    writers.add(matchId);
    try {
      return run();
    } finally {
      writers.delete(matchId);
    }
  }

  return {
    read: () => view(load()),
    commitKickOff(input) {
      return exclusive(() => {
        let state = load();
        if (state.problem) return view(state);
        let declaration;
        try {
          declaration = JSON.parse(controlledCanonical(input));
        } catch (error) {
          return result("Refused", "invalid-declaration", state);
        }
        if (!validDeclaration(declaration, state.context)) return result("Refused", "invalid-declaration", state);
        if (state.declaration) {
          if (!same(declaration, state.declaration)) return result("Refused", "declaration-conflict", state);
          if (state.receiptCount === 2) return result("ValidReplay", "", state);
        } else {
          const prepared = preparedRecords(state.context, declaration, state.scope);
          const problem = state.ledger.append(state.stored, { kind: "start-intent", declaration, prepared }, 2);
          if (problem) return result("OutcomeUnknown", problem, { ...state, declaration });
          state = load();
          if (state.problem) return view(state);
          if (!state.declaration || !same(declaration, state.declaration)) {
            return result("OutcomeUnknown", "declaration-read-back-mismatch", state);
          }
        }
        return advance(state);
      });
    },
    recover() {
      return exclusive(() => {
        const state = load();
        if (state.problem || !state.declaration || state.receiptCount === 2) return view(state);
        return advance(state);
      });
    },
  };
}
