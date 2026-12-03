import {
  CONTROLLED_RECORD_CAPACITY, CONTROLLED_RECORD_FRAME_BYTES, controlledCanonical, openControlledWatchMatchMemory,
} from "./controlled_match_memory.js";
import { exactFields, recordProblem, validId } from "./controlled_match_record.js";
import { openCaptureLedger, indexCaptureLedger } from "./controlled_capture_ledger.js";
import { buildEntry, observationProblem, sanction, subjectKind, validReason } from "./controlled_capture_command.js";
import { fixtureDiscipline, fixtureSubject } from "./controlled_capture_projection.js";
import { resolveSelectedMatch } from "./selected_match.js";
import { LAW12_REPORT_CATALOGUE } from "./law12_report_catalogue.js";
import { sha256Hex } from "./sha256_hex.js";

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

function hasFilePort(fs) {
  return fs && ["statSync", "readFileSync", "openSync", "writeSync", "closeSync"].every((key) => typeof fs[key] === "function") &&
    ["O_WRONLY", "O_CREAT", "O_APPEND"].every((key) => Number.isSafeInteger(fs[key]) && fs[key] > 0) &&
    new Set([fs.O_WRONLY, fs.O_CREAT, fs.O_APPEND]).size === 3;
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
  const matchId = options?.matchId;
  const config = { ...options, matchId, applicationCapture: true };
  const bindings = Array.isArray(config.subjectBindings)
    ? config.subjectBindings.filter((row) => row?.matchId === matchId).map((row) => ({ ...row }))
    : [];
  config.subjectBindings = bindings;
  let catalogue;
  try {
    catalogue = comparable(config.catalogue);
  } catch (error) {
    catalogue = null;
  }
  const catalogueAccepted = catalogueValid(catalogue);
  const memory = openControlledWatchMatchMemory(config);

  function result(status, reason = "", details = {}) {
    return {
      status, reason, matchId, captureStorageCertified: false, authoritativeCaptureAdmitted: false, ...details,
    };
  }
  const refuse = (reason) => result("Refused", reason);
  const unknown = (reason, details) => result("OutcomeUnknown", reason, details);

  function selection() {
    if (config.controlled !== true || config.exclusiveWriter !== true) return { error: "controlled-exclusive-writer-required" };
    if ((options.subjectBindings != null && !Array.isArray(options.subjectBindings)) ||
        bindings.some((row) => !subjectKind(row.subjectKind) || !validId(row.subjectId) || !validId(row.teamId)) ||
        !hasFilePort(config.fs) || typeof config.allocateIntentId !== "function" || typeof config.fixtureRecordedAt !== "function" ||
        !catalogueAccepted) return { error: "capture-configuration" };
    const selected = resolveSelectedMatch(config);
    return selected.ok ? { context: selected.context } : { error: selected.reason };
  }

  function load() {
    const { error, context } = selection();
    if (error) return { decision: error === "controlled-exclusive-writer-required" ||
      error === "capture-configuration" || error === "match-id" ? refuse(error) : unknown(error) };
    try {
      const ledgerScope = sha256Hex(controlledCanonical([
        CONTROLLED_CAPTURE_VERSION, context.contentHash, catalogue,
        [...new Set(bindings.map(controlledCanonical))].sort(),
      ]));
      const ledger = openCaptureLedger(config.fs, matchId, ledgerScope);
      const stored = ledger.read();
      const indexed = indexCaptureLedger(stored.rows);
      const sport = memory.read();
      if (sport.status === "read") {
        const { confirmed, pending } = indexed;
        const expected = pending ? [...confirmed, pending.entry] : confirmed;
        if (!same(sport.entries, expected) && (!pending || !same(sport.entries, confirmed))) {
          return { ...indexed, decision: unknown("history-frontier-mismatch"), sport };
        }
      } else if (!indexed.pending) {
        return { ...indexed, decision: unknown(sport.reason), sport };
      }
      return { context, ledger, stored, sport, ...indexed };
    } catch (error) {
      return { decision: unknown("unverified-capture-ledger") };
    }
  }

  function exclusively(run) {
    if (activeWriters.has(matchId)) return refuse("writer-busy");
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
    const committed = state.sport.status === "read"
      ? memory.append(entry)
      : memory.recoverWitness(entry, state.confirmed);
    if (committed.status !== "local-record-verified" && committed.status !== "replay") {
      return unknown(committed.reason, details);
    }
    if (!same(committed.entries, [...state.confirmed, entry])) return unknown("history-frontier-mismatch", details);
    const receipt = writeRow(state, { kind: "receipt", recordId: details.recordId });
    if (receipt) return unknown(receipt.reason, details);
    return result(committed.status === "replay" ? "ValidReplay" : "Confirmed", "", details);
  }

  function submit(draft, observationId) {
    return exclusively(() => {
      const state = load();
      if (state.decision) return state.decision;
      if (draft?.matchId !== matchId || !validId(draft.captureIntentId) || !draft.command ||
          typeof draft.command !== "object" || Array.isArray(draft.command)) return refuse("invalid-draft");
      const { captureIntentId } = draft;
      let command;
      try {
        command = comparable(draft.command);
      } catch (error) {
        return refuse("invalid-draft");
      }
      const previous = state.submissions.get(captureIntentId);
      if (previous) {
        if (previous.observationId !== observationId || !same(previous.command, command)) return refuse("capture-intent-conflict");
        if (state.pending === previous) return advance(state);
        if (state.sport.status !== "read") return unknown(state.sport.reason, detailsOf(previous));
        return result("ValidReplay", "", detailsOf(previous));
      }
      if (state.pending) return unknown("pending-submission", detailsOf(state.pending));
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
      const entry = buildEntry(command, captureIntentId, state.context, bindings, state.confirmed, recordedAt);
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

  return {
    version: CONTROLLED_CAPTURE_VERSION,

    // Allocation alone creates neither a ledger entry nor a Match Record.
    createDraft(command) {
      const { error } = selection();
      if (error) return refuse(error);
      try {
        const captureIntentId = config.allocateIntentId();
        if (!validId(captureIntentId)) return refuse("intent-allocation");
        return { matchId, captureIntentId, command: comparable(command) };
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
}
