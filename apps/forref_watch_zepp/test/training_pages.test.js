import test from "node:test";
import { writeFileSync as writeSnapshot } from "node:fs";
import assert from "node:assert/strict";
import { register } from "node:module";
import { directoryReadCount, platformFile, platformPaths, fileWriteCount, resetPlatformFiles, rmSync, writeFileSync, setRemoveFailure, setWriteFailure, failNextRead } from "./platform/fs_backend.js";
import {
  Geolocation, HeartRate, Vibrator, emitGesture, emitKey, GESTURE_LEFT, GESTURE_RIGHT, KEY_BACK, KEY_EVENT_CLICK,
  backs, liveWidgets, pushes, replaces, resetWidgets, emitWrist, WRIST_MOTION_LIFT,
} from "./platform/zos_bundle.js";
import { inside } from "../utils/geometry.js";
import { endTraining, parseTrainingPlan, projectTraining, startTraining, trainingHash } from "../utils/training_session.js";
import { TRAINING_PULL, TRAINING_STORED } from "../utils/training_wire.js";

register("./platform/zos_hooks.js", import.meta.url);

const id = (n) => "10000000-0000-4000-8000-" + n.toString().padStart(12, "0");
const timed = (n, role, name, durationMs) => ({ id: id(n), role, name, durationMs });
const plan = {
  schema: "forref.training.plan.v1", planId: id(1), revision: 1, name: "Interval Conditioning",
  blocks: [
    timed(2, "warmup", "Warm-up", 600000),
    { id: id(3), role: "repeat", name: "Intervals", repetitions: 12, blocks: [
      timed(4, "work", "Effort", 30000), timed(5, "recovery", "Recovery", 30000),
    ] },
    timed(6, "cooldown", "Cool-down", 300000),
  ],
};
const start = 1730000000000;
const scope = {
  associationId: id(201), phoneInstallationId: id(202), watchInstallationId: id(200),
};

function labels() { return liveWidgets().map(({ props }) => props.text).filter((text) => typeof text === "string"); }

function action(label) {
  const match = liveWidgets().find(({ type, props }) => type === "button" && props.text === label);
  if (match) return match.props.click_func;
  const viewport = liveWidgets().find(({ type }) => type === "view-container");
  const text = viewport?.children.find(({ props }) => props.text === label);
  return text && viewport.children.find(({ props }) =>
    props.click_func && props.y <= text.props.y && props.y + props.h >= text.props.y + text.props.h)?.props.click_func;
}

function click(label) {
  const press = action(label);
  assert.equal(typeof press, "function", label);
  press();
}

let specs;
async function setup(t, round = false) {
  resetWidgets();
  resetPlatformFiles();
  pushes.length = 0;
  replaces.length = 0;
  const app = { globalData: { clockEpoch: "e-test" } };
  const time = { now: start };
  const refreshes = new Map();
  let nextInterval = 0;
  t.mock.method(globalThis, "setInterval", (callback, delay) => {
    const handle = ++nextInterval;
    refreshes.set(handle, { callback, delay });
    return handle;
  });
  t.mock.method(globalThis, "clearInterval", (handle) => refreshes.delete(handle));
  const originalNow = Date.now;
  Date.now = () => time.now;
  globalThis.forrefDeviceNow = () => time.now;
  globalThis.getApp = () => app;
  globalThis.testDeviceInfo = round
    ? { width: 480, height: 480, round, screenShape: 1 }
    : { width: 390, height: 450, round, screenShape: 0 };
  globalThis.forrefVibratorTypes = { CONTINUOUS: 21, PAUSE: 22 };
  const patterns = globalThis.forrefVibrationPatterns = [];
  const display = [];
  globalThis.forrefDisplayCall = (name, ms) => { display.push([name, ms]); };
  if (!specs) {
    specs = [];
    globalThis.Page = (spec) => specs.push(spec);
    for (const name of ["train", "train-warm", "train-live", "train-done"]) {
      await import("../page/gt/" + name + "/index.page.js");
    }
    delete globalThis.Page;
  }
  const store = await import("../utils/training_store.js");
  const timing = await import("../utils/training_runtime.js");
  t.after(() => {
    Date.now = originalNow;
    delete globalThis.forrefDisplayCall;
    resetWidgets();
    resetPlatformFiles();
    for (const key of ["getApp", "testDeviceInfo", "forrefVibratorTypes", "forrefVibrationPatterns", "testAppPlugin",
      "forrefDeviceNow", "forrefPhoneTimeCallback"]) delete globalThis[key];
  });
  const sequence = () => patterns.map((pattern) => pattern.filter(({ type }) => type === 21).map(({ duration }) => duration));
  return { pages: specs.map((spec) => Object.create(spec)), time, app, store, timing, sequence, refreshes, display };
}

function open(page, data) {
  page.onInit(JSON.stringify(data));
  page.build();
  return page;
}

function pair() {
  writeFileSync({ path: "data://forref_watch_installation_v1.txt", data: scope.watchInstallationId });
  writeFileSync({ path: "data://forref_device_association_v2.json", data: JSON.stringify({ state: "paired", ...scope }) });
}

test("reference 27 minute session advances offline through all 12 repetitions without a tap", async (t) => {
  const { pages: [list, preview, live, done], store, time, sequence, refreshes } = await setup(t);
  const { syncTraining } = await import("../utils/training_sync.js");
  pair();
  const planHash = trainingHash(parseTrainingPlan(plan));
  const received = await syncTraining((method, params) => {
    if (method === TRAINING_PULL) return { ok: true, plans: [plan], hashes: [planHash] };
    assert.equal(method, TRAINING_STORED);
    assert.equal(params.planHash, planHash);
    return { ok: true, stored: true, planId: params.planId, revision: params.revision };
  });
  assert.equal(received.stored, 1);
  rmSync({ path: "data://forref_device_association_v2.json" });
  open(list);
  assert.ok(labels().includes("27:00 · PLANNED"));
  click(plan.name);
  open(preview, JSON.parse(pushes[0].params));
  for (const label of ["27:00", "Warm-up", "10:00", "Intervals · 12 ×", "12:00", "Effort", "Recovery", "00:30", "Cool-down", "05:00"]) {
    assert.ok(labels().includes(label), label);
  }
  const startButton = action("START");
  startButton();
  startButton();
  assert.equal(pushes.length, 1);
  assert.equal(replaces.length, 1);
  assert.equal(store.trainingExecutions().items.length, 1);
  const { executionId } = JSON.parse(replaces[0].params);
  open(live, { executionId });
  assert.equal(live._sheet, 1);
  const measurements = labels().filter((label) => ["—", "bpm", "km"].includes(label));
  assert.deepEqual(measurements, ["—", "bpm", "—", "km"]);
  assert.equal(action("PAUSE"), undefined);
  const phases = [];
  const [refresh] = refreshes.values();
  for (let second = 1; second <= 1620; second++) {
    time.now = start + second * 1000;
    refresh.callback();
    if (second >= 600 && second < 1320 && (second - 600) % 30 === 0) {
      phases.push([live._view.step.role, live._view.step.repeatIndex]);
    }
  }
  assert.deepEqual(phases, Array.from({ length: 12 }, (_, i) =>
    [["work", i + 1], ["recovery", i + 1]]).flat());
  const ended = store.trainingExecution(executionId);
  assert.deepEqual(ended.end, { atUtc: start + 1620000, reason: "completed" });
  assert.equal(projectTraining(ended, time.now).activeMs, 1620000);
  assert.equal(projectTraining(ended, time.now).completedSteps, 26);
  assert.equal(refreshes.size, 0);
  assert.equal(replaces.length, 2);
  const cues = sequence();
  assert.deepEqual(cues[0], [400]);
  assert.deepEqual(cues.slice(1, 3), [[250, 250, 250], [250, 250]]);
  assert.equal(cues.filter((cue) => cue.join() === "500").length, 12);
  assert.equal(cues.filter((cue) => cue.join() === "250,250,250").length, 26);
  assert.deepEqual(cues.slice(-2), [[250, 250, 250], [300, 300, 300]]);
  open(done, JSON.parse(replaces[1].params));
  assert.ok(labels().includes("Training ended"));
  assert.equal(action("Delete"), undefined);
  click("Sync");
  assert.ok(labels().includes("Phone disconnected"));
  assert.ok(store.trainingExecution(executionId));
});

test("carousel controls pause during effort and recovery, resume on Live, and stop only after review", async (t) => {
  const { pages: [, , live], store, timing, time, sequence } = await setup(t, true);
  const session = startTraining({ ...plan, blocks: plan.blocks.slice(1) }, id(20), start);
  assert.ok(store.saveTrainingExecution(session));
  timing.beginTrainingTiming(session, start);
  open(live, { executionId: session.executionId });
  assert.equal(live._sheet, 1);
  const dot = () => liveWidgets().filter(({ type, props }) => type === "button" && props.w === 40);
  assert.equal(dot().length, 2);
  dot()[0].props.click_func();
  assert.equal(live._sheet, 0);
  dot()[1].props.click_func();
  assert.equal(live._sheet, 1);
  assert.equal(emitGesture(GESTURE_RIGHT), true);
  for (const { type, props } of liveWidgets().filter(({ type }) => type === "button")) {
    assert.equal(type, "button");
    assert.ok(inside(globalThis.testDeviceInfo, props.x, props.y, props.w, props.h));
  }
  for (let second = 1; second <= 5; second++) { time.now = start + second * 1000; live.tick(); }
  click("PAUSE");
  const remaining = live._view.remainingMs;
  const pauseCues = sequence().length;
  live.onHide();
  time.now = start + 120000;
  live.onShow();
  assert.equal(live._view.remainingMs, remaining);
  assert.equal(live._view.activeMs, 5000);
  assert.equal(live._view.paused, true);
  assert.equal(sequence().length, pauseCues);
  click("RESUME");
  assert.equal(live._sheet, 1);
  for (let second = 1; second <= 25; second++) { time.now = start + (120 + second) * 1000; live.tick(); }
  assert.equal(live._view.step.role, "recovery");
  assert.equal(emitGesture(GESTURE_RIGHT), true);
  click("PAUSE");
  const recovery = live._view.remainingMs;
  time.now += 40000;
  live.tick();
  assert.equal(live._view.remainingMs, recovery);
  click("RESUME");
  assert.equal(emitGesture(GESTURE_RIGHT), true);
  click("STOP");
  assert.equal(emitKey(KEY_BACK, KEY_EVENT_CLICK), true);
  assert.equal(store.trainingExecution(session.executionId).end, null);
  click("STOP");
  click("Stop");
  assert.equal(replaces.length, 1);
  const stopped = store.trainingExecution(session.executionId);
  assert.equal(stopped.end.reason, "ended-early");
  assert.equal(projectTraining(stopped, stopped.end.atUtc).activeMs, 30000);
  assert.deepEqual(sequence().at(-1), [600]);
});

