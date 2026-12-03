// Match-scoped pre-game and controlled clock preview.
// The canonical provision remains the identity. This file is not a second authority
// and it does not admit an official match, period, or terminal record.
// Display samples do not rewrite a UTC-segment session. Commands do, after read-back.
// The legacy diagnostic clock files and the singleton live session stay untouched.
import { readStoredText } from "./goal_journal.js";
import { durablePath } from "./installation_continuity.js";
import {
  Phase,
  Trust,
  applyIntent,
  displayText,
  formatElapsed,
  freshSession,
  isUtcSegment,
  liveFrame,
  present,
} from "./match_clock.js";
import { resolveSelectedMatch } from "./selected_match.js";

export const LIFECYCLE_OWNER_FILE = "forref_watch_lifecycle_owner_v1.txt";

const COMMANDS = {
  PAUSE: true,
  RESUME: true,
  END_FIRST_HALF: true,
  START_SECOND_HALF: true,
  FULL_TIME: true,
  SUSPEND_GAME: true,
  RESUME_GAME: true,
  ABANDON_GAME: true,
  CONTINUE_FROM_LAST: true,
};

const CONFIRM = {
  END_FIRST_HALF: true,
  FULL_TIME: true,
  SUSPEND_GAME: true,
  ABANDON_GAME: true,
};

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

const runtime = {
  nonce: "lifecycle-boot",
  ownerMatchId: "",
  page: 0,
  writes: 0,
};

export function resetMatchLifecycleForTests() {
  runtime.nonce = "lifecycle-" + Math.random().toString(16).slice(2);
  runtime.ownerMatchId = "";
  runtime.page = 0;
  runtime.writes = 0;
}

export function lifecycleStorageWrites() {
  return runtime.writes;
}

export function bindLifecyclePage(ticket) {
  runtime.page += 1;
  if (!ticket) return { page: runtime.page };
  return {
    matchId: ticket.matchId,
    nonce: ticket.nonce,
    phase: ticket.phase,
    seq: ticket.seq,
    page: runtime.page,
  };
}

export function lifecycleFileName(matchId) {
  if (typeof matchId !== "string" || !/^[A-Za-z0-9-]{8,80}$/.test(matchId)) return "";
  return "forref_watch_lifecycle_v1." + matchId + ".txt";
}

function readText(fs, name) {
  return readStoredText(fs, durablePath(name));
}

function writeText(fs, name, text) {
  runtime.writes += 1;
  const path = durablePath(name);
  try {
    fs.writeFileSync({ path: path, data: text, options: { encoding: "utf8" } });
  } catch (err) {
    return false;
  }
  const back = readStoredText(fs, path);
  return back.status === "ok" && back.text === text;
}

function readOwner(fs) {
  const read = readText(fs, LIFECYCLE_OWNER_FILE);
  if (read.status === "absent") return { ok: true, matchId: "" };
  if (read.status !== "ok") return { ok: false, reason: "lifecycle-uncertain", uncertain: true };
  const matchId = String(read.text).trim();
  if (matchId && !lifecycleFileName(matchId)) {
    return { ok: false, reason: "lifecycle-uncertain", uncertain: true };
  }
  return { ok: true, matchId: matchId };
}

export function lifecycleOwnerMatch(fs) {
  return readOwner(fs);
}

function readRecord(fs, matchId) {
  const name = lifecycleFileName(matchId);
  if (!name) return { status: "uncertain" };
  const read = readText(fs, name);
  if (read.status === "absent") return { status: "absent" };
  if (read.status !== "ok") return { status: "unreadable" };
  try {
    const value = JSON.parse(read.text);
    if (!value || value.v !== 1 || typeof value !== "object" || Array.isArray(value)) return { status: "uncertain" };
    return { status: "ok", value: value };
  } catch (err) {
    return { status: "uncertain" };
  }
}

function writeRecord(fs, record) {
  const name = lifecycleFileName(record.matchId);
  if (!name) return false;
  return writeText(fs, name, JSON.stringify(record));
}

function sameIdentity(record, context) {
  return record.matchId === context.matchId &&
    record.contentHash === context.contentHash &&
    record.principalId === context.principalId &&
    record.writerDeviceId === context.writerDeviceId &&
    record.generation === context.generation &&
    record.homeTeamId === context.homeTeamId &&
    record.homeName === context.homeName &&
    record.awayTeamId === context.awayTeamId &&
    record.awayName === context.awayName &&
    record.halfDurationMs === context.halfDurationMs;
}

