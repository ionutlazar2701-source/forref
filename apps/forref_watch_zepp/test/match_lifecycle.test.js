import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { CLOCK_FILE } from "../utils/clock_store_paths.js";
import { GOAL_JOURNAL_FILE } from "../utils/goal_journal.js";
import { durablePath } from "../utils/installation_continuity.js";
import { SEGMENT_MAX_MS } from "../utils/match_clock.js";
import { commitVerified, transferRootName } from "../utils/match_registry.js";
import {
  LIFECYCLE_OWNER_FILE,
  beginWarmup,
  bindLifecyclePage,
  chooseKickoffTeam,
  endWarmup,
  lifecycleFileName,
  lifecycleOwnerMatch,
  lifecycleStorageWrites,
  openActivatedLifecycle,
  performLifecycleCommand,
  resetMatchLifecycleForTests,
  sampleControlledClock,
  sampleWarmup,
  startControlledPreview,
} from "../utils/match_lifecycle.js";
import { createMemoryTextStore } from "../utils/provision_transport.js";
import { canonicalWatchProvisionV1, createMemoryProvisionStore, stageMarker } from "../utils/watch_provision.js";
import { sha256Hex } from "../utils/sha256_hex.js";

const installation = "22222222-2222-4222-8222-222222222222";
const MINUTE_MS = 60 * 1000;
const matchA = spec("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa", "principal-a", "team-a-home", "North", "team-a-away", "South", 45);
const matchB = spec("bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb", "principal-b", "team-b-home", "East", "team-b-away", "West", 35);
const matchC = spec("cccccccc-cccc-4ccc-8ccc-cccccccccccc", "principal-c", "team-c-home", "Red", "team-c-away", "Blue", 30);
const matches = [matchA, matchB, matchC];

function spec(matchId, principalId, homeTeamId, homeName, awayTeamId, awayName, minutes) {
  return {
    matchId: matchId,
    principalId: principalId,
    writerDeviceId: installation,
    homeTeamId: homeTeamId,
    homeName: homeName,
    awayTeamId: awayTeamId,
    awayName: awayName,
    halfDurationMs: minutes * MINUTE_MS,
    provisionVersion: 1,
  };
}

function hashOf(doc) {
  return sha256Hex(canonicalWatchProvisionV1(doc));
}

function memoryFs(seed) {
  const files = Object.assign({}, seed || {});
  const reads = [];
  return {
    files: files,
    reads: reads,
    readFileSync(request) {
      reads.push(request.path);
      if (!Object.prototype.hasOwnProperty.call(files, request.path)) {
        throw new Error("ENOENT");
      }
      return files[request.path];
    },
    writeFileSync(request) {
      files[request.path] = request.data;
    },
  };
}

function world() {
  const provisions = {};
  matches.forEach((doc) => {
    const store = createMemoryProvisionStore();
    const canonical = canonicalWatchProvisionV1(doc);
    store.root = canonical;
    store.admission = stageMarker(sha256Hex(canonical), "WATCH_CONFIG_VERIFIED");
    provisions[transferRootName(doc.matchId)] = store;
  });
  const registry = createMemoryTextStore();
  matches.forEach((doc) => {
    assert.equal(commitVerified(registry, {
      matchId: doc.matchId,
      homeTeamId: doc.homeTeamId,
      homeName: doc.homeName,
      awayTeamId: doc.awayTeamId,
      awayName: doc.awayName,
      halfDurationMs: doc.halfDurationMs,
      contentHash: hashOf(doc),
      writerDeviceId: doc.writerDeviceId,
      generation: 1,
      status: "verified",
    }).ok, true);
  });
  const installationStore = createMemoryTextStore();
  installationStore.write(installation);
  const fs = memoryFs();
  const calls = [];
  function input(match) {
    return {
      matchId: match.matchId,
      registry: registry,
      installation: installationStore,
      openProvision(rootName, admissionName) {
        if (admissionName !== rootName.replace(/\.root$/, ".admission")) return null;
        return provisions[rootName] || null;
      },
      fs: fs,
      request() {
        calls.push("request");
        throw new Error("offline");
      },
    };
  }
  return { provisions: provisions, registry: registry, fs: fs, calls: calls, input: input };
}

