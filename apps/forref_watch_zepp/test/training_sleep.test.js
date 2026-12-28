import { writeFileSync as writeTrace } from "node:fs";
import { register } from "node:module";
import assert from "node:assert/strict";
import test from "node:test";
import { resetPlatformFiles, writeFileSync, platformFile, setWriteFailure } from "./platform/fs_backend.js";
import {
  endTraining, pauseTraining, projectTraining, resumeTraining, startTraining,
} from "../utils/training_session.js";
import { backupDeadlines, cueAt, nextCheck } from "../utils/training_cues.js";

register("./platform/zos_hooks.js", import.meta.url);
const { createCueHost } = await import("../utils/training_cue_host.js");
const { checkSleepingTraining, createCueWorker } = await import("../utils/training_cue_worker.js");
const { deliverCue, readSchedule } = await import("../utils/training_cue_store.js");
const { saveTrainingExecution, trainingExecution } = await import("../utils/training_store.js");
const { beginTrainingTiming } = await import("../utils/training_runtime.js");
const uuid = n => "10000000-0000-4000-8000-" + n.toString().padStart(12, "0");
const start = 1730000000123;
const service = "app-service/training_service";

function setup(t, overrides = {}, durations = [10000, 8000, 9000, 7000]) {
  resetPlatformFiles();
  const app = { globalData: { clockEpoch: "e-test" } };
  globalThis.getApp = () => app;
  globalThis.forrefVibratorTypes = { CONTINUOUS: 21, PAUSE: 22 };
  const patterns = globalThis.forrefVibrationPatterns = [];
  globalThis.forrefScreenStatus = 2;
  const time = { now: start };
  t.mock.method(Date, "now", () => time.now);
  const item = startTraining({
    schema: "forref.training.plan.v1", planId: uuid(1), revision: 1, name: "Run",
    blocks: durations.map((durationMs, i) => ({
      id: uuid(10 + i), role: ["warmup", "work", "recovery", "cooldown"][i % 4],
      name: "Stage " + i, ...(durationMs ? { durationMs } : {}),
    })),
  }, uuid(2), start);
  assert.ok(saveTrainingExecution(item));
  assert.ok(beginTrainingTiming(item, start));
  const alarms = new Map(), started = [], stopped = [];
  let serial = 0;
  const host = createCueHost({
    queryPermission: () => [2], getAllAppServices: () => [],
    start(options) { started.push(options); options.complete_func({ result: true }); return 0; },
    stop(options) { stopped.push(options.file); return 0; },
    set(options) { alarms.set(++serial, options); return serial; },
    cancel: id => alarms.delete(id),
    ...overrides,
  });
  const arm = (session = item) => host.arm(session, projectTraining(session, time.now), time.now);
  arm();
  t.after(() => {
    resetPlatformFiles();
    for (const key of ["getApp", "forrefVibratorTypes", "forrefVibrationPatterns",
      "forrefScreenStatus", "forrefPhoneTimeCallback", "forrefAlarm"]) delete globalThis[key];
  });
  const cues = () => patterns.map(row => row.filter(x => x.type === 21).map(x => x.duration));
  return { arm, host, time, item, alarms, started, stopped, cues };
}

function timers(time) {
  let pending, exited = 0, id = 0;
  const worker = createCueWorker({
    createSysTimer(periodic, delay, callback) {
      assert.equal(periodic, false);
      assert.equal(pending, undefined);
      pending = { at: time.now + delay, callback };
      return ++id;
    },
    stopTimer() { pending = undefined; },
    exit() { exited++; },
  });
  worker.run();
  return {
    worker, next: () => pending?.at, exits: () => exited,
    run(late = 0) {
      const current = pending;
      pending = undefined;
      time.now = current.at + late;
      current.callback();
    },
  };
}

