import { screenMark } from "./screen_trace.js";
// Disposable, isolated field rehearsal. These entries are NOT Match Records.
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { durablePath } from "./installation_continuity.js";
import { applyIntent, displayText, formatElapsed, freshSession, gateSegment, isRunning, livePeriodMs, Phase, present, REGULATION_HALF_MS, Trust } from "./match_clock.js";
import { readRehearsalReceipt, rehearsalPrefix, rehearsalStepName as name } from "./rehearsal_archive.js";
import { readSegment, segmentName, SEGMENT_PREFIX, SEGMENT_SIZE, STEP_LIMIT, storeSegment } from "./rehearsal_segments.js";
import { validateDiscipline } from "./rehearsal_discipline.js";
import { MAX_RETURN_STEPS as MAX_STEPS } from "./rehearsal_return_wire.js";
import { sha256Hex } from "./sha256_hex.js";
import { validVisualId } from "./visual_pair_wire.js";

const SCHEMA = "forref.rehearsal-step.v1";
// Header team and participant IDs each permit up to 768 escaped ASCII bytes.
const STANDARD_LIMIT = 1280;
const REPLAY_CACHE_BYTES = 32 * 1024;
const stepLimit = (action) => action === "DISCIPLINE" ? STEP_LIMIT : STANDARD_LIMIT;
// A device guard for the rehearsal display, not a Laws of the Game limit.
export const MAX_ADDED_TIME_MS = 30 * 60 * 1000;
const EMERGENCY = "EMERGENCY_FINISH";
const LIMIT_ACTIONS = { END_FIRST_HALF_AT_LIMIT: "END_FIRST_HALF", FULL_TIME_AT_LIMIT: "FULL_TIME" };
const EXTRA_HALF_MS = 15 * 60 * 1000;
const HALF_TIME_BREAK_MS = 15 * 60 * 1000;
const ordinal = (n) => String(n).padStart(3, "0");
const hash = (value) => /^[0-9a-f]{64}$/.test(value || "");
const validTime = (value) => Number.isSafeInteger(value) && value >= 0;
const good = (current, key, seq) => ({ ok: true, key, current, seq });
const refused = (reason) => ({ ok: false, reason });

function actions(state) {
  if (state.finished) return [];
  switch (state.clock.phase) {
    case Phase.READY: return state.kickoffTeamId ? ["START_GAME", "CHANGE_KICKOFF", "OBSERVATION"] : ["SELECT_KICKOFF", "OBSERVATION"];
    case Phase.FIRST_HALF_RUNNING: return ["GOAL", "DISCIPLINE", "SUBSTITUTION", "PAUSE", "END_FIRST_HALF", "SUSPEND_GAME"];
    case Phase.FIRST_HALF_PAUSED: return ["GOAL", "DISCIPLINE", "SUBSTITUTION", "RESUME", "END_FIRST_HALF", "SUSPEND_GAME"];
    case Phase.FIRST_HALF_SUSPENDED: return ["GOAL", "DISCIPLINE", "SUBSTITUTION", "RESUME_GAME"];
    case Phase.HALF_TIME: return ["DISCIPLINE", "START_SECOND_HALF"];
    case Phase.SECOND_HALF_RUNNING: return ["GOAL", "DISCIPLINE", "SUBSTITUTION", "PAUSE", "FULL_TIME", "SUSPEND_GAME"];
    case Phase.SECOND_HALF_PAUSED: return ["GOAL", "DISCIPLINE", "SUBSTITUTION", "RESUME", "FULL_TIME", "SUSPEND_GAME"];
    case Phase.SECOND_HALF_SUSPENDED: return ["GOAL", "DISCIPLINE", "SUBSTITUTION", "RESUME_GAME"];
    case Phase.FULL_TIME:
      return !state.extraTime && state.clock.halfLimitMs === REGULATION_HALF_MS
        ? ["DISCIPLINE", "FINISH", "START_EXTRA_TIME"] : ["DISCIPLINE", "FINISH"];
    default: return [];
  }
}