function finiteMs(value) {
  return typeof value === "number" && isFinite(value) && value >= 0;
}

function secondPhase(phase) {
  return phase === Phase.SECOND_HALF_RUNNING ||
    phase === Phase.SECOND_HALF_PAUSED ||
    phase === Phase.SECOND_HALF_SUSPENDED ||
    phase === Phase.FULL_TIME;
}

function runningPhase(phase) {
  return phase === Phase.FIRST_HALF_RUNNING || phase === Phase.SECOND_HALF_RUNNING;
}

function auditClock(record) {
  const clock = record.clock;
  if (!clock || typeof clock !== "object" || Array.isArray(clock)) return "clock";
  let known = false;
  for (const key in Phase) {
    if (Phase[key] === clock.phase) known = true;
  }
  if (!known) return "phase";
  if (clock.trust !== Trust.OBSERVED && clock.trust !== Trust.UNVERIFIED && clock.trust !== Trust.FROZEN) return "trust";
  if (clock.engine != null && clock.engine !== "utc_segment") return "engine";
  if (clock.periodSlot !== 1 && clock.periodSlot !== 2) return "period";
  if (clock.phase !== Phase.ABANDONED) {
    const slot = secondPhase(clock.phase) ? 2 : 1;
    if (clock.periodSlot !== slot) return "period";
  }
  if (!finiteMs(clock.firstHalfClosedMs) || !finiteMs(clock.secondHalfClosedMs)) return "elapsed";
  if (!secondPhase(clock.phase) && clock.phase !== Phase.ABANDONED && clock.secondHalfClosedMs !== 0) return "elapsed";
  if (clock.halfLimitMs !== record.halfDurationMs) return "half-limit";
  if (!Array.isArray(clock.appliedIntentIds) || clock.appliedIntentIds.length > 64) return "intent";
  if (!clock.appliedIntentIds.every((id) => typeof id === "string" && id.length > 0 && id.length <= 128)) return "intent";
  if (new Set(clock.appliedIntentIds).size !== clock.appliedIntentIds.length) return "intent";
  if (typeof clock.seq !== "number" || !isFinite(clock.seq) || clock.seq < 0 || Math.floor(clock.seq) !== clock.seq) return "sequence";
  if (clock.seq < clock.appliedIntentIds.length) return "sequence";
  if (!Array.isArray(clock.journal) || clock.journal.length > 30) return "journal";
  for (let i = 0; i < clock.journal.length; i += 1) {
    const entry = clock.journal[i];
    if (!entry || typeof entry !== "object" || typeof entry.intent !== "string" || typeof entry.seq !== "number") return "journal";
  }
  const open = clock.openStartUtc;
  const last = clock.lastUtc;
  if (open != null && !finiteMs(open)) return "anchor";
  if (last != null && !finiteMs(last)) return "anchor";
  if (open != null && last != null && last < open) return "anchor";
  if (clock.trust === Trust.UNVERIFIED) {
    if (open != null) return "anchor";
  } else if (runningPhase(clock.phase)) {
    if (!finiteMs(open) || !finiteMs(last)) return "anchor";
  } else if (open != null) {
    return "anchor";
  }
  if (clock.phase === Phase.READY) {
    if (clock.seq !== 0 || clock.appliedIntentIds.length !== 0 || clock.journal.length !== 0) return "sequence";
    if (clock.firstHalfClosedMs !== 0 || clock.secondHalfClosedMs !== 0) return "elapsed";
    if (clock.trust !== Trust.FROZEN) return "trust";
  }
  return "";
}