test("sleep crosses multiple phases, repeated wake-ups and completion without fabricating a pause or replaying haptics", async (t) => {
  const { pages: [, , live], store, timing, time, sequence, app } = await setup(t);
  const session = startTraining(plan, id(31), start);
  assert.ok(store.saveTrainingExecution(session));
  assert.ok(timing.beginTrainingTiming(session, start));
  // W04 can run in a new page context with only the exact persisted evidence.
  delete app.globalData.trainingClock;
  open(live, { executionId: session.executionId });
  time.now = start + 585000;
  live.tick();
  assert.equal(live._view.remainingMs, 15000);
  live.onHide();
  time.now = start + 645000;
  live.onShow();
  assert.equal(live._view.activeMs, 645000);
  assert.equal(live._view.step.role, "recovery");
  assert.equal(live._view.step.repeatIndex, 1);
  assert.equal(live._view.remainingMs, 15000);
  for (const [seconds, role, repeat] of [[889, "recovery", 5], [964, "work", 7], [1315, "recovery", 12], [1615, "cooldown", null]]) {
    live.onHide();
    time.now = start + seconds * 1000;
    live.onShow();
    assert.equal(live._view.activeMs, seconds * 1000);
    assert.equal(live._view.step.role, role);
    assert.equal(live._view.step.repeatIndex, repeat);
    assert.equal(live._view.paused, false);
  }
  assert.deepEqual(store.trainingExecution(session.executionId).pauses, []);
  assert.deepEqual(sequence(), []);
  live.onHide();
  time.now = start + 1695000;
  live.onShow();
  const ended = store.trainingExecution(session.executionId);
  assert.deepEqual(ended.end, { atUtc: start + 1620000, reason: "completed" });
  assert.equal(projectTraining(ended, time.now).activeMs, 1620000);
  assert.equal(replaces.length, 1);
  assert.deepEqual(sequence(), []);
});

test("one W03 Start remains RUNNING after a delayed page load and W04 refreshes without an app timer", async (t) => {
  const { pages: [, preview, live], store, time, sequence, app, refreshes } = await setup(t);
  const data = app.globalData;
  app._options = { globalData: data };
  delete app.globalData;
  assert.ok(store.saveTrainingPlan(plan));
  open(preview, { planId: plan.planId });
  const press = action("START");
  press();
  press();
  const { executionId } = JSON.parse(replaces[0].params);
  const original = store.trainingExecution(executionId);
  assert.equal(original.startedAtUtc, start);
  assert.deepEqual(original.pauses, []);
  delete data.trainingClock;
  time.now += 7500;
  open(live, { executionId });
  assert.equal(live._sheet, 1);
  assert.equal(live._view.status, "running");
  assert.equal(live._view.remainingMs, 592500);
  assert.equal(refreshes.size, 1);
  const [first] = refreshes.values();
  assert.equal(first.delay, 1000);
  assert.ok(labels().includes("09:53"));
  time.now += 1000;
  first.callback();
  assert.ok(labels().includes("09:52"));
  assert.equal(live._view.remainingMs, 591500);
  live.onHide();
  assert.equal(refreshes.size, 0);
  time.now += 2000;
  first.callback();
  assert.ok(labels().includes("09:52"));
  live.onShow();
  assert.equal(refreshes.size, 1);
  assert.ok(labels().includes("09:50"));
  assert.deepEqual(sequence(), [[400]]);
  live.onDestroy();
  assert.equal(refreshes.size, 0);
  assert.equal(store.trainingExecutions().items.length, 1);
});

test("the visible countdown advances between taps and after Resume even if Zepp rejects an in-place update", async (t) => {
  const { pages: [, , live], store, timing, time, refreshes } = await setup(t);
  const session = startTraining(plan, id(59), start);
  assert.ok(store.saveTrainingExecution(session));
  assert.ok(timing.beginTrainingTiming(session, start));
  open(live, { executionId: session.executionId });
  assert.ok(labels().includes("10:00"));
  const [refresh] = refreshes.values();
  time.now += 1000;
  refresh.callback();
  assert.ok(labels().includes("09:59"));
  time.now = start + 13000;
  emitGesture(GESTURE_RIGHT);
  click("PAUSE");
  time.now += 5000;
  click("RESUME");
  const digits = liveWidgets().find(({ props }) => props.text === "09:47");
  assert.ok(digits);
  digits.setProperty = () => false;
  time.now += 1000;
  refresh.callback();
  assert.ok(labels().includes("09:46"));
  assert.equal(refreshes.size, 1);
});

test("lost, changed, backward, or corrupt timing evidence withholds digits without altering the execution", async (t) => {
  const { pages: [, , live], store, timing, time, app, sequence } = await setup(t);
  const session = startTraining(plan, id(60), start);
  assert.ok(store.saveTrainingExecution(session));
  assert.ok(timing.beginTrainingTiming(session, start));
  open(live, { executionId: session.executionId });
  time.now = start + 1000;
  live.tick();
  time.now = start + 500;
  live.tick();
  assert.ok(labels().includes("Time uncertain"));
  time.now = start + 2000;
  live.tick();
  assert.ok(labels().includes("Time uncertain"));
  assert.deepEqual(store.trainingExecution(session.executionId), session);
  live.onDestroy();

  const probe = (n, invalidate) => {
    const item = startTraining(plan, id(n), start);
    assert.ok(store.saveTrainingExecution(item));
    assert.ok(timing.beginTrainingTiming(item, start));
    time.now = start;
    invalidate(item);
    const other = open(Object.create(Object.getPrototypeOf(live)), { executionId: item.executionId });
    assert.ok(labels().includes(n === 65 ? "Checking clock…" : "Time uncertain"));
    assert.equal(action("Resume"), undefined);
    assert.deepEqual(store.trainingExecution(item.executionId), item);
    other.onDestroy();
  };
  probe(61, item => { delete app.globalData.trainingClock; rmSync({ path: "data://forref_training_utc." + item.executionId + ".json" }); });
  probe(62, () => globalThis.forrefPhoneTimeCallback());
  probe(63, () => { time.now += 6 * 60 * 60 * 1000 + 1; });
  probe(64, (item) => {
    delete app.globalData.trainingClock;
    writeFileSync({ path: "data://forref_training_utc." + item.executionId + ".json", data: "{torn" });
  });
  probe(65, () => { time.now = null; });
  assert.deepEqual(sequence(), []);
});

test("W04 stage lanes preserve the timer and fit Romanian labels on both form factors", async (t) => {
  const { pages: [, , live], store, timing, time, app } = await setup(t);
  const phases = ["Încălzire", "Alergare", "Sprint", "Recuperare", "Revenire"];
  app.globalData.display = "A";
  app.globalData.localeTest = "ro-RO";
  const fixture = {
    ...plan, blocks: [{ ...plan.blocks[1], blocks: phases.map((name, i) => timed(100 + i, "work", name, 10000)) }],
  };
  for (const round of [false, true]) {
    globalThis.testDeviceInfo = round
      ? { width: 480, height: 480, round, screenShape: 1 }
      : { width: 390, height: 450, round, screenShape: 0 };
    const session = startTraining(fixture, id(round ? 71 : 70), start);
    assert.ok(store.saveTrainingExecution(session));
    assert.ok(timing.beginTrainingTiming(session, start));
    time.now = start;
    const page = open(Object.create(Object.getPrototypeOf(live)), { executionId: session.executionId });
    for (const [index, title] of phases.entries()) {
      time.now = start + index * 10000;
      page.tick();
      const read = (label) => liveWidgets().find(({ type, props }) => type === "text" && props.text === label)?.props;
      const phase = read(title.toUpperCase());
      const timer = read("00:10");
      const repetition = read("Etapa " + (index + 1) + " / 60 · Repetarea 1 / 12");
      const next = read("URMEAZĂ");
      assert.equal(phase.text_size, 32);
      assert.equal(timer.text_size, 80);
      assert.ok(phase.y + phase.h <= timer.y);
      assert.ok(repetition.y + repetition.h <= next.y);
      assert.ok(next.w >= 200);
      for (const { x, y, w, h, text_style } of [phase, timer, repetition, next]) {
        assert.ok(inside(globalThis.testDeviceInfo, x, y, w, h));
        assert.equal(text_style, "ellipsis");
      }
    }
    page.onDestroy();
  }
});

test("failed, duplicate and confirmed W04A transfers preserve exact results until deliberate deletion", async (t) => {
  const { pages: [, , , done], store, sequence } = await setup(t);
  const { syncTraining, syncTrainingResult } = await import("../utils/training_sync.js");
  pair();
  assert.ok(store.saveTrainingPlan(plan));
  const end = endTraining(startTraining(plan, id(41), start), start + 1000, "ended-early");
  assert.ok(store.saveTrainingExecution(end));
  let request = async () => ({ ok: false, reason: "conflict" });
  let linkVisits = 0;
  globalThis.testAppPlugin = () => ({
    onCreate() {
      linkVisits++;
      this.globalData.messaging = {
        onCall() {},
        disConnect() {},
        request: (...args) => request(...args),
      };
    },
  });
  t.after(() => done.onDestroy());
  open(done, { executionId: end.executionId });
  assert.equal(linkVisits, 0);
  click("Sync");
  await new Promise(setImmediate);
  assert.ok(labels().includes("Transfer interrupted"));
  assert.ok(store.trainingExecution(end.executionId));
  assert.equal(action("Delete"), undefined);
  const receipts = new Map();
  const reply = (method, body) => {
    if (!body?.execution) return { ok: true, plans: [], hashes: [] };
    const { requestId, execution } = body;
    const known = receipts.has(execution.executionId);
    receipts.set(execution.executionId, execution);
    return { ok: true, synced: true, requestId, executionId: execution.executionId,
      planHash: execution.planHash, disposition: known ? "duplicate" : "received" };
  };
  assert.equal(await syncTrainingResult(end, (method, body) => ({ ...reply(method, body), requestId: "wrong" }), scope, () => true), "uncertain");
  request = async ({ method, params }) => ({ ...reply(method, params), requestId: "wrong" });
  click("Retry sync");
  await new Promise(setImmediate);
  assert.ok(labels().includes("Confirmation pending"));
  assert.equal(action("Delete"), undefined);
  request = async ({ method, params }) => reply(method, params);
  click("Check status");
  await new Promise(setImmediate);
  assert.ok(labels().includes("SAVED ON PHONE"));
  assert.equal(receipts.size, 1);
  assert.ok(store.trainingExecution(end.executionId));
  assert.equal((await syncTraining(reply)).ok, true);
  assert.ok(store.trainingExecution(end.executionId), "Home Sync leaves a W04A result for deliberate Delete");
  click("Delete");
  click("Cancel");
  assert.ok(store.trainingPlan(plan.planId));
  assert.ok(store.trainingExecution(end.executionId));
  click("Delete");
  click("Delete");
  assert.equal(store.trainingExecution(end.executionId), null);
  assert.equal(store.trainingPlan(plan.planId), null);
  assert.ok(!platformPaths().some(path => path.includes(end.executionId)));
  assert.deepEqual(sequence(), [[400, 400], [400, 400], [200]]);
  assert.ok(labels().includes("DELETED FROM WATCH"));
});

test("the result page recovers an interrupted authorized deletion of the selected record", async (t) => {
  const { pages: [, , , done], store } = await setup(t);
  const result = endTraining(startTraining(plan, id(50), start), start + 1000, "ended-early");
  assert.ok(store.saveTrainingExecution(result));
  const other = endTraining(startTraining(plan, id(51), start), start + 1000, "ended-early");
  assert.ok(store.saveTrainingExecution(other));
  const prepared = store.prepareTrainingResult(result);
  assert.equal(store.deleteDeliveredTraining(prepared), false);
  assert.equal(store.retainTrainingDelivery(prepared), true);
  setRemoveFailure("data://forref_training_exec." + result.executionId + ".json");
  assert.equal(store.deleteDeliveredTraining(prepared), false);
  assert.ok(store.trainingExecution(result.executionId));
  setRemoveFailure(null);
  open(done, { executionId: result.executionId });
  assert.ok(labels().includes("DELETION UNCONFIRMED"));
  click("Check status");
  assert.equal(store.trainingExecution(result.executionId), null);
  assert.deepEqual(store.trainingExecution(other.executionId), other);
  assert.ok(labels().includes("DELETED FROM WATCH"));
});

