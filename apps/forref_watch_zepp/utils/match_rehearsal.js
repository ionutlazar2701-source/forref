import { screenMark } from "./screen_trace.js";
// Disposable, isolated field rehearsal. These entries are NOT Match Records.
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { durablePath } from "./installation_continuity.js";
import { applyIntent, displayText, formatElapsed, freshSession, gateSegment, isRunning, Phase, present, Trust } from "./match_clock.js";
import { readRehearsalReceipt, rehearsalPrefix, rehearsalStepName as name } from "./rehearsal_archive.js";
import { validateDiscipline } from "./rehearsal_discipline.js";
import { MAX_RETURN_STEPS as MAX_STEPS } from "./rehearsal_return_wire.js";
import { sha256Hex } from "./sha256_hex.js";
import { validVisualId } from "./visual_pair_wire.js";

const SCHEMA = "forref.rehearsal-step.v1";
// Header team and participant IDs each permit up to 768 escaped ASCII bytes.
const STANDARD_LIMIT = 1280;
const REPLAY_CACHE_BYTES = 32 * 1024;
const FILE_LIMIT = 2304;
const stepLimit = (action) => action === "DISCIPLINE" ? FILE_LIMIT : STANDARD_LIMIT;
// A device guard for the rehearsal display, not a Laws of the Game limit.
export const MAX_ADDED_TIME_MS = 30 * 60 * 1000;
const EMERGENCY = "EMERGENCY_FINISH";
const LIMIT_ACTIONS = { END_FIRST_HALF_AT_LIMIT: "END_FIRST_HALF", FULL_TIME_AT_LIMIT: "FULL_TIME" };
const HALF_TIME_BREAK_MS = 15 * 60 * 1000;
const ordinal = (n) => String(n).padStart(3, "0");
const hash = (value) => /^[0-9a-f]{64}$/.test(value || "");
const validTime = (value) => Number.isSafeInteger(value) && value >= 0;
const good = (current, key, seq) => ({ ok: true, key, current, seq });
const refused = (reason) => ({ ok: false, reason });

function actions(state) {
  if (state.finished) return [];
  switch (state.clock.phase) {
    case Phase.READY: return state.kickoffTeamId ? ["START_GAME"] : ["SELECT_KICKOFF"];
    case Phase.FIRST_HALF_RUNNING: return ["GOAL", "DISCIPLINE", "PAUSE", "END_FIRST_HALF", "SUSPEND_GAME"];
    case Phase.FIRST_HALF_PAUSED: return ["GOAL", "DISCIPLINE", "RESUME", "END_FIRST_HALF", "SUSPEND_GAME"];
    case Phase.FIRST_HALF_SUSPENDED: return ["GOAL", "DISCIPLINE", "RESUME_GAME"];
    case Phase.HALF_TIME: return ["DISCIPLINE", "START_SECOND_HALF"];
    case Phase.SECOND_HALF_RUNNING: return ["GOAL", "DISCIPLINE", "PAUSE", "FULL_TIME", "SUSPEND_GAME"];
    case Phase.SECOND_HALF_PAUSED: return ["GOAL", "DISCIPLINE", "RESUME", "FULL_TIME", "SUSPEND_GAME"];
    case Phase.SECOND_HALF_SUSPENDED: return ["GOAL", "DISCIPLINE", "RESUME_GAME"];
    case Phase.FULL_TIME: return ["DISCIPLINE", "FINISH"];
    default: return [];
  }
}

function observe(state, at) {
  if (!validTime(at) || at < state.at) return null;
  const observed = gateSegment(state.clock, at);
  return observed.ok ? observed.session : null;
}

function endingAvailable(state) {
  return !state.finished && state.clock.phase !== Phase.READY;
}