test("screen off: preflight at -5s, 3-2-1, all phase cues and completion without page ticks", t => {
  const { item, time, started, alarms, cues } = setup(t);
  assert.equal(started.length, 1);
  assert.equal(started[0].file, service);
  assert.equal(started[0].reload, false);
  assert.equal(alarms.size, 8);
  const clock = timers(time);
  const boundaries = [10000, 18000, 27000, 34000];
  const expected = [[250, 250], [500], [150, 150], [300, 300, 300]];
  for (const [i, elapsed] of boundaries.entries()) {
    const end = start + elapsed;
    assert.equal(clock.next(), end - 5000);
    clock.run(128);
    for (const n of [3, 2, 1]) {
      assert.equal(clock.next(), end - n * 1000);
      clock.run(90);
      assert.equal(cues().length, i * 2 + 1);
      assert.deepEqual(cues().at(-1), [250, 250, 250]);
      assert.deepEqual(globalThis.forrefVibrationPatterns.at(-1).map(a => a.duration), [250, 660, 250, 750, 250]);
    }
    assert.equal(clock.next(), end);
    clock.run(55);
    assert.deepEqual(cues().at(-1), expected[i]);
    time.now = Math.ceil(end / 1000) * 1000;
    checkSleepingTraining("alarm");
    assert.equal(cues().length, (i + 1) * 2);
  }
  assert.equal(clock.next(), start + 34000 + 55 + 1400);
  clock.run();
  assert.equal(clock.exits(), 1);
  assert.deepEqual(trainingExecution(item.executionId), item);
});

test("alarm backup covers a silent timer once, no duplicate on wake or delayed callback", t => {
  const { item, time, alarms, cues } = setup(t);
  const first = [...alarms.values()][0];
  assert.equal(first.url, "app-service/training_alarm");
  assert.equal(first.store, false);
  assert.equal(first.time, Math.ceil((start + 10000) / 1000));
  time.now = first.time * 1000 + 230;
  checkSleepingTraining("alarm");
  checkSleepingTraining("service");
  globalThis.forrefScreenStatus = 1;
  deliverCue(item, cueAt(item, projectTraining(item, time.now), time.now), time.now, "page");
  assert.deepEqual(cues(), [[250, 250]]);
  globalThis.forrefScreenStatus = 2;
  time.now = start + 20200;
  checkSleepingTraining("alarm");
  assert.equal(cues().length, 1);
});

test("pause clears deadlines, resume shifts them, stale generation and stop remain silent", t => {
  const { host, time, item, stopped, alarms, cues, arm } = setup(t);
  const old = readSchedule().generation;
  time.now += 4000;
  const paused = saveTrainingExecution(pauseTraining(item, time.now));
  arm(paused);
  assert.equal(alarms.size, 0);
  assert.deepEqual(stopped, [service]);
  time.now += 6000;
  assert.equal(checkSleepingTraining("alarm"), null);
  const resumed = resumeTraining(paused, time.now);
  assert.ok(beginTrainingTiming(resumed, time.now));
  assert.ok(saveTrainingExecution(resumed));
  arm(resumed);
  assert.equal(readSchedule().end, start + 16000);
  time.now += 6000;
  assert.equal(checkSleepingTraining("service", old), null);
  checkSleepingTraining("service");
  assert.deepEqual(cues(), [[250, 250]]);
  assert.ok(saveTrainingExecution(endTraining(resumed, time.now, "ended-early")));
  time.now += 8000;
  assert.equal(checkSleepingTraining("alarm"), null);
  host.disarm(item.executionId);
  assert.equal(readSchedule(), null);
  assert.equal(alarms.size, 0);
});

test("permission callback after stop cannot restart alerts", t => {
  let reply;
  const { host, item, started, stopped } = setup(t, {
    queryPermission: () => [0], requestPermission(options) { reply = options.callback; return 0; },
  });
  host.disarm(item.executionId);
  reply([2]);
  assert.deepEqual(started, []);
  assert.deepEqual(stopped, []);
});

test("an existing Match service leaves the independent native reserve armed", t => {
  const { item, host, started, stopped, alarms } = setup(t, {
    getAllAppServices: () => [{ file: "app-service/clock_service" }],
  });
  assert.equal(alarms.size, 8);
  host.disarm(item.executionId);
  assert.deepEqual([started, stopped], [[], []]);
});

test("screen-on stays page-owned, faulty timing, rollback and torn evidence suppress background alerts", t => {
  const { time, cues, item } = setup(t);
  globalThis.forrefScreenStatus = 1;
  time.now += 10000;
  checkSleepingTraining("service");
  globalThis.forrefScreenStatus = 2;
  assert.equal(checkSleepingTraining("service", null, time.now + 500), null);
  globalThis.forrefPhoneTimeCallback();
  assert.equal(checkSleepingTraining("alarm"), null);
  const path = "data://forref_training_utc." + item.executionId + ".json";
  assert.equal(JSON.parse(platformFile(path)).fault, "PHONE_TIME_SETTING");
  writeFileSync({ path, data: "{bad" });
  assert.equal(checkSleepingTraining("service"), null);
  assert.deepEqual(cues(), []);
});