test("a stale plan preview cannot start a second execution for another plan", async (t) => {
  const { pages: [, preview], store } = await setup(t);
  assert.ok(store.saveTrainingPlan(plan));
  open(preview, { planId: plan.planId });
  const staleStart = action("START");
  const another = { ...plan, planId: id(80), name: "Another plan" };
  const active = startTraining(another, id(81), start);
  assert.ok(store.saveTrainingExecution(active));
  staleStart();
  assert.deepEqual(store.trainingExecutions().items, [active]);
  assert.deepEqual(replaces, []);
  assert.equal(action("START"), undefined);
  assert.equal(action("Resume"), undefined);
});

test("long lists route once, show the selected structure and cancel pending Start on Back", async (t) => {
  const { pages: [list, preview], store } = await setup(t);
  for (let i = 1; i <= 12; i++) {
    assert.ok(store.saveTrainingPlan({ ...plan, planId: id(100 + i), name: "Run " + i }));
  }
  open(list);
  const native = liveWidgets().find(({ type }) => type === "view-container");
  assert.ok(native.children.filter(n => n.type === "button").length < 12);
  globalThis.forrefDeferTimers = true;
  t.after(() => {
    delete globalThis.forrefDeferTimers;
    delete globalThis.forrefDeferredTimer;
  });
  const stale = action("Run 1");
  const first = native.children.find(n => n.props.click_func === stale);
  const initialCount = native.children.length;
  first.emit("down");
  assert.ok(native.children.some(n => n.props.color === 0x3fc3be));
  native.props.scroll_frame_func({ yoffset: -1007 });
  first.emit("up");
  stale();
  assert.ok(!list._opening);
  assert.equal(native.children.length, initialCount);
  assert.ok(!native.children.some(n => n.props.color === 0x3fc3be));
  native.props.scroll_complete_func({ yoffset: 0 });
  assert.ok(action("Run 1"));
  native.props.scroll_frame_func({ yoffset: 1007 });
  const heading = liveWidgets().find(n => n.props.text === "TRAIN");
  click("Run 12");
  stale();
  assert.equal(pushes.length, 0);
  assert.deepEqual(labels(), ["TRAIN", "Loading workout…"]);
  assert.ok(liveWidgets().includes(heading));
  const panel = liveWidgets().find(n => n.type === "view-container");
  assert.ok(panel.props.y >= heading.props.y + heading.props.h);
  globalThis.forrefDeferredTimer();
  assert.equal(pushes.length, 1);
  const params = JSON.parse(pushes[0].params);
  assert.equal(params.planId, id(112));
  list.onHide();
  assert.ok(liveWidgets().includes(panel));
  const reads = directoryReadCount();
  globalThis.forrefDeferredTimer = null;
  open(preview, params);
  assert.equal(globalThis.forrefDeferredTimer, null);
  assert.equal(directoryReadCount(), reads);
  assert.ok(labels().includes("Warm-up"));
  assert.ok(labels().includes("27:00"));
  assert.ok(!labels().some(text => /loading/i.test(text)));
  const oldStart = action("START");
  assert.ok(oldStart);
  preview.onHide();
  oldStart();
  assert.deepEqual(store.trainingExecutions().items, []);
  preview.onShow();
  assert.deepEqual(labels(), ["Loading workout…"]);
  const late = globalThis.forrefDeferredTimer;
  preview.onHide();
  late();
  assert.ok(!action("START"));
  preview.onShow();
  globalThis.forrefDeferredTimer();
  assert.ok(action("START"));
  preview.onDestroy();
});

test("an unchanged GPS checkpoint verifies bytes and restores damaged or changed segments", async (t) => {
  const { store } = await setup(t);
  const executionId = id(123);
  const path = "data://forref_training_track." + executionId + ".json";
  const points = [[0, 40, 25], null, [10000, 40, 26]];
  assert.ok(store.saveTrainingTrack(executionId, points));
  const before = fileWriteCount();
  assert.ok(store.saveTrainingTrack(executionId, points, true));
  assert.equal(fileWriteCount(), before);
  writeFileSync({ path, data: "broken" });
  assert.ok(store.saveTrainingTrack(executionId, points, true));
  assert.deepEqual(store.trainingTrack(executionId).points, points);
  const moved = [points[0], null, [10000, 40, 27]];
  assert.ok(store.saveTrainingTrack(executionId, moved, true));
  assert.deepEqual(store.trainingTrack(executionId).points, moved);
  assert.equal(fileWriteCount(), before + 3);
});

test("time uncertainty can be discarded after review without a result or losing the plan", async t => {
  const { pages: [list, warm, live], store, timing, app, refreshes } = await setup(t);
  const item = startTraining(plan, id(512), start);
  const prior = endTraining(startTraining({ ...plan, planId: id(517) }, id(513), start), start + 3000, "ended-early");
  assert.ok(store.saveTrainingPlan(plan));
  assert.ok(store.saveTrainingExecution(prior));
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(store.saveTrainingTrack(item.executionId, [[10, 40, 25]]));
  assert.ok(timing.beginTrainingTiming(item, start));
  globalThis.forrefPhoneTimeCallback();
  open(live, { executionId: item.executionId });
  click("Stop session");
  const stale = action("Discard");
  assert.equal(emitKey(KEY_BACK, KEY_EVENT_CLICK), true);
  stale();
  assert.ok(store.trainingExecution(item.executionId));
  click("Stop session");
  click("Cancel");
  click("Stop session");
  live.tick();
  assert.ok(labels().includes("No result will be saved"));
  const confirm = action("Discard");
  confirm();
  confirm();
  assert.equal(backs.length, 1);
  assert.equal(refreshes.size, 0);
  assert.equal(store.trainingExecution(item.executionId), null);
  assert.equal(store.trainingTrack(item.executionId), null);
  assert.deepEqual(store.trainingExecution(prior.executionId), prior);
  assert.ok(store.trainingPlan(plan.planId));
  assert.equal(replaces.length, 0);
  open(list);
  open(warm, { planId: plan.planId });
  click("START");
  assert.equal(store.trainingExecutions().items.filter(v => !v.end).length, 1);
});

test("discard refuses changed or completed sessions and can retry a failed removal", async t => {
  const { pages: [, , live], store } = await setup(t, true);
  const item = startTraining(plan, id(518), start);
  assert.ok(store.saveTrainingExecution(item));
  open(live, { executionId: item.executionId });
  click("Stop session");
  assert.ok(store.saveTrainingTrack(item.executionId, [[10, 40, 25]]));
  click("Discard");
  assert.ok(store.trainingExecution(item.executionId));
  assert.ok(labels().includes("Could not remove"));
  setRemoveFailure("data://forref_training_track." + item.executionId + ".json");
  click("Stop session");
  click("Discard");
  assert.ok(store.trainingExecution(item.executionId));
  assert.ok(store.trainingTrack(item.executionId));
  setRemoveFailure(null);
  click("Stop session");
  const done = endTraining(item, start + 1000, "ended-early");
  assert.ok(store.saveTrainingExecution(done));
  click("Discard");
  assert.deepEqual(store.trainingExecution(item.executionId), done);
  assert.ok(store.trainingTrack(item.executionId));
  assert.equal(backs.length, 0);
  live.onDestroy();
});

test("Train opens one localized workout loader below the status bar and publishes the plan directly", async t => {
  const { pages: [list], store, app } = await setup(t);
  app.globalData.localeTest = "ro-RO";
  app.globalData.display = "A";
  assert.ok(store.saveTrainingPlan(plan));
  globalThis.forrefDeferTimers = true;
  t.after(() => {
    list.onDestroy();
    delete globalThis.forrefDeferTimers;
    delete globalThis.forrefDeferredTimer;
  });
  open(list);
  assert.deepEqual(labels(), ["Se încarcă", "antrenamentul…"]);
  const panel = liveWidgets().find(n => n.type === "view-container");
  assert.equal(panel.props.y, 64);
  assert.deepEqual(panel.children.slice(1).map(n => n.props.y + panel.props.y), [165, 205, 243]);
  globalThis.forrefDeferredTimer();
  assert.ok(labels().includes(plan.name));
  assert.ok(!labels().some(text => /încarcă/i.test(text)));
});

test("a stale recovery action cannot discard an active or delivered workout", async t => {
  const { pages: [, , live], store, timing } = await setup(t);
  const item = startTraining(plan, id(601), start);
  assert.ok(store.saveTrainingExecution(item));
  open(live, { executionId: item.executionId });
  click("Stop session");
  const stale = action("Discard");
  assert.ok(timing.beginTrainingTiming(item, start));
  stale();
  assert.ok(live._view);
  assert.ok(store.trainingExecution(item.executionId));
  live.onDestroy();
  writeFileSync({ path: "data://forref_training_delivered." + item.executionId + ".json", data: "{torn" });
  assert.equal(store.unfinishedSnapshot(item), null);
});

test("returning after verified Delete never republishes a finished workout as PLANNED", async t => {
  const { pages: [list, , , done], store, app } = await setup(t);
  const item = endTraining(startTraining(plan, id(701), start), start + 1000, "ended-early");
  assert.ok(store.saveTrainingPlan(plan));
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(store.saveTrainingTrack(item.executionId, [[10, 40, 25]]));
  writeFileSync({ path: "data://forref_training_utc." + item.executionId + ".json", data: "remaining clock" });
  assert.ok(store.retainTrainingDelivery(store.prepareTrainingResult(item)));
  open(list);
  click(plan.name);
  list.onHide();
  open(done, JSON.parse(pushes[0].params));
  assert.equal(app.globalData.trainPending, null);
  click("Delete");
  click("Delete");
  assert.ok(labels().includes("DELETED FROM WATCH"));
  done.onHide();
  list.onShow();
  assert.ok(labels().includes("TRAIN"));
  assert.ok(!labels().some(text => text.includes(plan.name) || text.includes("PLANNED")));
  assert.ok(!platformPaths().some(path => path.includes(plan.planId) || path.includes(item.executionId)));
});

test("plan removal failure keeps the authorized execution for cleanup on retry", async t => {
  const { store } = await setup(t);
  const item = endTraining(startTraining(plan, id(702), start), start + 1000, "ended-early");
  assert.ok(store.saveTrainingPlan(plan));
  assert.ok(store.saveTrainingExecution(item));
  const result = store.prepareTrainingResult(item);
  assert.equal(store.deleteDeliveredTraining(result), false);
  assert.ok(store.trainingPlan(plan.planId));
  assert.ok(store.retainTrainingDelivery(result));
  setRemoveFailure("data://forref_training_plan." + plan.planId + ".json");
  assert.equal(store.deleteDeliveredTraining(result), false);
  assert.ok(store.trainingExecution(item.executionId));
  setRemoveFailure(null);
  assert.equal(store.recoverTrainingCleanup(), true);
  assert.ok(!platformPaths().some(path => path.includes(plan.planId) || path.includes(item.executionId)));
});