function admit(box, match) {
  const input = box.input(match);
  return {
    registry: input.registry,
    installation: input.installation,
    openProvision: input.openProvision,
  };
}

function activate(box, doc) {
  box.provisions[transferRootName(doc.matchId)].admission = stageMarker(hashOf(doc), "WATCH_ACTIVATED");
}

function fileOf(doc) {
  return durablePath(lifecycleFileName(doc.matchId));
}

function recordOf(box, doc) {
  return JSON.parse(box.fs.files[fileOf(doc)]);
}

test("an activated match opens offline and a verified match stays outside the lifecycle", () => {
  resetMatchLifecycleForTests();
  const box = world();
  const verified = openActivatedLifecycle(box.input(matchA));
  assert.equal(verified.ok, false);
  assert.equal(verified.reason, "not-activated");
  assert.equal(box.fs.files[fileOf(matchA)], undefined);
  assert.equal(box.calls.length, 0);

  activate(box, matchB);
  const admission = box.provisions[transferRootName(matchB.matchId)].admission;
  const opened = openActivatedLifecycle(box.input(matchB));
  assert.equal(opened.ok, true);
  assert.equal(opened.view.homeName, "East");
  assert.equal(opened.view.awayName, "West");
  assert.equal(opened.view.halfDurationMs, 35 * MINUTE_MS);
  assert.equal(opened.view.halfLimitMs, 35 * MINUTE_MS);
  assert.equal(opened.view.phase, "READY");
  assert.equal(opened.view.running, false);
  assert.equal(opened.view.openStartUtc, null);
  assert.equal(opened.view.officialMatchStarted, false);
  assert.equal(opened.view.officialPeriodStarted, false);
  assert.equal(box.calls.length, 0);
  assert.equal(box.provisions[transferRootName(matchB.matchId)].admission, admission);
  assert.equal(box.provisions[transferRootName(matchA.matchId)].admission.includes("WATCH_ACTIVATED"), false);
  assert.equal(box.provisions[transferRootName(matchC.matchId)].admission.includes("WATCH_ACTIVATED"), false);

  const again = openActivatedLifecycle(box.input(matchB));
  assert.equal(again.ok, true);
  assert.equal(again.view.phase, "READY");
  assert.equal(box.calls.length, 0);
});