function auditRecord(record) {
  if (!record || record.v !== 1) return "schema";
  if (typeof record.matchId !== "string" || !lifecycleFileName(record.matchId)) return "identity";
  if (typeof record.contentHash !== "string" || !/^[0-9a-f]{64}$/.test(record.contentHash)) return "hash";
  if (typeof record.principalId !== "string" || record.principalId.length < 1) return "principal";
  if (typeof record.writerDeviceId !== "string" || !UUID.test(record.writerDeviceId)) return "writer";
  if (record.generation !== 1) return "generation";
  if (typeof record.homeTeamId !== "string" || typeof record.awayTeamId !== "string") return "team";
  if (typeof record.homeName !== "string" || typeof record.awayName !== "string") return "team";
  if (!record.homeName || !record.awayName) return "team";
  if (typeof record.halfDurationMs !== "number" || !isFinite(record.halfDurationMs) || record.halfDurationMs <= 0 || Math.floor(record.halfDurationMs) !== record.halfDurationMs) {
    return "half-duration";
  }
  if (typeof record.epoch !== "string" || record.epoch.length < 1) return "epoch";
  if (record.kickoffTeamId !== "" && record.kickoffTeamId !== record.homeTeamId && record.kickoffTeamId !== record.awayTeamId) return "kickoff";
  if (record.clock && record.clock.phase !== Phase.READY && record.kickoffTeamId !== record.homeTeamId && record.kickoffTeamId !== record.awayTeamId) {
    return "kickoff";
  }
  const warmup = record.warmup;
  if (!warmup || typeof warmup !== "object" || typeof warmup.running !== "boolean") return "warmup";
  if (!finiteMs(warmup.elapsedMs)) return "warmup";
  if (warmup.anchorUtc != null && !finiteMs(warmup.anchorUtc)) return "warmup";
  if (record.clock && record.clock.phase !== Phase.READY && warmup.running) return "warmup";
  if (record.officialMatchStarted === true || record.officialPeriodStarted === true || record.officialMatchEnded === true) return "official";
  const clockProblem = auditClock(record);
  if (clockProblem) return clockProblem;
  return "";
}

function blank(context) {
  const clock = freshSession();
  clock.engine = "utc_segment";
  clock.integrity = "UTC_ASSUMED";
  clock.notice = "NO_PRIOR_PROOF";
  clock.halfLimitMs = context.halfDurationMs;
  return {
    v: 1,
    matchId: context.matchId,
    contentHash: context.contentHash,
    principalId: context.principalId,
    writerDeviceId: context.writerDeviceId,
    generation: context.generation,
    homeTeamId: context.homeTeamId,
    homeName: context.homeName,
    awayTeamId: context.awayTeamId,
    awayName: context.awayName,
    halfDurationMs: context.halfDurationMs,
    epoch: "lifecycle-" + context.matchId,
    kickoffTeamId: "",
    clock: clock,
    warmup: { running: false, anchorUtc: null, elapsedMs: 0, uncertain: false },
    officialMatchStarted: false,
    officialPeriodStarted: false,
    officialMatchEnded: false,
  };
}

function closed(reason, uncertain) {
  return {
    ok: false,
    reason: reason,
    uncertain: !!uncertain,
    officialMatchStarted: false,
    officialPeriodStarted: false,
    officialMatchEnded: false,
  };
}

function warmupElapsed(warmup, utc) {
  const base = warmup && finiteMs(warmup.elapsedMs) ? warmup.elapsedMs : 0;
  if (warmup && warmup.running && utc != null && finiteMs(warmup.anchorUtc) && utc >= warmup.anchorUtc) {
    return base + (utc - warmup.anchorUtc);
  }
  return base;
}

function viewOf(record, utc) {
  const shown = present(record.clock, utc == null ? record.clock.lastUtc : utc);
  const warmup = record.warmup || { running: false, elapsedMs: 0, uncertain: false };
  const elapsed = warmupElapsed(warmup, utc);
  const unverified = shown.unverified || record.clock.trust === Trust.UNVERIFIED;
  return {
    matchId: record.matchId,
    contentHash: record.contentHash,
    principalId: record.principalId,
    writerDeviceId: record.writerDeviceId,
    generation: record.generation,
    homeTeamId: record.homeTeamId,
    homeName: record.homeName,
    awayTeamId: record.awayTeamId,
    awayName: record.awayName,
    halfDurationMs: record.halfDurationMs,
    halfLimitMs: record.clock.halfLimitMs,
    kickoffTeamId: record.kickoffTeamId || "",
    phase: shown.phase,
    digits: unverified ? null : shown.digits,
    face: unverified ? null : displayText(shown),
    running: unverified ? false : shown.running,
    unverified: unverified,
    added: unverified ? false : shown.added,
    mark: unverified ? null : shown.mark,
    integrity: unverified ? "TIME_UNKNOWN" : shown.integrity,
    actions: unverified ? shown.actions : shown.actions,
    openStartUtc: record.clock.openStartUtc,
    seq: record.clock.seq,
    warmupRunning: !!warmup.running,
    warmupElapsedMs: elapsed,
    warmupDigits: formatElapsed(elapsed),
    warmupUncertain: !!warmup.uncertain,
    officialMatchStarted: false,
    officialPeriodStarted: false,
    officialMatchEnded: false,
    terminal: shown.phase === Phase.FULL_TIME || shown.phase === Phase.ABANDONED,
  };
}