test("deleting an acknowledged result preserves a newer plan revision", async t => {
  const { store } = await setup(t);
  const item = endTraining(startTraining(plan, id(703), start), start + 1000, "ended-early");
  const next = { ...plan, revision: 2, name: "Next workout" };
  assert.ok(store.saveTrainingPlan(next));
  assert.ok(store.saveTrainingExecution(item));
  const result = store.prepareTrainingResult(item);
  assert.ok(store.retainTrainingDelivery(result));
  assert.ok(store.deleteDeliveredTraining(result));
  assert.deepEqual(store.trainingPlan(plan.planId), parseTrainingPlan(next));
});

for (const round of [true, false]) {
  test("START uses the W03 label and a safe touch area, round=" + round, async t => {
    const { pages: [, warm], store } = await setup(t, round);
    assert.ok(store.saveTrainingPlan(plan));
    open(warm, { planId: plan.planId });
    const { props: p } = liveWidgets().find(n => n.props.text === "START");
    assert.equal(p.font, "fonts/watch-medium.ttf");
    assert.equal(p.text_size, 40);
    assert.equal(p.y + p.h / 2, 399);
    assert.ok(inside(globalThis.testDeviceInfo, p.x, p.y, p.w, p.h));
  });
}

test("leaving Train during a sliced preview cancels navigation and retires the panel", async t => {
  const { pages: [list], store, app } = await setup(t);
  assert.ok(store.saveTrainingPlan(plan));
  for (let n = 0; n < 10; n++) {
    const run = startTraining({ ...plan, planId: id(800 + n), name: "History" }, id(900 + n), start);
    assert.ok(store.saveTrainingExecution(endTraining(run, start + 1000, "ended-early")));
  }
  open(list);
  liveWidgets().find(n => n.type === "view-container").props.scroll_frame_func({ yoffset: 950 });
  globalThis.forrefDeferTimers = true;
  t.after(() => {
    delete globalThis.forrefDeferTimers;
    delete globalThis.forrefDeferredTimer;
  });
  click(plan.name);
  const first = globalThis.forrefDeferredTimer;
  first();
  const next = globalThis.forrefDeferredTimer;
  assert.notEqual(first, next);
  assert.deepEqual(labels(), ["TRAIN", "Loading workout…"]);
  list.onHide();
  next();
  assert.equal(pushes.length, 0);
  assert.ok(!app.globalData.trainPending);
  assert.ok(!list._loadingPanel);
});

// Capture the actual widget trees at each event. No wall-clock delays,
// mocked domain commands, or writes to watch storage should occur on hold.
function trainFrame() {
  const children = new Set(liveWidgets().flatMap(n => n.children));
  const read = n => ({
    type: n.type, ...n.props,
    ...(n.type === "button" ? { background: n.pressed ? n.props.press_color : n.props.normal_color } : {}),
    ...(n.children.length ? { children: n.children.map(read) } : {}),
  });
  const roots = liveWidgets().filter(n => !children.has(n));
  const panel = roots.find(n => n.type === "group");
  // The Controls background covers Live. Its children have local coordinates.
  const frame = panel ? [
    ...panel.children.map(n => ({ ...read(n), x: n.props.x + panel.props.x, y: n.props.y + panel.props.y })),
    ...roots.slice(roots.indexOf(panel) + 1).map(read),
  ] : roots.map(read);
  return JSON.parse(JSON.stringify(frame));
}

for (const round of [false, true]) for (const ro of [false, true]) {
  const variant = (round ? "round" : "rect") + "-" + (ro ? "RO" : "EN");
  test("Train pressed, release, cancellation and unavailable actions " + variant, async t => {
    const { pages: [list, warm, live, results], app, store, timing, time } = await setup(t, round);
    Object.assign(app.globalData, { display: "A", localeTest: ro ? "ro-RO" : "en-US" });
    const shots = {};
    const button = name => liveWidgets().find(n => n.type === "button" && n.props.text === name);
    const hold = (key, node, whileHeld) => {
      assert.ok(node, key);
      const writes = fileWriteCount();
      const routed = [pushes.length, replaces.length, backs.length];
      const before = trainFrame();
      node.emit("down");
      const held = trainFrame();
      if (key === "current-dot") assert.deepEqual(held, before, key);
      else assert.notDeepEqual(held, before, key);
      if (node.props.text) {
        const { x, y, w, h, color, press_color, normal_color } = node.props;
        assert.ok(inside(globalThis.testDeviceInfo, x, y, w, h), key);
        assert.equal(press_color, 0);
        assert.equal(normal_color, 0);
        assert.equal(color, 0x3fc3be);
        assert.ok(held.every(n => !n.background));
        assert.equal(before.find(n => n.text === node.props.text && n.type === "button").color, 0xffffff);
      }
      whileHeld?.();
      assert.deepEqual(trainFrame(), held);
      node.emit("up");
      const released = trainFrame();
      assert.deepEqual(released, before);
      node.emit("down");
      node.emit("out");
      assert.deepEqual(trainFrame(), before);
      assert.equal(fileWriteCount(), writes);
      assert.deepEqual([pushes.length, replaces.length, backs.length], routed);
      shots[key] = { before, held, released };
    };
    assert.ok(store.saveTrainingPlan(plan));
    open(list);
    const viewport = liveWidgets().find(n => n.type === "view-container");
    const row = viewport.children.find(n => n.type === "button");
    hold("row", row);
    row.emit("down");
    viewport.props.scroll_frame_func({ yoffset: 1 });
    assert.deepEqual(trainFrame(), shots.row.before);
    row.emit("up");
    list.onHide();
    open(warm, { planId: plan.planId });
    hold("start", button("START"));
    warm.onHide();
    const item = startTraining(plan, id(710), start);
    assert.ok(store.saveTrainingExecution(item));
    assert.ok(timing.beginTrainingTiming(item, start));
    open(warm, { planId: plan.planId });
    hold("preview-resume", button(ro ? "Continuă" : "Resume"));
    warm.onHide();
    open(live, { executionId: item.executionId });
    const dots = liveWidgets().filter(n => n.type === "button" && n.props.w === 40);
    hold("dot", dots[0]);
    hold("current-dot", dots[1]);
    emitGesture(GESTURE_RIGHT);
    const pause = button(ro ? "PAUZĂ" : "PAUSE");
    const stop = ro ? "OPREȘTE" : "STOP";
    hold("pause", pause, () => { time.now += 1000; live.tick(); });
    hold("stop", button(stop));
    pause.props.click_func();
    hold("resume", button(ro ? "CONTINUĂ" : "RESUME"));
    hold("paused-stop", button(stop));
    click(stop);
    hold("confirm", button(ro ? "Oprește" : "Stop"));
    hold("continue", button(ro ? "Continuă antrenamentul" : "Continue training"));
    live.onHide();
    const completed = endTraining(item, start + 1620000, "completed");
    assert.ok(store.saveTrainingExecution(completed));
    open(results, { executionId: item.executionId });
    const del = ro ? "Șterge" : "Delete";
    const sync = ro ? "Sincronizează" : "Sync";
    assert.equal(button(del), undefined);
    assert.ok(labels().includes(del));
    hold("sync", button(sync));
    click(sync);
    hold("retry", button(ro ? "Reîncearcă" : "Retry sync"));
    assert.ok(store.retainTrainingDelivery(store.prepareTrainingResult(completed)));
    results.onHide();
    const done = open(Object.create(Object.getPrototypeOf(results)), { executionId: item.executionId });
    assert.equal(button(sync), undefined);
    assert.ok(!button(ro ? "Sincronizat" : "Synced"));
    hold("delete", button(del));
    click(del);
    hold("delete-confirm", button(del));
    hold("cancel", button(ro ? "Anulează" : "Cancel"));
    assert.ok(store.trainingExecution(item.executionId));
    setRemoveFailure("data://forref_training_exec." + item.executionId + ".json");
    click(del);
    hold("check", button(ro ? "Verifică starea" : "Check status"));
    setRemoveFailure(null);
    click(ro ? "Verifică starea" : "Check status");
    hold("done", button(ro ? "Gata" : "Done"));
    done.onHide();

    const manual = startTraining({ ...plan, blocks: [{ id: id(716), name: "Run", role: "work" }] }, id(717), time.now);
    assert.ok(store.saveTrainingExecution(manual));
    assert.ok(timing.beginTrainingTiming(manual, time.now));
    const freshLive = () => open(Object.create(Object.getPrototypeOf(live)), { executionId: manual.executionId });
    const blocks = freshLive();
    emitGesture(GESTURE_RIGHT);
    hold("block", button(ro ? "BLOC GATA" : "BLOCK DONE"));
    blocks.onDestroy();
    globalThis.forrefPhoneTimeCallback();
    const recovery = freshLive();
    const offer = ro ? "Oprește sesiunea" : "Stop session";
    hold("discard-offer", button(offer));
    click(offer);
    hold("discard", button(ro ? "Șterge" : "Discard"));
    hold("discard-cancel", button(ro ? "Anulează" : "Cancel"));
    recovery.onHide();
    if (process.env.FORREF_TRAIN_PROOF_DIR) {
      writeSnapshot(process.env.FORREF_TRAIN_PROOF_DIR + "/" + variant + ".json", JSON.stringify(shots));
    }
  });
}

test("Train uses Live Match UTC through 100 process changes, missing sensor time and both swipes", async t => {
  const { app, store, timing, time, pages: [, , live], sequence, refreshes } = await setup(t);
  const item = startTraining(plan, id(914), start);
  assert.ok(timing.beginTrainingTiming(item, start));
  assert.ok(store.saveTrainingExecution(item));
  globalThis.forrefDeviceNow = () => { throw Error("Time sensor suspended"); };
  for (let cycle = 1; cycle <= 100; cycle++) {
    time.now = start + cycle * 15123;
    app.globalData = { clockEpoch: "e" + time.now };
    const wake = open(Object.create(Object.getPrototypeOf(live)), { executionId: item.executionId });
    assert.equal(refreshes.size, 1);
    assert.equal(wake._view.activeMs, cycle * 15123);
    assert.deepEqual(wake._view.step, projectTraining(item, time.now).step);
    const stale = [...refreshes.values()][0];
    wake.onShow();
    assert.equal(refreshes.size, 1);
    time.now++;
    stale.callback();
    assert.equal(wake._view.activeMs, cycle * 15123);
    assert.ok(emitGesture(GESTURE_LEFT));
    assert.ok(action("PAUSE"));
    assert.ok(emitGesture(GESTURE_RIGHT));
    assert.equal(wake._sheet, 1);
    if (cycle % 3 === 0) wake.onHide();
    wake.onDestroy();
    assert.equal(refreshes.size, 0);
  }
  assert.deepEqual(store.trainingExecution(item.executionId), item);
  assert.deepEqual(sequence(), []);
});