test("warm-up, kick-off selection, and one controlled start stay inside match B", () => {
  resetMatchLifecycleForTests();
  const box = world();
  activate(box, matchB);
  const legacyClock = "LEGACY-CLOCK-RUNNING";
  const legacyGoals = "LEGACY-GOAL";
  box.fs.files[durablePath(CLOCK_FILE)] = legacyClock;
  box.fs.files[durablePath(GOAL_JOURNAL_FILE)] = legacyGoals;
  const opened = openActivatedLifecycle(box.input(matchB));
  const warmed = beginWarmup(box.fs, matchB.matchId, 1_700_000_000_000, opened.ticket, admit(box, matchB));
  const walked = sampleWarmup(box.fs, matchB.matchId, 1_700_000_010_000, warmed.ticket);
  assert.equal(walked.view.warmupElapsedMs, 10000);
  assert.equal(walked.view.warmupDigits, "00:10");
  assert.equal(walked.view.phase, "READY");
  assert.equal(walked.view.openStartUtc, null);
  const stopped = endWarmup(box.fs, matchB.matchId, 1_700_000_012_000, walked.ticket, admit(box, matchB));
  assert.equal(stopped.view.warmupRunning, false);
  assert.equal(stopped.view.warmupElapsedMs, 12000);
  assert.equal(stopped.view.phase, "READY");

  const unnamed = startControlledPreview(box.fs, matchB.matchId, 1_700_000_020_000, stopped.ticket, admit(box, matchB));
  assert.equal(unnamed.ok, false);
  assert.equal(unnamed.reason, "kickoff-required");
  const picked = chooseKickoffTeam(box.fs, matchB.matchId, matchB.homeTeamId, stopped.ticket, admit(box, matchB));
  assert.equal(picked.ok, true);
  assert.equal(picked.view.kickoffTeamId, "team-b-home");
  assert.equal(picked.view.phase, "READY");
  const rejected = chooseKickoffTeam(box.fs, matchB.matchId, "HOME", picked.ticket, admit(box, matchB));
  assert.equal(rejected.ok, false);

  const t0 = 1_700_000_030_000;
  const started = startControlledPreview(box.fs, matchB.matchId, t0, picked.ticket, admit(box, matchB));
  assert.equal(started.started, true);
  assert.equal(started.view.phase, "FIRST_HALF_RUNNING");
  assert.equal(started.view.halfLimitMs, 35 * MINUTE_MS);
  assert.equal(started.view.officialMatchStarted, false);
  assert.equal(started.view.officialPeriodStarted, false);
  assert.equal(started.view.digits, "00:00");
  const replay = startControlledPreview(box.fs, matchB.matchId, t0 + 1000, started.ticket, admit(box, matchB));
  assert.equal(replay.replay, true);
  assert.equal(replay.view.openStartUtc, t0);
  assert.equal(recordOf(box, matchB).clock.appliedIntentIds.length, 1);

  const moved = sampleControlledClock(box.fs, matchB.matchId, t0 + 5000, started.ticket);
  assert.equal(moved.view.digits, "00:05");
  assert.equal(moved.view.running, true);
  let cursor = t0 + 5000;
  let view = moved.view;
  while (cursor < t0 + (35 * MINUTE_MS) + 1000) {
    cursor += MINUTE_MS;
    view = sampleControlledClock(box.fs, matchB.matchId, cursor, started.ticket).view;
  }
  assert.equal(view.added, true);
  assert.equal(view.mark, 35);
  assert.equal(view.officialMatchStarted, false);

  assert.equal(box.fs.files[durablePath(CLOCK_FILE)], legacyClock);
  assert.equal(box.fs.files[durablePath(GOAL_JOURNAL_FILE)], legacyGoals);
  assert.equal(box.fs.reads.includes(durablePath(CLOCK_FILE)), false);
  assert.equal(box.fs.reads.includes(durablePath(GOAL_JOURNAL_FILE)), false);
  assert.equal(box.fs.files[fileOf(matchA)], undefined);
  assert.equal(box.fs.files[fileOf(matchC)], undefined);
});

test("restart resumes B, rejects a stale callback, and keeps A and C untouched", () => {
  resetMatchLifecycleForTests();
  const box = world();
  activate(box, matchB);
  activate(box, matchC);
  const opened = openActivatedLifecycle(box.input(matchB));
  const picked = chooseKickoffTeam(box.fs, matchB.matchId, matchB.awayTeamId, opened.ticket, admit(box, matchB));
  const t0 = 1_700_000_100_000;
  const started = startControlledPreview(box.fs, matchB.matchId, t0, picked.ticket, admit(box, matchB));
  const stale = started.ticket;
  const before = box.fs.files[fileOf(matchB)];
  resetMatchLifecycleForTests();
  const rejected = sampleControlledClock(box.fs, matchB.matchId, t0 + 2000, stale);
  assert.equal(rejected.reason, "stale-callback");
  assert.equal(box.fs.files[fileOf(matchB)], before);

  const resumed = openActivatedLifecycle(box.input(matchB));
  assert.equal(resumed.ok, true);
  assert.equal(resumed.view.phase, "FIRST_HALF_RUNNING");
  assert.equal(resumed.view.openStartUtc, t0);
  assert.equal(resumed.view.kickoffTeamId, "team-b-away");
  assert.equal(resumed.view.halfLimitMs, 35 * MINUTE_MS);
  assert.equal(resumed.view.homeName, "East");
  const next = sampleControlledClock(box.fs, matchB.matchId, t0 + 8000, resumed.ticket);
  assert.equal(next.view.digits, "00:08");

  const other = openActivatedLifecycle(box.input(matchC));
  assert.equal(other.ok, false);
  assert.equal(other.reason, "lifecycle-held");
  assert.equal(box.fs.files[fileOf(matchC)], undefined);
  assert.equal(recordOf(box, matchB).clock.openStartUtc, t0);
  const verified = openActivatedLifecycle(box.input(matchA));
  assert.equal(verified.reason, "not-activated");
  assert.equal(box.fs.files[fileOf(matchA)], undefined);
});