test("short phases retain priority over countdown, no deadline inferred past a manual step", t => {
  const { time, cues, alarms, item } = setup(t, {}, [1000, 1000, null, 30000]);
  assert.equal(alarms.size, 2);
  const clock = timers(time);
  clock.run();
  clock.run();
  assert.deepEqual(cues(), [[250, 250], [500]]);
  const view = projectTraining(item, time.now);
  assert.equal(nextCheck(view, time.now), null);
  assert.deepEqual(backupDeadlines(item, view, time.now), []);
  clock.run();
  assert.equal(clock.exits(), 1);
});

test("denied permission or unavailable timer leaves one-shot fallback, failed creation exits", t => {
  const { started, cues, time } = setup(t, { queryPermission: () => [0], requestPermission: () => 1 });
  assert.equal(started.length, 0);
  let exits = 0;
  createCueWorker({ createSysTimer() { throw Error("offline"); }, exit() { exits++; } }).run();
  assert.equal(exits, 1);
  time.now += 10000;
  checkSleepingTraining("alarm");
  assert.equal(cues().length, 1);
});

test("the continuous worker covers 26 phases beyond the alarm reserve with no UI or alarm callbacks", t => {
  const { item, time, cues, alarms } = setup(t, {}, [10000]);
  const blocks = [
    { id: uuid(70), role: "warmup", name: "Warmup", durationMs: 600000 },
    { id: uuid(71), role: "repeat", name: "Intervals", repetitions: 12, blocks: [
      { id: uuid(72), role: "work", name: "Work", durationMs: 30000 },
      { id: uuid(73), role: "recovery", name: "Recovery", durationMs: 30000 },
    ] },
    { id: uuid(74), role: "cooldown", name: "Cooldown", durationMs: 300000 },
  ];
  const training = startTraining({ schema: "forref.training.plan.v1", planId: uuid(80),
    name: "Repeated", revision: 1, blocks }, uuid(81), start);
  assert.ok(saveTrainingExecution(endTraining(item, start + 1, "ended-early")));
  assert.ok(saveTrainingExecution(training));
  assert.ok(beginTrainingTiming(training, start));
  const host = createCueHost({
    set: option => { const id = alarms.size + 10; alarms.set(id, option); return id; },
    cancel: id => alarms.delete(id), queryPermission: () => [2], getAllAppServices: () => [service],
  });
  host.arm(training, projectTraining(training, start), start);
  assert.equal(alarms.size, 16);
  const clock = timers(time);
  const events = [];
  for (let n = 0; n < 135 && clock.next(); n++) {
    const count = cues().length;
    clock.run(n % 4 * 50);
    if (cues().length === count) continue;
    const pulses = cues().at(-1);
    // Expand the requested motor timeline. These are simulated commands.
    let at = time.now - start;
    if (pulses.join() === "250,250,250") {
      for (const action of globalThis.forrefVibrationPatterns.at(-1)) {
        if (action.type === 21) events.push([at, action.duration]);
        at += action.duration;
      }
    } else events.push([at, ...pulses]);
  }
  assert.equal(clock.exits(), 1);
  assert.equal(cues().length, 26 * 2);
  assert.equal(events.length, 26 * 4);
  let elapsed = 0;
  for (const [i, step] of training.steps.entries()) {
    elapsed += step.durationMs;
    const row = events.slice(i * 4, i * 4 + 4);
    const expected = i === 25 ? [300, 300, 300] : i === 24 ? [150, 150] : i % 2 ? [500] : [250, 250];
    assert.deepEqual(row.map(([, ...pattern]) => pattern), [[250], [250], [250], expected]);
    for (const [j, [at]] of row.entries()) {
      const lag = at - (elapsed - (3 - j) * 1000);
      assert.ok(lag >= 0 && lag <= 150);
    }
  }
  assert.deepEqual(trainingExecution(training.executionId), training);
  if (process.env.FORREF_CUE_TRACE) {
    writeTrace(process.env.FORREF_CUE_TRACE, JSON.stringify(events));
  }
});

test("authorization and unavailable alarm paths expose the actual coverage", t => {
  let allow;
  const { host, started } = setup(t, {
    queryPermission: () => [0], requestPermission(options) { allow = options.callback; return 0; },
    set() { throw Error("alarm unsupported"); },
  });
  allow([2]);
  assert.equal(started.length, 1);
  assert.equal(host.warning(), null);
});