function clockStatus(state, at) {
  const clock = observe(state, at);
  if (!clock || clock.trust === Trust.UNVERIFIED) return { clock: null, stage: "unverified" };
  const closed = clock.periodSlot === 2 ? clock.secondHalfClosedMs : clock.firstHalfClosedMs;
  const maximum = clock.halfLimitMs + MAX_ADDED_TIME_MS;
  if (closed > maximum && clock.phase !== Phase.HALF_TIME && clock.phase !== Phase.FULL_TIME) {
    return { clock: null, stage: "unverified" };
  }
  if (!isRunning(clock.phase)) return { clock, stage: "held" };
  const elapsed = closed + at - clock.openStartUtc;
  if (elapsed >= maximum) return { clock, stage: "limit", capAt: clock.openStartUtc + maximum - closed };
  return { clock, stage: elapsed >= clock.halfLimitMs ? "added" : "running" };
}

export function rehearsalClockStage(state, at) {
  return state.finished ? "held" : clockStatus(state, at).stage;
}

function reduce(current, step, header, replay = false) {
  if (step.action === EMERGENCY) {
    if (!endingAvailable(current) || step.at !== null || step.team !== null || step.discipline !== undefined) return null;
    return { ...current, finished: true, clock: { ...current.clock, openStartUtc: null,
      phase: Phase.ABANDONED, trust: Trust.UNVERIFIED, integrity: "TIME_UNKNOWN" } };
  }
  const capAction = LIMIT_ACTIONS[step.action];
  const status = capAction ? clockStatus(current, step.at) : null;
  if (capAction && (status.stage !== "limit" || !actions(current).includes(capAction))) return null;
  const clock = status ? status.clock : observe(current, step.at);
  // Build 115 and earlier started from a lone KICK_OFF entry. Read those bytes
  // as recorded, but never let a new action skip the team choice.
  const legacyStart = replay && step.seq === 1 && step.action === "KICK_OFF" && current.clock.phase === Phase.READY;
  if (!clock || (!legacyStart && !actions(current).includes(capAction || step.action))) return null;
  if (step.action !== "DISCIPLINE" && step.discipline !== undefined) return null;
  const next = { ...current, clock, at: step.at };
  const projectEvent = (kind, discipline) => {
    const inPeriod = /^(FIRST|SECOND)_HALF_(RUNNING|PAUSED|SUSPENDED)$/.test(clock.phase);
    const time = inPeriod ? displayText(present(clock, step.at)) : null;
    next.events = [...current.events, {
      kind, teamId: step.team, time, discipline, period: inPeriod ? clock.periodSlot : null, seq: step.seq,
    }];
  };
  if (step.action === "SELECT_KICKOFF") {
    if (step.team !== header.homeTeamId && step.team !== header.awayTeamId) return null;
    next.kickoffTeamId = step.team;
  } else if (step.action === "GOAL") {
    if (step.team === header.homeTeamId) next.home++;
    else if (step.team === header.awayTeamId) next.away++;
    else return null;
    projectEvent("GOAL", null);
  } else if (step.action === "DISCIPLINE") {
    const discipline = validateDiscipline(header, step.team, step.discipline);
    if (!discipline) return null;
    next.lastDiscipline = { discipline, teamId: step.team, at: step.at };
    next.cards = [...(current.cards || []), {
      discipline, teamId: step.team, time: displayText(present(clock, step.at)) || "",
    }];
    projectEvent("CARD", discipline);
  } else {
    if (step.team !== null) return null;
    if (step.action === "FINISH") next.finished = true;
    else {
      const intent = capAction || (step.action === "START_GAME" ? "KICK_OFF" : step.action);
      const applied = applyIntent(clock, intent, { utcMillis: status ? status.capAt : step.at, intentId: ordinal(step.seq) });
      if (!applied.ok) return null;
      next.clock = applied.session;
      if (intent === "END_FIRST_HALF") next.breakStartedAt = step.at;
    }
  }
  return next;
}