test("damaged lifecycle persistence stays uncertain and is not replaced", () => {
  resetMatchLifecycleForTests();
  const box = world();
  activate(box, matchB);
  openActivatedLifecycle(box.input(matchB));
  box.fs.files[fileOf(matchB)] = "not-json";
  resetMatchLifecycleForTests();
  const damaged = openActivatedLifecycle(box.input(matchB));
  assert.equal(damaged.ok, false);
  assert.equal(damaged.diagnostic, "record-corrupt");
  assert.equal(damaged.uncertain, true);
  assert.equal(damaged.officialMatchStarted, false);
  assert.equal(box.fs.files[fileOf(matchB)], "not-json");

  box.fs.files[fileOf(matchB)] = JSON.stringify({
    v: 1,
    matchId: matchB.matchId,
    contentHash: hashOf(matchB),
    principalId: matchB.principalId,
    writerDeviceId: matchB.writerDeviceId,
    generation: 1,
    homeTeamId: matchB.homeTeamId,
    homeName: matchB.homeName,
    awayTeamId: matchB.awayTeamId,
    awayName: matchB.awayName,
    halfDurationMs: 45 * MINUTE_MS,
    clock: { halfLimitMs: 45 * MINUTE_MS, phase: "READY" },
  });
  const mismatched = openActivatedLifecycle(box.input(matchB));
  assert.equal(mismatched.diagnostic, "identity-halfDurationMs");
  assert.equal(mismatched.uncertain, true);
  assert.equal(JSON.parse(box.fs.files[fileOf(matchB)]).halfDurationMs, 45 * MINUTE_MS);
});

test("the lifecycle route does not import the diagnostic clock or a sporting writer", () => {
  const lifecycle = readFileSync(new URL("../utils/match_lifecycle.js", import.meta.url), "utf8");
  const live = readFileSync(new URL("../page/gt/match-live/index.page.js", import.meta.url), "utf8");
  const toss = readFileSync(new URL("../page/gt/toss/index.page.js", import.meta.url), "utf8");
  const select = readFileSync(new URL("../page/gt/select/index.page.js", import.meta.url), "utf8");
  const incident = readFileSync(new URL("../page/gt/incident/index.page.js", import.meta.url), "utf8");
  const enter = select.slice(select.indexOf("enter(matchId)"), select.indexOf("activate(matchId)"));
  assert.equal(lifecycle.includes("REGULATION_HALF_MS"), false);
  assert.equal(lifecycle.includes("live_session"), false);
  assert.equal(lifecycle.includes("clock_store_paths"), false);
  assert.equal(lifecycle.includes("MATCH_STARTED"), false);
  assert.equal(lifecycle.includes("PERIOD_STARTED"), false);
  assert.equal(live.includes("live_session"), false);
  assert.equal(live.includes("goal_capture"), false);
  assert.equal(live.includes("openLocalGoal"), false);
  assert.equal(live.includes("0-0"), false);
  assert.equal(live.includes("0–0"), false);
  assert.equal(toss.includes("tossWinner"), false);
  assert.equal(toss.includes("tossChoice"), false);
  assert.equal(enter.includes("startControlledActivation"), false);
  assert.equal(enter.includes("openDeviceLifecycle"), false);
  assert.equal(enter.includes("openAssignedPreGame"), true);
  assert.equal(incident.includes("recordingUnavailable"), true);
  assert.equal(incident.includes("goal_capture"), false);
  const controls = readFileSync(new URL("../page/gt/match-controls/index.page.js", import.meta.url), "utf8");
  assert.equal(controls.includes("live_session"), false);
  assert.equal(controls.includes("goal_capture"), false);
  assert.equal(controls.includes("KICK_OFF"), true);
  assert.equal(live.includes("setWidgetText"), true);
});