test("when both Zepp mechanisms refuse, Controls warns about screen-on only", t => {
  const { host } = setup(t, { queryPermission: () => [1], set: () => 0 });
  assert.equal(host.warning(), "trainScreenAlerts");
});

test("service entry starts at -5 and runs through completion without any page timers", async t => {
  const { time, started, cues } = setup(t, {}, [10000]);
  const entries = [];
  let pending, id = 0, exits = 0;
  globalThis.AppService = entry => entries.push(entry);
  globalThis.forrefSysTimer = (periodic, delay, callback) => {
    assert.equal(periodic, false);
    assert.equal(pending, undefined);
    pending = { at: time.now + delay, callback };
    return ++id;
  };
  globalThis.forrefServiceExit = () => { exits++; };
  t.after(() => {
    delete globalThis.AppService;
    delete globalThis.forrefSysTimer;
    delete globalThis.forrefServiceExit;
  });
  await import("../app-service/training_service.js");
  await import("../app-service/training_alarm.js");
  const [worker, alarm] = entries;
  assert.equal(started[0].param, String(start + 5000));
  time.now += 320;
  worker.onInit(started[0].param);
  for (const offset of [5000, 7000, 8000, 9000, 10000, 11400]) {
    const job = pending;
    pending = undefined;
    time.now = start + offset;
    assert.equal(job.at, time.now);
    job.callback();
    if (offset === 7000 || offset === 10000) {
      time.now = Math.ceil(time.now / 1000) * 1000;
      alarm.onInit();
    }
  }
  assert.equal(exits, 1);
  assert.deepEqual(cues(), [[250, 250, 250], [300, 300, 300]]);
  worker.onDestroy();
});

test("rounded countdown alarm alone covers a sleeping page and deduplicates on wake", t => {
  const { item, time, started, alarms, cues } = setup(t, { queryPermission: () => [1] });
  assert.equal(started.length, 0);
  const reserve = [...alarms.values()].find(a => a.time === Math.ceil((start + 7000) / 1000));
  time.now = reserve.time * 1000;
  checkSleepingTraining("alarm");
  assert.deepEqual(cues(), [[250, 250, 250]]);
  time.now = start + 8100;
  checkSleepingTraining("service");
  globalThis.forrefScreenStatus = 1;
  deliverCue(item, cueAt(item, projectTraining(item, time.now), time.now), time.now, "page");
  globalThis.forrefScreenStatus = 2;
  time.now = start + 11600;
  checkSleepingTraining("alarm");
  assert.deepEqual(cues(), [[250, 250, 250], [250, 250]]);
});

test("alarm launch in the second countdown window only sends remaining taps", t => {
  const { time, cues } = setup(t);
  time.now = start + 8200;
  checkSleepingTraining("alarm");
  time.now = start + 9000;
  checkSleepingTraining("service");
  assert.deepEqual(cues(), [[250, 250]]);
});

test("firmware refusing a sequence gets a single finite preset at each deadline", async t => {
  const { time } = setup(t);
  const { Vibrator, VIBRATOR_SCENE_DURATION } = await import("./platform/zos_bundle.js");
  const modes = [];
  t.mock.method(Vibrator.prototype, "start", function (option) {
    if (Array.isArray(option)) return false;
    modes.push(this.mode);
  });
  for (const n of [3, 2, 1]) {
    time.now = start + 10000 - n * 1000;
    checkSleepingTraining("service");
    checkSleepingTraining("service");
  }
  assert.deepEqual(modes, Array(3).fill(VIBRATOR_SCENE_DURATION));
});

test("a synchronous service refusal overrides an accepted start request", t => {
  const { host } = setup(t, { start(options) { options.complete_func({ result: false }); return 0; } });
  assert.equal(host.warning(), "trainLimitedAlerts");
});

test("a denied cue marker write does not restart the same native sequence", t => {
  const { time, cues } = setup(t);
  setWriteFailure("data://forref_train_last_cue.txt");
  for (const ms of [7000, 8000, 9000]) {
    time.now = start + ms;
    checkSleepingTraining("service");
  }
  setWriteFailure(null);
  time.now = start + 10000;
  checkSleepingTraining("service");
  assert.deepEqual(cues(), [[250, 250, 250], [250, 250]]);
});