test("cold Train wake after Pause excludes held time and resets only the new step", async t => {
  const { app, store, timing, time, pages: [, , live] } = await setup(t);
  const item = startTraining(plan, id(915), start);
  assert.ok(timing.beginTrainingTiming(item, start));
  assert.ok(store.saveTrainingExecution(item));
  open(live, { executionId: item.executionId });
  time.now += 590000;
  emitGesture(GESTURE_LEFT);
  click("PAUSE");
  live.onDestroy();
  app.globalData = { clockEpoch: "e-wake" };
  time.now += 80000;
  const wake = open(Object.create(Object.getPrototypeOf(live)), { executionId: item.executionId });
  assert.equal(wake._view.remainingMs, 10000);
  emitGesture(GESTURE_LEFT);
  click("RESUME");
  wake.onHide();
  time.now = 0;
  wake.onShow();
  assert.ok(labels().includes("Checking clock…"));
  time.now = start + 680000;
  wake.tick();
  assert.equal(wake._view.activeMs, 600000);
  assert.equal(wake._view.remainingMs, 30000);
  assert.equal(wake._view.step.role, "work");
  wake.onDestroy();
});

test("pulse callbacks between ticks, duplicates, restart, delivery proof and deletion", async t => {
  const { app, store, timing, time, pages: [, , live] } = await setup(t);
  let bpm = 148, notify;
  t.mock.method(HeartRate.prototype, "getCurrent", () => bpm);
  t.mock.method(HeartRate.prototype, "onCurrentChange", fn => { notify = fn; });
  t.mock.method(HeartRate.prototype, "offCurrentChange", fn => { assert.equal(fn, notify); notify = null; });
  const item = startTraining(plan, id(916), start);
  assert.ok(timing.beginTrainingTiming(item, start));
  assert.ok(store.saveTrainingExecution(item));
  open(live, { executionId: item.executionId });
  const stale = notify;
  const writes = fileWriteCount();
  time.now += 250;
  for (bpm of [0, NaN, 148, 150, 150, 235]) notify();
  assert.equal(fileWriteCount(), writes);
  live.onDestroy();
  assert.equal(notify, null);
  bpm = 151;
  stale();
  app.globalData = { clockEpoch: "e-wake" };
  time.now += 12000;
  const wake = open(Object.create(Object.getPrototypeOf(live)), { executionId: item.executionId });
  emitGesture(GESTURE_LEFT);
  click("PAUSE");
  bpm = 179;
  notify();
  click("STOP");
  click("Stop");
  const result = store.prepareTrainingResult(store.trainingExecution(item.executionId));
  assert.equal(result.payload.pulseV1, "003a12v6!000001fp7d");
  assert.equal(result.payload.pulsePartial, false);
  assert.equal(result.hashes.length, 3);
  assert.equal(notify, null);
  assert.ok(store.retainTrainingDelivery(result));
  const path = "data://forref_training_pulse." + item.executionId + ".json";
  const original = platformFile(path);
  writeFileSync({ path, data: original.replace("003a", "003b") });
  assert.equal(store.trainingResultSummary(item.executionId).delivered, "uncertain");
  assert.equal(store.deleteDeliveredTraining(result), false);
  writeFileSync({ path, data: original });
  assert.ok(store.deleteDeliveredTraining(result));
  assert.equal(platformFile(path), null);
  wake.onDestroy();
});

for (const round of [false, true]) test("W04 GPS indicator retains distance on loss, round=" + round, async t => {
  const { app, store, timing, time, pages: [, , live] } = await setup(t, round);
  Object.assign(app.globalData, { localeTest: "ro-RO", display: "A" });
  let signal = true;
  t.mock.method(HeartRate.prototype, "getCurrent", () => 148);
  t.mock.method(Geolocation.prototype, "getStatus", () => signal ? "A" : "V");
  t.mock.method(Geolocation.prototype, "getLatitude", () => 44);
  t.mock.method(Geolocation.prototype, "getLongitude", () => 26);
  const blocks = Array.from({ length: 5 }, (_, i) => timed(500 + i, "work", i === 3 ? "Efort" : "Recuperare", 90000));
  blocks.push({ id: id(520), role: "repeat", name: "Serii", repetitions: 9, blocks: [timed(521, "work", "Efort", 30000)] });
  const item = startTraining({ ...plan, blocks }, id(917), start);
  item.metrics = { hrSamples: 1, hrMax: 148, hrSum: 148, distanceMeters: 2400, trackPoints: 2, trackTruncated: false, maxSpeedMps: null };
  assert.ok(store.saveTrainingTrack(item.executionId, [[10, 44, 26], [2000, 44, 26]]));
  assert.ok(timing.beginTrainingTiming(item, start));
  assert.ok(store.saveTrainingExecution(item));
  time.now += 318000;
  open(live, { executionId: item.executionId });
  const frames = [];
  for (signal of [true, false, true]) {
    live.tick();
    const frame = trainFrame();
    const img = name => frame.find(n => n.src === "ui/train-" + name + ".png");
    const heart = img("heart"), dot = img(signal ? "gps-ok" : "gps-lost");
    assert.deepEqual([heart.w, heart.h, heart.y], [20, 20, round ? 251 : 231]);
    assert.deepEqual([dot.w, dot.h, dot.y], [12, 12, round ? 255 : 235]);
    for (const label of ["00:42", "148", "2.40", "Etapa 4 / 14", "RECUPERARE · 01:30"]) assert.ok(labels().includes(label), label);
    frames.push(frame);
  }
  assert.deepEqual(frames[0], frames[2]);
  if (process.env.FORREF_TRAIN_PROOF_DIR) writeSnapshot(process.env.FORREF_TRAIN_PROOF_DIR +
    (round ? "/round-live.json" : "/rect-live.json"), JSON.stringify(frames));
  live.onDestroy();
});

test("sleep cannot append heart changes after the planned finish", async t => {
  const { store, timing, time, pages: [, , live] } = await setup(t);
  let notify;
  t.mock.method(HeartRate.prototype, "getCurrent", () => time.now === start ? 148 : 151);
  t.mock.method(HeartRate.prototype, "onCurrentChange", fn => { notify = fn; });
  const item = startTraining(plan, id(918), start);
  assert.ok(timing.beginTrainingTiming(item, start));
  assert.ok(store.saveTrainingExecution(item));
  open(live, { executionId: item.executionId });
  live.onHide();
  time.now += 1800000;
  notify();
  live.onShow();
  const result = store.prepareTrainingResult(store.trainingExecution(item.executionId));
  assert.equal(result.payload.pulseV1, "003a");
});

test("three hours of changing pulse at 1 Hz fit, capacity overflow is explicit", async () => {
  const { decodePulse, recordPulse } = await import("../utils/training_pulse.js");
  const execution = { executionId: id(919), startedAtUtc: start };
  const series = decodePulse({ status: "absent" }, execution);
  for (let i = 0; i < 10800; i++) recordPulse(series, i * 1000, 100 + i % 2);
  assert.equal(series.partial, false);
  assert.equal(series.data.length, 43200);
  for (let i = 10800; i < 11600; i++) recordPulse(series, i * 1000, 100 + i % 2);
  const restored = decodePulse({ status: "read", text: JSON.stringify({ ...execution, ...series }) }, execution);
  assert.equal(restored.partial, true);
  assert.equal(restored.last, 11499000);
  assert.equal(restored.bpm, 101);
});

test("Train page can be destroyed, then reopened on the same boundary without a second vibration", async t => {
  const { app, store, timing, time, pages: [, , live], sequence, refreshes } = await setup(t);
  const { checkSleepingTraining } = await import("../utils/training_cue_worker.js");
  const { readSchedule } = await import("../utils/training_cue_store.js");
  let next = 0;
  const alarms = new Map();
  globalThis.forrefAlarm = {
    set(options) { alarms.set(++next, options); return next; },
    cancel(id) { alarms.delete(id); },
  };
  t.after(() => { delete globalThis.forrefAlarm; delete globalThis.forrefScreenStatus; });
  const session = startTraining(plan, id(941), start);
  assert.ok(store.saveTrainingExecution(session));
  assert.ok(timing.beginTrainingTiming(session, start));
  open(live, { executionId: session.executionId });
  assert.equal(alarms.size, 16);
  live.onHide();
  live.onDestroy();
  assert.equal(refreshes.size, 0);
  assert.equal(readSchedule().alarms.length, 16);
  globalThis.forrefScreenStatus = 2;
  time.now = start + 600000;
  checkSleepingTraining("alarm");
  assert.deepEqual(sequence(), [[250, 250]]);
  app.globalData = { clockEpoch: "e-wake" };
  globalThis.forrefScreenStatus = 1;
  time.now += 100;
  const wake = open(Object.create(Object.getPrototypeOf(live)), { executionId: session.executionId });
  assert.equal(wake._view.step.role, "work");
  assert.deepEqual(sequence(), [[250, 250]]);
  assert.equal(readSchedule().alarms.length, 16);
  emitGesture(GESTURE_LEFT);
  assert.ok(labels().includes("Limited screen-off alerts"));
  click("PAUSE");
  assert.equal(readSchedule(), null);
  click("RESUME");
  assert.ok(readSchedule());
  emitGesture(GESTURE_LEFT);
  click("STOP");
  click("Stop");
  assert.equal(readSchedule(), null);
  assert.equal(refreshes.size, 0);
  globalThis.forrefScreenStatus = 2;
  time.now += 30000;
  assert.equal(checkSleepingTraining("alarm"), null);
  assert.deepEqual(sequence().at(-1), [600]);
});

test("Bip 6 consumes Back without deleting the touch target, even on a duplicate swipe and trailing tap", async t => {
  const { pages: [, , live], store, timing, time, refreshes } = await setup(t);
  const item = startTraining(plan, id(942), start);
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(timing.beginTrainingTiming(item, start));
  open(live, { executionId: item.executionId });
  const original = liveWidgets();
  const dot = original.filter(n => n.type === "button" && n.props.w === 40)[1];
  dot.emit("down");
  assert.ok(emitGesture(GESTURE_LEFT));
  assert.ok(original.every(node => liveWidgets().includes(node)));
  assert.ok(emitGesture(GESTURE_LEFT));
  dot.emit("up");
  dot.props.click_func();
  assert.ok(action("PAUSE"));
  const stale = action("PAUSE");
  time.now = start + 600000;
  live.tick();
  assert.ok(action("PAUSE"));
  assert.equal(live._view.step.role, "work");
  stale();
  assert.ok(emitGesture(GESTURE_RIGHT));
  dot.props.click_func();
  assert.equal(live._sheet, 1);
  assert.equal(store.trainingExecution(item.executionId).pauses.length, 0);
  assert.equal(refreshes.size, 1);
  assert.deepEqual([backs.length, replaces.length, pushes.length], [0, 0, 0]);
});

test("Controls restores swipe after Zepp drops input on hide, consumes transient Back and ignores retired actions", async t => {
  const { pages: [, , live], store, timing, time } = await setup(t);
  const item = startTraining(plan, id(943), start);
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(timing.beginTrainingTiming(item, start));
  open(live, { executionId: item.executionId });
  const dot = liveWidgets().find(n => n.type === "button" && n.props.w === 40);
  live.onHide();
  resetWidgets();
  time.now = 0;
  live.onShow();
  assert.ok(labels().includes("Checking clock…"));
  assert.ok(emitKey(KEY_BACK, KEY_EVENT_CLICK));
  assert.ok(emitGesture(GESTURE_LEFT));
  time.now = start + 2000;
  live.tick();
  dot.props.click_func();
  assert.equal(live._sheet, 1);
  assert.ok(emitGesture(GESTURE_LEFT));
  assert.ok(action("PAUSE"));
  live.onHide();
  live.onShow();
  click("PAUSE");
  click("RESUME");
  assert.ok(emitGesture(GESTURE_LEFT));
  const retired = action("STOP");
  live.onDestroy();
  retired();
  assert.equal(live._confirmEnd, false);
  assert.equal(store.trainingExecution(item.executionId).end, null);
  assert.deepEqual([backs.length, replaces.length, pushes.length], [0, 0, 0]);
});