function ticketFor(record) {
  return {
    matchId: record.matchId,
    nonce: runtime.nonce,
    phase: record.clock.phase,
    seq: record.clock.seq,
    page: runtime.page,
  };
}

function accepted(record, extra, utc) {
  const view = extra && extra.view ? extra.view : viewOf(record, utc);
  return Object.assign({
    ok: true,
    reason: "",
    uncertain: view.unverified,
    ticket: ticketFor(record),
    view: view,
    officialMatchStarted: false,
    officialPeriodStarted: false,
    officialMatchEnded: false,
  }, extra || {});
}

function unfinished(record) {
  if (!record || !record.clock) return false;
  if (record.warmup && record.warmup.running) return true;
  const phase = record.clock.phase;
  return phase !== Phase.READY && phase !== Phase.FULL_TIME && phase !== Phase.ABANDONED;
}

function terminal(record) {
  return record && record.clock && (record.clock.phase === Phase.FULL_TIME || record.clock.phase === Phase.ABANDONED);
}

function heldOther(fs, matchId) {
  const owner = readOwner(fs);
  if (!owner.ok) return owner;
  if (!owner.matchId || owner.matchId === matchId) return { ok: true };
  const other = readRecord(fs, owner.matchId);
  if (other.status !== "ok") return closed("lifecycle-uncertain", true);
  if (auditRecord(other.value)) return closed("lifecycle-uncertain", true);
  if (unfinished(other.value)) return closed("lifecycle-held", false);
  return { ok: true };
}

function releaseOwner(fs, matchId) {
  const owner = readOwner(fs);
  if (!owner.ok) return false;
  if (owner.matchId && owner.matchId !== matchId) return true;
  return writeText(fs, LIFECYCLE_OWNER_FILE, "\n");
}

function commit(fs, record, utc) {
  record.officialMatchStarted = false;
  record.officialPeriodStarted = false;
  record.officialMatchEnded = false;
  if (!writeRecord(fs, record)) return closed("lifecycle-uncertain", true);
  const back = readRecord(fs, record.matchId);
  if (back.status !== "ok" || auditRecord(back.value)) return closed("lifecycle-uncertain", true);
  if (terminal(back.value) && !releaseOwner(fs, record.matchId)) return closed("lifecycle-uncertain", true);
  const saved = readRecord(fs, record.matchId);
  if (saved.status !== "ok") return closed("lifecycle-uncertain", true);
  return accepted(saved.value, null, utc);
}

export function openActivatedLifecycle(input) {
  const selected = resolveSelectedMatch({
    matchId: input.matchId,
    registry: input.registry,
    installation: input.installation,
    openProvision: input.openProvision,
  });
  if (!selected.ok) return closed(selected.reason, false);
  const context = selected.context;
  if (context.admissionState !== "WATCH_ACTIVATED") return closed("not-activated", false);
  const held = heldOther(input.fs, context.matchId);
  if (!held.ok) return held;
  const loaded = readRecord(input.fs, context.matchId);
  if (loaded.status === "uncertain" || loaded.status === "unreadable") return closed("lifecycle-uncertain", true);
  if (loaded.status === "ok") {
    const record = loaded.value;
    if (!sameIdentity(record, context) || auditRecord(record)) return closed("lifecycle-uncertain", true);
    const owner = readOwner(input.fs);
    if (!owner.ok) return owner;
    if (owner.matchId !== record.matchId) {
      if (!writeText(input.fs, LIFECYCLE_OWNER_FILE, record.matchId)) return closed("lifecycle-uncertain", true);
      console.log("FORREF_LIFECYCLE owner-restored match=" + record.matchId);
    }
    runtime.ownerMatchId = record.matchId;
    return accepted(record);
  }
  const owner = readOwner(input.fs);
  if (!owner.ok) return owner;
  if (owner.matchId === context.matchId) return closed("lifecycle-uncertain", true);
  const created = blank(context);
  if (auditRecord(created)) return closed("lifecycle-uncertain", true);
  if (!writeRecord(input.fs, created)) return closed("lifecycle-uncertain", true);
  if (!writeText(input.fs, LIFECYCLE_OWNER_FILE, created.matchId)) return closed("lifecycle-uncertain", true);
  runtime.ownerMatchId = created.matchId;
  return accepted(created);
}