function command(box, match, ticket, intent, utc, confirmed, epoch) {
  return performLifecycleCommand({
    fs: box.fs,
    matchId: match.matchId,
    intent: intent,
    utc: utc,
    ticket: ticket,
    confirmed: confirmed,
    epoch: epoch,
    admission: admit(box, match),
  });
}

test("match B reaches full time through the engine actions and then C can open", () => {
  resetMatchLifecycleForTests();
  const box = world();
  activate(box, matchB);
  const opened = openActivatedLifecycle(box.input(matchB));
  const picked = chooseKickoffTeam(box.fs, matchB.matchId, matchB.homeTeamId, opened.ticket, admit(box, matchB));
  const warmed = beginWarmup(box.fs, matchB.matchId, 1_700_000_000_000, picked.ticket, admit(box, matchB));
  const started = startControlledPreview(box.fs, matchB.matchId, 1_700_000_010_000, warmed.ticket, admit(box, matchB));
  assert.equal(started.started, true);
  assert.equal(started.warmupDisposition, "stopped-before-start");
  assert.equal(started.view.warmupRunning, false);
  assert.equal(started.view.phase, "FIRST_HALF_RUNNING");
  assert.equal(started.view.face, "00:00");
  const t0 = 1_700_000_010_000;
  const mark = t0 + matchB.halfDurationMs;
  const before = lifecycleStorageWrites();
  const atMark = sampleControlledClock(box.fs, matchB.matchId, mark, started.ticket);
  const added = sampleControlledClock(box.fs, matchB.matchId, mark + 1000, started.ticket);
  assert.equal(atMark.view.face, "35:00");
  assert.equal(atMark.view.added, false);
  assert.equal(added.view.face, "35 + 00:01");
  assert.equal(added.view.mark, 35);
  assert.equal(added.displayOnly, true);
  assert.equal(lifecycleStorageWrites(), before);
  assert.equal(added.view.officialMatchStarted, false);

  const paused = command(box, matchB, started.ticket, "PAUSE", mark + 1000, true);
  assert.equal(paused.view.phase, "FIRST_HALF_PAUSED");
  assert.equal(paused.view.face, "35 + 00:01");
  const resumed = command(box, matchB, paused.ticket, "RESUME", mark + 2000, true);
  assert.equal(resumed.view.phase, "FIRST_HALF_RUNNING");
  const unconfirmed = command(box, matchB, resumed.ticket, "END_FIRST_HALF", mark + 3000, false);
  assert.equal(unconfirmed.reason, "confirm-required");
  assert.equal(JSON.parse(box.fs.files[fileOf(matchB)]).clock.phase, "FIRST_HALF_RUNNING");
  const half = command(box, matchB, resumed.ticket, "END_FIRST_HALF", mark + 3000, true);
  assert.equal(half.view.phase, "HALF_TIME");
  const second = command(box, matchB, half.ticket, "START_SECOND_HALF", mark + 4000, true);
  assert.equal(second.view.phase, "SECOND_HALF_RUNNING");
  assert.equal(second.view.face, "35:00");
  const suspendAsk = command(box, matchB, second.ticket, "SUSPEND_GAME", mark + 5000, false);
  assert.equal(suspendAsk.reason, "confirm-required");
  const suspended = command(box, matchB, second.ticket, "SUSPEND_GAME", mark + 5000, true);
  assert.equal(suspended.view.phase, "SECOND_HALF_SUSPENDED");
  const held = sampleControlledClock(box.fs, matchB.matchId, mark + 20000, suspended.ticket);
  assert.equal(held.view.face, "35:01");
  const continued = command(box, matchB, suspended.ticket, "RESUME_GAME", mark + 21000, true);
  assert.equal(continued.view.phase, "SECOND_HALF_RUNNING");
  const after = sampleControlledClock(box.fs, matchB.matchId, mark + 26000, continued.ticket);
  assert.equal(after.view.face, "35:06");
  const fullAsk = command(box, matchB, continued.ticket, "FULL_TIME", mark + 26000, false);
  assert.equal(fullAsk.reason, "confirm-required");
  const finished = command(box, matchB, continued.ticket, "FULL_TIME", mark + 26000, true);
  assert.equal(finished.view.phase, "FULL_TIME");
  assert.equal(finished.view.terminal, true);
  assert.equal(finished.view.face === "00:00", false);
  assert.equal(finished.view.officialMatchEnded, false);
  assert.equal(lifecycleOwnerMatch(box.fs).matchId, "");
  assert.equal(box.provisions[transferRootName(matchB.matchId)].admission.includes("WATCH_ACTIVATED"), true);

  const snapshot = box.fs.files[fileOf(matchB)];
  resetMatchLifecycleForTests();
  const reopened = openActivatedLifecycle(box.input(matchB));
  assert.equal(reopened.view.phase, "FULL_TIME");
  assert.equal(reopened.view.face === "00:00", false);
  assert.equal(reopened.view.kickoffTeamId, matchB.homeTeamId);
  activate(box, matchC);
  const other = openActivatedLifecycle(box.input(matchC));
  assert.equal(other.ok, true);
  assert.equal(other.view.phase, "READY");
  assert.equal(other.view.halfLimitMs, 30 * MINUTE_MS);
  assert.equal(box.fs.files[fileOf(matchB)], snapshot);
  assert.equal(box.fs.files[fileOf(matchA)], undefined);
  assert.equal(box.calls.length, 0);
});

