// Match-scoped pre-game and controlled clock preview.
// The canonical provision remains the identity. This file is not a second authority
// and it does not admit an official match or period start.
// The legacy diagnostic clock files and the singleton live session stay untouched.
import { readStoredText } from "./goal_journal.js";
import { durablePath } from "./installation_continuity.js";
import { applyIntent, formatElapsed, freshSession, present, sample } from "./match_clock.js";
import { resolveSelectedMatch } from "./selected_match.js";

export const LIFECYCLE_OWNER_FILE = "forref_watch_lifecycle_owner_v1.txt";

const runtime = {
  nonce: "lifecycle-boot",
  ownerMatchId: "",
};

export function resetMatchLifecycleForTests() {
  runtime.nonce = "lifecycle-" + Math.random().toString(16).slice(2);
  runtime.ownerMatchId = "";
}

export function lifecycleFileName(matchId) {
  if (typeof matchId !== "string" || !/^[A-Za-z0-9-]{8,80}$/.test(matchId)) return "";
  return "forref_watch_lifecycle_v1." + matchId + ".txt";
}

function readText(fs, name) {
  return readStoredText(fs, durablePath(name));
}

function writeText(fs, name, text) {
  const path = durablePath(name);
  fs.writeFileSync({ path: path, data: text, options: { encoding: "utf8" } });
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
    if (!value || value.v !== 1 || typeof value !== "object") return { status: "uncertain" };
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

function clockBound(record) {
  const clock = record && record.clock;
  return !!(
    clock &&
    typeof clock.halfLimitMs === "number" &&
    clock.halfLimitMs > 0 &&
    clock.halfLimitMs === record.halfDurationMs &&
    clock.phase
  );
}

function unfinished(record) {
  if (!record || !record.clock) return false;
  if (record.warmup && record.warmup.running) return true;
  const phase = record.clock.phase;
  return phase !== "READY" && phase !== "FULL_TIME" && phase !== "ABANDONED";
}

function blank(context) {
  const clock = freshSession();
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
  };
}

function closed(reason, uncertain) {
  return {
    ok: false,
    reason: reason,
    uncertain: !!uncertain,
    officialMatchStarted: false,
    officialPeriodStarted: false,
  };
}

function viewOf(record) {
  const shown = present(record.clock, record.clock.lastUtc);
  const warmup = record.warmup || { running: false, elapsedMs: 0, uncertain: false };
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
    digits: shown.digits,
    running: shown.running,
    unverified: shown.unverified,
    added: shown.added,
    mark: shown.mark,
    openStartUtc: record.clock.openStartUtc,
    warmupRunning: !!warmup.running,
    warmupElapsedMs: warmup.elapsedMs || 0,
    warmupDigits: formatElapsed(warmup.elapsedMs || 0),
    warmupUncertain: !!warmup.uncertain,
    officialMatchStarted: false,
    officialPeriodStarted: false,
  };
}

function accepted(record, extra) {
  return Object.assign({
    ok: true,
    reason: "",
    uncertain: false,
    ticket: { matchId: record.matchId, nonce: runtime.nonce },
    view: viewOf(record),
    officialMatchStarted: false,
    officialPeriodStarted: false,
  }, extra || {});
}

function heldOther(fs, matchId) {
  const owner = readOwner(fs);
  if (!owner.ok) return owner;
  if (!owner.matchId || owner.matchId === matchId) return { ok: true };
  const other = readRecord(fs, owner.matchId);
  if (other.status !== "ok") return closed("lifecycle-uncertain", true);
  if (unfinished(other.value)) return closed("lifecycle-held", false);
  return { ok: true };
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
    if (record.officialMatchStarted || record.officialPeriodStarted || !sameIdentity(record, context) || !clockBound(record)) {
      return closed("lifecycle-uncertain", true);
    }
    if (!writeText(input.fs, LIFECYCLE_OWNER_FILE, record.matchId)) return closed("lifecycle-uncertain", true);
    runtime.ownerMatchId = record.matchId;
    return accepted(record);
  }
  const created = blank(context);
  if (!writeRecord(input.fs, created)) return closed("lifecycle-uncertain", true);
  if (!writeText(input.fs, LIFECYCLE_OWNER_FILE, created.matchId)) return closed("lifecycle-uncertain", true);
  runtime.ownerMatchId = created.matchId;
  return accepted(created);
}