function encode(binding, seq, previous, action, at, team, discipline) {
  const body = JSON.stringify({
    schema: SCHEMA, matchId: binding.matchId, watchId: binding.watchId, documentHash: binding.documentHash,
    seq, previous, action, at, team, discipline,
  }).replace(/[^\x00-\x7f]/g, (c) => "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));
  return body.slice(0, -1) + ',"digest":"' + sha256Hex(body) + '"}';
}

function enumerate(fs, matchId) {
  const files = fs.readdirSync({ path: "data://" });
  if (!Array.isArray(files)) return null;
  const selected = [];
  for (const entry of files) {
    if (typeof entry !== "string") return null;
    const leaf = entry.split("/").pop();
    if (leaf.startsWith(rehearsalPrefix(matchId))) selected.push(leaf);
  }
  if (selected.length > MAX_STEPS) return null;
  return selected.sort();
}

export function createMatchRehearsal({ fs, documents, installation }) {
  // A bounded memo of byte comparisons. Always re-read and replay every step,
  // and only reuse hashes when the current bytes and their predecessor match.
  let checked = null;
  // Only screen reads yield. The writer and exporter still run a complete
  // synchronous validation against current storage before taking any action.
  function* replay(matchId, includeSteps = false, archived = false, progressive = false) {
    try {
      const identity = installation();
      if (!validVisualId(matchId) || !identity?.ok || !validVisualId(identity.id)) return refused("scope");
      const receiptState = readRehearsalReceipt(fs, matchId);
      if (receiptState.status !== (archived ? "verified" : "absent")) return refused("archived");
      const { header, document, status, phoneInstallationId } = documents.read(identity.id, matchId);
      if (status !== "read" || !header || !hash(document?.documentHash)) return refused("document");
      const binding = { matchId, watchId: identity.id, documentHash: document.documentHash };
      if (progressive) screenMark("match-rehearsal.document");
      const matches = enumerate(fs, matchId);
      if (progressive) screenMark("match-rehearsal.directory");
      if (!matches) return refused("storage");
      const scope = matchId + ":" + identity.id + ":" + binding.documentHash;
      const cached = checked?.scope === scope ? checked.entries : [];
      const entries = [];
      let resumed = false;
      let memoBytes = 0;
      let previous = binding.documentHash;
      const steps = includeSteps ? [] : null;
      let current = {
        clock: { ...freshSession(), engine: "utc_segment", halfLimitMs: header.halfDurationMs },
        home: 0, away: 0, at: 0, finished: false, kickoffTeamId: null, lastDiscipline: null,
        cards: [], events: [], breakStartedAt: null,
      };
      for (let index = 0; index < matches.length; index++) {
        const seq = index + 1;
        if (matches[index] !== name(matchId, seq)) return refused("storage");
        const raw = readExchangeFile(fs, durablePath(matches[index]), FILE_LIMIT);
        if (raw.status !== "read") return refused("storage");
        const step = JSON.parse(raw.text);
        current = reduce(current, step, header, true);
        if (!current || raw.text.length > stepLimit(step.action)) return refused("storage");
        let entry = cached[index];
        if (entry?.before !== previous || entry?.text !== raw.text) {
          const discipline = step.action === "DISCIPLINE" ? current.lastDiscipline.discipline : undefined;
          if (raw.text !== encode(binding, seq, previous, step.action, step.at, step.team, discipline)) return refused("storage");
          entry = { before: previous, text: raw.text, head: sha256Hex(raw.text) };
        }
        memoBytes += raw.text.length;
        if (memoBytes <= REPLAY_CACHE_BYTES) entries.push(entry);
        previous = entry.head;
        if (steps) steps.push(raw.text);
        if (progressive && index + 1 < matches.length) {
          const dispatched = yield;
          if (dispatched) resumed = true;
        }
      }
      // A real timer turn lets another page receive a document, append a
      // step or archive the session. Never publish a mixed frontier.
      if (resumed) {
        const latest = enumerate(fs, matchId);
        const owner = installation();
        const stored = documents.read(identity.id, matchId);
        const receipt = readRehearsalReceipt(fs, matchId);
        if (!latest || latest.length !== matches.length || latest.some((name, i) => matches[i] !== name) ||
            !owner?.ok || owner.id !== identity.id || stored.status !== "read" ||
            stored.document.canonical !== document.canonical || stored.phoneInstallationId !== phoneInstallationId ||
            receipt.status !== receiptState.status ||
            JSON.stringify(receipt.receipt) !== JSON.stringify(receiptState.receipt)) return refused("stale");
      }
      if (archived) {
        const { receipt } = receiptState;
        if (!current.finished || receipt.count !== matches.length || receipt.head !== previous ||
            receipt.documentHash !== binding.documentHash || receipt.watchInstallationId !== identity.id ||
            receipt.phoneInstallationId !== phoneInstallationId) return refused("archived");
      }
      if (progressive) screenMark("match-rehearsal.replayed");
      checked = { scope, entries };
      return { ...good(current, previous, matches.length), binding, header, phoneInstallationId, steps };
    } catch {
      return refused("storage");
    }
  }
  function load(matchId, includeSteps, archived) {
    const result = replay(matchId, includeSteps, archived).next();
    return result.done ? result.value : refused("storage");
  }
  return {
    display: (matchId, archived = false) => replay(matchId, false, archived, true),
    load: (matchId, includeSteps) => load(matchId, includeSteps),
    inspectArchived: (matchId) => load(matchId, false, true),
    exportFinished(matchId) {
      const actual = load(matchId, true);
      if (!actual.ok || !actual.current.finished) return null;
      return { matchId, watchInstallationId: actual.binding.watchId, phoneInstallationId: actual.phoneInstallationId,
        documentHash: actual.binding.documentHash, count: actual.seq, head: actual.key, steps: actual.steps };
    },
    perform(matchId, expected, action, at, team = null, discipline) {
      const actual = load(matchId);
      if (!actual.ok) return actual;
      if (actual.seq !== expected?.seq || actual.key !== expected?.key ||
          expected.binding?.matchId !== matchId) return refused("stale");
      if (!rehearsalActions(actual.current, at, actual.seq).includes(action)) return refused("action");
      // The emergency declaration has journal ordering but no asserted event time.
      if (action === EMERGENCY) at = null;
      const seq = actual.seq + 1;
      const current = reduce(actual.current, { action, at, team, seq, discipline }, actual.header);
      if (!current) return refused("action");
      const path = durablePath(name(matchId, seq));
      const normalized = action === "DISCIPLINE" ? current.lastDiscipline.discipline : undefined;
      const encoded = encode(actual.binding, seq, actual.key, action, at, team, normalized);
      if (readExchangeFile(fs, path, stepLimit(action)).status !== "absent" ||
          !writeExchangeFile(fs, path, encoded, stepLimit(action))) return refused("storage");
      return { ...actual, ...good(current, sha256Hex(encoded), seq) };
    },
  };
}

export function rehearsalFace(current, at) {
  if (current.finished) return displayText(present(current.clock, current.at));
  const status = clockStatus(current, at);
  return status.clock ? displayText(present(status.clock, status.capAt ?? at)) : null;
}

export function rehearsalActions(current, at, seq = 0) {
  if (current.finished || seq >= MAX_STEPS) return [];
  const terminal = endingAvailable(current) ? [EMERGENCY] : [];
  if (seq === MAX_STEPS - 1) return current.clock.phase === Phase.FULL_TIME ? ["FINISH", ...terminal] : terminal;
  const status = clockStatus(current, at);
  if (!status.clock) return terminal;
  if (status.stage === "limit") return [
    current.clock.periodSlot === 2 ? "FULL_TIME_AT_LIMIT" : "END_FIRST_HALF_AT_LIMIT",
    ...terminal,
  ];
  return actions(current);
}

// Read-only projection of the recorded whistle. No countdown ticks are stored
// and the result is never passed to the match clock or its transitions.
export function rehearsalBreakFace(current, at) {
  if (current.clock.phase !== Phase.HALF_TIME || !validTime(current.breakStartedAt) ||
      !validTime(at) || at < current.at) return null;
  const remaining = Math.max(0, HALF_TIME_BREAK_MS - (at - current.breakStartedAt));
  return formatElapsed(Math.ceil(remaining / 1000) * 1000);
}

export function rehearsalRunning(current) {
  return isRunning(current.clock.phase);
}