// A second pair of halves uses the same UTC engine and the same journal.
// Offsets are scheduled playing time, never elapsed breaks or injury time.
export function rehearsalPeriod(state) {
  return state.clock.periodSlot + (state.extraTime ? 2 : 0);
}

function matchFace(state, clock, at) {
  if (!state.extraTime) return displayText(present(clock, at));
  if (clock.trust === Trust.UNVERIFIED) return null;
  const elapsed = livePeriodMs(clock, at);
  const base = REGULATION_HALF_MS * 2 + (clock.periodSlot - 1) * EXTRA_HALF_MS;
  if (elapsed > EXTRA_HALF_MS) {
    return Math.round((base + EXTRA_HALF_MS) / 60000) + " + " + formatElapsed(elapsed - EXTRA_HALF_MS);
  }
  return formatElapsed(base + elapsed);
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

// V1 journals before 145 omitted shirtNumber on goals. Only replay may
// accept those bytes. Never manufacture an identity from a shirt number.
const shirt = n => Number.isInteger(n) && n >= 1 && n <= 99;
function validDetails(step, header, replay) {
  const { action, shirtNumber, incomingNumber, observation, team } = step;
  if (action !== "OBSERVATION" && observation !== undefined) return false;
  if (action !== "SUBSTITUTION" && incomingNumber !== undefined) return false;
  if (action === "GOAL") return shirt(shirtNumber) || (replay && shirtNumber === undefined);
  if (action === "SUBSTITUTION") return shirt(shirtNumber) && shirt(incomingNumber) &&
    shirtNumber !== incomingNumber && (team === header.homeTeamId || team === header.awayTeamId);
  if (action === "DISCIPLINE" && shirtNumber !== undefined) {
    const id = step.discipline?.participantId;
    return shirt(shirtNumber) && step.discipline?.kind === "PARTICIPANT" && (id === null ||
      (header.participants || []).some(p => p.teamId === team && p.participantId === id && p.shirtNumber === shirtNumber));
  }
  if (shirtNumber !== undefined) return false;
  if (action !== "OBSERVATION") return true;
  return (team === null || team === header.homeTeamId || team === header.awayTeamId) &&
    typeof observation === "string" && /^(DISCIPLINE|SAFETY|ADMIN|OTHER)(\/(SURFACE|EQUIPMENT|OTHER))?$/.test(observation);
}

function reduce(current, step, header, replay = false) {
  if (!validDetails(step, header, replay && !current.extraTime)) return null;
  if (step.action === EMERGENCY) {
    if (!endingAvailable(current) || step.at !== null || step.team !== null || step.discipline !== undefined) return null;
    return { ...current, finished: true, clock: { ...current.clock, openStartUtc: null,
      phase: Phase.ABANDONED, trust: Trust.UNVERIFIED, integrity: "TIME_UNKNOWN" } };
  }
  const capAction = LIMIT_ACTIONS[step.action];
  const status = capAction || current.extraTime ? clockStatus(current, step.at) : null;
  if (!capAction && status?.stage === "limit") return null;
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
    const time = inPeriod ? matchFace(current, clock, step.at) : null;
    next.events = [...current.events, {
      kind, teamId: step.team, time, discipline, shirtNumber: step.shirtNumber, incomingNumber: step.incomingNumber,
      observation: step.observation, period: inPeriod ? rehearsalPeriod(current) : null, seq: step.seq,
    }];
  };
  if (step.action === "SELECT_KICKOFF" || step.action === "CHANGE_KICKOFF") {
    if (step.team === current.kickoffTeamId) return null;
    if (step.team !== header.homeTeamId && step.team !== header.awayTeamId) return null;
    next.kickoffTeamId = step.team;
  } else if (step.action === "OBSERVATION" || step.action === "SUBSTITUTION") {
    projectEvent(step.action, null);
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
      discipline, teamId: step.team, shirtNumber: step.shirtNumber, time: matchFace(current, clock, step.at) || "",
    }];
    projectEvent("CARD", discipline);
  } else {
    if (step.team !== null) return null;
    if (step.action === "FINISH") next.finished = true;
    else if (step.action === "START_EXTRA_TIME") {
      // The first FULL_TIME closes regulation. Only FINISH seals the journal.
      const extra = { ...freshSession(), engine: "utc_segment", halfLimitMs: EXTRA_HALF_MS };
      const applied = applyIntent(extra, "KICK_OFF", { utcMillis: step.at, intentId: ordinal(step.seq) });
      if (!applied.ok) return null;
      next.clock = applied.session;
      next.extraTime = true;
      next.breakStartedAt = null;
    } else {
      const intent = capAction || (step.action === "START_GAME" ? "KICK_OFF" : step.action);
      const applied = applyIntent(clock, intent, { utcMillis: capAction ? status.capAt : step.at, intentId: ordinal(step.seq) });
      if (!applied.ok) return null;
      next.clock = applied.session;
      if (intent === "END_FIRST_HALF") next.breakStartedAt = step.at;
    }
  }
  return next;
}

