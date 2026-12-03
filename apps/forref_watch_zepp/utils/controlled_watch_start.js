import { commitReceiptedRecord, openCaptureLedger } from "./controlled_capture_ledger.js";
import { indexStartPrefix } from "./controlled_start_prefix.js";
import { preparedRecords, startAttachment, validDeclaration } from "./controlled_start_declaration.js";
import {
  CONTROLLED_START_NAMESPACE, controlledCanonical, hasControlledFilePort, openControlledWatchMatchMemory,
} from "./controlled_match_memory.js";
import { resolveSelectedMatch } from "./selected_match.js";
import { sha256Hex } from "./sha256_hex.js";

export const CONTROLLED_START_VERSION = "forref.controlled-watch-start.v1";
const unavailable = Object.freeze({ kind: "ScoreUnavailable" });
const writers = new Set();

function digest(value) {
  return sha256Hex(controlledCanonical(value));
}

function same(left, right) {
  return controlledCanonical(left) === controlledCanonical(right);
}

/**
 * Controlled declaration/commit experiment. No live clock or official writer
 * is opened by this port. The host owns the exclusive writer precondition.
 */
export function openControlledWatchStart(options) {
  const matchId = options?.matchId;
  const config = { ...options, matchId, startFixture: true, unifiedCapture: false, subjectBindings: [] };
  const memory = openControlledWatchMatchMemory(config);

  function result(status, reason = "", state = {}) {
    const receiptCount = state.receiptCount ?? 0;
    const recordsVerified = state.verifiedCount ?? null;
    const ready = (status === "VerifiedStart" || status === "ValidReplay") &&
      receiptCount === 2 && recordsVerified === 2;
    return {
      version: CONTROLLED_START_VERSION, matchId, status, reason,
      intentId: state.declaration?.intentId ?? null,
      receiptCount, recordsVerified,
      recovery: ready ? "verified" : ["IntentPending", "IncompleteStart"].includes(status) ? "resume-original" :
        status === "OutcomeUnknown" ? "inspect-original" : "none",
      score: ready ? state.sport.score : unavailable,
      attachment: ready ? startAttachment(state.context, state.prepared) : null,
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
      const prefix = indexStartPrefix(stored.rows, context, scope);
      const state = { context, scope, ledger, stored, sport, ...prefix };
      if (prefix.problem) return state;
      if (stored.rows.length === 0) {
        return sport.status === "read" && sport.entries.length === 0
          ? { ...state, verifiedCount: 0 } : { ...state, problem: "unproven-start-history" };
      }
      if (prefix.rowsConsumed !== stored.rows.length) return { ...state, problem: "invalid-start-receipt" };
      const { prepared, receiptCount } = prefix;
      if (sport.status !== "read") {
        return receiptCount === 2 ? { ...state, problem: sport.reason } : state;
      }
      const verifiedCount = sport.entries.length;
      if (verifiedCount < receiptCount || verifiedCount > Math.min(receiptCount + 1, 2) ||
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
      const expectedCount = state.receiptCount + 1;
      const write = commitReceiptedRecord(memory, state, state.pending.entry);
      if (write.reason) {
        return result("OutcomeUnknown", write.reason, { ...state, verifiedCount: write.recordsVerified ?? null });
      }
      state = load();
      if (state.problem) return view(state);
      if (!state.declaration || !same(initial.declaration, state.declaration) ||
          state.receiptCount !== expectedCount) return result("OutcomeUnknown", "start-frontier-mismatch", state);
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
