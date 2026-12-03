import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { CLOCK_FILE } from "../utils/clock_store_paths.js";
import { GOAL_JOURNAL_FILE } from "../utils/goal_journal.js";
import { durablePath } from "../utils/installation_continuity.js";
import { commitVerified, transferRootName } from "../utils/match_registry.js";
import {
  beginWarmup,
  chooseKickoffTeam,
  endWarmup,
  lifecycleFileName,
  openActivatedLifecycle,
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
  const warmed = beginWarmup(box.fs, matchB.matchId, 1_700_000_000_000, opened.ticket);
  const walked = sampleWarmup(box.fs, matchB.matchId, 1_700_000_010_000, warmed.ticket);
  assert.equal(walked.view.warmupElapsedMs, 10000);
  assert.equal(walked.view.warmupDigits, "00:10");
  assert.equal(walked.view.phase, "READY");
  assert.equal(walked.view.openStartUtc, null);
  const stopped = endWarmup(box.fs, matchB.matchId, 1_700_000_012_000, walked.ticket);
  assert.equal(stopped.view.warmupRunning, false);
  assert.equal(stopped.view.warmupElapsedMs, 12000);
  assert.equal(stopped.view.phase, "READY");

  const unnamed = startControlledPreview(box.fs, matchB.matchId, 1_700_000_020_000, stopped.ticket);
  assert.equal(unnamed.ok, false);
  assert.equal(unnamed.reason, "kickoff-required");
  const picked = chooseKickoffTeam(box.fs, matchB.matchId, matchB.homeTeamId, stopped.ticket);
  assert.equal(picked.ok, true);
  assert.equal(picked.view.kickoffTeamId, "team-b-home");
  assert.equal(picked.view.phase, "READY");
  const rejected = chooseKickoffTeam(box.fs, matchB.matchId, "HOME", picked.ticket);
  assert.equal(rejected.ok, false);

  const t0 = 1_700_000_030_000;
  const started = startControlledPreview(box.fs, matchB.matchId, t0, picked.ticket);
  assert.equal(started.started, true);
  assert.equal(started.view.phase, "FIRST_HALF_RUNNING");
  assert.equal(started.view.halfLimitMs, 35 * MINUTE_MS);
  assert.equal(started.view.officialMatchStarted, false);
  assert.equal(started.view.officialPeriodStarted, false);
  assert.equal(started.view.digits, "00:00");
  const replay = startControlledPreview(box.fs, matchB.matchId, t0 + 1000, started.ticket);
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
  chooseKickoffTeam(box.fs, matchB.matchId, matchB.awayTeamId, opened.ticket);
  const t0 = 1_700_000_100_000;
  const started = startControlledPreview(box.fs, matchB.matchId, t0, opened.ticket);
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
  assert.equal(enter.includes("openDeviceLifecycle"), true);
  assert.equal(incident.includes("recordingUnavailable"), true);
  assert.equal(incident.includes("goal_capture"), false);
});
