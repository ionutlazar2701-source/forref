import { stableStringify } from "./capture_candidate.js";
import { isAbsentFileError } from "./capture_storage.js";
import { recordProblem, validId } from "./controlled_match_record.js";
import { createFileGoalStore } from "./goal_journal.js";
import { resolveSelectedMatch } from "./selected_match.js";
import { sha256Hex } from "./sha256_hex.js";

const NAMESPACE = "forref_watch_controlled_match_v1.";
export const CONTROLLED_UTC_SCORE_NAMESPACE = "forref_watch_controlled_utc_score_v1.";
export const CONTROLLED_MATCH_NAMESPACE = "forref_watch_controlled_match_memory_v1.";
export const CONTROLLED_START_NAMESPACE = "forref_watch_controlled_start_v1.";
export const CONTROLLED_CAPTURE_NAMESPACE = "forref_watch_controlled_capture_v1.";
export const CONTROLLED_RECORD_CAPACITY = 256;
export const CONTROLLED_RECORD_FRAME_BYTES = 4096;
const UNAVAILABLE = Object.freeze({ kind: "ScoreUnavailable" });
const CONFLICTED = Object.freeze({ kind: "ScoreConflicted" });

export function controlledCanonical(entry) {
  // Byte-for-byte read-back on the watch uses ASCII even for Unicode IDs.
  return stableStringify(entry).replace(/[^\x00-\x7f]/g, (char) =>
    "\\u" + char.charCodeAt(0).toString(16).padStart(4, "0"));
}

function filesFor(fs, matchId, namespace) {
  const name = namespace + matchId;
  return { journal: controlledFile(fs, name + ".journal"), witness: controlledFile(fs, name + ".witness") };
}

export function hasControlledFilePort(fs) {
  return fs && ["statSync", "readFileSync", "openSync", "writeSync", "closeSync"].every((key) => typeof fs[key] === "function") &&
    ["O_WRONLY", "O_CREAT", "O_APPEND"].every((key) => Number.isSafeInteger(fs[key]) && fs[key] > 0) &&
    new Set([fs.O_WRONLY, fs.O_CREAT, fs.O_APPEND]).size === 3;
}

export function controlledFile(fs, path) {
  const appender = createFileGoalStore(fs, path);
  return {
    append: appender.appendFrame,
    read(limit) {
      let stat;
      try {
        stat = fs.statSync({ path });
      } catch (error) {
        if (error?.code ? error.code === "ENOENT" : isAbsentFileError(error)) return "";
        throw error;
      }
      // @zos/fs statSync returns undefined for a missing data file.
      if (stat == null) return "";
      if (!stat || !Number.isSafeInteger(stat.size) || stat.size <= 0 || stat.size > limit) {
        throw new Error("invalid file length");
      }
      const text = fs.readFileSync({ path, options: { encoding: "utf8" } });
      if (typeof text !== "string" || text.length !== stat.size || /[^\x00-\x7f]/.test(text)) {
        throw new Error("unverified file content");
      }
      return text;
    },
  };
}

function witnessLine(scopeHash, frame) {
  return sha256Hex(scopeHash + "\n" + frame) + "\n";
}

function failed(reason, score = UNAVAILABLE) {
  return { ok: false, reason, score };
}

function conflictReason(reason) {
  return reason === "authority-conflict" || reason === "identity-conflict" || reason === "sequence-conflict";
}

