import {
  CONTROLLED_CAPTURE_NAMESPACE, CONTROLLED_MATCH_NAMESPACE, CONTROLLED_UTC_SCORE_NAMESPACE, CONTROLLED_RECORD_CAPACITY, CONTROLLED_RECORD_FRAME_BYTES, controlledCanonical, hasControlledFilePort, openControlledWatchMatchMemory,
} from "./controlled_match_memory.js";
import { exactFields, recordProblem, validId } from "./controlled_match_record.js";
import { commitReceiptedRecord, openCaptureLedger, indexCaptureLedger } from "./controlled_capture_ledger.js";
import { buildEntry, observationProblem, sanction, subjectKind, validReason } from "./controlled_capture_command.js";
import { preparedRecords, startAttachment, validDeclaration, validUtcDeclaration } from "./controlled_start_declaration.js";
import { indexStartPrefix } from "./controlled_start_prefix.js";
import { fixtureDiscipline, fixtureSubject } from "./controlled_capture_projection.js";
import { resolveSelectedMatch } from "./selected_match.js";
import { LAW12_REPORT_CATALOGUE } from "./law12_report_catalogue.js";
import { sha256Hex } from "./sha256_hex.js";

export const CONTROLLED_UTC_SCORE_VERSION = "forref.controlled-utc-score.v1";
export const CONTROLLED_MATCH_VERSION = "forref.controlled-match-memory.v1";
export const CONTROLLED_CAPTURE_VERSION = "forref.controlled-watch-capture.v1";
const unavailable = Object.freeze({ kind: "ScoreUnavailable" });
const activeWriters = new Set();

function comparable(value) {
  return JSON.parse(controlledCanonical(value));
}

function same(left, right) {
  return controlledCanonical(left) === controlledCanonical(right);
}

function catalogueValid(catalogue) {
  if (!exactFields(catalogue, ["version", "entries"]) || !validId(catalogue.version) ||
      !Array.isArray(catalogue.entries)) return false;
  const byCode = new Map();
  for (const row of catalogue.entries) {
    const fields = ["code", "sanction", "subjectKinds"];
    if (row && Object.prototype.hasOwnProperty.call(row, "parentCode")) fields.push("parentCode");
    if (!exactFields(row, fields) || !validId(row.code) || !sanction(row.sanction) || byCode.has(row.code) ||
        !Array.isArray(row.subjectKinds) || row.subjectKinds.length === 0 || !row.subjectKinds.every(subjectKind) ||
        new Set(row.subjectKinds).size !== row.subjectKinds.length) return false;
    byCode.set(row.code, row);
  }
  if (catalogue.version === LAW12_REPORT_CATALOGUE.version) {
    return byCode.size === LAW12_REPORT_CATALOGUE.entries.length &&
      LAW12_REPORT_CATALOGUE.entries.every((expected) => same(byCode.get(expected.code) ?? null, expected));
  }
  return catalogue.entries.every((row) => {
    if (row.parentCode == null) return true;
    const parent = byCode.get(row.parentCode);
    return parent && parent.parentCode == null && parent.sanction === row.sanction &&
      row.subjectKinds.every((kind) => parent.subjectKinds.includes(kind));
  });
}

function observationsResolved(state) {
  return [...state.observations.values()].every((item) => item.reconciliation.status === "reconciled");
}

function disciplineAvailable(state) {
  return !state.decision && !state.pending && state.sport.score.kind === "KnownScore" && observationsResolved(state);
}

function reasonState(reason) {
  return reason ? { status: "recorded", ...reason } : { status: "pending" };
}

function reconcileProblem(observation, command, context, bindings) {
  if (observation.type !== command.type) return "observation-type";
  if (observation.type === "SUBSTITUTION") {
    if (observation.teamId !== command.teamId) return "observation-team";
    const known = observation.knownParticipants;
    if (known && (known.outgoingId !== null && known.outgoingId !== command.outgoingId ||
        known.incomingId !== null && known.incomingId !== command.incomingId)) return "observation-participant-conflict";
    return "";
  }
  if (observation.subjectKind !== command.subject?.kind ||
      fixtureSubject(bindings, context, command.subject).teamId !== observation.teamId) {
    return "observation-subject";
  }
  if (observation.knownSubject && observation.knownSubject.id !== command.subject.id) return "observation-subject-conflict";
  if (observation.pathway && observation.pathway !== "unresolved" && observation.pathway !== command.pathway) {
    return "observation-pathway";
  }
  return "";
}