test("if native group visibility fails, Controls still opens and Stop still requires review", async t => {
  const { pages: [, , live], store, timing } = await setup(t);
  const item = startTraining(plan, id(944), start);
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(timing.beginTrainingTiming(item, start));
  open(live, { executionId: item.executionId });
  assert.ok(emitGesture(GESTURE_LEFT));
  const stale = action("PAUSE");
  const group = liveWidgets().find(n => n.type === "group");
  group.setProperty = () => false;
  assert.ok(emitGesture(GESTURE_RIGHT));
  assert.ok(labels().includes("10:00"));
  assert.equal(action("PAUSE"), undefined);
  assert.ok(emitGesture(GESTURE_LEFT));
  stale();
  assert.ok(action("PAUSE"));
  click("STOP");
  assert.ok(action("Stop"));
  assert.ok(emitKey(KEY_BACK, KEY_EVENT_CLICK));
  assert.ok(action("PAUSE"));
  assert.deepEqual(store.trainingExecution(item.executionId).pauses, []);
  assert.equal(store.trainingExecution(item.executionId).end, null);
  assert.deepEqual([backs.length, replaces.length, pushes.length], [0, 0, 0]);
});

test("Live swipe and left dot open Controls without a timer or new native widgets", async t => {
  const { pages: [, , live], store, timing, time, app, refreshes } = await setup(t);
  Object.assign(app.globalData, { localeTest: "ro-RO", display: "A" });
  const item = startTraining(plan, id(945), start);
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(timing.beginTrainingTiming(item, start));
  open(live, { executionId: item.executionId });
  const dots = () => liveWidgets().filter(n => n.type === "button" && n.props.w === 40);
  const initial = dots();
  const digits = liveWidgets().find(n => n.props.text === "10:00");
  const timerCalls = globalThis.forrefTimerCalls;
  let creations = 0;
  globalThis.forrefRejectWidget = () => { creations++; return true; };
  t.after(() => { delete globalThis.forrefRejectWidget; });
  for (let n = 0; n < 100; n++) {
    time.now += 500;
    if (n % 2) dots()[0].props.click_func();
    else assert.ok(emitGesture(GESTURE_LEFT));
    assert.ok(action("PAUZĂ"));
    assert.ok(action("OPREȘTE"));
    assert.equal(live._sheet, 0);
    const stalePause = action("PAUZĂ");
    time.now += 500;
    if (n % 2) dots()[1].props.click_func();
    else assert.ok(emitGesture(GESTURE_RIGHT));
    assert.equal(live._sheet, 1);
    stalePause();
    assert.equal(action("PAUZĂ"), undefined);
    assert.ok(liveWidgets().includes(digits));
    assert.equal(dots()[0], initial[0]);
    live.tick();
  }
  assert.equal(creations, 0);
  assert.equal(globalThis.forrefTimerCalls, timerCalls);
  assert.equal(refreshes.size, 1);
  assert.equal(digits.props.text, "08:20");
  assert.deepEqual(store.trainingExecution(item.executionId).pauses, []);
  assert.deepEqual([backs.length, replaces.length, pushes.length], [0, 0, 0]);
});

test("Controls remains reachable if native text buttons fail every time", async t => {
  const { pages: [, , live], store, timing } = await setup(t);
  const item = startTraining(plan, id(946), start);
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(timing.beginTrainingTiming(item, start));
  globalThis.forrefRejectWidget = (type, props) => type === "button" && !!props.text;
  t.after(() => { delete globalThis.forrefRejectWidget; });
  open(live, { executionId: item.executionId });
  assert.ok(emitGesture(GESTURE_LEFT));
  assert.ok(labels().includes("PAUSE"));
  assert.ok(labels().includes("STOP"));
  const tap = y => liveWidgets().find(n => n.type === "button" && n.props.h === 64 && n.props.y === y).props.click_func();
  tap(74);
  assert.ok(live._view.paused);
  tap(74);
  assert.equal(live._sheet, 1);
  assert.equal(live._view.paused, false);
  assert.ok(emitGesture(GESTURE_LEFT));
  tap(246 - 64);
  assert.ok(labels().includes("Stop"));
  assert.ok(emitKey(KEY_BACK, KEY_EVENT_CLICK));
  assert.ok(labels().includes("PAUSE"));
  assert.equal(store.trainingExecution(item.executionId).end, null);
});

test("Controls works without a group or the optional alert label, including manual steps", async t => {
  const { pages: [, , live], store, timing, time } = await setup(t);
  const item = startTraining({ ...plan, blocks: [
    { id: id(2), name: "Run", role: "work" }, timed(3, "recovery", "Walk", 30000),
  ] }, id(947), start);
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(timing.beginTrainingTiming(item, start));
  globalThis.forrefRejectWidget = (type, props) => type === "group" || props.text === "Alerts only with screen on";
  t.after(() => { delete globalThis.forrefRejectWidget; });
  open(live, { executionId: item.executionId });
  liveWidgets().find(n => n.type === "button" && n.props.w === 40).props.click_func();
  time.now += 4000;
  click("BLOCK DONE");
  assert.equal(live._view.step.role, "recovery");
  assert.ok(action("PAUSE"));
  assert.ok(action("STOP"));
  assert.ok(emitGesture(GESTURE_RIGHT));
  assert.ok(labels().includes("00:30"));
  assert.ok(emitGesture(GESTURE_LEFT));
  click("PAUSE");
  click("RESUME");
  assert.equal(live._sheet, 1);
  assert.equal(store.trainingExecution(item.executionId).end, null);
  assert.deepEqual([backs.length, replaces.length, pushes.length], [0, 0, 0]);
});

async function openCountdown(t) {
  const { pages: [, , live], store, timing, time, sequence } = await setup(t);
  const item = startTraining({ ...plan, blocks: [timed(2, "work", "Run", 10000)] }, id(948), start);
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(timing.beginTrainingTiming(item, start));
  open(live, { executionId: item.executionId });
  let job;
  t.mock.method(globalThis, "setTimeout", (callback, delay) => {
    job = { callback, delay };
    return 81;
  });
  t.mock.method(globalThis, "clearTimeout", id => { if (id === 81) job.cancelled = true; });
  time.now = start + 5000;
  live.tick();
  assert.equal(job.delay, 2000);
  return { live, time, sequence, job };
}

test("Train starts one native 3-2-1 sequence without waiting for the next screen refresh", async t => {
  const { live, time, sequence, job } = await openCountdown(t);
  assert.equal(live._livePaint.nodes.timer.props.color, 0x333333);
  time.now = start + 7000;
  job.callback();
  assert.equal(live._livePaint.nodes.timer.props.color, 0xffffff);
  assert.deepEqual(sequence(), [[250, 250, 250]]);
  assert.deepEqual(globalThis.forrefVibrationPatterns[0].map(a => a.duration), [250, 750, 250, 750, 250]);
  for (const ms of [8100, 9200, 10000]) {
    time.now = start + ms;
    live.tick();
  }
  assert.deepEqual(sequence(), [[250, 250, 250], [300, 300, 300]]);
});

test("reopening Train recovers the countdown and Pause stops the motor", async t => {
  const { live, time, sequence, job } = await openCountdown(t);
  live.onHide();
  assert.ok(job.cancelled);
  time.now = start + 7200;
  job.callback();
  assert.deepEqual(sequence(), []);
  live.onShow();
  assert.deepEqual(sequence(), [[250, 250, 250]]);
  const stop = t.mock.method(Vibrator.prototype, "stop");
  emitGesture(GESTURE_LEFT);
  click("PAUSE");
  assert.equal(stop.mock.callCount(), 1);
  time.now += 2000;
  live.tick();
  assert.deepEqual(sequence(), [[250, 250, 250], [150]]);
  live.onDestroy();
});

test("pausing before 3-2-1 invalidates even a queued callback", async t => {
  const { live, time, sequence, job } = await openCountdown(t);
  emitGesture(GESTURE_LEFT);
  click("PAUSE");
  assert.ok(job.cancelled);
  time.now = start + 7000;
  job.callback();
  assert.deepEqual(sequence(), [[150]]);
  live.onDestroy();
});

test("only the pinned warm-up leaves Train, updates stay bound to the verified match", async t => {
  const { store } = await setup(t);
  const { syncTraining } = await import("../utils/training_sync.js");
  const { readWarmup } = await import("../utils/match_warmup.js");
  pair();
  const match = id(401), other = id(402);
  const workout = parseTrainingPlan({ ...plan, planId: id(15) });
  const first = parseTrainingPlan({ ...plan, name: "Încălzire" });
  const newer = parseTrainingPlan({ ...first, revision: 2 });
  const hash = trainingHash(first);
  assert.ok(store.saveTrainingPlan(first));
  assert.ok(store.saveTrainingPlan(workout));
  let pinned = first, downloads = 0, wrong = false, firstPull = true;
  const ask = async (method, params) => {
    const reply = { ok: true, requestId: params.requestId };
    if (method === TRAINING_STORED) {
      firstPull = false;
      return { ...reply, stored: true, planId: plan.planId, revision: 1, planHash: hash };
    }
    assert.equal(method, TRAINING_PULL);
    if (params.warmupMatchId) {
      downloads++;
      return { ...reply, warmupMatchId: wrong ? other : match, planHash: params.planHash, plans: [pinned] };
    }
    assert.deepEqual(params.warmupMatches, [match, other]);
    return { ...reply, plans: firstPull ? [first] : [], hashes: firstPull ? [hash] : [],
      warmups: { [match]: pinned && trainingHash(pinned), [other]: null } };
  };
  const sync = () => syncTraining(ask, () => true, [match, other]);
  assert.ok((await sync()).ok);
  assert.deepEqual(store.trainingPlans().items, [workout]);
  assert.deepEqual(readWarmup(match, scope).plan, first);
  assert.equal(readWarmup(other, scope).absent, true);
  assert.equal(readWarmup(match, { ...scope, phoneInstallationId: id(99) }), null);
  assert.ok((await sync()).ok);
  assert.equal(downloads, 1);
  assert.ok(store.saveTrainingPlan(newer));
  assert.ok((await sync()).ok);
  assert.deepEqual(store.trainingPlan(plan.planId), newer);
  wrong = true;
  pinned = newer;
  assert.equal((await sync()).ok, false);
  assert.deepEqual(readWarmup(match, scope).plan, first);
  wrong = false;
  assert.ok((await sync()).ok);
  assert.deepEqual(readWarmup(match, scope).plan, newer);
  assert.deepEqual(store.trainingPlans().items, [workout]);
  pinned = null;
  assert.ok((await sync()).ok);
  assert.equal(readWarmup(match, scope).absent, true);
});