function readHistory(files, context, bindings, scopeHash, startMode) {
  try {
    const journal = files.journal.read(CONTROLLED_RECORD_CAPACITY * CONTROLLED_RECORD_FRAME_BYTES);
    const witness = files.witness.read(CONTROLLED_RECORD_CAPACITY * 65);
    const frames = journal.split("\n");
    if (frames.pop() !== "" || frames.length > CONTROLLED_RECORD_CAPACITY ||
        frames.some((frame) => !frame || frame.length >= CONTROLLED_RECORD_FRAME_BYTES)) {
      return failed("invalid-journal");
    }
    if (frames.map((frame) => witnessLine(scopeHash, frame)).join("") !== witness) {
      return failed("history-witness-mismatch");
    }

    const entries = [];
    const records = new Map();
    const intents = new Set();
    for (const frame of frames) {
      const entry = JSON.parse(frame);
      if (controlledCanonical(entry) !== frame) return failed("invalid-journal");
      if (entry?.record && (records.has(entry.record.recordId) || intents.has(entry.captureIntentId))) {
        return failed("identity-conflict", CONFLICTED);
      }
      const problem = recordProblem(entry, context, bindings, records, startMode);
      if (problem) return failed(problem, conflictReason(problem) ? CONFLICTED : UNAVAILABLE);
      records.set(entry.record.recordId, entry.record);
      intents.add(entry.captureIntentId);
      entries.push(entry);
    }

    return { ok: true, entries, frames, records, journal, witness };
  } catch (error) {
    return failed("unverified-history");
  }
}

function scoreOf(context, entries) {
  if (entries.length < 2) return UNAVAILABLE;
  const goalsByTeam = Object.create(null);
  goalsByTeam[context.homeTeamId] = 0;
  goalsByTeam[context.awayTeamId] = 0;
  for (const { record } of entries) {
    if (record.payload.semanticType === "GOAL") goalsByTeam[record.payload.scoringTeamId] += 1;
  }
  return { kind: "KnownScore", goalsByTeam };
}

/**
 * Synchronous, single-writer controlled experiment. Construct with the same
 * selected-match dependencies as resolveSelectedMatch and a Zepp-style fs.
 * No runtime page, clock, admission, or transport is bound to this port.
 */