export function inspectLifecycleTicket(fs, matchId, ticket) {
  return requireTicket(fs, matchId, ticket);
}

function requireTicket(fs, matchId, ticket) {
  if (!ticket || ticket.nonce !== runtime.nonce || ticket.matchId !== matchId || runtime.ownerMatchId !== matchId) {
    return closed("stale-callback", false);
  }
  if (ticket.page != null && ticket.page !== runtime.page) return closed("stale-page", false);
  const loaded = readRecord(fs, matchId);
  if (loaded.status !== "ok") return closed("lifecycle-uncertain", true);
  const problem = auditRecord(loaded.value);
  if (problem) return closed("lifecycle-uncertain", true);
  if (ticket.phase != null && ticket.phase !== loaded.value.clock.phase) return closed("stale-phase", false);
  if (ticket.seq != null && ticket.seq !== loaded.value.clock.seq) return closed("stale-command", false);
  return { ok: true, record: loaded.value };
}

function revalidate(record, admission) {
  if (!admission || !admission.registry || !admission.installation || typeof admission.openProvision !== "function") {
    return closed("admission-required", false);
  }
  const selected = resolveSelectedMatch({
    matchId: record.matchId,
    registry: admission.registry,
    installation: admission.installation,
    openProvision: admission.openProvision,
  });
  if (!selected.ok) return closed(selected.reason, false);
  if (selected.context.admissionState !== "WATCH_ACTIVATED") return closed("not-activated", false);
  if (!sameIdentity(record, selected.context)) return closed("lifecycle-uncertain", true);
  return { ok: true };
}

function stopWarmup(record, utc) {
  const warmup = record.warmup;
  if (!warmup || !warmup.running) return;
  if (utc != null && finiteMs(warmup.anchorUtc) && utc >= warmup.anchorUtc) {
    warmup.elapsedMs += utc - warmup.anchorUtc;
  }
  warmup.running = false;
  warmup.anchorUtc = null;
}

export function chooseKickoffTeam(fs, matchId, teamId, ticket, admission) {
  const opened = requireTicket(fs, matchId, ticket);
  if (!opened.ok) return opened;
  const record = opened.record;
  const admitted = revalidate(record, admission);
  if (!admitted.ok) return admitted;
  if (record.clock.phase !== Phase.READY) return Object.assign(closed("kickoff-locked", false), { view: viewOf(record) });
  if (teamId !== record.homeTeamId && teamId !== record.awayTeamId) {
    return Object.assign(closed("team", false), { view: viewOf(record) });
  }
  record.kickoffTeamId = teamId;
  return commit(fs, record);
}

export function beginWarmup(fs, matchId, utc, ticket, admission) {
  const opened = requireTicket(fs, matchId, ticket);
  if (!opened.ok) return opened;
  const record = opened.record;
  const admitted = revalidate(record, admission);
  if (!admitted.ok) return admitted;
  if (record.clock.phase !== Phase.READY) return Object.assign(closed("warmup-closed", false), { view: viewOf(record) });
  if (utc == null) return Object.assign(closed("clock-unavailable", false), { view: viewOf(record) });
  if (!record.warmup.running) {
    record.warmup.running = true;
    record.warmup.anchorUtc = utc;
  }
  return commit(fs, record);
}

export function sampleWarmup(fs, matchId, utc, ticket) {
  const opened = requireTicket(fs, matchId, ticket);
  if (!opened.ok) return opened;
  const record = opened.record;
  const warmup = record.warmup;
  if (!warmup || !warmup.running || utc == null || warmup.anchorUtc == null) return accepted(record, null, utc);
  if (utc < warmup.anchorUtc) {
    warmup.uncertain = true;
    return commit(fs, record, utc);
  }
  return accepted(record, { view: viewOf(record, utc), displayOnly: true }, utc);
}

export function endWarmup(fs, matchId, utc, ticket, admission) {
  const opened = requireTicket(fs, matchId, ticket);
  if (!opened.ok) return opened;
  const record = opened.record;
  const admitted = revalidate(record, admission);
  if (!admitted.ok) return admitted;
  stopWarmup(record, utc);
  return commit(fs, record, utc);
}