test("lifecycle guards reject stale commands, late kickoff changes, and in-match warm-up", () => {
  resetMatchLifecycleForTests();
  const box = world();
  activate(box, matchB);
  activate(box, matchC);
  const opened = openActivatedLifecycle(box.input(matchB));
  const picked = chooseKickoffTeam(box.fs, matchB.matchId, matchB.awayTeamId, opened.ticket, admit(box, matchB));
  const t0 = 1_700_000_300_000;
  const started = startControlledPreview(box.fs, matchB.matchId, t0, picked.ticket, admit(box, matchB));
  const before = box.fs.files[fileOf(matchB)];
  const lateKick = chooseKickoffTeam(box.fs, matchB.matchId, matchB.homeTeamId, started.ticket, admit(box, matchB));
  assert.equal(lateKick.reason, "kickoff-locked");
  const warm = beginWarmup(box.fs, matchB.matchId, t0 + 1000, started.ticket, admit(box, matchB));
  assert.equal(warm.reason, "warmup-closed");
  const stalePhase = command(box, matchB, opened.ticket, "PAUSE", t0 + 1000, true);
  assert.equal(stalePhase.reason, "stale-phase");
  const crossed = performLifecycleCommand({
    fs: box.fs,
    matchId: matchC.matchId,
    intent: "PAUSE",
    utc: t0 + 1000,
    ticket: started.ticket,
    confirmed: true,
    admission: admit(box, matchC),
  });
  assert.equal(crossed.reason, "stale-callback");
  assert.equal(box.fs.files[fileOf(matchC)], undefined);
  bindLifecyclePage(started.ticket);
  const stalePage = command(box, matchB, started.ticket, "PAUSE", t0 + 1000, true);
  assert.equal(stalePage.reason, "stale-page");
  assert.equal(box.fs.files[fileOf(matchB)], before);
});