export function openControlledWatchMatchMemory(options) {
  const matchId = options?.matchId;
  const unified = options?.unifiedCapture === true;
  const startMode = unified ? "anchored-with-events" :
    options?.startFixture === true ? "anchored-start-only" : null;
  const namespace = unified
    ? (options?.utcScoreFixture === true ? CONTROLLED_UTC_SCORE_NAMESPACE : CONTROLLED_MATCH_NAMESPACE)
    : startMode ? CONTROLLED_START_NAMESPACE : options?.applicationCapture === true ? CONTROLLED_CAPTURE_NAMESPACE : NAMESPACE;
  function outcome(status, reason, score, entries) {
    return { matchId, status, reason, score, entries, captureStorageCertified: false, authoritativeCaptureAdmitted: false };
  }

  const inputBindings = options?.subjectBindings ?? [];
  const bindings = Array.isArray(inputBindings)
    ? inputBindings.filter((binding) => binding?.matchId === matchId).map((binding) => ({
      matchId,
      subjectKind: binding.subjectKind,
      subjectId: binding.subjectId,
      teamId: binding.teamId,
    }))
    : null;
  function load() {
    if (options?.controlled !== true) return failed("controlled-only");
    if (namespace !== NAMESPACE && options.exclusiveWriter !== true) {
      return failed("exclusive-writer-required");
    }
    const selected = resolveSelectedMatch({ ...options, matchId });
    if (!selected.ok) return failed(selected.reason);
    if (startMode && selected.context.admissionState !== "WATCH_ACTIVATED") return failed("activation-required");
    if (!bindings || bindings.some((binding) =>
      ![binding.subjectKind, binding.subjectId, binding.teamId].every(validId))) return failed("invalid-bindings");
    if (!options.fs) return failed("storage-unavailable");
    const context = selected.context;
    const bindingEvidence = [...new Set(bindings.map(controlledCanonical))].sort();
    const scopeHash = sha256Hex(controlledCanonical([namespace, context.contentHash, bindingEvidence]));
    const files = filesFor(options.fs, matchId, namespace);
    const history = readHistory(files, context, bindings, scopeHash, startMode);
    return { ...history, context, files, scopeHash };
  }

  return {
    read() {
      const history = load();
      if (!history.ok) return outcome("refused", history.reason, history.score, []);
      return outcome("read", "", scoreOf(history.context, history.entries), history.entries);
    },

    // Only the application boundary supplies the persisted submission and
    // independently receipted prefix. Any other damaged tail stays untouched.
    recoverWitness(input, confirmedEntries) {
      const current = load();
      if (namespace === NAMESPACE || options?.exclusiveWriter !== true ||
          current.reason !== "history-witness-mismatch" || !current.files) {
        return outcome("refused", "recovery-unverified", UNAVAILABLE, []);
      }
      try {
        const { files, scopeHash, context } = current;
        const prior = confirmedEntries.map(controlledCanonical);
        const frame = controlledCanonical(input);
        const expected = [...prior, frame];
        const journal = files.journal.read(CONTROLLED_RECORD_CAPACITY * CONTROLLED_RECORD_FRAME_BYTES);
        const witness = files.witness.read(CONTROLLED_RECORD_CAPACITY * 65);
        if (journal !== expected.join("\n") + "\n" ||
            witness !== prior.map((row) => witnessLine(scopeHash, row)).join("")) {
          return outcome("refused", "recovery-unverified", UNAVAILABLE, []);
        }
        const line = witnessLine(scopeHash, frame);
        const checked = readHistory({
          journal: { read: () => journal },
          witness: { read: () => witness + line },
        }, context, bindings, scopeHash, startMode);
        if (!checked.ok || files.witness.append(line).status !== "ok") {
          return outcome("refused", "unverified-write", UNAVAILABLE, []);
        }
        const back = load();
        if (!back.ok || back.journal !== journal || back.witness !== witness + line) {
          return outcome("refused", "unverified-read-back", UNAVAILABLE, []);
        }
        return outcome("local-record-verified", "", scoreOf(back.context, back.entries), back.entries);
      } catch (error) {
        return outcome("refused", "recovery-unverified", UNAVAILABLE, []);
      }
    },

    append(input) {
      const history = load();
      if (!history.ok) return outcome("refused", history.reason, history.score, []);
      let frame;
      let entry;
      try {
        frame = controlledCanonical(input);
        if (frame.length >= CONTROLLED_RECORD_FRAME_BYTES) return outcome("refused", "record-size", UNAVAILABLE, []);
        entry = JSON.parse(frame);
      } catch (error) {
        return outcome("refused", "invalid-record", UNAVAILABLE, []);
      }

      const { context, entries, files, frames, records, scopeHash } = history;
      if (entry?.record?.matchId !== matchId) return outcome("refused", "cross-match", UNAVAILABLE, []);
      const existing = entries.findIndex((previous) =>
        previous.record.recordId === entry.record.recordId ||
        previous.captureIntentId === entry.captureIntentId ||
        previous.record.originSequence === entry.record.originSequence);
      if (existing !== -1) {
        if (frames[existing] !== frame) return outcome("refused", "identity-conflict", CONFLICTED, []);
        return outcome("replay", "", scoreOf(context, entries), entries);
      }
      const problem = recordProblem(entry, context, bindings, records, startMode);
      if (problem) return outcome("refused", problem, conflictReason(problem) ? CONFLICTED : UNAVAILABLE, []);
      if (entries.length >= CONTROLLED_RECORD_CAPACITY) return outcome("refused", "history-capacity", UNAVAILABLE, []);

      const line = witnessLine(scopeHash, frame);
      try {
        if (files.journal.append(frame + "\n").status !== "ok" ||
            files.witness.append(line).status !== "ok") {
          return outcome("refused", "unverified-write", UNAVAILABLE, []);
        }
      } catch (error) {
        return outcome("refused", "unverified-write", UNAVAILABLE, []);
      }
      const back = load();
      if (!back.ok || back.journal !== history.journal + frame + "\n" || back.witness !== history.witness + line) {
        return outcome("refused", "unverified-read-back", UNAVAILABLE, []);
      }
      return outcome("local-record-verified", "", scoreOf(back.context, back.entries), back.entries);
    },
  };
}