test("a transient preflight read error retries without delaying the countdown", t => {
  const { time, cues, item } = setup(t);
  const path = "data://forref_training_utc." + item.executionId + ".json";
  const evidence = platformFile(path);
  const clock = timers(time);
  writeFileSync({ path, data: "{" });
  clock.run();
  assert.equal(clock.next(), start + 5150);
  writeFileSync({ path, data: evidence });
  clock.run();
  assert.equal(clock.next(), start + 7000);
  clock.run();
  assert.deepEqual(cues(), [[250, 250, 250]]);
  clock.worker.close();
});

test("sleep GPS: restores only active real fixes, including auto-finish, once per interval", async t => {
  const { item, time, arm } = setup(t, {}, [180000]);
  const { backgroundGps, replayGps, clearGps } = await import("../utils/training_gps.js");
  let notify, status = "A", stopped = false;
  const stop = backgroundGps({
    readSchedule, trainingExecution, getSettings: () => ({screen: {status: 2}}),
    Geolocation: class {
      start() {}
      onChange(cb) { notify = cb; }
      offChange(cb) { assert.equal(cb, notify); }
      stop() { stopped = true; }
      getLatitude() { return 45 + (time.now - start) / 40000000; }
      getLongitude() { return 26; }
      getStatus() { return status; }
    },
  });
  for (let s = 1; s <= 181; s++) {
    time.now = start + s * 1000;
    status = s >= 20 && s < 40 ? "V" : "A";
    notify();
  }
  const fixes = [];
  replayGps(item, start, start + 180000, p => fixes.push(p.elapsedMs));
  assert.equal(fixes.length, 80);
  assert.equal(fixes[0], 1000);
  assert.equal(fixes.at(-1), 178000);
  assert.ok(fixes.every(t => t < 20000 || t >= 40000));
  replayGps(item, start + fixes.at(-1), time.now, () => assert.fail());
  clearGps(item.executionId, 2);
  replayGps(item, start, time.now, p => assert.ok(p.elapsedMs >= 120000));
  clearGps(item.executionId);
  replayGps(item, start, time.now, () => assert.fail());
  arm();
  stop();
  notify();
  assert.ok(stopped);
});

test("long workout: bounded track preserves endpoints, real breaks and measured distance", async () => {
  const { makeTrackRoom, observePosition, emptyTrainingBody } = await import("../utils/training_metrics.js");
  let body = emptyTrainingBody();
  const points = [];
  for (let s = 0; s <= 7200; s += 2) {
    if (s > 3400 && s < 3430) continue;
    makeTrackRoom(body, points);
    const step = observePosition(body, {elapsedMs: s * 1000, lat: 44 + s * 0.000022, lon: 26}, true);
    body = step.body;
    if (step.broke) points.push(null);
    if (step.point) points.push(step.point);
  }
  assert.equal(body.trackTruncated, false);
  assert.ok(body.trackPoints <= 1200 && body.distanceMeters > 17000);
  assert.equal(points[0][0], 0);
  assert.equal(points.at(-1)[0], 7200000);
  assert.equal(points.filter(p => p === null).length, 1);
  points.forEach((p, i) => { if (p && points[i-1]) assert.ok(p[0] - points[i-1][0] <= 15000); });
});

test("152 sleep HR survives two hidden intervals without GPS, rejects invalid and post-finish readings", async t => {
  const { item, time } = setup(t, {}, [180000]);
  const { backgroundGps, replayPulse, clearGps } = await import("../utils/training_gps.js");
  let notify;
  let bpm;
  const stop = backgroundGps({
    readSchedule, trainingExecution, getSettings: () => ({screen: {status: 2}}),
    HeartRate: class {
      getCurrent() { return bpm; }
      onCurrentChange(cb) { notify = cb; }
      offCurrentChange() { notify = null; }
    },
  });
  const result = [];
  for (const minute of [0, 1]) {
    for (let s = 1; s <= 60; s++) {
      bpm = s === 5 ? 0 : 120 + s;
      time.now = start + minute * 60000 + s * 1000;
      notify();
    }
    replayPulse(item, start + minute * 60000, time.now, (ms, value) => result.push([ms, value]));
  }
  assert.equal(result.length, 118);
  assert.deepEqual(result.at(-1), [120000, 180]);
  time.now = start + 181000;
  notify();
  replayPulse(item, start + 120000, time.now, () => assert.fail());
  clearGps(item.executionId);
  replayPulse(item, start, time.now, () => assert.fail());
  stop();
  assert.equal(notify, null);
});