test("offline match preview, live, resume and finish never expose the warm-up in Train", async t => {
  const { pages: [list, preview, live], store, time, display } = await setup(t);
  const { storeWarmup } = await import("../utils/match_warmup.js");
  const warmup = { matchId: id(550), watchInstallationId: scope.watchInstallationId,
    phoneInstallationId: scope.phoneInstallationId };
  const saved = parseTrainingPlan(plan);
  assert.ok(storeWarmup(warmup.matchId, scope, saved, trainingHash(saved)));
  const params = { planId: plan.planId, warmup };
  open(preview, params);
  assert.ok(labels().includes("27:00"));
  assert.ok(labels().includes("Intervals · 12 ×"));
  click("START");
  const { executionId } = JSON.parse(replaces[0].params);
  assert.deepEqual(store.trainingExecution(executionId).warmup, warmup);
  open(list);
  assert.ok(!labels().includes(plan.name));
  open(Object.create(specs[1]), params);
  click("Resume");
  assert.equal(JSON.parse(replaces[1].params).executionId, executionId);
  open(live, { executionId });
  emitGesture(GESTURE_LEFT);
  assert.equal(live._sheet, 1);
  emitGesture(GESTURE_RIGHT);
  assert.equal(live._sheet, 0);
  time.now += 4000;
  click("PAUSE");
  click("RESUME");
  time.now += 27 * 60000;
  live.tick();
  assert.equal(store.trainingExecution(executionId).end.reason, "completed");
  assert.deepEqual(display, [], "a match warm-up must retain normal Zepp display behavior");
  assert.deepEqual(store.trainingExecution(executionId).warmup, warmup);
  assert.equal(replaces.length, 2);
  open(Object.create(specs[0]));
  assert.ok(!labels().includes(plan.name));
  open(Object.create(specs[1]), params);
  assert.equal(action("START"), undefined);
  // A standalone sync cannot deliver this recording or replace its plan.
  pair();
  const { syncTraining } = await import("../utils/training_sync.js");
  const { readWarmup } = await import("../utils/match_warmup.js");
  const calls = [];
  const result = await syncTraining((method, params) => {
    calls.push(method);
    return { ok: true, requestId: params.requestId, warmups: { [warmup.matchId]: null }, plans: [], hashes: [] };
  }, () => true, [warmup.matchId]);
  assert.deepEqual(calls, [TRAINING_PULL]);
  assert.equal(result.ok, false);
  assert.deepEqual(readWarmup(warmup.matchId, scope).plan, saved);
  assert.deepEqual(store.trainingExecution(executionId).warmup, warmup);
});

test("150 train live consumes the service track through two sleeps and automatic completion", async t => {
  const { store, timing, time, pages: [, , live] } = await setup(t);
  const { readSchedule } = await import("../utils/training_cue_store.js");
  const { backgroundGps } = await import("../utils/training_gps.js");
  let notify;
  t.mock.method(Geolocation.prototype, "getStatus", () => "A");
  t.mock.method(Geolocation.prototype, "getLatitude", () => 44 + (time.now - start) / 40000000);
  t.mock.method(Geolocation.prototype, "getLongitude", () => 26);
  t.mock.method(Geolocation.prototype, "onChange", fn => { notify = fn; });
  const item = startTraining({ ...plan,blocks:[timed(902,"work","Easy",120000)] }, id(988), start);
  assert.ok(timing.beginTrainingTiming(item, start));
  assert.ok(store.saveTrainingExecution(item));
  open(live, { executionId: item.executionId });
  const stop = backgroundGps({
    readSchedule, trainingExecution: store.trainingExecution, Geolocation, getSettings: () => ({screen:{status:2}}),
  });
  for (let i=0;i<2;i++) {
    live.onHide();
    for(let n=0;n<30;n++) { time.now+=2000; notify(); }
    live.onShow();
  }
  stop();
  const outcome = store.prepareTrainingResult(store.trainingExecution(item.executionId));
  assert.ok(outcome);
  const {track, metrics} = outcome.payload;
  assert.equal(outcome.payload.motionV1.length, 59 * 12);
  assert.equal(outcome.payload.motionPartial, false);
  assert.equal(track.length,60);
  assert.equal(track[0][0],0);
  assert.equal(track.at(-1)[0],118000);
  assert.ok(track.every(p=>p!=null));
  assert.equal(metrics.trackPoints,60);
  assert.ok(metrics.distanceMeters > 300 && metrics.distanceMeters < 340);
});

async function openDisplay(t, round = false, blocks = [timed(2, "work", "Run", 120000)]) {
  const state = await setup(t, round);
  const { pages: [, , live], store, timing, time } = state;
  const item = startTraining({ ...plan, blocks }, id(156), start);
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(timing.beginTrainingTiming(item, start));
  open(live, { executionId: item.executionId });
  const tick = ms => { time.now = start + ms; live.tick(); };
  return { ...state, live, tick, item, timer: () => live._livePaint.nodes.timer };
}

const holdDisplay = [["page", 60000], ["wrist", 60000]];
const releaseDisplay = [["resetWrist", undefined], ["resetPage", undefined]];

for (const round of [false, true]) test("156 Train dims in place, lift and first touch restore the original controls, round=" + round, async t => {
  const { live, tick, timer, display, refreshes } = await openDisplay(t, round);
  const initial = liveWidgets();
  const clock = timer();
  const heart = initial.find(n => n.props.src === "ui/train-heart.png");
  const frame = () => trainFrame().map(n => [n.x, n.y, n.w, n.h, n.text_size, n.font]);
  const geometry = frame();
  assert.deepEqual(display, holdDisplay);
  tick(4999);
  assert.equal(clock.props.color, 0xffffff);
  tick(5000);
  assert.equal(clock.props.color, 0x333333);
  assert.equal(heart.props.alpha, 51);
  assert.deepEqual(frame(), geometry);
  assert.equal(clock.props.text, "01:55");
  emitWrist({ type: 0, motion: WRIST_MOTION_LIFT });
  emitWrist({ type: 3, motion: WRIST_MOTION_LIFT + 1 });
  assert.equal(clock.props.color, 0x333333);
  emitWrist({ type: 3, motion: WRIST_MOTION_LIFT });
  assert.equal(clock.props.color, 0xffffff);
  assert.equal(heart.props.alpha, 255);
  tick(10000);
  assert.equal(clock.props.color, 0x333333);
  clock.emit("down");
  assert.equal(clock.props.color, 0xffffff);
  tick(15000);
  assert.equal(clock.props.color, 0x333333);
  initial.find(n => n.type === "fill" && n.props.color === 0).emit("down");
  assert.equal(clock.props.color, 0xffffff);
  tick(20000);
  assert.equal(clock.props.color, 0x333333);
  assert.ok(emitGesture(GESTURE_LEFT));
  assert.equal(clock.props.color, 0xffffff);
  assert.equal(live._sheet, 0);
  assert.ok(initial.every(node => liveWidgets().includes(node)));
  const pause = liveWidgets().find(n => n.props.text === "PAUSE");
  tick(25000);
  assert.equal(pause.props.color, 0x333333);
  pause.emit("down");
  assert.equal(pause.props.color, 0x3fc3be);
  pause.emit("up");
  assert.equal(pause.props.color, 0xffffff);
  pause.props.click_func();
  assert.equal(live._view.paused, true);
  assert.deepEqual(display, [...holdDisplay, ...releaseDisplay]);
  tick(45000);
  assert.equal(timer().props.color, 0xffffff);
  click("RESUME");
  assert.equal(live._sheet, 1);
  assert.equal(timer().props.color, 0xffffff);
  assert.deepEqual(display.slice(-2), holdDisplay);
  tick(50000);
  assert.equal(timer().props.color, 0x333333);
  assert.equal(refreshes.size, 1);
  const dot = liveWidgets().find(n => n.type === "button" && n.props.w === 40);
  dot.emit("down");
  assert.equal(timer().props.color, 0xffffff);
  dot.emit("up");
  dot.props.click_func();
  click("STOP");
  tick(56000);
  assert.equal(liveWidgets().find(n => n.props.text === "Stop").props.color, 0xffffff);
  click("Stop");
  live.onDestroy();
  assert.equal(refreshes.size, 0);
  assert.deepEqual(display, [...holdDisplay, ...releaseDisplay, ...holdDisplay, ...releaseDisplay]);
});

test("156 Train lights the countdown, the next phase and manual stages independently of the clock", async t => {
  const { live, tick, timer } = await openDisplay(t, false, [
    timed(2, "work", "Run", 12000), timed(3, "recovery", "Walk", 10000),
    { id: id(4), role: "work", name: "Open" },
  ]);
  for (const [ms, lit] of [[5000, false], [8999, false], [9000, true], [12000, true], [16999, true],
    [17000, false], [19000, true], [22000, true], [27000, false]]) {
    tick(ms);
    assert.equal(timer().props.color, lit ? 0xffffff : 0x333333, String(ms));
  }
  assert.equal(timer().props.text, "00:05");
  live.onDestroy();
});

test("156 Train releases both display settings on hide, time fault and teardown", async t => {
  const { live, tick, display, time, timer } = await openDisplay(t);
  tick(30000);
  assert.deepEqual(display, [...holdDisplay, ...holdDisplay]);
  live.onHide();
  assert.deepEqual(display.slice(-2), releaseDisplay);
  emitWrist({ type: 3, motion: WRIST_MOTION_LIFT });
  time.now += 20000;
  live.onShow();
  assert.deepEqual(display.slice(-2), holdDisplay);
  assert.equal(timer().props.color, 0xffffff);
  tick(55000);
  assert.equal(timer().props.color, 0x333333);
  tick(54000);
  assert.equal(live._view, null);
  assert.deepEqual(display.slice(-2), releaseDisplay);
  live.onDestroy();
  assert.equal(display.length, 10);
});

test("156 changing GPS status while dim keeps the new widgets dim until a lift", async t => {
  let valid = false;
  t.mock.method(Geolocation.prototype, "getStatus", () => valid ? "A" : "V");
  t.mock.method(Geolocation.prototype, "getLatitude", () => 44);
  t.mock.method(Geolocation.prototype, "getLongitude", () => 26);
  const { live, tick, timer, display } = await openDisplay(t);
  tick(5000);
  const old = timer();
  valid = true;
  tick(6000);
  assert.notEqual(timer(), old);
  assert.equal(timer().props.color, 0x333333);
  const gps = liveWidgets().find(n => n.props.src === "ui/train-gps-ok.png");
  assert.equal(gps.props.alpha, 51);
  emitWrist({ type: 3, motion: WRIST_MOTION_LIFT });
  assert.equal(timer().props.color, 0xffffff);
  assert.equal(gps.props.alpha, 255);
  live.onDestroy();
  assert.deepEqual(display, [...holdDisplay, ...releaseDisplay]);
});

test("156 unavailable display overrides cannot block cues, controls or completion", async t => {
  const { pages: [, , live], store, timing, time, sequence } = await setup(t);
  globalThis.forrefDisplayCall = name => {
    if (name === "page") throw new Error("display unavailable");
    return 1;
  };
  const item = startTraining({ ...plan, blocks: [timed(2, "work", "Run", 10000)] }, id(156), start);
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(timing.beginTrainingTiming(item, start));
  open(live, { executionId: item.executionId });
  assert.ok(emitGesture(GESTURE_LEFT));
  assert.ok(action("PAUSE"));
  time.now += 7000;
  live.tick();
  time.now += 3000;
  live.tick();
  assert.deepEqual(sequence(), [[250, 250, 250], [300, 300, 300]]);
  assert.equal(store.trainingExecution(item.executionId).end.reason, "completed");
});