export function openControlledWatchCapture(options) {
  return openCapture(options, CONTROLLED_CAPTURE_NAMESPACE);
}

export function openControlledWatchMatch(options) {
  return openCapture(options, CONTROLLED_MATCH_NAMESPACE);
}

export function openControlledUtcScoreMatch(options) {
  return openCapture(options, CONTROLLED_UTC_SCORE_NAMESPACE);
}

function openCapture(options, namespace) {
  const matchId = options?.matchId;
  const unified = namespace !== CONTROLLED_CAPTURE_NAMESPACE;
  const utcOnly = namespace === CONTROLLED_UTC_SCORE_NAMESPACE;
  const config = {
    ...options, matchId, applicationCapture: true, startFixture: false,
    unifiedCapture: unified, utcScoreFixture: utcOnly,
  };
  const version = utcOnly ? CONTROLLED_UTC_SCORE_VERSION : unified ? CONTROLLED_MATCH_VERSION : CONTROLLED_CAPTURE_VERSION;
  const acceptsDeclaration = utcOnly ? validUtcDeclaration : validDeclaration;
  const noElapsed = utcOnly ? { elapsedTimeCertified: false, officialFirstHalfAuthorized: false } : {};
  const bindings = Array.isArray(config.subjectBindings)
    ? config.subjectBindings.filter((row) => row?.matchId === matchId).map((row) => ({ ...row }))
    : [];
  config.subjectBindings = bindings;
  let catalogue;
  try {
    catalogue = comparable(config.catalogue ?? (unified ? LAW12_REPORT_CATALOGUE : undefined));
  } catch (error) {
    catalogue = null;
  }
  const catalogueAccepted = catalogueValid(catalogue);
  const memory = openControlledWatchMatchMemory(config);

  function result(status, reason = "", details = {}) {
    return {
      status, reason, matchId, captureStorageCertified: false, authoritativeCaptureAdmitted: false, ...noElapsed, ...details,
    };
  }
  const refuse = (reason) => result("Refused", reason);
  const unknown = (reason, details) => result("OutcomeUnknown", reason, details);

  function selection() {
    if (config.controlled !== true || config.exclusiveWriter !== true) return { error: "controlled-exclusive-writer-required" };
    if ((options.subjectBindings != null && !Array.isArray(options.subjectBindings)) ||
        bindings.some((row) => !subjectKind(row.subjectKind) || !validId(row.subjectId) || !validId(row.teamId)) ||
        !hasControlledFilePort(config.fs) || typeof config.allocateIntentId !== "function" || typeof config.fixtureRecordedAt !== "function" ||
        !catalogueAccepted) return { error: "capture-configuration" };
    const selected = resolveSelectedMatch(config);
    if (!selected.ok) return { error: selected.reason };
    if (unified && selected.context.admissionState !== "WATCH_ACTIVATED") return { error: "activation-required" };
    return { context: selected.context };
  }

  function load() {
    const { error, context } = selection();
    if (error) return { decision: error === "controlled-exclusive-writer-required" ||
      error === "capture-configuration" || error === "match-id" || error === "activation-required" ? refuse(error) : unknown(error) };
    try {
      const ledgerScope = sha256Hex(controlledCanonical([
        version, context.contentHash, catalogue,
        [...new Set(bindings.map(controlledCanonical))].sort(),
      ]));
      const ledger = openCaptureLedger(config.fs, matchId, ledgerScope, namespace);
      const stored = ledger.read();
      const start = unified ? indexStartPrefix(stored.rows, context, ledgerScope, acceptsDeclaration) : null;
      if (start?.problem) return { context, start, decision: unknown(start.problem) };
      const indexed = start && start.receiptCount < 2
        ? start
        : indexCaptureLedger(stored.rows.slice(start?.rowsConsumed ?? 0), start?.confirmed);
      const sport = memory.read();
      const state = { context, ledger, ledgerScope, stored, sport, ...indexed, start };
      if (sport.status === "read") {
        const { confirmed, pending } = indexed;
        const expected = pending ? [...confirmed, pending.entry] : confirmed;
        if (!same(sport.entries, expected) && (!pending || !same(sport.entries, confirmed))) {
          return { ...state, decision: unknown("history-frontier-mismatch") };
        }
      } else if (!indexed.pending) {
        return { ...state, decision: unknown(sport.reason) };
      }
      return state;
    } catch (error) {
      return { decision: unknown("unverified-capture-ledger") };
    }
  }

  function exclusively(run, onBusy = () => refuse("writer-busy")) {
    if (activeWriters.has(matchId)) return onBusy();
    activeWriters.add(matchId);
    try {
      return run();
    } finally {
      activeWriters.delete(matchId);
    }
  }

  function writeRow(state, row, reserve = 0) {
    const problem = state.ledger.append(state.stored, row, reserve);
    if (!problem) return null;
    return problem === "ledger-write-unknown" ? unknown(problem) : refuse(problem);
  }

  function detailsOf(submission) {
    return { captureIntentId: submission.entry.captureIntentId, recordId: submission.entry.record.recordId };
  }

  function advance(state) {
    const submission = state.pending;
    if (!submission) return refuse("no-pending-submission");
    const { entry } = submission;
    const details = detailsOf(submission);
    if (entry.record.payload.pathway === "SECOND_CAUTION" &&
        (submission.reason !== null || !observationsResolved(state))) {
      // A pre-alignment pending command remains available for review.
      return unknown("pending-second-caution-incompatible", details);
    }
    const write = commitReceiptedRecord(memory, state, entry);
    if (write.reason) return unknown(write.reason, details);
    return result(write.replay ? "ValidReplay" : "Confirmed", "", details);
  }

  function submit(draft, observationId) {
    return exclusively(() => {
      const state = load();
      if (state.decision) return state.decision;
      if (unified && state.start.receiptCount !== 2) {
        return state.start.pending ? unknown("start-pending") : refuse("verified-start-required");
      }
      if ((unified && draft?.contentHash !== state.context.contentHash) ||
          ((draft?.fixtureVersion === CONTROLLED_UTC_SCORE_VERSION) !== utcOnly)) return refuse("draft-scope-mismatch");
      if (draft?.matchId !== matchId || !validId(draft.captureIntentId) || !draft.command ||
          typeof draft.command !== "object" || Array.isArray(draft.command)) return refuse("invalid-draft");
      const { captureIntentId } = draft;
      let command;
      try {
        command = comparable(draft.command);
      } catch (error) {
        return refuse("invalid-draft");
      }
      if (unified && command.type !== "GOAL") return refuse("goal-only");
      const previous = state.submissions.get(captureIntentId);
      if (previous) {
        if (previous.observationId !== observationId || !same(previous.command, command)) return refuse("capture-intent-conflict");
        if (state.pending === previous) return advance(state);
        if (state.sport.status !== "read") return unknown(state.sport.reason, detailsOf(previous));
        return result("ValidReplay", "", detailsOf(previous));
      }
      if (state.pending) return unknown("pending-submission", detailsOf(state.pending));
      if (unified && (state.start.declaration.intentId === captureIntentId ||
          state.start.confirmed.some((entry) => entry.captureIntentId === captureIntentId))) {
        return refuse("capture-intent-conflict");
      }
      if ([...state.observations.values()].some((row) => row.captureIntentId === captureIntentId)) return refuse("capture-intent-conflict");
      if (state.confirmed.length >= CONTROLLED_RECORD_CAPACITY) return refuse("history-capacity");

      let reason = command.reason ?? null;
      if (observationId !== null) {
        const observation = state.observations.get(observationId);
        if (!observation || observation.reconciliation.status !== "unresolved") return refuse("observation-unavailable");
        const problem = reconcileProblem(observation, command, state.context, bindings);
        if (problem) return refuse(problem);
        if (reason && observation.reason && !same(reason, observation.reason)) return refuse("observation-reason-conflict");
        reason ??= observation.reason;
      }
      if (reason !== null && !validReason(reason, command.type, command.subject?.kind, catalogue, command.pathway)) {
        return refuse("reason-incompatible");
      }
      if (command.type === "SEND_OFF" && command.pathway === "SECOND_CAUTION" && !disciplineAvailable(state)) {
        return refuse("discipline-unavailable");
      }
      let recordedAt;
      try {
        recordedAt = config.fixtureRecordedAt();
      } catch (error) {
        return refuse("fixture-timestamp-unavailable");
      }
      const entry = buildEntry(command, captureIntentId, state.context, bindings, state.confirmed, recordedAt,
        utcOnly ? CONTROLLED_UTC_SCORE_VERSION : undefined);
      if (!entry) return refuse("command-invalid-or-unresolved");
      const records = new Map(state.confirmed.map(({ record }) => [record.recordId, record]));
      const problem = recordProblem(entry, state.context, bindings, records);
      if (problem) return refuse(problem);
      if (controlledCanonical(entry).length >= CONTROLLED_RECORD_FRAME_BYTES) return refuse("record-size");
      const rejected = writeRow(state, { kind: "submit", command, entry, reason, observationId }, 1);
      if (rejected) return { ...rejected, ...detailsOf({ entry }) };
      const ready = load();
      return ready.decision ?? advance(ready);
    });
  }

  function startResult(status, reason, state) {
    const verified = status === "VerifiedStart" || status === "ValidReplay";
    const prepared = state.start?.prepared;
    return {
      ...result(status, reason), intentId: state.start?.declaration?.intentId ?? null,
      receiptCount: state.start?.receiptCount ?? 0,
      recordsVerified: !state.decision && state.sport?.status === "read" ? Math.min(2, state.sport.entries.length) : null,
      recovery: verified ? "verified" : ["IntentPending", "IncompleteStart"].includes(status) ? "resume-original" :
        status === "OutcomeUnknown" ? "inspect-original" : "none",
      attachment: verified && !utcOnly ? startAttachment(state.context, prepared) : null,
      ...(utcOnly ? {
        declarationEvidence: verified ? {
          ...prepared.anchor,
          matchStartedRecordId: prepared.entries[0].record.recordId,
          periodStartedRecordId: prepared.entries[1].record.recordId,
          temporalTrust: "controlled-chronology-verified",
        } : null,
        elapsedTime: { status: "unavailable" },
      } : {}),
      officialFirstHalfAuthorized: false,
    };
  }

  function startView(state) {
    if (state.decision) return startResult(state.decision.status, state.decision.reason, state);
    if (state.sport.status !== "read") return startResult("OutcomeUnknown", state.sport.reason, state);
    if (state.start.receiptCount === 2) return startResult("VerifiedStart", "", state);
    if (state.sport.entries.length === 2) return startResult("OutcomeUnknown", "start-receipt-pending", state);
    if (!state.start.declaration) return startResult("NotStarted", "", state);
    return startResult(state.sport.entries.length === 0 ? "IntentPending" : "IncompleteStart",
      "resume-original-declaration", state);
  }

  function advanceStart(initial) {
    let state = initial;
    while (state.start.receiptCount < 2) {
      const expectedCount = state.start.receiptCount + 1;
      const write = commitReceiptedRecord(memory, state, state.start.pending.entry);
      if (write.reason) {
        return startResult("OutcomeUnknown", write.reason, { ...state, sport: null });
      }
      state = load();
      if (state.decision) return startView(state);
      if (!state.start.declaration || !same(initial.start.declaration, state.start.declaration) ||
          state.start.receiptCount !== expectedCount) return startResult("OutcomeUnknown", "start-frontier-mismatch", state);
    }
    return startView(state);
  }

  const capture = {
    version: CONTROLLED_CAPTURE_VERSION,

    // Allocation alone creates neither a ledger entry nor a Match Record.
    createDraft(command) {
      const { error, context } = selection();
      if (error) return refuse(error);
      try {
        const captureIntentId = config.allocateIntentId();
        if (!validId(captureIntentId)) return refuse("intent-allocation");
        return {
          matchId, ...(unified ? { contentHash: context.contentHash } : {}),
          ...(utcOnly ? { fixtureVersion: version } : {}), captureIntentId, command: comparable(command),
        };
      } catch (error) {
        return refuse("invalid-draft");
      }
    },
    submit: (draft) => submit(draft, null),
    reconcile: (observationId, draft) => validId(observationId) ? submit(draft, observationId) : refuse("observation-unavailable"),
    recover() {
      return exclusively(() => {
        const state = load();
        return state.decision ?? advance(state);
      });
    },
    observe(draft) {
      return exclusively(() => {
        const state = load();
        if (state.decision) return state.decision;
        if (draft?.matchId !== matchId || !validId(draft.captureIntentId)) return refuse("invalid-draft");
        const problem = observationProblem(draft.command, state.context, catalogue, bindings);
        if (problem) return refuse(problem);
        const captureIntentId = draft.captureIntentId;
        if (state.submissions.has(captureIntentId)) return refuse("capture-intent-conflict");
        const observationId = "watch-observation-" + sha256Hex(controlledCanonical([matchId, captureIntentId]));
        const previous = state.observations.get(observationId);
        if (previous) {
          const { observationId: id, matchId: match, captureIntentId: intent, reconciliation, ...command } = previous;
          return same(command, draft.command)
            ? result("ValidReplay", "", { observationId, captureIntentId }) : refuse("capture-intent-conflict");
        }
        if (state.pending) return unknown("pending-submission", detailsOf(state.pending));
        const observation = { ...draft.command, observationId, matchId, captureIntentId };
        const written = writeRow(state, { kind: "observe", observation });
        return written ? { ...written, observationId, captureIntentId } : result("Confirmed", "", { observationId, captureIntentId });
      });
    },
    annotate(recordId, reason) {
      return exclusively(() => {
        const state = load();
        if (state.decision) return state.decision;
        const record = state.confirmed.find((entry) => entry.record.recordId === recordId)?.record;
        if (!record || !validReason(reason, record.payload.semanticType, record.payload.subjectKind, catalogue, record.payload.pathway)) {
          return refuse("reason-incompatible");
        }
        const previous = state.annotations.get(recordId);
        if (previous) {
          if (same(previous, reason)) return result("ValidReplay", "", { recordId });
          const next = catalogue.entries.find((row) => row.code === reason.code);
          return refuse(next?.parentCode === previous.code ? "reason-refinement-blocked" : "reason-conflict");
        }
        if (state.pending) return unknown("pending-submission", detailsOf(state.pending));
        const written = writeRow(state, { kind: "reason", recordId, reason });
        return written ? { ...written, recordId } : result("Confirmed", "", { recordId });
      });
    },
    submission(captureIntentId) {
      if (!validId(captureIntentId)) return refuse("invalid-intent");
      const state = load();
      if (state.decision) return state.decision;
      const row = state.submissions.get(captureIntentId);
      if (row === state.pending || state.sport.status !== "read") {
        return unknown("pending-submission", row ? detailsOf(row) : {});
      }
      return row ? result("ValidReplay", "", detailsOf(row)) : refuse("submission-absent");
    },
    resolveSubject(subject) {
      const { error, context } = selection();
      if (error || !subjectKind(subject?.kind) || !validId(subject.id)) return { status: "unresolved" };
      return fixtureSubject(bindings, context, subject);
    },
    read() {
      const state = load();
      const observations = [...(state.observations?.values() ?? [])].map((observation) => ({
        ...observation, reasonState: sanction(observation.type) ? reasonState(observation.reason) : null,
      }));
      const pending = state.pending ? {
        ...detailsOf(state.pending), commandType: state.pending.command.type, observationId: state.pending.observationId,
        reasonState: sanction(state.pending.command.type)
          ? (state.pending.reason ? { status: "selected", ...state.pending.reason } : reasonState(null)) : null,
      } : null;
      const score = state.decision || pending
        ? (state.sport?.score.kind === "ScoreConflicted" ? state.sport.score : unavailable)
        : state.sport.score;
      const known = score.kind === "KnownScore";
      const completeDiscipline = disciplineAvailable(state);
      const sportingDiscipline = known
        ? fixtureDiscipline(state.confirmed) : { standingCautions: [], sendOffs: [] };
      const discipline = {
        status: score.kind === "ScoreConflicted" ? "conflicted" : completeDiscipline ? "known" : "unavailable",
        standingCautions: sportingDiscipline.standingCautions.map((row) => ({
          ...row, pendingSendOff: completeDiscipline && row.pendingSendOff,
        })),
        sendOffs: sportingDiscipline.sendOffs,
      };
      return {
        version: CONTROLLED_CAPTURE_VERSION, matchId, score, discipline, observations, pending,
        recovery: state.decision?.status === "Refused" ? "closed" : state.decision || pending ? "outcome-unknown" : "ready",
        reason: state.decision?.reason ?? (pending ? state.sport.reason || "pending-submission" : ""),
        teams: state.context ? { home: state.context.homeTeamId, away: state.context.awayTeamId } : null,
        confirmedCaptures: !state.decision && state.sport.status === "read"
          ? state.confirmed.map(({ captureIntentId, record }) => ({
            captureIntentId, recordId: record.recordId, commandType: record.payload.semanticType,
          })) : [],
        reasons: !state.decision && state.sport.status === "read"
          ? state.confirmed.filter(({ record }) => sanction(record.payload.semanticType)).map(({ record }) => ({
            matchId, recordId: record.recordId, ...reasonState(state.annotations.get(record.recordId)),
          })) : [],
        captureStorageCertified: false, authoritativeCaptureAdmitted: false,
      };
    },
  };
  if (!unified) return capture;

  return {
    version,
    read() {
      const state = load();
      const start = startView(state);
      const context = state.context;
      const pendingEvent = state.start?.receiptCount === 2 && state.pending ? detailsOf(state.pending) : null;
      const identity = context ? {
        matchId, contentHash: context.contentHash, principalId: context.principalId,
        writerDeviceId: context.writerDeviceId, generation: context.generation, authorityScope: "MAIN_REFEREE",
        homeTeamId: context.homeTeamId, awayTeamId: context.awayTeamId, halfDurationMs: context.halfDurationMs,
      } : null;
      return {
        version, matchId, identity, start, pendingEvent, ...noElapsed,
        ...(utcOnly ? { elapsedTime: { status: "unavailable" } } : {}),
        score: start.status === "VerifiedStart" && !pendingEvent ? state.sport.score :
          state.sport?.score.kind === "ScoreConflicted" ? state.sport.score : unavailable,
        captureStorageCertified: false, authoritativeCaptureAdmitted: false, officialFirstHalfAuthorized: false,
      };
    },
    commitKickOff(input) {
      return exclusively(() => {
        let state = load();
        if (state.decision) return startView(state);
        let declaration;
        try {
          declaration = comparable(input);
        } catch (error) {
          return startResult("Refused", "invalid-declaration", state);
        }
        if (!acceptsDeclaration(declaration, state.context)) return startResult("Refused", "invalid-declaration", state);
        if (state.start.declaration) {
          if (!same(declaration, state.start.declaration)) return startResult("Refused", "declaration-conflict", state);
          if (state.start.receiptCount === 2) {
            return state.sport.status === "read" ? startResult("ValidReplay", "", state) : startView(state);
          }
        } else {
          const prepared = preparedRecords(state.context, declaration, state.ledgerScope);
          const failure = writeRow(state, { kind: "start-intent", declaration, prepared }, 2);
          if (failure) return startResult(failure.status, failure.reason, { ...state, sport: null });
          state = load();
          if (state.decision) return startView(state);
          if (!state.start.declaration || !same(declaration, state.start.declaration)) {
            return startResult("OutcomeUnknown", "declaration-read-back-mismatch", state);
          }
        }
        return advanceStart(state);
      }, () => startResult("Refused", "writer-busy", {}));
    },
    recoverStart() {
      return exclusively(() => {
        const state = load();
        if (state.decision || !state.start.declaration || state.start.receiptCount === 2) return startView(state);
        return advanceStart(state);
      }, () => startResult("Refused", "writer-busy", {}));
    },
    createGoalDraft(teamId) {
      return capture.createDraft({ type: "GOAL", teamId });
    },
    submitGoal(draft) {
      return submit(draft, null);
    },
    recoverEvent() {
      return exclusively(() => {
        const state = load();
        if (state.decision) return state.decision;
        if (state.start.receiptCount !== 2) return refuse("verified-start-required");
        return advance(state);
      });
    },
  };
}