test("damaged, missing, and failed persistence stay uncertain and do not restart at zero", () => {
  resetMatchLifecycleForTests();
  const box = world();
  activate(box, matchB);
  const opened = openActivatedLifecycle(box.input(matchB));
  const picked = chooseKickoffTeam(box.fs, matchB.matchId, matchB.homeTeamId, opened.ticket, admit(box, matchB));
  const t0 = 1_700_000_400_000;
  const started = startControlledPreview(box.fs, matchB.matchId, t0, picked.ticket, admit(box, matchB));
  const good = box.fs.files[fileOf(matchB)];
  delete box.fs.files[durablePath(LIFECYCLE_OWNER_FILE)];
  resetMatchLifecycleForTests();
  const restored = openActivatedLifecycle(box.input(matchB));
  assert.equal(restored.view.phase, "FIRST_HALF_RUNNING");
  assert.equal(restored.view.seq > 0, true);
  assert.equal(lifecycleOwnerMatch(box.fs).matchId, matchB.matchId);

  delete box.fs.files[fileOf(matchB)];
  resetMatchLifecycleForTests();
  const missing = openActivatedLifecycle(box.input(matchB));
  assert.equal(missing.uncertain, true);
  assert.equal(box.fs.files[fileOf(matchB)], undefined);
  assert.equal(missing.view, undefined);

  box.fs.files[fileOf(matchB)] = good;
  box.fs.files[durablePath(LIFECYCLE_OWNER_FILE)] = matchB.matchId;
  resetMatchLifecycleForTests();
  const live = openActivatedLifecycle(box.input(matchB));
  box.fs.files[fileOf(matchB)] = JSON.stringify({ v: 1, matchId: matchB.matchId, clock: { phase: "LIVE", halfLimitMs: 1 } });
  resetMatchLifecycleForTests();
  const shaped = openActivatedLifecycle(box.input(matchB));
  assert.equal(shaped.uncertain, true);
  assert.equal(JSON.parse(box.fs.files[fileOf(matchB)]).clock.phase, "LIVE");

  box.fs.files[fileOf(matchB)] = good;
  resetMatchLifecycleForTests();
  const running = openActivatedLifecycle(box.input(matchB));
  box.fs.writeFileSync = function () {
    throw new Error("interrupted");
  };
  const failed = command(box, matchB, running.ticket, "PAUSE", t0 + 5000, true);
  assert.equal(failed.uncertain, true);
  assert.equal(failed.view, undefined);
  assert.equal(JSON.parse(good).clock.phase, "FIRST_HALF_RUNNING");
  assert.equal(box.fs.files[fileOf(matchB)], good);
});

test("UTC segment continuity keeps assumed time and fails closed on broken observations", () => {
  resetMatchLifecycleForTests();
  const box = world();
  activate(box, matchB);
  const opened = openActivatedLifecycle(box.input(matchB));
  const picked = chooseKickoffTeam(box.fs, matchB.matchId, matchB.homeTeamId, opened.ticket, admit(box, matchB));
  const t0 = 1_700_000_500_000;
  const started = startControlledPreview(box.fs, matchB.matchId, t0, picked.ticket, admit(box, matchB));
  const screenOff = sampleControlledClock(box.fs, matchB.matchId, t0 + 30000, started.ticket);
  assert.equal(screenOff.view.face, "00:30");
  assert.equal(screenOff.view.integrity, "UTC_ASSUMED");
  assert.equal(screenOff.displayOnly, true);
  const slept = sampleControlledClock(box.fs, matchB.matchId, t0 + 10 * MINUTE_MS, started.ticket);
  assert.equal(slept.view.face, "10:00");
  assert.equal(slept.view.unverified, false);
  const writes = lifecycleStorageWrites();
  const begun = Date.now();
  for (let i = 0; i < 100; i += 1) {
    sampleControlledClock(box.fs, matchB.matchId, t0 + 10 * MINUTE_MS + i * 1000, started.ticket);
  }
  const elapsed = Date.now() - begun;
  assert.equal(lifecycleStorageWrites(), writes);
  assert.ok(elapsed < 1000, "display samples took " + elapsed + "ms");
  console.log("FORREF_LIFECYCLE display-samples=100 elapsedMs=" + elapsed + " writes=0");

  resetMatchLifecycleForTests();
  const reopened = openActivatedLifecycle(box.input(matchB));
  const paused = command(box, matchB, reopened.ticket, "PAUSE", t0 + 11 * MINUTE_MS, true, "process-restart");
  assert.equal(paused.view.phase, "FIRST_HALF_PAUSED");
  assert.equal(paused.view.face, "11:00");
  const resumed = command(box, matchB, paused.ticket, "RESUME", t0 + 12 * MINUTE_MS, true);
  const backward = sampleControlledClock(box.fs, matchB.matchId, t0, resumed.ticket);
  assert.equal(backward.uncertain, true);
  assert.equal(backward.view.face, null);
  assert.equal(backward.view.digits, null);
  assert.equal(backward.view.phase === "READY", false);
  const recovered = command(box, matchB, backward.ticket, "CONTINUE_FROM_LAST", t0 + 12 * MINUTE_MS, true);
  assert.equal(recovered.ok, true);
  assert.equal(recovered.view.phase === "READY", false);
  assert.equal(recovered.view.face === "00:00", false);

  resetMatchLifecycleForTests();
  const fresh = world();
  activate(fresh, matchB);
  const again = openActivatedLifecycle(fresh.input(matchB));
  const kick = chooseKickoffTeam(fresh.fs, matchB.matchId, matchB.homeTeamId, again.ticket, admit(fresh, matchB));
  const live = startControlledPreview(fresh.fs, matchB.matchId, t0, kick.ticket, admit(fresh, matchB));
  const saved = fresh.fs.files[fileOf(matchB)];
  const outside = sampleControlledClock(fresh.fs, matchB.matchId, t0 + SEGMENT_MAX_MS + 1, live.ticket);
  assert.equal(outside.uncertain, true);
  assert.equal(outside.view.digits, null);
  assert.equal(outside.view.face, null);
  fresh.fs.files[fileOf(matchB)] = saved;
  resetMatchLifecycleForTests();
  const restored = openActivatedLifecycle(fresh.input(matchB));
  const missing = sampleControlledClock(fresh.fs, matchB.matchId, null, restored.ticket);
  assert.equal(missing.uncertain, true);
  assert.equal(missing.view.digits, null);
  assert.equal(missing.view.phase === "READY", false);
  assert.equal(missing.retryClock, true);
  assert.deepEqual(missing.view.actions, []);
  assert.equal(fresh.fs.files[fileOf(matchB)], saved);
  const retry = sampleControlledClock(fresh.fs, matchB.matchId, t0 + 9 * MINUTE_MS, restored.ticket);
  assert.equal(retry.view.face, "09:00");
  assert.equal(retry.displayOnly, true);
  assert.equal(fresh.fs.files[fileOf(matchB)], saved);
});