test("156 Train samples through 15 minutes of dim display, preserving a real GNSS outage", async t => {
  const { pages: [, , live], store, timing, time, display, refreshes } = await setup(t);
  const item = startTraining({ ...plan, blocks: [timed(2, "work", "Run", 900000)] }, id(156), start);
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(timing.beginTrainingTiming(item, start));
  const seconds = () => (time.now - start) / 1000;
  t.mock.method(Geolocation.prototype, "getStatus", () => seconds() > 400 && seconds() < 420 ? "V" : "A");
  t.mock.method(Geolocation.prototype, "getLatitude", () => 44 + 2.5 * seconds() / 111195);
  t.mock.method(Geolocation.prototype, "getLongitude", () => 26);
  t.mock.method(HeartRate.prototype, "getCurrent", () => 132 + seconds() % 10);
  open(live, { executionId: item.executionId });
  const refresh = Array.from(refreshes.values())[0];
  for (let second = 1; second <= 900; second++) {
    time.now += 1000;
    refresh.callback();
    if (second % 60 === 0 && second < 900) {
      assert.equal(live._livePaint.nodes.timer.props.color, 0x333333);
      emitWrist({ type: 3, motion: WRIST_MOTION_LIFT });
    }
  }
  const { payload } = store.prepareTrainingResult(store.trainingExecution(item.executionId));
  assert.equal(payload.metrics.hrSamples, 900);
  assert.equal(payload.metrics.trackPoints, 441);
  assert.equal(payload.track.filter(row => row === null).length, 1);
  const gap = payload.track.indexOf(null);
  assert.deepEqual([payload.track[gap - 1][0], payload.track[gap + 1][0]], [400000, 420000]);
  assert.equal(payload.metrics.distanceMeters, 2195);
  assert.equal(display.filter(([name]) => name === "page").length, 30);
  assert.deepEqual(display.slice(-2), releaseDisplay);
  assert.equal(refreshes.size, 0);
});

test("159 automatic finish, full sensor transfer and verified reopen with Zepp options-only state", async t => {
  const { pages: [list, , live, done], store, timing, time, app, refreshes } = await setup(t);
  pair();
  app._options = { globalData: app.globalData };
  delete app.globalData;
  const item = startTraining({ ...plan, name: "Alergare ușoară", blocks: [timed(2, "work", "Efort", 900000)] }, id(159), start);
  const executionId = item.executionId;
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(timing.beginTrainingTiming(item, start));
  t.mock.method(Geolocation.prototype, "getStatus", () => "A");
  t.mock.method(Geolocation.prototype, "getLatitude", () => 44 + 2.5 * (time.now - start) / 111195000);
  t.mock.method(Geolocation.prototype, "getLongitude", () => 26);
  t.mock.method(HeartRate.prototype, "getCurrent", () => 120 + ((time.now - start) / 1000) % 8);
  open(live, { executionId });
  const refresh = Array.from(refreshes.values())[0];
  for (let second = 1; second <= 900; second++) {
    time.now += 1000;
    refresh.callback();
  }
  assert.equal(live._points, null);
  assert.equal(live._series, null);
  assert.equal(replaces.at(-1).url, "page/gt/train-done/index.page");
  live.onDestroy();
  const closed = store.trainingExecution(executionId);
  assert.deepEqual(closed.end, { atUtc: start + 900000, reason: "completed" });
  const expected = store.prepareTrainingResult(closed);
  assert.ok(expected.payload.track.length > 400 && expected.payload.motionV1.length > 4000);
  assert.equal(expected.payload.pulseV1.length, 3600);
  const received = [];
  const deadlines = [];
  globalThis.testAppPlugin = () => ({
    onCreate() {
      this.globalData.messaging = {
        onCall() {}, disConnect() {},
        request({ params }, { timeout }) {
          const { requestId, execution } = params;
          deadlines.push(timeout);
          received.push(execution);
          if (process.env.FORREF_TRAIN_PROOF_DIR) {
            writeSnapshot(process.env.FORREF_TRAIN_PROOF_DIR + "/train159-" + received.length + ".json", JSON.stringify(params));
          }
          return { ok: true, synced: true, requestId: received.length === 1 ? "lost" : requestId,
            executionId, planHash: item.planHash, disposition: received.length === 1 ? "received" : "duplicate" };
        },
      };
    },
  });
  open(done, JSON.parse(replaces.at(-1).params));
  assert.ok(labels().includes("Training ended"));
  click("Sync");
  await new Promise(setImmediate);
  assert.equal(action("Delete"), undefined);
  assert.equal(store.trainingResultSummary(executionId).delivered, "absent");
  click("Check status");
  await new Promise(setImmediate);
  assert.deepEqual(received, [expected.payload, expected.payload]);
  assert.ok(deadlines.every(ms => ms > 8000 && ms <= 60000));
  assert.ok(labels().includes("SAVED ON PHONE"));
  done.onDestroy();
  open(list);
  click(item.planName);
  assert.deepEqual(app._options.globalData.trainPending.value, { summary: { reason: "completed", delivered: "verified" } });
  list.onHide();
  const again = Object.create(specs[3]);
  open(again, JSON.parse(pushes.at(-1).params));
  assert.ok(labels().includes("SAVED ON PHONE"));
  assert.equal(typeof action("Delete"), "function");
  assert.deepEqual(store.prepareTrainingResult(store.trainingExecution(executionId)), expected);
  again.onDestroy();
  list.onDestroy();
});

test("159 near-limit plan retains runtime metrics and a terminal timestamp beyond 16k", async t => {
  const { store } = await setup(t);
  const expanded = { ...plan, name: "Alergare", blocks: [
    { id: id(2), name: "Set", role: "repeat", repetitions: 26,
      blocks: [3, 4, 5, 6].map(n => timed(n, "work", "Alergări", 5000)) },
  ] };
  expanded.blocks[0].blocks[0].name = "Alerg";
  const item = startTraining(expanded, id(160), start);
  const end = endTraining(item, start + 520000, "completed");
  assert.ok(JSON.stringify(end).length <= 16000, "admitted before sensor observations");
  const measured = { ...end, metrics: { hrSamples: 520, hrSum: 62400, hrMax: 120, distanceMeters: 0,
    maxSpeedMps: null, trackPoints: 0, trackTruncated: false } };
  assert.ok(JSON.stringify(measured).length > 16000);
  assert.ok(store.saveTrainingExecution(measured));
  assert.deepEqual(store.prepareTrainingResult(store.trainingExecution(item.executionId)).payload, measured);
});

test("159 transient final write and unavailable files retry without a false receipt or lost data", async t => {
  const { pages: [, , live, done], time, store, timing } = await setup(t);
  pair();
  const item = startTraining({ ...plan, blocks: [timed(2, "work", "Run", 30000)] }, id(161), start);
  const { executionId } = item;
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(timing.beginTrainingTiming(item, start));
  open(live, { executionId });
  setWriteFailure("data://forref_training_exec." + executionId + ".json");
  time.now += 30000;
  live.tick();
  assert.ok(!store.trainingExecution(executionId).end);
  assert.equal(replaces.length, 0);
  setWriteFailure(null);
  time.now += 1000;
  live.tick();
  assert.deepEqual(store.trainingExecution(executionId).end, { atUtc: start + 30000, reason: "completed" });
  live.onDestroy();
  const receipt = "data://forref_training_delivered." + executionId + ".json";
  writeFileSync({ path: receipt, data: "{torn" });
  open(done, { executionId });
  assert.equal(action("Delete"), undefined);
  assert.equal(action("Sync"), undefined);
  rmSync({ path: receipt });
  click("Check status");
  const pulse = "data://forref_training_pulse." + executionId + ".json";
  writeFileSync({ path: pulse, data: "{torn" });
  click("Sync");
  await new Promise(setImmediate);
  assert.ok(labels().includes("Storage unavailable"));
  assert.equal(typeof action("Retry sync"), "function");
  assert.equal(action("Delete"), undefined);
  assert.equal(platformFile(pulse), "{torn");
  assert.ok(store.trainingExecution(executionId).end);
  assert.equal(platformFile(receipt), null);
  done.onDestroy();
});

test("159 superseded BLE visit never acknowledges the old job or locks its retry button", async t => {
  const { pages: [, , , done], store, app } = await setup(t);
  pair();
  const executionId = id(162);
  const closed = endTraining(startTraining(plan, executionId, start), start + 500, "ended-early");
  assert.ok(store.saveTrainingExecution(closed));
  open(done, { executionId });
  globalThis.testAppPlugin = () => ({
    onCreate() {
      this.globalData.messaging = {
        onCall() {}, disConnect() {},
        request({ params }) {
          app.globalData.linkVisit++;
          return { ok: true, synced: true, requestId: params.requestId, executionId,
            planHash: closed.planHash, disposition: "received" };
        },
      };
    },
  });
  click("Sync");
  await new Promise(setImmediate);
  assert.ok(labels().includes("Transfer interrupted"));
  assert.equal(typeof action("Retry sync"), "function");
  assert.equal(action("Delete"), undefined);
  assert.equal(store.trainingResultSummary(executionId).delivered, "absent");
  done.onDestroy();
});

test("159 UTF-8 read limits agree for watch labels and a changed result cannot reuse the recorded hashes", async t => {
  const { utf8Length, utf8Bytes } = await import("../utils/sha256_hex.js");
  for (const name of ["Sprint", "Alergare ușoară", "走る", "🏃‍♂️", "\ud800"]) {
    assert.equal(utf8Length(name), utf8Bytes(name).length);
  }
  const { store } = await setup(t);
  const item = endTraining(startTraining(plan, id(163), start), start + 1000, "ended-early");
  assert.ok(store.saveTrainingExecution(item));
  assert.ok(store.saveTrainingTrack(item.executionId, [[500, 44, 26]]));
  const result = store.prepareTrainingResult(item);
  result.payload.track[0][1] = 45;
  assert.equal(store.retainTrainingDelivery(result), false);
  assert.equal(store.confirmTrainingCleanup(result), false);
  assert.equal(store.trainingResultSummary(item.executionId).delivered, "absent");
  assert.deepEqual(store.trainingTrack(item.executionId).points, [[500, 44, 26]]);
});

test("159 RO reopening a saved session tolerates a transient read and never publishes a hidden result", async t => {
  const { pages: [, , , done], app, store } = await setup(t);
  Object.assign(app.globalData, { display: "A", localeTest: "ro-RO" });
  const executionId = id(164);
  const closed = endTraining(startTraining(plan, executionId, start), start + 1620000, "completed");
  assert.ok(store.saveTrainingExecution(closed));
  const path = "data://forref_training_exec." + executionId + ".json";
  const original = platformFile(path);
  const writes = fileWriteCount();
  t.after(() => {
    delete globalThis.forrefDeferTimers;
    delete globalThis.forrefDeferredTimer;
    done.onDestroy();
  });
  failNextRead(path);
  globalThis.forrefDeferTimers = true;
  open(done, { executionId });
  globalThis.forrefDeferredTimer();
  const late = globalThis.forrefDeferredTimer;
  assert.ok(!labels().includes("Recuperare necesară"));
  done.onHide();
  late();
  assert.ok(!action("Sincronizează"));
  delete globalThis.forrefDeferTimers;
  failNextRead(path);
  done.onShow();
  assert.ok(labels().includes("Antrenament încheiat"));
  assert.equal(typeof action("Sincronizează"), "function");
  assert.ok(!labels().includes("Recuperare necesară"));
  assert.equal(fileWriteCount(), writes);
  assert.equal(platformFile(path), original);
});