function requireOpen(fs, matchId, ticket) {
  if (!ticket || ticket.nonce !== runtime.nonce || ticket.matchId !== matchId || runtime.ownerMatchId !== matchId) {
    return closed("stale-callback", false);
  }
  const loaded = readRecord(fs, matchId);
  if (loaded.status !== "ok") return closed("lifecycle-uncertain", true);
  const record = loaded.value;
  if (record.officialMatchStarted || record.officialPeriodStarted || !clockBound(record)) {
    return closed("lifecycle-uncertain", true);
  }
  return { ok: true, record: record };
}

function commit(fs, record) {
  record.officialMatchStarted = false;
  record.officialPeriodStarted = false;
  if (!writeRecord(fs, record)) return closed("lifecycle-uncertain", true);
  return accepted(record);
}

export function chooseKickoffTeam(fs, matchId, teamId, ticket) {
  const opened = requireOpen(fs, matchId, ticket);
  if (!opened.ok) return opened;
  const record = opened.record;
  if (teamId !== record.homeTeamId && teamId !== record.awayTeamId) {
    return Object.assign(closed("team", false), { view: viewOf(record) });
  }
  const clock = JSON.stringify(record.clock);
  record.kickoffTeamId = teamId;
  if (JSON.stringify(record.clock) !== clock) return closed("lifecycle-uncertain", true);
  return commit(fs, record);
}

export function beginWarmup(fs, matchId, utc, ticket) {
  const opened = requireOpen(fs, matchId, ticket);
  if (!opened.ok) return opened;
  const record = opened.record;
  if (utc == null) return Object.assign(closed("clock-unavailable", false), { view: viewOf(record) });
  if (!record.warmup) record.warmup = { running: false, anchorUtc: null, elapsedMs: 0, uncertain: false };
  if (!record.warmup.running) {
    record.warmup.running = true;
    record.warmup.anchorUtc = utc;
  }
  return commit(fs, record);
}

export function sampleWarmup(fs, matchId, utc, ticket) {
  const opened = requireOpen(fs, matchId, ticket);
  if (!opened.ok) return opened;
  const record = opened.record;
  const warmup = record.warmup;
  if (!warmup || !warmup.running || utc == null || warmup.anchorUtc == null) return accepted(record);
  const delta = utc - warmup.anchorUtc;
  if (delta < 0) warmup.uncertain = true;
  else {
    warmup.elapsedMs += delta;
    warmup.anchorUtc = utc;
  }
  return commit(fs, record);
}

export function endWarmup(fs, matchId, utc, ticket) {
  const opened = requireOpen(fs, matchId, ticket);
  if (!opened.ok) return opened;
  const record = opened.record;
  const warmup = record.warmup;
  if (warmup && warmup.running && utc != null && warmup.anchorUtc != null && utc >= warmup.anchorUtc) {
    warmup.elapsedMs += utc - warmup.anchorUtc;
  }
  if (warmup) {
    warmup.running = false;
    warmup.anchorUtc = null;
  }
  return commit(fs, record);
}

export function startControlledPreview(fs, matchId, utc, ticket) {
  const opened = requireOpen(fs, matchId, ticket);
  if (!opened.ok) return opened;
  const record = opened.record;
  if (record.kickoffTeamId !== record.homeTeamId && record.kickoffTeamId !== record.awayTeamId) {
    return Object.assign(closed("kickoff-required", false), { view: viewOf(record) });
  }
  if (record.clock.phase !== "READY") {
    return accepted(record, { replay: true, started: false });
  }
  if (utc == null) return Object.assign(closed("clock-unavailable", false), { view: viewOf(record) });
  const result = applyIntent(record.clock, "KICK_OFF", {
    utcMillis: utc,
    epoch: record.epoch,
    intentId: "lifecycle-kickoff-" + matchId,
  });
  if (!result.ok || result.session.halfLimitMs !== record.halfDurationMs) {
    return Object.assign(closed(result.ok ? "lifecycle-uncertain" : result.reason, !result.ok ? false : true), { view: viewOf(record) });
  }
  record.clock = result.session;
  const saved = commit(fs, record);
  if (!saved.ok) return saved;
  console.log(
    "FORREF_LIFECYCLE start=controlled official=false match=" +
      matchId +
      " halfMs=" +
      record.halfDurationMs
  );
  return Object.assign(saved, { replay: false, started: true });
}

export function sampleControlledClock(fs, matchId, utc, ticket) {
  const opened = requireOpen(fs, matchId, ticket);
  if (!opened.ok) return opened;
  const record = opened.record;
  const sampled = sample(record.clock, { utcMillis: utc, epoch: record.epoch });
  record.clock = sampled.session;
  if (record.clock.halfLimitMs !== record.halfDurationMs) return closed("lifecycle-uncertain", true);
  return commit(fs, record);
}