function encode(binding, seq, previous, action, at, team, discipline, { shirtNumber, incomingNumber, observation }) {
  const body = JSON.stringify({
    schema: SCHEMA, matchId: binding.matchId, watchId: binding.watchId, documentHash: binding.documentHash,
    seq, previous, action, at, team, discipline, shirtNumber, incomingNumber, observation,
  }).replace(/[^\x00-\x7f]/g, (c) => "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));
  return body.slice(0, -1) + ',"digest":"' + sha256Hex(body) + '"}';
}

function enumerate(fs, matchId, segments) {
  const files = fs.readdirSync({ path: "data://" });
  if (!Array.isArray(files)) return null;
  const selected = [];
  const prefix = rehearsalPrefix(matchId);
  const packed = SEGMENT_PREFIX + matchId + ".";
  let minimum = 0;
  for (const entry of files) {
    if (typeof entry !== "string") return null;
    const leaf = entry.slice(entry.lastIndexOf("/") + 1);
    if (leaf.startsWith(prefix)) selected.push(leaf);
    if (leaf.startsWith(packed)) {
      const end = Number(leaf.slice(packed.length, -4));
      if (!Number.isInteger(end) || end < SEGMENT_SIZE || end > MAX_STEPS ||
          end % SEGMENT_SIZE || leaf !== segmentName(matchId, end)) return null;
      minimum = Math.max(minimum, end);
      if (segments) segments.add(end);
    }
  }
  if (selected.length < minimum || selected.length > MAX_STEPS) return null;
  return selected.sort();
}

// A display projection never supplies a record. Freeze nested event,
// discipline and clock data too, since the view is returned to the UI.
function freezeProjection(value) {
  if (value && typeof value === "object" && !Object.isFrozen(value)) {
    for (const key of Object.keys(value)) freezeProjection(value[key]);
    Object.freeze(value);
  }
  return value;
}

export function createMatchRehearsal({ fs, documents, installation }) {
  // One bounded, disposable prefix. Only the screen can skip reductions,
  // and only after checking every original byte in sequence. Writers and
  // exports still perform a full synchronous replay against current storage.
  let checked = null;
  function* replay(matchId, { includeSteps, archived, progressive, preGameOnly, rebuild, tail } = {}) {
    let packed = null;
    try {
      const identity = installation();
      if (!validVisualId(matchId) || !identity?.ok || !validVisualId(identity.id)) return refused("scope");
      const receiptState = readRehearsalReceipt(fs, matchId);
      if (receiptState.status !== (archived ? "verified" : "absent")) return refused("archived");
      const { header, document, status, phoneInstallationId } = preGameOnly
        ? documents.readCached(identity.id, matchId) : documents.read(identity.id, matchId);
      if (status === "miss") return refused("defer");
      if (status !== "read" || !header || !hash(document?.documentHash)) return refused("document");
      const binding = { matchId, watchId: identity.id, documentHash: document.documentHash };
      if (progressive) screenMark("match-rehearsal.document");
      const segments = progressive && !rebuild ? new Set() : null;
      const matches = enumerate(fs, matchId, segments);
      if (progressive) screenMark("match-rehearsal.directory");
      if (!matches) return refused("storage");
      if (preGameOnly && matches.length) return refused("defer");
      const scope = matchId + ":" + identity.id + ":" + phoneInstallationId + ":" + binding.documentHash;
      const memo = checked?.scope === scope ? checked : null;
      const cached = memo ? memo.entries : [];
      const reuse = progressive && !rebuild && memo?.projection && matches.length >= cached.length;
      let prefix = null;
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
        const slot = index % SEGMENT_SIZE;
        if (slot === 0) {
          const end = index + SEGMENT_SIZE;
          packed = segments?.has(end) ? readSegment(fs, matchId, end) : null;
          if (packed) screenMark("match-rehearsal.segment");
        }
        // Never synthesize the anchor, and require every original name.
        const raw = packed && slot < packed.length ? { status: "read", text: packed[slot] } :
          readExchangeFile(fs, durablePath(matches[index]), STEP_LIMIT);
        if (raw.status !== "read") return refused("storage");
        if (tail && index > matches.length - SEGMENT_SIZE) tail.push(raw.text);
        let entry = cached[index];
        const same = entry && entry.before === previous && entry.text === raw.text;
        if (reuse && index < cached.length) {
          if (!same) {
            // Restart once without the projection. A replaced prefix must
            // pass the full decoder and hash chain, even at the same size.
            return yield* replay(matchId, { archived, progressive, rebuild: true });
          }
          if (seq === cached.length) {
            current = memo.projection;
            screenMark("match-rehearsal.prefix");
          }
        } else {
          const step = JSON.parse(raw.text);
          current = reduce(current, step, header, true);
          if (!current || raw.text.length > stepLimit(step.action)) return refused(packed ? "segment" : "storage");
          if (!same) {
            const discipline = step.action === "DISCIPLINE" ? current.lastDiscipline.discipline : undefined;
            if (raw.text !== encode(binding, seq, previous, step.action, step.at, step.team, discipline, step)) return refused(packed ? "segment" : "storage");
            entry = { before: previous, text: raw.text, head: sha256Hex(raw.text) };
          }
        }
        memoBytes += raw.text.length;
        if (memoBytes <= REPLAY_CACHE_BYTES) {
          entries.push(entry);
          prefix = current;
        }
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
      checked = { scope, entries, memoBytes, projection: progressive ? freezeProjection(prefix) : null };
      return { ...good(current, previous, matches.length), binding, header, phoneInstallationId, steps };
    } catch {
      return refused(packed ? "segment" : "storage");
    }
  }
  function* display(matchId, archived = false) {
    const result = yield* replay(matchId, { progressive: true, archived });
    if (result.reason !== "segment") return result;
    // A bad cache cannot block good originals or supply a partial score.
    return yield* replay(matchId, { progressive: true, archived, rebuild: true });
  }
  function load(matchId, includeSteps, archived, tail) {
    const result = replay(matchId, { includeSteps, archived, tail }).next();
    return result.done ? result.value : refused("storage");
  }
  return {
    // After the tap has yielded, an unchanged document with no history
    // can finish in the first frame. Never hash a roster or replay here.
    preGame: (matchId) => replay(matchId, { progressive: true, preGameOnly: true }).next().value,
    display,
    load: (matchId, includeSteps) => load(matchId, includeSteps),
    inspectArchived: (matchId) => load(matchId, false, true),
    exportFinished(matchId) {
      const actual = load(matchId, true);
      if (!actual.ok || !actual.current.finished) return null;
      return { matchId, watchInstallationId: actual.binding.watchId, phoneInstallationId: actual.phoneInstallationId,
        documentHash: actual.binding.documentHash, count: actual.seq, head: actual.key, steps: actual.steps };
    },
    perform(matchId, expected, action, at, team = null, discipline, details = {}) {
      const tail = expected?.seq % SEGMENT_SIZE === SEGMENT_SIZE - 1 ? [] : null;
      const actual = load(matchId, false, false, tail);
      if (!actual.ok) return actual;
      if (actual.seq !== expected?.seq || actual.key !== expected?.key ||
          expected.binding?.matchId !== matchId) return refused("stale");
      if (!rehearsalActions(actual.current, at, actual.seq).includes(action)) return refused("action");
      // The emergency declaration has journal ordering but no asserted event time.
      if (action === EMERGENCY) at = null;
      const seq = actual.seq + 1;
      const { shirtNumber, incomingNumber, observation } = details;
      const step = { action, at, team, seq, discipline, shirtNumber, incomingNumber, observation };
      const current = reduce(actual.current, step, actual.header);
      if (!current) return refused("action");
      const path = durablePath(name(matchId, seq));
      const normalized = action === "DISCIPLINE" ? current.lastDiscipline.discipline : undefined;
      const encoded = encode(actual.binding, seq, actual.key, action, at, team, normalized, step);
      if (readExchangeFile(fs, path, stepLimit(action)).status !== "absent" ||
          !writeExchangeFile(fs, path, encoded, stepLimit(action))) return refused("storage");
      const head = sha256Hex(encoded);
      if (tail) storeSegment(fs, matchId, seq, tail);
      // Reuse the hash of the exact read-back on the next replay. Do not
      // build or freeze a display snapshot on the live write path.
      if (checked.memoBytes + encoded.length <= REPLAY_CACHE_BYTES) {
        checked.entries.push({ before: actual.key, text: encoded, head });
        checked.memoBytes += encoded.length;
      }
      return { ...actual, ...good(current, head, seq) };
    },
  };
}

export function rehearsalDisplay(current, at, prefs) {
  const ordinary = rehearsalFace(current, at);
  if (!ordinary || !prefs || current.finished || current.extraTime) return ordinary;
  const status = clockStatus(current, at);
  if (!status.clock) return null;
  const ms = livePeriodMs(status.clock, status.capAt ?? at);
  // Never hide stoppage or change the journal, alerts or clock anchors.
  if (ms > status.clock.halfLimitMs) return ordinary;
  if (prefs.time === "remaining") return formatElapsed(Math.ceil((status.clock.halfLimitMs - ms) / 1000) * 1000);
  return prefs.half === "relative" ? formatElapsed(ms) : ordinary;
}

export function rehearsalFace(current, at) {
  if (current.finished) return matchFace(current, current.clock, current.at);
  const status = clockStatus(current, at);
  return status.clock ? matchFace(current, status.clock, status.capAt ?? at) : null;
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
  // Reserve enough slots to end both extra halves and finish the match.
  const allowed = actions(current);
  return seq > MAX_STEPS - 5 ? allowed.filter(action => action !== "START_EXTRA_TIME") : allowed;
}

// Read-only projection of the recorded whistle. No countdown ticks are stored
// and the result is never passed to the match clock or its transitions.
export function rehearsalBreakFace(current, at) {
  if (current.clock.phase !== Phase.HALF_TIME || !validTime(current.breakStartedAt) ||
      !validTime(at) || at < current.at) return null;
  if (current.extraTime) return formatElapsed(at - current.breakStartedAt);
  const remaining = Math.max(0, HALF_TIME_BREAK_MS - (at - current.breakStartedAt));
  return formatElapsed(Math.ceil(remaining / 1000) * 1000);
}

export function rehearsalRunning(current) {
  return isRunning(current.clock.phase);
}