test("commands recheck admission, and abandon is a confirmed terminal preview", () => {
  resetMatchLifecycleForTests();
  const box = world();
  activate(box, matchB);
  const opened = openActivatedLifecycle(box.input(matchB));
  const picked = chooseKickoffTeam(box.fs, matchB.matchId, matchB.homeTeamId, opened.ticket, admit(box, matchB));
  const t0 = 1_700_000_600_000;
  const started = startControlledPreview(box.fs, matchB.matchId, t0, picked.ticket, admit(box, matchB));
  box.provisions[transferRootName(matchB.matchId)].admission = stageMarker(hashOf(matchB), "WATCH_CONFIG_VERIFIED");
  const blocked = command(box, matchB, started.ticket, "PAUSE", t0 + 1000, true);
  assert.equal(blocked.reason, "not-activated");
  assert.equal(JSON.parse(box.fs.files[fileOf(matchB)]).clock.phase, "FIRST_HALF_RUNNING");
  activate(box, matchB);
  const suspended = command(box, matchB, started.ticket, "SUSPEND_GAME", t0 + 2000, true);
  assert.equal(suspended.view.phase, "FIRST_HALF_SUSPENDED");
  const ask = command(box, matchB, suspended.ticket, "ABANDON_GAME", t0 + 2000, false);
  assert.equal(ask.reason, "confirm-required");
  const abandoned = command(box, matchB, suspended.ticket, "ABANDON_GAME", t0 + 2000, true);
  assert.equal(abandoned.view.phase, "ABANDONED");
  assert.equal(abandoned.view.terminal, true);
  assert.equal(abandoned.view.officialMatchEnded, false);
  assert.equal(lifecycleOwnerMatch(box.fs).matchId, "");
  assert.equal(box.provisions[transferRootName(matchB.matchId)].admission.includes("WATCH_ACTIVATED"), true);
  assert.equal(box.fs.files[fileOf(matchA)], undefined);
  assert.equal(box.fs.files[fileOf(matchC)], undefined);
});