export function startControlledPreview(fs, matchId, utc, ticket, admission) {
  const opened = requireTicket(fs, matchId, ticket);
  if (!opened.ok) return opened;
  const record = opened.record;
  const admitted = revalidate(record, admission);
  if (!admitted.ok) return admitted;
  if (record.kickoffTeamId !== record.homeTeamId && record.kickoffTeamId !== record.awayTeamId) {
    return Object.assign(closed("kickoff-required", false), { view: viewOf(record) });
  }
  if (record.clock.phase !== Phase.READY) return accepted(record, { replay: true, started: false });
  if (utc == null) return Object.assign(closed("clock-unavailable", false), { view: viewOf(record) });
  const warmupDisposition = record.warmup.running ? "stopped-before-start" : "idle";
  stopWarmup(record, utc);
  const result = applyIntent(record.clock, "KICK_OFF", {
    utcMillis: utc,
    epoch: record.epoch,
    intentId: "lifecycle-kickoff-" + matchId,
  });
  if (!result.ok || result.session.halfLimitMs !== record.halfDurationMs) {
    return Object.assign(closed(result.ok ? "lifecycle-uncertain" : result.reason, !result.ok), { view: viewOf(record) });
  }
  record.clock = result.session;
  const saved = commit(fs, record, utc);
  if (!saved.ok) return saved;
  console.log(
    "FORREF_LIFECYCLE start=controlled official=false match=" +
      matchId +
      " halfMs=" +
      record.halfDurationMs +
      " warmup=" +
      warmupDisposition +
      " engine=" +
      (isUtcSegment(record.clock) ? "utc_segment" : "sampler")
  );
  return Object.assign(saved, { replay: false, started: true, warmupDisposition: warmupDisposition });
}

export function sampleControlledClock(fs, matchId, utc, ticket) {
  const opened = requireTicket(fs, matchId, ticket);
  if (!opened.ok) return opened;
  const record = opened.record;
  const frame = liveFrame(record.clock, utc, record.epoch);
  const failed = !frame.admitted || frame.session.trust === Trust.UNVERIFIED;
  const samplerTick = !isUtcSegment(record.clock) && frame.admitted && frame.session.lastUtc !== record.clock.lastUtc;
  if (failed || samplerTick) {
    record.clock = frame.session;
    const saved = commit(fs, record, utc);
    if (!saved.ok) return saved;
    return Object.assign(saved, { displayOnly: false });
  }
  return accepted(record, { view: viewOf(record, utc), displayOnly: true }, utc);
}

export function performLifecycleCommand(input) {
  if (!input || !COMMANDS[input.intent]) return closed("not-a-control", false);
  const opened = requireTicket(input.fs, input.matchId, input.ticket);
  if (!opened.ok) return opened;
  const record = opened.record;
  const admitted = revalidate(record, input.admission);
  if (!admitted.ok) return admitted;
  if (CONFIRM[input.intent] && input.confirmed !== true) {
    return Object.assign(closed("confirm-required", false), { view: viewOf(record) });
  }
  if (input.utc == null) return Object.assign(closed("clock-unavailable", false), { view: viewOf(record) });
  const result = applyIntent(record.clock, input.intent, {
    utcMillis: input.utc,
    epoch: input.epoch || record.epoch,
    intentId: "lifecycle-" + input.intent + "-" + input.matchId + "-" + (record.clock.seq + 1),
    confirmed: input.confirmed === true,
  });
  if (!result.ok) {
    if (result.session && result.session.trust === Trust.UNVERIFIED) {
      record.clock = result.session;
      const failed = commit(input.fs, record, input.utc);
      if (!failed.ok) return failed;
      return Object.assign(failed, { ok: false, reason: result.reason, uncertain: true });
    }
    return Object.assign(closed(result.reason, false), { view: viewOf(record) });
  }
  if (result.session.halfLimitMs !== record.halfDurationMs) return closed("lifecycle-uncertain", true);
  record.clock = result.session;
  const saved = commit(input.fs, record, input.utc);
  if (!saved.ok) return saved;
  console.log(
    "FORREF_LIFECYCLE command=" +
      input.intent +
      " official=false match=" +
      input.matchId +
      " phase=" +
      saved.view.phase +
      " integrity=" +
      saved.view.integrity +
      " writes=" +
      runtime.writes
  );
  return Object.assign(saved, { applied: true });
}
