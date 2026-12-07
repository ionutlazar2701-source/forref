// Disposable, isolated field rehearsal. These entries are NOT Match Records.
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { durablePath } from "./installation_continuity.js";
import { applyIntent, displayText, formatElapsed, freshSession, gateSegment, isRunning, Phase, present } from "./match_clock.js";
import { readRehearsalReceipt, rehearsalPrefix, rehearsalStepName as name } from "./rehearsal_archive.js";
import { validateDiscipline } from "./rehearsal_discipline.js";
import { MAX_RETURN_STEPS as MAX_STEPS } from "./rehearsal_return_wire.js";
import { sha256Hex } from "./sha256_hex.js";
import { validVisualId } from "./visual_pair_wire.js";

const SCHEMA = "forref.rehearsal-step.v1";
// Header team and participant IDs each permit up to 768 escaped ASCII bytes.
const STANDARD_LIMIT = 1280;
const FILE_LIMIT = 2304;
const stepLimit = (action) => action === "DISCIPLINE" ? FILE_LIMIT : STANDARD_LIMIT;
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

function reduce(current, step, header, replay = false) {
  const clock = observe(current, step.at);
  // Build 115 and earlier started from a lone KICK_OFF entry. Read those bytes
  // as recorded, but never let a new action skip the team choice.
  const legacyStart = replay && step.seq === 1 && step.action === "KICK_OFF" && current.clock.phase === Phase.READY;
  if (!clock || (!legacyStart && !actions(current).includes(step.action))) return null;
  if (step.action !== "DISCIPLINE" && step.discipline !== undefined) return null;
  const next = { ...current, clock, at: step.at };
  const firstHalf = clock.phase === Phase.FIRST_HALF_RUNNING || clock.phase === Phase.FIRST_HALF_PAUSED ||
    clock.phase === Phase.FIRST_HALF_SUSPENDED;
  const addFirstHalfEvent = (kind, discipline) => {
    if (!firstHalf) return;
    next.firstHalfEvents = [...current.firstHalfEvents, {
      kind, teamId: step.team, time: displayText(present(clock, step.at)), discipline,
    }];
  };
  if (step.action === "SELECT_KICKOFF") {
    if (step.team !== header.homeTeamId && step.team !== header.awayTeamId) return null;
    next.kickoffTeamId = step.team;
  } else if (step.action === "GOAL") {
    if (step.team === header.homeTeamId) next.home++;
    else if (step.team === header.awayTeamId) next.away++;
    else return null;
    addFirstHalfEvent("GOAL", null);
  } else if (step.action === "DISCIPLINE") {
    const discipline = validateDiscipline(header, step.team, step.discipline);
    if (!discipline) return null;
    next.lastDiscipline = { discipline, teamId: step.team, at: step.at };
    next.cards = [...(current.cards || []), {
      discipline, teamId: step.team, time: displayText(present(clock, step.at)) || "",
    }];
    addFirstHalfEvent("CARD", discipline);
  } else {
    if (step.team !== null) return null;
    if (step.action === "FINISH") next.finished = true;
    else {
      const intent = step.action === "START_GAME" ? "KICK_OFF" : step.action;
      const applied = applyIntent(clock, intent, { utcMillis: step.at, intentId: ordinal(step.seq) });
      if (!applied.ok) return null;
      next.clock = applied.session;
      if (step.action === "END_FIRST_HALF") next.breakStartedAt = step.at;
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
  function load(matchId, includeSteps = false) {
    try {
      const identity = installation();
      if (!validVisualId(matchId) || !identity?.ok || !validVisualId(identity.id)) return refused("scope");
      if (readRehearsalReceipt(fs, matchId).status !== "absent") return refused("archived");
      const { header, document, status, phoneInstallationId } = documents.read(identity.id, matchId);
      if (status !== "read" || !header || !hash(document?.documentHash)) return refused("document");
      const binding = { matchId, watchId: identity.id, documentHash: document.documentHash };
      const matches = enumerate(fs, matchId);
      if (!matches) return refused("storage");
      let previous = binding.documentHash;
      const steps = includeSteps ? [] : null;
      let current = {
        clock: { ...freshSession(), engine: "utc_segment", halfLimitMs: header.halfDurationMs },
        home: 0, away: 0, at: 0, finished: false, kickoffTeamId: null, lastDiscipline: null,
        cards: [], firstHalfEvents: [], breakStartedAt: null,
      };
      for (let index = 0; index < matches.length; index++) {
        const seq = index + 1;
        if (matches[index] !== name(matchId, seq)) return refused("storage");
        const raw = readExchangeFile(fs, durablePath(matches[index]), FILE_LIMIT);
        if (raw.status !== "read") return refused("storage");
        const step = JSON.parse(raw.text);
        current = reduce(current, step, header, true);
        if (!current || raw.text.length > stepLimit(step.action)) return refused("storage");
        const discipline = step.action === "DISCIPLINE" ? current.lastDiscipline.discipline : undefined;
        if (raw.text !== encode(binding, seq, previous, step.action, step.at, step.team, discipline)) return refused("storage");
        previous = sha256Hex(raw.text);
        if (steps) steps.push(raw.text);
      }
      return { ...good(current, previous, matches.length), binding, header, phoneInstallationId, steps };
    } catch {
      return refused("storage");
    }
  }
  return {
    load,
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
      if (actual.seq >= MAX_STEPS) return refused("storage");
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
  const clock = current.finished ? current.clock : observe(current, at);
  return clock ? displayText(present(clock, current.finished ? current.at : at)) : null;
}

export function rehearsalActions(current, at) {
  return observe(current, at) ? actions(current) : [];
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
