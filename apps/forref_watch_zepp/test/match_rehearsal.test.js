import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { register } from "node:module";
import test from "node:test";
import { canonicalAssignmentEnvelopeV2, parseAssignmentEnvelopeV2 } from "../utils/assignment_envelope.js";
import { createDeviceAssociation } from "../utils/device_association.js";
import { durablePath, PAIR_VISUAL_STAGE_FILE, readDurableInstallation } from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { buildMatchDocumentV1 } from "../utils/match_document_v1.js";
import { matchIndexName, readIndexRow, storeIndexRow } from "../utils/match_index.js";
import { segmentName, SEGMENT_SIZE } from "../utils/rehearsal_segments.js";
import { storeMatchPresentation } from "../utils/match_presentation.js";
import { createMatchRehearsal, rehearsalActions, rehearsalBreakFace, rehearsalClockStage, rehearsalFace } from "../utils/match_rehearsal.js";
import { installMatchTelemetry } from "../utils/telemetry.js";
import { createReceivedMatchDocuments } from "../utils/received_match_documents.js";
import { disciplineReasons, PARTICIPANT, RED, REHEARSAL_LAW12_VERSION, TEAM_OFFICIAL, YELLOW } from "../utils/rehearsal_discipline.js";
import { sha256Hex } from "../utils/sha256_hex.js";
import * as fs from "./platform/fs_backend.js";
import { VIBRATOR_SCENE_SHORT_STRONG, Vibrator, backs, emitGesture, emitKey, GESTURE_LEFT, GESTURE_RIGHT, KEY_BACK, KEY_EVENT_CLICK, KEY_EVENT_LONG_PRESS, KEY_SHORTCUT, liveWidgets, pushes, replaces, resetWidgets } from "./platform/zos_bundle.js";
import { installVoiceHost } from "../utils/voice_capture.js";

const canonical = JSON.parse(readFileSync(new URL("./fixtures/mm_02_verified_empty_score.json", import.meta.url))).assignmentCanonical;
const { recipientInstallationId: watch, homeTeamId, awayTeamId } = parseAssignmentEnvelopeV2(canonical, true).document;
const phone = "11111111-1111-4111-8111-111111111111";
const docs = createReceivedMatchDocuments(fs);
const t0 = 1700000000000;
const min = 60000;
const file = (matchId, seq) => durablePath(`forref_rehearsal_v1.${matchId}.${String(seq).padStart(3, "0")}.json`);
const write = (path, data) => fs.writeFileSync({ path, data });

function received(digit, duration = 30, homeName = "Știința", awayName = "Oaspeți", participants) {
  const matchId = `${digit.repeat(8)}-${digit.repeat(4)}-4${digit.repeat(3)}-8${digit.repeat(3)}-${digit.repeat(12)}`;
  const header = { ...parseAssignmentEnvelopeV2(canonical, true).document, matchId, halfDurationMs: duration * min,
    homeName, awayName, ...(participants ? { participants } : {}) };
  const document = buildMatchDocumentV1(canonicalAssignmentEnvelopeV2(header));
  assert.ok(docs.retain({ matchId, document, phoneInstallationId: phone, watchInstallationId: watch }));
  return matchId;
}

function start() {
  fs.resetPlatformFiles();
  write(durablePath(INSTALLATION_FILE), watch);
  return received("a");
}

const store = (files = fs) => createMatchRehearsal({
  fs: files, documents: docs, installation: () => readDurableInstallation(files),
});

test("received C30 rehearsal survives pauses, both halves, explicit Finish and a fresh reader", () => {
  const id = start();
  const other = received("b", 35);
  const legacy = durablePath(PAIR_VISUAL_STAGE_FILE);
  write(legacy, "leave old bytes");
  fs.setOpenOverride(() => assert.fail("no descriptor or official writer"));
  const s = store();
  let state = s.load(id);
  const act = (action, at, team) => {
    state = s.perform(id, state, action, at, team, undefined, action === "GOAL" ? { shirtNumber: 5 } : {});
    assert.ok(state.ok, `${action}: ${state.reason}`);
  };
  assert.equal(s.perform(id, state, "FINISH", t0).reason, "action");
  assert.equal(s.perform(id, state, "START_GAME", t0).reason, "action");
  assert.equal(s.perform(id, state, "KICK_OFF", t0).reason, "action");
  assert.equal(s.perform(id, state, "GOAL", t0, homeTeamId, undefined, { shirtNumber: 5 }).reason, "action");
  assert.equal(s.perform(id, state, "SELECT_KICKOFF", t0, "wrong-team").reason, "action");
  const stale = state;
  act("SELECT_KICKOFF", t0 - 10 * min, awayTeamId);
  state = store().load(id);
  assert.equal(state.current.kickoffTeamId, awayTeamId);
  assert.equal(s.perform(id, state, "SELECT_KICKOFF", t0, homeTeamId).reason, "action");
  assert.equal(rehearsalFace(state.current, t0 - min), "00:00");
  act("START_GAME", t0);
  assert.equal(s.perform(id, stale, "START_GAME", t0).reason, "stale");
  assert.deepEqual([state.current.home, state.current.away, rehearsalFace(state.current, t0)], [0, 0, "00:00"]);
  assert.equal(rehearsalFace(state.current, t0 + 31 * min), "30 + 01:00");
  assert.equal(rehearsalFace(state.current, t0 - 1), null);
  assert.equal(s.perform(id, state, "GOAL", t0 + min, "not-a-team", undefined, { shirtNumber: 5 }).reason, "action");
  act("GOAL", t0 + min, homeTeamId);
  act("PAUSE", t0 + 10 * min);
  assert.equal(rehearsalFace(state.current, t0 + 11 * min), "10:00");
  act("RESUME", t0 + 11 * min);
  act("END_FIRST_HALF", t0 + 31 * min);
  assert.equal(store().load(id).current.clock.phase, "HALF_TIME");
  act("START_SECOND_HALF", t0 + 40 * min);
  assert.equal(rehearsalFace(state.current, t0 + 40 * min), "30:00");
  act("GOAL", t0 + 41 * min, awayTeamId);
  act("FULL_TIME", t0 + 71 * min);
  assert.equal(store().load(id).current.finished, false);
  act("FINISH", t0 + 72 * min);
  const reopened = store().load(id);
  assert.deepEqual([reopened.current.home, reopened.current.away, reopened.current.finished], [1, 1, true]);
  assert.equal(rehearsalFace(reopened.current, t0 + 76 * min), "60 + 01:00");
  assert.equal(s.perform(id, reopened, "GOAL", t0 + 74 * min, homeTeamId, undefined, { shirtNumber: 5 }).reason, "action");
  assert.equal(store().load(other).current.clock.phase, "READY");
  assert.equal(fs.platformFile(legacy), "leave old bytes");
  assert.ok(fs.platformPaths().every((path) => /forref_rehearsal_v1|forref_received_document_v1/.test(path) ||
    path === legacy || path === durablePath(INSTALLATION_FILE)));
});

test("torn or altered entries and gaps never appear as an empty or valid rehearsal", () => {
  const id = start();
  const s = store();
  const ready = s.perform(id, s.load(id), "SELECT_KICKOFF", t0 - 1, homeTeamId);
  const live = s.perform(id, ready, "START_GAME", t0);
  assert.ok(live.ok);
  const shortWrite = store({ ...fs, writeFileSync(request) { write(request.path, request.data.slice(0, -1)); } });
  assert.equal(shortWrite.perform(id, live, "GOAL", t0 + 1, homeTeamId, undefined, { shirtNumber: 5 }).reason, "storage");
  assert.equal(store().load(id).reason, "storage");
  const torn = fs.platformFile(file(id, 3));
  assert.equal(s.perform(id, live, "PAUSE", t0 + 1).reason, "storage");
  assert.equal(fs.platformFile(file(id, 3)), torn);
  fs.rmSync({ path: file(id, 3) });
  const paused = s.perform(id, live, "PAUSE", t0 + 1);
  assert.ok(paused.ok);
  const finalEntry = fs.platformFile(file(id, 3));
  assert.ok(s.load(id).ok);
  write(file(id, 3), finalEntry.replace(String(t0 + 1), String(t0 + 2)));
  assert.equal(store().load(id).reason, "storage");
  write(file(id, 3), finalEntry);
  fs.rmSync({ path: file(id, 1) });
  assert.equal(store().load(id).reason, "storage");
  assert.equal(s.load(id).reason, "storage", "cached hashes cannot hide replaced bytes");
});

test("legacy KICK_OFF entries reopen played history without a new toss or score reset", () => {
  const id = start();
  const s = store();
  const documentHash = s.load(id).binding.documentHash;
  const old = JSON.stringify({
    schema: "forref.rehearsal-step.v1", matchId: id, watchId: watch, documentHash,
    seq: 1, previous: documentHash, action: "KICK_OFF", at: t0, team: null,
  });
  const bytes = old.slice(0, -1) + ',"digest":"' + sha256Hex(old) + '"}';
  write(file(id, 1), bytes);
  const live = s.load(id);
  assert.equal(live.current.clock.phase, "FIRST_HALF_RUNNING");
  assert.ok(s.perform(id, live, "GOAL", t0 + min, awayTeamId, undefined, { shirtNumber: 5 }).ok);
  const reopened = store().load(id);
  assert.deepEqual([reopened.current.home, reopened.current.away], [0, 1]);
  assert.equal(s.perform(id, reopened, "SELECT_KICKOFF", t0 + min, homeTeamId).reason, "action");
  assert.equal(fs.platformFile(file(id, 1)), bytes);
});

register(new URL("./platform/zos_hooks.js", import.meta.url));

const { matchWarmup } = await import("../utils/training_sync.js");
let pages;
async function loadPages() {
  if (!pages) {
    pages = [];
    globalThis.Page = (spec) => pages.push(spec);
    await import("../page/gt/select/index.page.js");
    await import("../page/gt/match-rehearsal/index.page.js");
    await import("../page/gt/match-entry/index.page.js");
  }
  resetWidgets();
  pushes.splice(0, pushes.length);
  replaces.length = 0;
  return pages;
}

function passEntry() {
  const request = replaces.at(-1);
  assert.equal(request.url, "page/gt/match-entry/index.page");
  const entry = Object.create(pages[2]);
  entry.onInit(request.params);
  entry.build();
  if (globalThis.forrefDeferTimers) {
    const run = globalThis.forrefDeferredTimer;
    globalThis.forrefDeferredTimer = null;
    run();
  }
  entry.onDestroy();
  return replaces.at(-1);
}

const app = { globalData: { matchWarmup } };
globalThis.getApp = () => app;

const labels = () => liveWidgets().map(({ props }) => props?.text);
function callback(label) {
  const nodes = liveWidgets();
  const direct = nodes.find(({ props }) => props?.text === label && props?.click_func);
  if (direct) return direct.props.click_func;
  const icon = { SUBS: "sub", GOAL: "goal", "YELLOW CARD": "yellow", "RED CARD": "red", "CARTONAȘ ROȘU": "red" }[label];
  const match = nodes.findLast(({ props }) => props?.text === label ||
    (icon && props?.src === "ui/master-event-" + icon + ".png"));
  const covers = (widget) => {
    if (!match || !widget.props?.click_func) return false;
    const { x, y, w, h } = match.props;
    const hit = widget.props;
    return x + w / 2 >= hit.x && x + w / 2 < hit.x + hit.w &&
      y + h / 2 >= hit.y && y + h / 2 < hit.y + hit.h;
  };
  const container = nodes.find(({ children }) => children?.includes(match));
  const children = new Set(nodes.flatMap(node => node.children || []));
  const widget = (container?.children || nodes.filter(node => !children.has(node))).find(covers);
  if (widget) return widget.props.click_func;
  if (label === "BACK" || label === "cancel") return () => assert.equal(emitKey(KEY_BACK, KEY_EVENT_CLICK), true);
  assert.fail(`missing ${label} in ${labels().join(" | ")}`);
}
const tap = (label) => callback(label)();
const swipe = (event, times = 1) => {
  for (let step = 0; step < times; step++) assert.equal(emitGesture(event), true);
};

test("Finish exposes sync; only a bound receipt unlocks explicit, match-scoped cleanup", async (t) => {
  const id = start();
  const other = received("b");
  const s = store();
  let state = s.load(id);
  for (const [at, action] of ["SELECT_KICKOFF", "START_GAME", "END_FIRST_HALF", "START_SECOND_HALF", "FULL_TIME"].entries()) {
    state = s.perform(id, state, action, t0 + at, action === "SELECT_KICKOFF" ? homeTeamId : null);
    assert.ok(state.ok, state.reason);
  }
  const assignmentHash = state.header.contentHash;
  assert.ok(storeMatchPresentation(fs, id, assignmentHash, {
    matchId: id, assignmentHash, home: { abbreviation: "ZMW" }, away: { abbreviation: "AȘT" },
  }));
  const [selectSpec, pageSpec] = await loadPages();
  t.mock.method(Date, "now", () => t0 + 100);
  const sessionId = "99999999-9999-4999-8999-999999999999";
  assert.ok(createDeviceAssociation(fs).commit(watch, { sessionId, phoneInstallationId: phone, watchInstallationId: watch }));
  const { storeWarmup, readWarmup } = await import("../utils/match_warmup.js");
  const { saveTrainingExecution, trainingExecution } = await import("../utils/training_store.js");
  const { startTraining, endTraining, parseTrainingPlan, trainingHash } = await import("../utils/training_session.js");
  const warmup = { matchId: id, phoneInstallationId: phone, watchInstallationId: watch };
  const plan = parseTrainingPlan({
    schema: "forref.training.plan.v1", planId: "dddddddd-dddd-4ddd-8ddd-dddddddddddd",
    revision: 1, name: "Jog", blocks: [{ id: phone, role: "work", name: "Jog", durationMs: min }],
  });
  const resultId = "eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee";
  const run = startTraining(plan, resultId, t0 - min);
  assert.ok(storeWarmup(id, warmup, plan, trainingHash(plan)));
  assert.ok(saveTrainingExecution({ ...endTraining(run, t0, "completed"), warmup }));
  const { createMatchActivity, readActivity } = await import("../utils/match_activity.js");
  const sensors = createMatchActivity(fs, () => t0 + 1);
  sensors.follow({ ...state.binding, period: 1, anchor: t0, limit: min });
  sensors.heart(136);
  assert.ok(sensors.flush(true));
  const activity = readActivity(fs, state.binding);
  let warmupSent = 0;
  let connected = 0;
  let requests = 0;
  let replyMode = "mismatch";
  const oldData = app.globalData;
  app.globalData = { matchWarmup };
  globalThis.testAppPlugin = () => ({
    onCreate() {
      connected++;
      this.globalData.messaging = {
        onCall() {},
        disConnect() {},
        async request({ params }) {
          requests++;
          if (params.execution) {
            warmupSent++;
            assert.equal(params.execution.warmup, undefined);
            assert.equal(params.warmupMatchId, id);
            assert.equal(params.execution.executionId, resultId);
            return {
              ok: true, requestId: params.requestId, disposition: "duplicate", synced: true,
              planHash: params.execution.planHash, executionId: resultId,
              warmupMatchId: warmupSent === 1 ? other : id,
            };
          }
          const { steps: _, offset: __, activity: samples, ...binding } = params;
          if (samples) {
            assert.equal(samples, activity.activity);
            assert.equal(params.activityHash, activity.activityHash);
            if (replyMode === "wrongActivity") binding.activityHash = "0".repeat(64);
          }
          if (replyMode === "offline") return { ok: false, reason: "unavailable" };
          return {
            ...binding, ok: true, disposition: "received", next: params.count,
            ...(replyMode === "mismatch" ? { head: "0".repeat(64) } : {}),
          };
        },
      };
    },
  });
  const page = { ...pageSpec };
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  const settle = () => new Promise((resolve) => setImmediate(resolve));
  try {
    assert.ok(!labels().includes("SYNC MATCH"));
    tap("FINISH");
    tap("CONFIRM");
    assert.ok(labels().includes("SYNC MATCH"));
    assert.ok(!labels().includes("Remove from Watch"));
    assert.equal(connected, 0, "offline finish never opens the link");
    tap("SYNC MATCH");
    assert.ok(labels().includes("Ready to sync"));
    delete app.globalData.matchWarmup;
    tap("SYNC NOW");
    await settle();
    assert.equal(requests, 0);
    assert.ok(labels().includes("Status uncertain"));
    assert.ok(!labels().includes("Remove from Watch"));
    app.globalData.matchWarmup = matchWarmup;
    tap("CHECK STATUS");
    assert.ok(labels().includes("Synchronizing…"));
    await settle();
    assert.ok(!labels().includes("Match synchronized"));
    assert.ok(!labels().includes("Remove from Watch"));
    assert.ok(labels().includes("Status uncertain"));
    replyMode = "wrongActivity";
    tap("CHECK STATUS");
    await settle();
    assert.ok(!labels().includes("Match synchronized"));
    assert.deepEqual(readActivity(fs, state.binding), activity);
    replyMode = "received";
    assert.equal(warmupSent, 0);
    tap("CHECK STATUS");
    await settle();
    assert.equal(warmupSent, 1);
    assert.ok(trainingExecution(resultId), "the wrong match cannot release a warm-up");
    assert.ok(!labels().includes("Match synchronized"));
    tap("CHECK STATUS");
    await settle();
    assert.equal(warmupSent, 2);
    assert.equal(trainingExecution(resultId), null);
    assert.ok(labels().includes("Match synchronized"));
    page.onHide();
    page.onShow();
    assert.ok(labels().includes("FULL TIME"));
    assert.ok(labels().includes("ZMW") && labels().includes("AȘT"));
    tap("MATCH EVENTS");
    assert.ok(labels().includes("ZMW 0 – 0 AȘT"));
    tap("Goals");
    assert.ok(labels().includes("ZMW") && labels().includes("AȘT"));
    swipe(GESTURE_RIGHT, 2);
    tap("SYNC MATCH");
    assert.ok(labels().includes("Match synchronized"));
    tap("Remove from Watch");
    const beforeCancel = requests;
    tap("CANCEL");
    assert.equal(requests, beforeCancel);
    assert.equal(docs.read(watch, id).status, "read");
    assert.ok(labels().includes("Match synchronized"));
    swipe(GESTURE_RIGHT);
    replyMode = "offline";
    tap("SYNC MATCH");
    tap("Remove from Watch");
    tap("Remove from Watch");
    await settle();
    assert.equal(docs.read(watch, id).status, "read");
    replyMode = "received";
    tap("Remove from Watch");
    tap("Remove from Watch");
    await settle();
    assert.ok(labels().includes("Removed from Watch"));
    const selector = { ...selectSpec };
    selector.onInit();
    selector.build();
    assert.deepEqual(docs.ids(), [other]);
    assert.ok(readWarmup(id, warmup).absent);
    assert.ok(readActivity(fs, state.binding).absent);
    assert.equal(warmupSent, 2);
    assert.equal(docs.read(watch, other).status, "read");
    assert.equal(readDurableInstallation(fs).id, watch);
    assert.equal(createDeviceAssociation(fs).read(watch).tuple.sessionId, sessionId);
  } finally {
    page.onDestroy();
    delete globalThis.testAppPlugin;
    app.globalData = oldData;
  }
});

test("warm-up and live match show hundredths without moving or replacing the metrics", async () => {
  const { matchMetrics } = await import("../utils/master_watch.js");
  const { watchSurface } = await import("../utils/watch_surface.js");
  const { clear } = await import("../utils/chrome.js");
  for (const round of [false, true]) {
    clear();
    const m = round ? { width: 480, height: 480, originY: 0, round }
      : { width: 390, height: 450, originY: 64, round };
    const update = matchMetrics(watchSurface(m), 214, { distanceKnown: false, hrFresh: true, hrBpm: 142 });
    const nodes = liveWidgets();
    const number = nodes.find(n => n.props.text === "—");
    const geometry = () => liveWidgets().map(({ props: p }) => [p.x, p.y, p.w, p.h]);
    const positions = geometry();
    for (const [meters, expected] of [[0, "0.00"], [15, "0.02"], [20, "0.02"], [150, "0.15"],
      [2400, "2.40"], [9994, "9.99"], [9995, "10.00"], [12450, "12.45"], [null, "—"]]) {
      update({ distanceKnown: meters != null, distanceMeters: meters, hrFresh: true, hrBpm: 142 });
      assert.equal(number.props.text, expected);
      assert.equal(number.props.text_size, expected.length > 4 ? 18 : 24);
      assert.deepEqual(geometry(), positions);
      assert.ok(liveWidgets().includes(number));
    }
    clear();
  }
});

test("live match keeps heart rate, distance and GPS visible and follows the rehearsal clock", async () => {
  const id = start();
  const followed = [];
  const previous = globalThis.__FORREF_MATCH_TELEMETRY__;
  installMatchTelemetry({
    followClock(info) { followed.push(info); },
    pulse: () => ({ distanceKnown: true, distanceMeters: 150, hrFresh: true, hrBpm: 142, hrState: "LIVE", gpsState: "READY" }),
  });
  const [, rehearsalSpec] = await loadPages();
  const page = { ...rehearsalSpec };
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  try {
    tap("KICK-OFF");
    tap("Știința");
    tap("START GAME");
    for (const text of ["142", "bpm", "0.15", "km"]) assert.ok(labels().includes(text));
    assert.ok(liveWidgets().some(n => n.props.src === "ui/train-gps-ok.png" && n.visible));
    tap("Știința");
    tap("YELLOW CARD");
    assert.ok(labels().includes("⌫"));
    assert.equal(followed.at(-1).phase, "FIRST_HALF_RUNNING");
    assert.equal(followed.at(-1).matchKey, "KICK_OFF-" + id);
    assert.equal(followed.find((info) => info.phase === "FIRST_HALF_RUNNING").boot, true);
    assert.equal(followed.at(-1).boot, false);
    assert.equal(store().load(id).current.home, 0);
  } finally {
    page.onDestroy();
    globalThis.__FORREF_MATCH_TELEMETRY__ = previous;
  }
});

test("live carousel swipes stay on the match and swipe-right goes Back before kick-off", async () => {
  const id = start();
  const [, spec] = await loadPages();
  const page = { ...spec };
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  try {
    assert.ok(labels().includes("Știința – Oaspeți"));
    tap("KICK-OFF");
    tap("Știința");
    assert.ok(labels().includes("START GAME"));
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("COIN TOSS"));
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("KICK-OFF"));
    tap("KICK-OFF");
    tap("Oaspeți");
    assert.ok(labels().includes("Kick-off · Oaspeți"));
    const startGame = callback("START GAME");
    startGame();
    startGame();
    assert.equal(store().load(id).seq, 3);
    assert.ok(labels().includes("1ST HALF"));
    swipe(GESTURE_RIGHT);
    assert.equal(page.sheet, 0);
    assert.ok(labels().includes("CONTROLS"));
    swipe(GESTURE_RIGHT);
    assert.equal(page.sheet, 0);
    swipe(GESTURE_LEFT);
    assert.equal(page.sheet, 1);
    assert.ok(labels().includes("1ST HALF"));
    swipe(GESTURE_LEFT);
    assert.equal(page.sheet, 2);
    swipe(GESTURE_LEFT);
    assert.equal(page.sheet, 2);
    assert.ok(labels().includes("CAUTIONS"));
    assert.ok(labels().includes("No cautions"));
    swipe(GESTURE_RIGHT);
    assert.equal(page.sheet, 1);
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("CONTROLS"));
    tap("SUSPEND");
    swipe(GESTURE_RIGHT);
    tap("SUSPEND");
    assert.ok(labels().includes("CONFIRM SUSPEND"));
    tap("SUSPEND");
    assert.ok(labels().some((label) => label?.includes("MATCH SUSPENDED")));
    swipe(GESTURE_LEFT, 2);
    assert.equal(typeof callback("Știința"), "function");
    swipe(GESTURE_RIGHT, 2);
    tap("RESUME GAME");
    swipe(GESTURE_LEFT);
    assert.ok(labels().includes("1ST HALF"));
    assert.equal(store().load(id).current.clock.phase, "FIRST_HALF_RUNNING");
    assert.equal(backs.length, 0);
  } finally { page.onDestroy(); }
});

test("a long-press records a spoken card and the referee confirms before it is stored", async (t) => {
  start();
  t.mock.method(Date, "now", () => t0 + 1000);
  const id = received("b", 35, "Știința", "Oaspeți", [player("h16", homeTeamId, "Ionescu", 16)]);
  const s = store();
  let state = s.load(id);
  state = s.perform(id, state, "SELECT_KICKOFF", t0, homeTeamId);
  state = s.perform(id, state, "START_GAME", t0);
  assert.ok(state.ok);
  const files = new Map();
  installVoiceHost({
    start(path) { files.set(path, "opus"); return { ok: true }; },
    stop() { return { ok: true }; },
    size(path) { return files.has(path) ? 4 : 0; },
    remove(path) { files.delete(path); },
    transcribe() { return { ok: true, transcript: "yellow Card, home, number 16, unsporting behaviour" }; },
  });
  const [, spec] = await loadPages();
  const page = { ...spec };
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  try {
    assert.equal(emitKey(KEY_SHORTCUT, KEY_EVENT_LONG_PRESS), true);
    assert.ok(labels().includes("LISTENING"));
    assert.equal(backs.length, 0);
    assert.equal(emitKey(1, KEY_EVENT_CLICK), true);
    assert.equal(backs.length, 0);
    assert.equal(files.size, 0);
    assert.ok(labels().includes("YELLOW CARD"));
    assert.ok(labels().includes("Știința"));
    assert.ok(labels().includes("#16 Ionescu"));
    assert.ok(labels().includes("Unsporting behaviour"));
    tap("CANCEL");
    assert.equal(s.load(id).seq, 2);
    assert.equal(emitKey(KEY_SHORTCUT, KEY_EVENT_LONG_PRESS), true);
    assert.equal(emitKey(KEY_SHORTCUT, KEY_EVENT_CLICK), true);
    tap("CONFIRM CARD");
    const card = s.load(id).current.lastDiscipline;
    assert.equal(card.discipline.code, "P_UNSPORTING");
    assert.equal(card.discipline.participantId, "h16");
    assert.equal(card.teamId, homeTeamId);
    assert.equal(s.load(id).seq, 3);
  } finally {
    page.onDestroy();
    installVoiceHost(null);
  }
});

test("the phone's reading of the recording opens the confirm card", async (t) => {
  start();
  t.mock.method(Date, "now", () => t0 + 1000);
  const id = received("b", 35, "Știința", "Oaspeți", [player("h16", homeTeamId, "Ionescu", 16)]);
  const s = store();
  let state = s.load(id);
  state = s.perform(id, state, "SELECT_KICKOFF", t0, homeTeamId);
  state = s.perform(id, state, "START_GAME", t0);
  assert.ok(state.ok);
  const files = new Map();
  installVoiceHost({
    start(path) { files.set(path, "opus"); return { ok: true }; },
    stop() { return { ok: true }; },
    size(path) { return files.has(path) ? 4 : 0; },
    remove(path) { files.delete(path); },
    transcribe() { return { ok: false, reason: "speech" }; },
  });
  const [, spec] = await loadPages();
  const page = { ...spec };
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  page.voiceBytes = () => new Uint8Array([1, 2, 3, 4]);
  let transcript = null;
  page.phoneTranscript = () => Promise.resolve(transcript);
  const stop = async () => {
    assert.equal(emitKey(KEY_SHORTCUT, KEY_EVENT_CLICK), true);
    assert.ok(labels().includes("READING THE RECORDING"));
    assert.equal(files.size, 0);
    await new Promise((resolve) => setImmediate(resolve));
  };
  try {
    assert.equal(emitKey(KEY_SHORTCUT, KEY_EVENT_LONG_PRESS), true);
    transcript = { ok: false, reason: "speech" };
    await stop();
    assert.ok(labels().includes("COULD NOT READ THE RECORDING"));
    assert.equal(s.load(id).seq, 2);
    assert.equal(emitKey(1, KEY_EVENT_CLICK), true);
    assert.equal(emitKey(KEY_SHORTCUT, KEY_EVENT_LONG_PRESS), true);
    transcript = { ok: true, transcript: "[unk] yellow card home number sixteen unsporting behavior" };
    await stop();
    assert.ok(labels().includes("YELLOW CARD"));
    assert.ok(labels().includes("#16 Ionescu"));
    tap("CANCEL");
    assert.equal(s.load(id).seq, 2);
    assert.equal(emitKey(KEY_SHORTCUT, KEY_EVENT_LONG_PRESS), true);
    await stop();
    tap("CONFIRM CARD");
    const card = s.load(id).current.lastDiscipline;
    assert.equal(card.discipline.code, "P_UNSPORTING");
    assert.equal(card.discipline.participantId, "h16");
    assert.equal(card.teamId, homeTeamId);
    assert.equal(s.load(id).seq, 3);
  } finally {
    page.onDestroy();
    installVoiceHost(null);
  }
});

test("Matches List → Pre-Game → Coin Toss → Live 0–0 → Start Game; offline Finish reopens 1–1", async (t) => {
  const id = start();
  const b35 = received("b", 35, "B35", "Iași");
  const a45 = received("c", 45, "A45", "Brașov");
  const extra = received("d", 30, "Alba", "Târgu Mureș");
  const [selectSpec, rehearsalSpec] = await loadPages();
  t.mock.method(Date, "now", () => now);
  let now = t0;
  const selector = { ...selectSpec };
  selector.onInit();
  selector.build();
  assert.ok(labels().includes("OFFICIATE"));
  assert.ok(!labels().includes("PRACTICE"));
  for (const code of ["Ș", "O", "B", "I", "A", "TM"]) assert.ok(labels().includes(code));
  assert.equal(labels().includes("NEXT"), false);
  assert.equal(labels().includes("PREVIOUS"), false);
  tap("Ș");
  assert.deepEqual(passEntry(), {
    url: "page/gt/match-rehearsal/index.page", params: JSON.stringify({ matchId: id, fromList: true }),
  });
  const open = () => {
    const page = { ...rehearsalSpec };
    page.onInit(replaces.at(-1).params);
    page.build();
    return page;
  };
  let page = open();
  try {
    assert.ok(labels().includes("Știința – Oaspeți"));
    assert.ok(!labels().some(text => /practice|rehearsal|simulare/i.test(text)));
    assert.ok(!labels().includes("START GAME"));
    tap("WARM-UP");
    tap("Intervals");
    assert.ok(labels().includes("4 × [Work 01:00 · Recovery 01:00]"));
    tap("START");
    assert.ok(labels().includes("04:00"));
    now += 3 * min;
    swipe(GESTURE_RIGHT);
    tap("Pause");
    assert.ok(labels().includes("01:00"));
    now += min;
    swipe(GESTURE_RIGHT);
    tap("Resume");
    assert.ok(labels().includes("01:00"));
    now += min;
    page.onHide();
    page.onShow();
    assert.ok(labels().includes("WORK"));
    swipe(GESTURE_RIGHT);
    tap("Stop");
    tap("Interrupt");
    assert.ok(labels().includes("Interrupted"));
    tap("Return to Pre-Match");
    tap("INCIDENT");
    assert.ok(labels().includes("Safety & Field"));
    tap("BACK");
    assert.equal(store().load(id).seq, 0);
    tap("KICK-OFF");
    assert.ok(labels().includes("COIN TOSS"));
    assert.ok(labels().includes("First-half kick-off"));
    const cancelled = callback("Oaspeți");
    tap("cancel");
    tap("KICK-OFF");
    cancelled();
    assert.equal(store().load(id).seq, 0);
    tap("Știința");
    assert.equal(store().load(id).current.kickoffTeamId, homeTeamId);
    assert.ok(labels().includes("START GAME"));
    assert.equal(labels().filter((label) => label === "0").length, 2);
    assert.ok(!labels().includes("1ST HALF · READY · 00:00"));
    assert.ok(labels().includes("START GAME"));
    assert.ok(labels().every((label) => !/score unavailable|score unverified/i.test(label || "")));
    assert.ok(!labels().includes("GOAL"));
    now += 2 * min;
    page.onDestroy();
    page = open();
    assert.ok(labels().includes("START GAME"));
    assert.ok(!labels().includes("1ST HALF · READY · 00:00"));
    assert.ok(labels().includes("START GAME"));
    tap("START GAME");
    assert.equal(labels().filter((label) => label === "0").length, 2);
    assert.equal(labels().filter(x => x === "—").length, 2);
    assert.ok(labels().includes("1ST HALF"));
    assert.ok(labels().includes("00:00"));
    assert.ok(!labels().some(text => /practice|rehearsal|simulare/i.test(text)));
    assert.ok(!labels().includes("START GAME"));
    now += min;
    tap("Știința");
    tap("GOAL");
    tap("✓");
    assert.equal(store().load(id).current.home, 0);
    tap("0");
    tap("5");
    const goal = callback("✓");
    goal();
    goal();
    assert.equal(store().load(id).current.events[0].shirtNumber, 5);
    swipe(GESTURE_RIGHT);
    tap("END 1H");
    tap("CONFIRM");
    page.onDestroy();
    page = open();
    tap("START 2ND HALF");
    now += min;
    tap("Oaspeți");
    tap("GOAL");
    tap("9");
    tap("✓");
    swipe(GESTURE_RIGHT);
    tap("END GAME");
    tap("CONFIRM");
    assert.ok(labels().includes("2ND HALF ENDED"));
    tap("FINISH");
    tap("CONFIRM");
    page.onDestroy();
    page = open();
    assert.ok(labels().includes("Știința") && labels().includes("Oaspeți"));
    assert.ok(labels().includes("1–1"));
    assert.ok(labels().includes("FULL TIME"));
    assert.equal(labels().includes("KICK-OFF"), false);
    for (const other of [b35, a45, extra]) assert.equal(store().load(other).seq, 0);
  } finally { page.onDestroy(); }
});

const player = (participantId, teamId, name, shirtNumber) => ({
  participantId, teamId, name, shirtNumber, role: "starter",
});
const reason = (sanction, kind, participantId, code) => ({
  sanction, kind, participantId, code, catalogueVersion: REHEARSAL_LAW12_VERSION,
});

test("Law 12 flow is team → card → recipient → reason; commits once and reopens offline", async (t) => {
  start();
  const id = received("b", 35, "Știința", "Oaspeți", [
    player("h4", homeTeamId, "Bălan", 4),
    player("h8", homeTeamId, "Mîndru", 8),
    player("h10", homeTeamId, "Lupu", 10),
    player("h11", homeTeamId, "Ionescu", 11),
    player("h12", homeTeamId, "Georgescu", 12),
    player("h15", homeTeamId, "Fănică", 15),
    player("a4", awayTeamId, "Marin", 4),
  ]);
  const [, spec] = await loadPages();
  const open = () => {
    const page = { ...spec };
    page.onInit(JSON.stringify({ matchId: id }));
    page.build();
    return page;
  };
  let now = t0;
  t.mock.method(Date, "now", () => now);
  let page = open();
  try {
    tap("KICK-OFF");
    tap("Știința");
    assert.ok(!liveWidgets().some(({ props }) => props?.text === "Știința" && props.click_func));
    tap("START GAME");
    tap("Știința");
    assert.ok(liveWidgets().some(({ props }) => props?.src === "ui/master-event-yellow.png"));
    tap("YELLOW CARD");
    tap("1");
    tap("5");
    tap("✓");
    assert.ok(labels().includes("REASON"));
    assert.ok(!labels().includes("Serious foul play"));
    const staleReason = callback("Dissent by word or action");
    tap("BACK");
    assert.ok(labels().includes("15"));
    staleReason();
    assert.equal(store().load(id).seq, 2);
    tap("✓");
    now += 5 * min;
    tap("Dissent by word or action");
    assert.equal(store().load(id).current.cards.length, 0);
    const commit = callback("SAVE");
    commit();
    commit();
    swipe(GESTURE_LEFT);
    assert.ok(labels().includes("CAUTIONS"));
    assert.ok(labels().includes("15") && labels().includes("5’"));
    tap("Oaspeți");
    tap("RED CARD");
    assert.ok(!labels().includes("#15 Fănică"));
    swipe(GESTURE_LEFT);
    tap("TEAM OFFICIAL · NOT LISTED");
    assert.ok(labels().includes("Delaying opponents' restart"));
    assert.ok(!labels().includes("Serious foul play"));
    assert.ok(labels().includes("Physical or aggressive behaviour"));
    tap("Physical or aggressive behaviour");
    tap("SAVE");
    page.onDestroy();
    page = open();
    assert.equal(labels().filter((label) => label === "0").length, 2);
    assert.ok(labels().includes("05:00"));
    swipe(GESTURE_LEFT);
    assert.ok(labels().includes("15"));
    const state = store().load(id);
    assert.equal(state.seq, 4);
    assert.deepEqual(JSON.parse(fs.platformFile(file(id, 3))).discipline, reason(YELLOW, PARTICIPANT, "h15", "P_DISSENT"));
    assert.deepEqual(state.current.lastDiscipline, {
      discipline: reason(RED, TEAM_OFFICIAL, null, "O_PHYSICAL"), teamId: awayTeamId, at: now,
    });
  } finally { page.onDestroy(); }
});

test("Romanian red-card reason screen is localized for a listed player", async (t) => {
  start();
  const id = received("b", 35, "Știința", "Oaspeți", [player("a4", awayTeamId, "Bălan", 4)]);
  const [, spec] = await loadPages();
  const s = store();
  const ready = s.perform(id, s.load(id), "SELECT_KICKOFF", t0, awayTeamId);
  assert.ok(s.perform(id, ready, "START_GAME", t0).ok);
  t.mock.method(Date, "now", () => t0 + min);
  app.globalData = { matchWarmup, display: "A", localeTest: "ro-RO" };
  const page = { ...spec };
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  try {
    tap("Oaspeți");
    tap("CARTONAȘ ROȘU");
    tap("4");
    tap("✓");
    assert.ok(labels().includes("MOTIV"));
    tap("Fault grosolan");
    tap("SALVEAZĂ");
    assert.equal(s.load(id).current.lastDiscipline.discipline.code, "P_SERIOUS_FOUL");
  } finally {
    page.onDestroy();
    app.globalData = { matchWarmup };
  }
});

test("Half-Time and Full Time share a verified Match Events view without writing sporting history", async (t) => {
  start();
  const id = received("b", 35, "Știința", "Oaspeți", [player("h4", homeTeamId, "Bălan", 4)]);
  const s = store();
  let state = s.load(id);
  const act = (action, at, team, card) => {
    state = s.perform(id, state, action, at, team, card, action === "GOAL" ? { shirtNumber: 5 } : {});
    assert.ok(state.ok, state.reason);
  };
  act("SELECT_KICKOFF", t0, homeTeamId);
  act("START_GAME", t0);
  act("GOAL", t0 + min, awayTeamId);
  act("GOAL", t0 + 2 * min, homeTeamId);
  act("DISCIPLINE", t0 + 7 * min, homeTeamId, reason(YELLOW, PARTICIPANT, "h4", "P_DISSENT"));
  const whistle = t0 + 36 * min;
  assert.equal(rehearsalBreakFace(state.current, whistle), null);
  act("END_FIRST_HALF", whistle);

  const [, spec] = await loadPages();
  let now = whistle;
  t.mock.method(Date, "now", () => now);
  let tick;
  t.mock.method(globalThis, "setInterval", (callback) => { tick = callback; return 42; });
  t.mock.method(globalThis, "clearInterval", () => { tick = null; });
  const open = () => {
    const page = { ...spec };
    page.onInit(JSON.stringify({ matchId: id }));
    page.build();
    return page;
  };
  const page = open();
  try {
    assert.ok(labels().includes("HALF-TIME BREAK"));
    assert.ok(labels().includes("15:00"));
    assert.equal(rehearsalFace(state.current, state.current.at), "35 + 01:00");
    now = whistle + 1000;
    tick();
    assert.ok(labels().includes("14:59"));
    const head = s.load(id).key;
    tap("MATCH EVENTS");
    assert.ok(labels().includes("Știința 1 – 1 Oaspeți"));
    tap("Goals");
    assert.ok(labels().includes("2’"));
    assert.ok(labels().includes("1’"));
    assert.equal(labels().includes("36’"), false);
    assert.equal(emitGesture(GESTURE_RIGHT), true);
    tap("Disciplinary sanctions");
    for (const cardLine of ["7’", "04", "No events recorded"]) {
      assert.ok(labels().includes(cardLine), cardLine);
    }
    tap("BACK");
    tap("Substitutions");
    assert.ok(labels().includes("No events recorded"));
    tap("BACK");
    tap("BACK");
    assert.ok(labels().includes("HALF-TIME BREAK"));
    assert.equal(s.load(id).key, head, "history navigation does not commit");
    now = whistle + 15 * min;
    tick();
    assert.ok(labels().includes("00:00"));
    assert.equal(tick, null);
    tap("START 2ND HALF");
    page.onDestroy();
  } finally { page.onDestroy(); }

  const second = whistle + 15 * min;
  state = s.load(id);
  assert.equal(state.current.clock.phase, "SECOND_HALF_RUNNING");
  act("GOAL", second + min, homeTeamId);
  act("FULL_TIME", second + 35 * min);
  act("FINISH", second + 35 * min);
  now = second + 35 * min;
  const done = open();
  try {
    assert.ok(labels().includes("FULL TIME"));
    const head = s.load(id).key;
    tap("MATCH EVENTS");
    assert.ok(labels().includes("Știința 2 – 1 Oaspeți"));
    tap("Goals");
    for (const goalLine of ["2’", "1’", "36’"]) {
      assert.ok(labels().includes(goalLine), goalLine);
    }
    assert.deepEqual(s.load(id).current.events.filter(({ kind }) => kind === "GOAL").map(({ period }) => period), [1, 1, 2]);
    tap("BACK");
    tap("BACK");
    assert.ok(labels().includes("FULL TIME"));
    assert.equal(s.load(id).key, head);
  } finally { done.onDestroy(); }
});

test("A paused first half starts the break at the whistle and can resume play before expiry", () => {
  const id = start();
  const s = store();
  let state = s.load(id);
  for (const [action, at, team] of [
    ["SELECT_KICKOFF", t0, homeTeamId], ["START_GAME", t0], ["PAUSE", t0 + min],
    ["END_FIRST_HALF", t0 + 2 * min],
  ]) {
    state = s.perform(id, state, action, at, team, undefined, action === "GOAL" ? { shirtNumber: 5 } : {});
    assert.ok(state.ok, state.reason);
  }
  const at = t0 + 3 * min;
  assert.equal(rehearsalBreakFace(state.current, at), "14:00");
  assert.equal(rehearsalFace(state.current, at), "01:00");
  const second = s.perform(id, state, "START_SECOND_HALF", at);
  assert.ok(second.ok);
  assert.equal(rehearsalBreakFace(second.current, at), null);
  assert.equal(rehearsalFace(second.current, at + min), "31:00");
});

test("discipline rejects wrong-team recipients and reason scopes; second caution never manufactures red", () => {
  const other = start();
  const id = received("b", 35, "Știința", "Oaspeți", [player("a4", awayTeamId, "Marin", 4)]);
  const s = store();
  let state = s.load(id);
  const yellow = reason(YELLOW, PARTICIPANT, "a4", "P_DISSENT");
  assert.equal(s.perform(id, state, "DISCIPLINE", t0, awayTeamId, yellow).reason, "action");
  state = s.perform(id, state, "SELECT_KICKOFF", t0, awayTeamId);
  state = s.perform(id, state, "START_GAME", t0);
  for (const [team, invalid] of [
    [homeTeamId, yellow],
    [awayTeamId, { ...yellow, code: "O_DISSENT" }],
    [awayTeamId, { ...yellow, sanction: RED }],
    [awayTeamId, { ...yellow, kind: TEAM_OFFICIAL, code: "O_DISSENT" }],
    [awayTeamId, { ...yellow, catalogueVersion: "other" }],
    [awayTeamId, { ...yellow, extra: true }],
  ]) assert.equal(s.perform(id, state, "DISCIPLINE", t0, team, invalid).reason, "action");
  state = s.perform(id, state, "PAUSE", t0 + min);
  for (const at of [t0 + 2 * min, t0 + 3 * min]) {
    state = s.perform(id, state, "DISCIPLINE", at, awayTeamId, yellow);
    assert.equal(state.current.lastDiscipline.discipline.sanction, YELLOW);
  }
  assert.equal(state.seq, 5);
  assert.equal(rehearsalFace(state.current, t0 + 3 * min), "01:00");
  assert.ok(disciplineReasons(RED, PARTICIPANT).includes("SECOND_CAUTION"));
  const red = reason(RED, PARTICIPANT, "a4", "SECOND_CAUTION");
  state = s.perform(id, state, "DISCIPLINE", t0 + 3 * min, awayTeamId, red);
  assert.equal(state.current.lastDiscipline.discipline.code, "SECOND_CAUTION");
  assert.equal(s.load(other).current.lastDiscipline, null);
  const stored = fs.platformFile(file(id, 6));
  write(file(id, 6), stored.replace("SECOND_CAUTION", "P_VIOLENT_CONDUCT"));
  assert.equal(s.load(id).reason, "storage");
});

test("added-time guard accumulates across pauses and permits closing either half at a capped display", () => {
  const id = start();
  const writer = store();
  let view = writer.load(id);
  const act = (action, at, team) => {
    view = writer.perform(id, view, action, at, team);
    assert.ok(view.ok, action + ": " + view.reason);
  };
  act("SELECT_KICKOFF", t0 - 1, homeTeamId);
  act("START_GAME", t0);
  act("PAUSE", t0 + 25 * min);
  act("RESUME", t0 + 30 * min);
  assert.equal(rehearsalFace(view.current, t0 + 64 * min), "30 + 29:00");
  assert.equal(rehearsalFace(view.current, t0 + 70 * min), "30 + 30:00");
  assert.equal(writer.perform(id, view, "GOAL", t0 + 70 * min, homeTeamId, undefined, { shirtNumber: 5 }).reason, "action");
  act("END_FIRST_HALF_AT_LIMIT", t0 + 70 * min);
  assert.equal(view.current.clock.firstHalfClosedMs, 60 * min);
  act("START_SECOND_HALF", t0 + 85 * min);
  assert.equal(writer.perform(id, view, "FULL_TIME_AT_LIMIT", t0 + 144 * min).reason, "action");
  act("FULL_TIME_AT_LIMIT", t0 + 151 * min);
  assert.equal(view.current.clock.secondHalfClosedMs, 60 * min);
  act("FINISH", t0 + 152 * min);
  assert.ok(store().load(id).current.finished);
});

test("Time Unverified offers deliberate termination with no clock claim and retains original events", async (t) => {
  const id = start();
  const writer = store();
  const team = writer.perform(id, writer.load(id), "SELECT_KICKOFF", t0 - 1, homeTeamId);
  const live = writer.perform(id, team, "START_GAME", t0);
  const goal = writer.perform(id, live, "GOAL", t0 + min, homeTeamId, undefined, { shirtNumber: 5 });
  assert.ok(goal.ok);
  const original = fs.platformFile(file(id, 3));
  assert.equal(writer.perform(id, goal, "FULL_TIME", t0 - 2).reason, "action");
  const [, pageSpec] = await loadPages();
  const page = Object.create(pageSpec);
  t.mock.method(Date, "now", () => t0 - 2);
  globalThis.forrefHapticModes = [];
  t.after(() => { page.onDestroy(); delete globalThis.forrefHapticModes; });
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  assert.ok(labels().some((label) => label?.includes("TIME UNVERIFIED")));
  tap("END MATCH NOW");
  assert.equal(writer.load(id).current.finished, false);
  tap("END MATCH NOW");
  assert.deepEqual(globalThis.forrefHapticModes, [4]);
  const reopened = store().load(id);
  assert.equal(reopened.current.clock.phase, "ABANDONED");
  assert.equal(rehearsalFace(reopened.current, t0 + min), null);
  assert.equal(reopened.current.finished, true);
  assert.deepEqual([reopened.current.home, reopened.current.away], [1, 0]);
  assert.equal(fs.platformFile(file(id, 3)), original);
  assert.equal(JSON.parse(fs.platformFile(file(id, 4))).at, null);
  assert.equal(writer.perform(id, reopened, "GOAL", t0 + min, homeTeamId, undefined, { shirtNumber: 5 }).reason, "action");
  assert.equal(writer.exportFinished(id).steps.length, 4);
});

test("period alerts use one bounded cue per boundary and skip elapsed alerts after reopening", async (t) => {
  const id = start();
  const writer = store();
  const team = writer.perform(id, writer.load(id), "SELECT_KICKOFF", t0 - 1, homeTeamId);
  const { current } = writer.perform(id, team, "START_GAME", t0);
  const [, pageSpec] = await loadPages();
  const page = Object.create(pageSpec);
  page.onInit(JSON.stringify({ matchId: id }));
  globalThis.forrefHapticModes = [];
  t.after(() => delete globalThis.forrefHapticModes);
  page.updatePeriodAlert(current, t0 + 29 * min, true);
  page.updatePeriodAlert(current, t0 + 30 * min, true);
  page.updatePeriodAlert(current, t0 + 29 * min, true);
  page.updatePeriodAlert(current, t0 + 31 * min, true);
  page.updatePeriodAlert(current, t0 + 60 * min, false);
  page.updatePeriodAlert(current, t0 + 60 * min, true);
  assert.deepEqual(globalThis.forrefHapticModes, [3]);
});

test("the Home sync page sends finished match and training results and receives both offered types", async (t) => {
  const id = start();
  const incoming = received("c", 35);
  const document = docs.read(watch, incoming).document;
  fs.rmSync({ path: "data://forref_received_document_v1." + incoming + ".json" });
  const sessionId = "99999999-9999-4999-8999-999999999999";
  assert.ok(createDeviceAssociation(fs).commit(watch, { sessionId, phoneInstallationId: phone, watchInstallationId: watch }));
  const writer = store();
  const team = writer.perform(id, writer.load(id), "SELECT_KICKOFF", t0 - 1, homeTeamId);
  const live = writer.perform(id, team, "START_GAME", t0);
  assert.ok(writer.perform(id, live, "EMERGENCY_FINISH", t0 - 2).ok);
  await loadPages();
  const { saveTrainingExecution, trainingExecution, trainingPlan } = await import("../utils/training_store.js");
  const { startTraining, endTraining, parseTrainingPlan, trainingHash } = await import("../utils/training_session.js");
  const plan = {
    schema: "forref.training.plan.v1", planId: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",
    revision: 1, name: "Ședință",
    blocks: [{ id: "11111111-1111-4111-8111-111111111111", role: "work", name: "Alergare", durationMs: 60000 }],
  };
  const { readWarmup } = await import("../utils/match_warmup.js");
  const warmup = parseTrainingPlan({ ...plan, planId: "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb" });
  const execId = "dddddddd-dddd-4ddd-8ddd-dddddddddddd";
  const active = "eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee";
  assert.ok(saveTrainingExecution(endTraining(startTraining(plan, execId, t0), t0 + min, "completed")));
  assert.ok(saveTrainingExecution(startTraining(plan, active, t0)));
  const methods = [];
  let offered = true;
  let matchOffered = true;
  let offline = false;
  let spec;
  globalThis.Page = (value) => { spec = value; };
  await import("../page/gt/sync/index.page.js");
  const page = Object.create(spec);
  const original = app.globalData;
  app.globalData = { matchWarmup };
  globalThis.testAppPlugin = () => ({
    onCreate() {
      this.globalData.messaging = {
        onCall() {}, disConnect() {},
        async request({ method, params }) {
          methods.push(method);
          if (offline) return { ok: false, disposition: "refused", reason: "connection-refused" };
          if (method.startsWith("WATCH_TRANSPORT_REHEARSAL")) {
            const { steps, offset, ...binding } = params;
            assert.equal(JSON.parse(steps.at(-1)).action, "EMERGENCY_FINISH");
            return { ...binding, ok: true, disposition: "received", next: params.count };
          }
          if (method.includes("CONFIGURATION_LIST")) return {
            ...params, ok: true, disposition: "prepared", matches: matchOffered ? [{ matchId: incoming, label: "Fixture" }] : [],
          };
          if (method.includes("CONFIGURATION_FETCH")) return {
            ...params, ok: true, disposition: "prepared", canonical: document.canonical, documentHash: document.documentHash,
          };
          if (method.includes("CONFIGURATION_STORED")) {
            assert.equal(docs.read(watch, incoming).document.documentHash, params.documentHash);
            matchOffered = false;
            return { ...params, ok: true, disposition: "stored" };
          }
          if (method.includes("TRAINING_PULL")) {
            if (params.warmupMatchId) {
              assert.equal(params.warmupMatchId, incoming);
              return { ...params, ok: true, plans: [warmup] };
            }
            assert.deepEqual(params.warmupMatches, [incoming]);
            return {
              ok: true, requestId: params.requestId, warmups: { [incoming]: trainingHash(warmup) },
              plans: offered ? [plan] : [], hashes: offered ? [trainingHash(parseTrainingPlan(plan))] : [],
            };
          }
          if (method.includes("TRAINING_STORED")) {
            offered = false;
            return { ...params, ok: true, stored: true };
          }
          if (method.includes("TRAINING_RESULT")) return {
            ok: true, synced: true, disposition: "received", requestId: params.requestId,
            executionId: params.execution.executionId, planHash: params.execution.planHash,
          };
          throw Error(method);
        },
      };
    },
  });
  t.after(() => {
    page.onDestroy();
    delete globalThis.testAppPlugin;
    app.globalData = original;
    delete app._options;
  });
  page.build();
  const syncWidgets = liveWidgets();
  const first = syncWidgets.find(node => node.type === "button");
  const rest = syncWidgets.map(node => ({ ...node.props }));
  first.emit("down");
  assert.deepEqual(syncWidgets.map(node => node.props),
    rest.map(props => props.text === "Sync with phone" ? { ...props, color: 0x3fc3be } : props));
  first.emit("out");
  assert.deepEqual(syncWidgets.map(node => node.props), rest);
  const stale = callback("Sync with phone");
  stale();
  stale();
  await new Promise((resolve) => setImmediate(resolve));
  assert.ok(labels().includes("Sync complete"), labels().join(" | "));
  assert.equal(methods.length, 8);
  assert.deepEqual(readWarmup(incoming, { phoneInstallationId: phone, watchInstallationId: watch }).plan, warmup);
  assert.equal(trainingPlan(warmup.planId), null);
  assert.equal(readIndexRow(fs, watch, incoming).documentHash, document.documentHash);
  assert.equal(docs.read(watch, incoming).status, "read");
  assert.ok(store().inspectArchived(id).current.finished);
  assert.equal(trainingPlan(plan.planId).name, plan.name);
  assert.equal(trainingExecution(execId), null);
  assert.ok(trainingExecution(active));
  app._options = { globalData: app.globalData };
  delete app.globalData;
  tap("Sync with phone");
  await new Promise((resolve) => setImmediate(resolve));
  assert.ok(labels().includes("Sync complete"));
  assert.equal(methods.filter((method) => method.includes("TRAINING_RESULT")).length, 1);
  assert.equal(methods.filter((method) => method.includes("CONFIGURATION_STORED")).length, 1);
  assert.equal(methods.filter((method) => method.startsWith("WATCH_TRANSPORT_REHEARSAL")).length, 1);
  offline = true;
  const finished = new Promise((resolve) => {
    page.execute = (job) => resolve(spec.execute.call(page, job));
  });
  tap("Sync with phone");
  await finished;
  assert.ok(labels().includes("Sync incomplete · retry"));
  assert.ok(labels().includes("Open FORREF and Zepp on your phone"));
  assert.ok(trainingExecution(active));
});

for (const round of [false, true]) for (const ro of [false, true]) {
  test("W12 uses bound kits, native press cancellation and authoritative added time " +
    (round ? "round" : "rect") + (ro ? " RO" : " EN"), async (t) => {
    start();
    const id = received("c", 45, "Borussia Dortmund", "Real Madrid");
    const s = store();
    let state = s.load(id);
    const assignmentHash = state.header.contentHash;
    const kits = { matchId: id, assignmentHash,
      home: { abbreviation: "BVB", primary: "000000", secondary: "FFD600" },
      away: { abbreviation: "RMA", primary: "FFFFFF", secondary: "AABBCC" } };
    assert.ok(storeMatchPresentation(fs, id, assignmentHash, kits));
    const [, spec] = await loadPages();
    const initialData = app.globalData;
    app.globalData = { matchWarmup, display: "A", localeTest: ro ? "ro-RO" : "" };
    globalThis.testDeviceInfo = { round, screenShape: round ? 1 : 0, width: round ? 480 : 390, height: round ? 480 : 450 };
    let now = t0;
    let tick;
    t.mock.method(Date, "now", () => now);
    t.mock.method(globalThis, "setInterval", fn => { tick = fn; return 42; });
    t.mock.method(globalThis, "clearInterval", () => { tick = null; });
    const act = (action, team) => {
      state = s.perform(id, state, action, now, team);
      assert.ok(state.ok, state.reason);
    };
    try {
      act("SELECT_KICKOFF", homeTeamId);
      act("START_GAME");
      for (const mark of [45, 90]) {
        const page = { ...spec };
        page.onInit(JSON.stringify({ matchId: id }));
        now += 45 * min;
        page.build();
        try {
          assert.ok(labels().includes("BVB") && labels().includes("RMA"));
          assert.ok(!labels().includes("Real Madrid"));
          const colors = liveWidgets().filter(n => n.type === "fill").map(n => n.props.color);
          assert.ok(colors.includes(0xffd600) && colors.includes(0xaabbcc));
          const label = liveWidgets().find(n => n.props.text === "BVB");
          const initial = { ...label.props };
          const button = liveWidgets().find(n => n.type === "button");
          const target = { ...button.props };
          assert.equal(target.press_src, "ui/row-touch.png");
          assert.equal(target.normal_src, "ui/row-touch.png");
          button.emit("down");
          assert.equal(label.props.color, 0x3fc3be);
          button.emit("out");
          assert.deepEqual(button.props, target);
          assert.deepEqual(label.props, initial);
          assert.equal(page.choice, null);
          assert.equal(rehearsalFace(state.current, now), mark + ":00");
          assert.ok(labels().includes(mark + ":00"));
          now += 1000;
          tick();
          assert.equal(rehearsalFace(state.current, now), mark + " + 00:01");
          assert.ok(labels().includes((ro ? "DUPĂ " : "AFTER ") + mark));
          assert.ok(labels().includes(mark + ":01"));
          assert.ok(!labels().some(text => /RECOM/.test(text)));
          const nodes = liveWidgets().slice();
          now += 1000;
          tick();
          assert.ok(labels().includes(mark + ":02"));
          assert.ok(nodes.every((node, i) => liveWidgets()[i] === node));
          assert.equal(s.load(id).seq, state.seq);
        } finally { page.onDestroy(); }
        if (mark === 45) {
          act("END_FIRST_HALF");
          now += 15 * min;
          act("START_SECOND_HALF");
        }
      }
    } finally {
      delete globalThis.testDeviceInfo;
      app.globalData = initialData;
    }
  });
}

test("selection paints immediately and a hidden or superseded read cannot enable a match", async (t) => {
  const matchId = start();
  const writer = store();
  let view = writer.perform(matchId, writer.load(matchId), "SELECT_KICKOFF", t0, homeTeamId);
  view = writer.perform(matchId, view, "START_GAME", t0 + 1);
  for (let i = 2; i < 14; i++) view = writer.perform(matchId, view, "GOAL", t0 + i, homeTeamId, undefined, { shirtNumber: 5 });
  assert.ok(view.ok);
  const [select, match] = (await loadPages()).map((spec) => Object.create(spec));
  t.mock.method(Date, "now", () => t0 + 100);
  t.after(() => {
    match.onDestroy();
    select.onDestroy();
    delete globalThis.forrefDeferTimers;
    delete globalThis.forrefDeferredTimer;
  });
  select.onInit();
  select.build();
  globalThis.forrefDeferTimers = true;
  const before = fs.directoryReadCount();
  select.openReceived(matchId);
  const navigate = globalThis.forrefDeferredTimer;
  select.openReceived(matchId);
  assert.equal(globalThis.forrefDeferredTimer, navigate);
  assert.ok(labels().includes("OFFICIATE"), "the tapped native button survives dispatch");
  navigate();
  const handoff = globalThis.forrefDeferredTimer;
  assert.ok(labels().includes("Loading match…"));
  assert.equal(fs.directoryReadCount(), before);
  select.onHide();
  handoff();
  assert.equal(replaces.length, 0);
  assert.equal(pushes.length, 0);

  match.onInit(JSON.stringify({ matchId }));
  match.build();
  assert.ok(labels().includes("Loading match…"));
  assert.equal(fs.directoryReadCount(), before);
  globalThis.forrefDeferredTimer();
  assert.ok(match.opening && !match.view);
  const stale = globalThis.forrefDeferredTimer;
  match.onHide();
  match.onShow();
  stale();
  assert.ok(match.opening && !match.view);
  globalThis.forrefDeferredTimer();
  assert.ok(writer.perform(matchId, view, "GOAL", t0 + 30, homeTeamId, undefined, { shirtNumber: 5 }).ok);
  globalThis.forrefDeferredTimer();
  assert.equal(match.view.ok, false);
  assert.equal(match.view.reason, "stale");
});

test("cached match document refuses another recipient and an equal-length edit", () => {
  const id = start();
  const path = durablePath("forref_received_document_v1." + id + ".json");
  const raw = fs.platformFile(path);
  const verified = docs.read(watch, id);
  assert.equal(verified.status, "read");
  assert.equal(docs.read(watch, id), verified);
  assert.equal(docs.read(phone, id).status, "uncertain");
  assert.throws(() => { verified.header.homeName = "changed"; });
  const tampered = raw.replace("Oaspe", "Xaspe");
  assert.notEqual(raw, tampered);
  assert.equal(raw.length, tampered.length);
  write(path, tampered);
  assert.equal(store().load(id).ok, false);
  write(path, raw);
  assert.equal(store().load(id).ok, true);
});

test("sync groups unstarted journals and checks cancellation before the next stage", async () => {
  const { createWatchSync } = await import("../utils/watch_sync.js");
  start();
  for (const digit of "bcdef1234") received(digit);
  const sessionId = "99999999-9999-4999-8999-999999999999";
  assert.ok(createDeviceAssociation(fs).commit(watch, { sessionId, phoneInstallationId: phone, watchInstallationId: watch }));
  const sync = createWatchSync(fs);
  const { peer } = sync.association();
  const phases = [];
  const requests = [];
  const options = {
    peer, allocate: () => sessionId, isCurrent: () => true,
    progress: async (phase) => phases.push(phase),
    request: async ({ method, params }) => {
      requests.push(method);
      if (method.includes("CONFIGURATION_LIST")) return { ...params, ok: true, disposition: "prepared", matches: [] };
      if (method.includes("TRAINING_PULL")) return { ok: true, requestId: params.requestId, plans: [], hashes: [], remaining: 0 };
      throw Error(method);
    },
  };
  const scans = fs.directoryReadCount();
  assert.ok((await sync.run(options)).ok);
  assert.equal(fs.directoryReadCount() - scans, 3);
  assert.deepEqual(phases, ["syncMatches", "syncMatches", "syncTraining"]);
  assert.equal(requests.length, 2);
  let current = true;
  const cancelled = await sync.run({ ...options, isCurrent: () => current, progress: () => { current = false; } });
  assert.equal(cancelled.ok, false);
  assert.equal(requests.length, 2);
});

test("the first verified rows open directly after navigation even after a long list scan", async (t) => {
  const matchId = start();
  const second = received("b");
  const assignmentHash = docs.read(watch, matchId).header.contentHash;
  assert.ok(storeMatchPresentation(fs, matchId, assignmentHash, {
    matchId, assignmentHash, home: { abbreviation: "HOM", primary: "FA0000" },
    away: { abbreviation: "AWY" }, kickoffMinutes: 0,
  }));
  for (const digit of "cdef") received(digit);
  const [select, match] = (await loadPages()).map(spec => Object.create(spec));
  t.after(() => {
    match.onDestroy();
    select.onDestroy();
    delete globalThis.forrefDeferTimers;
    delete globalThis.forrefDeferredTimer;
  });
  select.onInit();
  select.build();
  assert.equal(docs.readCached(watch, second).status, "read");
  globalThis.forrefDeferTimers = true;
  const scans = fs.directoryReadCount();
  const writes = fs.fileWriteCount();
  select.openReceived(matchId);
  globalThis.forrefDeferredTimer();
  assert.equal(replaces.length, 0);
  assert.equal(pushes.length, 0);
  assert.equal(labels().at(-1), "Loading match…");
  assert.equal(fs.directoryReadCount(), scans);
  globalThis.forrefDeferredTimer();
  globalThis.forrefDeferredTimer = null;
  assert.equal(docs.hasRecent(matchId), true);
  assert.equal(docs.hasRecent(second), false);
  assert.equal(docs.readCached(watch, second).status, "miss");
  select.onHide();
  match.onInit(passEntry().params);
  match.build();
  assert.equal(globalThis.forrefDeferredTimer, null);
  assert.equal(match.view.seq, 0);
  assert.ok(!labels().includes("Loading match…"));
  assert.equal(match.presentation.home.abbreviation, "HOM");
  assert.equal(match.presentation.kickoffMinutes, 0);
  assert.equal(match.view.ok, true);
  assert.ok(labels().includes("KICK-OFF"));
  assert.equal(fs.directoryReadCount(), scans + 1);
  assert.equal(fs.fileWriteCount(), writes);
});

test("a list hint never overrides new history, an archive marker, identity or mismatched bytes", () => {
  const id = start();
  const s = store();
  const path = durablePath("forref_received_document_v1." + id + ".json");
  const raw = fs.platformFile(path);
  const fresh = s.preGame(id);
  assert.equal(fresh.ok, true, "Sync read-back populated the bounded memo");
  write(path, raw.replace("Oaspe", "Xaspe"));
  assert.equal(s.preGame(id).reason, "defer");
  assert.equal(s.load(id).ok, false);
  write(path, raw);
  write(durablePath(INSTALLATION_FILE), phone);
  assert.equal(s.preGame(id).ok, false);
  write(durablePath(INSTALLATION_FILE), watch);
  const receipt = durablePath("forref_rehearsal_receipt_v1." + id + ".json");
  write(receipt, "{");
  assert.equal(s.preGame(id).reason, "archived");
  fs.rmSync({ path: receipt });
  assert.ok(s.perform(id, fresh, "SELECT_KICKOFF", t0, awayTeamId).ok);
  assert.equal(s.preGame(id).reason, "defer");
  assert.equal(s.load(id).current.kickoffTeamId, awayTeamId);
  write(file(id, 3), "corrupt");
  fs.rmSync({ path: file(id, 1) });
  assert.equal(s.preGame(id).reason, "defer", "even an orphan step blocks a new game");
  assert.equal(s.load(id).reason, "storage");
});

test("display reuses only an exact frozen prefix, then projects new steps and rejects changed bytes", () => {
  const id = start();
  const writer = store();
  const reader = store();
  const display = () => {
    const run = reader.display(id);
    let next = run.next();
    while (!next.done) next = run.next(true);
    return next.value;
  };
  let view = writer.perform(id, writer.load(id), "SELECT_KICKOFF", t0, homeTeamId);
  view = writer.perform(id, view, "START_GAME", t0 + 1);
  view = writer.perform(id, view, "GOAL", t0 + 2, homeTeamId, undefined, { shirtNumber: 5 });
  const first = display();
  assert.deepEqual(first, view);
  assert.throws(() => { first.current.events[0].teamId = awayTeamId; });
  assert.throws(() => { first.current.clock.journal[0].seq = 4; });
  assert.equal(display().current, first.current);
  view = writer.perform(id, view, "GOAL", t0 + 3, awayTeamId, undefined, { shirtNumber: 5 });
  assert.deepEqual(display(), view);
  assert.equal(first.current.away, 0);
  const path = file(id, 2);
  const raw = fs.platformFile(path);
  const changed = raw.replace(String(t0 + 1), String(t0 + 2));
  assert.notEqual(raw, changed);
  assert.equal(raw.length, changed.length);
  write(path, changed);
  assert.equal(display().reason, "storage");
  assert.equal(reader.perform(id, view, "GOAL", t0 + 4, homeTeamId, undefined, { shirtNumber: 5 }).reason, "storage");
  assert.equal(fs.platformFile(file(id, 5)), null);
  write(path, raw);
  assert.deepEqual(display(), view);
});

test("the list backfills old documents and reads a small row without opening the roster", () => {
  start();
  const id = received("c", 30, "Brașov", "Sibiu", [player("p1", homeTeamId, "Private Player")]);
  const name = matchIndexName(id);
  const files = new Set([name]);
  const original = docs.readForList(watch, id, 0, new Set());
  const raw = fs.platformFile(durablePath(name));
  assert.ok(raw && !raw.includes("Private Player") && !raw.includes("participants"));
  assert.equal(readIndexRow(fs, phone, id), null);
  const reads = [];
  const indexed = createReceivedMatchDocuments({ ...fs, readFileSync(request) {
    reads.push(request.path);
    return fs.readFileSync(request);
  } });
  assert.deepEqual(indexed.readForList(watch, id, 0, files), original);
  assert.deepEqual(reads, [durablePath(name)]);
  write(durablePath(name), raw.slice(0, -5));
  assert.deepEqual(indexed.readForList(watch, id, 0, files), original);
  assert.equal(fs.platformFile(durablePath(name)), raw);
  fs.rmSync({ path: durablePath("forref_received_document_v1." + id + ".json") });
  assert.ok(!docs.ids().includes(id), "an orphan index is never a match");
  assert.equal(store().load(id).ok, false);
});

test("a stale list row cannot enable controls and is repaired from the selected document", async (t) => {
  const id = start();
  const original = docs.readForList(watch, id, 0, new Set());
  assert.ok(storeIndexRow(fs, { ...original, homeName: "Wrong team" }));
  const [list, page] = (await loadPages()).map(spec => Object.create(spec));
  t.after(() => { page.onDestroy(); list.onDestroy(); });
  list.onInit();
  list.build();
  list.openReceived(id);
  page.onInit(passEntry().params);
  page.build();
  assert.equal(page.view.reason, "stale-index");
  assert.ok(!labels().includes("KICK-OFF"));
  assert.deepEqual(readIndexRow(fs, watch, id), original);
  assert.equal(store().load(id).seq, 0);
});

function journal(id, length, writer = store()) {
  let view = writer.perform(id, writer.load(id), "SELECT_KICKOFF", t0, homeTeamId);
  view = writer.perform(id, view, "START_GAME", t0 + 1);
  while (view.ok && view.seq < length) {
    view = writer.perform(id, view, "GOAL", t0 + view.seq, view.seq % 2 ? homeTeamId : awayTeamId, undefined, { shirtNumber: 5 });
  }
  assert.ok(view.ok);
  return view;
}

function readScreen(reader, id) {
  const it = reader.display(id);
  let result = it.next();
  while (!result.done) result = it.next(true);
  return result.value;
}

test("26 steps use three anchored segments and a two-step tail, with full replay on writes", () => {
  const id = start();
  const view = journal(id, 26);
  const reads = [];
  const reader = store({ ...fs, readFileSync(request) {
    if (request.path.includes("forref_rehearsal_v1")) reads.push(request.path);
    return fs.readFileSync(request);
  } });
  assert.deepEqual(readScreen(reader, id), view);
  assert.deepEqual(reads, [8, 16, 24].flatMap(n => [durablePath(segmentName(id, n)), file(id, n)])
    .concat([file(id, 25), file(id, 26)]));
  reads.length = 0;
  assert.ok(reader.perform(id, view, "GOAL", t0 + 26, homeTeamId, undefined, { shirtNumber: 5 }).ok);
  assert.deepEqual(reads.slice(0, 26), Array.from({ length: 26 }, (_, i) => file(id, i + 1)));
  assert.equal(readScreen(reader, id).current.home, 13);
});

test("torn segment, altered segment, old journal and a failed cache write all recover from originals", () => {
  const id = start();
  const path = durablePath(segmentName(id, SEGMENT_SIZE));
  const view = journal(id, SEGMENT_SIZE);
  const raw = fs.platformFile(path);
  const changed = raw.replace(String(t0), String(t0 + 1));
  assert.notEqual(changed, raw);
  for (const partial of ["", raw.slice(0, 10), raw.slice(0, -1), changed, raw + "\nextra"]) {
    write(path, partial);
    assert.deepEqual(readScreen(store(), id), view);
  }
  fs.rmSync({ path });
  assert.deepEqual(readScreen(store(), id), view);
  const other = received("f");
  const failed = store({ ...fs, writeFileSync(request) {
    if (request.path === durablePath(segmentName(other, SEGMENT_SIZE))) throw Error("full");
    fs.writeFileSync(request);
  } });
  const result = journal(other, SEGMENT_SIZE, failed);
  assert.deepEqual(readScreen(store(), other), result);
  write(durablePath(segmentName(other, SEGMENT_SIZE)), raw);
  assert.deepEqual(readScreen(store(), other), result, "another match's cache cannot supply events");
});

test("an anchor or sequence gap cannot be masked by a segment, even on a warm reopen", () => {
  const id = start();
  const view = journal(id, SEGMENT_SIZE);
  const reader = store();
  assert.deepEqual(readScreen(reader, id), view);
  const anchor = file(id, SEGMENT_SIZE);
  const raw = fs.platformFile(anchor);
  write(anchor, raw.slice(0, -1));
  assert.equal(readScreen(reader, id).ok, false);
  write(anchor, raw);
  const earlier = file(id, 3);
  const original = fs.platformFile(earlier);
  write(earlier, original.slice(0, -1));
  assert.equal(reader.perform(id, view, "EMERGENCY_FINISH", null).reason, "storage");
  assert.equal(reader.exportFinished(id), null);
  fs.rmSync({ path: earlier });
  assert.equal(readScreen(reader, id).ok, false);
  for (let seq = 1; seq <= SEGMENT_SIZE; seq++) fs.rmSync({ path: file(id, seq) });
  assert.equal(reader.preGame(id).ok, false);
  assert.equal(readScreen(reader, id).ok, false);
});

test("Sync repairs a torn segment on an unfinished legacy copy without exporting or rewriting steps", async () => {
  const { createWatchSync } = await import("../utils/watch_sync.js");
  const id = start();
  const view = journal(id, 17);
  const a = durablePath(segmentName(id, 8));
  const b = durablePath(segmentName(id, 16));
  const exact = [fs.platformFile(a), fs.platformFile(b)];
  const steps = store().load(id, true).steps;
  fs.rmSync({ path: a });
  write(b, "{");
  const sessionId = "99999999-9999-4999-8999-999999999999";
  assert.ok(createDeviceAssociation(fs).commit(watch, { sessionId, phoneInstallationId: phone, watchInstallationId: watch }));
  const sync = createWatchSync(fs);
  const { peer } = sync.association();
  const requests = [];
  const outcome = await sync.run({
    peer, allocate: () => sessionId, isCurrent: () => true,
    request: async ({ method, params }) => {
      requests.push(method);
      if (method.includes("CONFIGURATION_LIST")) return { ...params, ok: true, disposition: "prepared", matches: [] };
      if (method.includes("TRAINING_PULL")) return { ok: true, requestId: params.requestId, plans: [], hashes: [], remaining: 0 };
      throw Error(method);
    },
  });
  assert.ok(outcome.ok);
  assert.equal(requests.length, 2);
  assert.deepEqual([fs.platformFile(a), fs.platformFile(b)], exact);
  assert.deepEqual(store().load(id, true).steps, steps);
  assert.deepEqual(readScreen(store(), id), view);
});

test("W07–09 Back cancels drafts and only the confirmed observation joins this match", async t => {
  const id = start();
  t.mock.method(Date, "now", () => t0);
  const [, spec] = await loadPages();
  const page = { ...spec };
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  try {
    tap("INCIDENT");
    tap("Safety & Field");
    tap("Person not identified");
    tap("Playing surface");
    const stale = callback("Confirm observation");
    swipe(GESTURE_RIGHT, 4);
    stale();
    assert.equal(store().load(id).seq, 0);
    tap("INCIDENT");
    tap("Disciplinary");
    tap("Știința");
    tap("Skip details");
    tap("Confirm observation");
    const entry = store().load(id).current;
    assert.equal(entry.events[0].observation, "DISCIPLINE");
    assert.equal(entry.events[0].teamId, homeTeamId);
    assert.equal(entry.events[0].period, null);
    assert.equal(entry.clock.phase, "READY");
    assert.equal(entry.cards.length, 0);
    swipe(GESTURE_RIGHT);
    assert.equal(backs.length, 1);
  } finally { page.onDestroy(); }
});

test("W08 projects all ten phases, crosses delayed ticks and stops its timer after 15 min", async t => {
  const { warmPhase } = await import("../utils/officiate_pregame.js");
  const id = start();
  const [, spec] = await loadPages();
  let now = t0;
  let tick;
  t.mock.method(Date, "now", () => now);
  t.mock.method(globalThis, "setInterval", fn => { tick = fn; return 42; });
  t.mock.method(globalThis, "clearInterval", () => { tick = null; });
  for (let i = 0; i < 8; i++) {
    const next = warmPhase((4 + i) * min);
    assert.equal(next.name, i % 2 ? "warmRest" : "warmWork");
    assert.equal(next.round, Math.floor(i / 2) + 1);
  }
  const page = { ...spec };
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  try {
    tap("WARM-UP");
    tap("START");
    now += 11 * min + 30000;
    tick();
    assert.ok(labels().includes("RECOVERY") && labels().includes("00:30"));
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("Stop"));
    swipe(GESTURE_LEFT);
    now += 30000;
    tick();
    assert.ok(labels().includes("COOLDOWN") && labels().includes("03:00"));
    now += 3 * min;
    tick();
    assert.equal(tick, null);
    assert.ok(labels().includes("Finished reported"));
    tap("Return to Pre-Match");
    assert.equal(store().load(id).seq, 0);
  } finally { page.onDestroy(); }
});

test("W12.1 pressed frames, Back, numbers, substitutions, prior caution and archived review", async t => {
  const id = start();
  const writer = store();
  let now = t0;
  t.mock.method(Date, "now", () => now);
  const [, spec] = await loadPages();
  const page = { ...spec };
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  try {
    tap("KICK-OFF");
    tap("Știința");
    tap("START GAME");
    tap("Știința");
    const frames = liveWidgets().filter(n => n.type === "stroke");
    const buttons = liveWidgets().filter(n => n.type === "button");
    assert.equal(frames.length, 4);
    for (let i = 0; i < 4; i++) {
      buttons[i].emit("down");
      assert.deepEqual(frames.map(n => n.visible), frames.map((_, j) => i === j));
      buttons[i].emit("out");
      assert.ok(frames.every(n => !n.visible));
    }
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("1ST HALF"));
    tap("Oaspeți");
    tap("GOAL");
    tap("8");
    const cancelled = callback("✓");
    swipe(GESTURE_RIGHT, 2);
    cancelled();
    assert.equal(writer.load(id).seq, 2);
    now += 17 * min;
    tap("Știința");
    tap("GOAL");
    tap("1");
    tap("⌫");
    tap("0");
    tap("5");
    tap("✓");
    tap("Oaspeți");
    tap("YELLOW CARD");
    tap("5");
    tap("✓");
    tap("SKIP");
    tap("Oaspeți");
    tap("YELLOW CARD");
    tap("5");
    assert.ok(liveWidgets().some(n => n.props.text === "Prior caution — review" && n.visible));
    tap("⌫");
    assert.ok(liveWidgets().some(n => n.props.text === "Prior caution — review" && !n.visible));
    swipe(GESTURE_RIGHT, 2);
    tap("Știința");
    tap("SUBS");
    tap("Știința");
    tap("7");
    tap("✓");
    tap("7");
    tap("✓");
    assert.ok(labels().includes("IN"));
    tap("⌫");
    tap("1");
    tap("8");
    tap("✓");
    tap("CONFIRM");
    tap("VIEW SUBS (1)");
    assert.ok(labels().includes("07") && labels().includes("18"));
    swipe(GESTURE_RIGHT);
    tap("DONE");
    const reread = store();
    let state = reread.load(id);
    assert.deepEqual(state.current.events.map(e => [e.kind, e.shirtNumber, e.incomingNumber]), [
      ["GOAL", 5, undefined], ["CARD", 5, undefined], ["SUBSTITUTION", 7, 18],
    ]);
    for (const action of ["END_FIRST_HALF", "START_SECOND_HALF", "FULL_TIME", "FINISH"]) {
      state = reread.perform(id, state, action, ++now);
    }
    const group = reread.exportFinished(id);
    assert.equal(JSON.parse(group.steps[2]).shirtNumber, 5);
    assert.equal(JSON.parse(group.steps[4]).incomingNumber, 18);
    page.onHide();
    page.onShow();
    tap("MATCH EVENTS");
    tap("Goals");
    assert.ok(labels().includes("05") && labels().includes("17’"));
    assert.equal(store().load(id).key, state.key);
  } finally { page.onDestroy(); }
});

test("new goals require 1–99, legacy unnumbered goals replay without changing the saved bytes", () => {
  const id = start();
  const writer = store();
  const toss = writer.perform(id, writer.load(id), "SELECT_KICKOFF", t0, homeTeamId);
  const live = writer.perform(id, toss, "START_GAME", t0);
  for (const shirtNumber of [undefined, null, 0, 100, -1, 1.5, "05"]) {
    assert.equal(writer.perform(id, live, "GOAL", t0, homeTeamId, undefined, { shirtNumber }).reason, "action");
  }
  assert.equal(writer.perform(id, live, "SUBSTITUTION", t0, awayTeamId, undefined,
    { shirtNumber: 14, incomingNumber: 14 }).reason, "action");
  assert.equal(writer.perform(id, live, "PAUSE", t0, null, undefined, { shirtNumber: 9 }).reason, "action");
  const legacy = JSON.stringify({ schema: "forref.rehearsal-step.v1", ...live.binding,
    seq: 3, previous: live.key, action: "GOAL", at: t0, team: homeTeamId });
  const raw = legacy.slice(0, -1) + ',"digest":"' + sha256Hex(legacy) + '"}';
  write(file(id, 3), raw);
  const restored = store().load(id);
  assert.equal(restored.current.home, 1);
  assert.equal(restored.current.events[0].shirtNumber, undefined);
  assert.ok(writer.perform(id, restored, "GOAL", t0 + min, awayTeamId, undefined, { shirtNumber: 99 }).ok);
  assert.equal(fs.platformFile(file(id, 3)), raw);
  assert.equal(store().load(id).current.events[1].shirtNumber, 99);
});

test("added-time controls, pause and the safety limit show continuous digits without plus", async t => {
  start();
  const id = received("c", 45);
  const writer = store();
  const toss = writer.perform(id, writer.load(id), "SELECT_KICKOFF", t0, homeTeamId);
  assert.ok(writer.perform(id, toss, "START_GAME", t0).ok);
  let now = t0 + 47 * min + 18000;
  t.mock.method(Date, "now", () => now);
  const [, spec] = await loadPages();
  const page = { ...spec };
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  try {
    assert.ok(labels().includes("47:18"));
    swipe(GESTURE_RIGHT);
    tap("PAUSE");
    assert.ok(labels().some(text => text?.includes("47:18")));
    assert.ok(!labels().some(text => text?.includes("+")));
    now += min;
    tap("RESUME");
    swipe(GESTURE_LEFT);
    assert.ok(labels().includes("47:18"));
    page.onHide();
    now = t0 + 76 * min;
    page.onShow();
    assert.ok(labels().some(text => text?.includes("75:00")));
    assert.ok(!labels().some(text => text?.includes("+")));
    assert.equal(writer.load(id).current.clock.phase, "FIRST_HALF_RUNNING");
    tap("END 1ST HALF");
    assert.deepEqual(labels().filter(Boolean), ["CONFIRM", "BACK"]);
    tap("CONFIRM");
    tap("START 2ND HALF");
    now += 76 * min;
    page.onHide();
    page.onShow();
    tap("FULL TIME");
    assert.deepEqual(labels().filter(Boolean), ["CONFIRM", "BACK"]);
    tap("CONFIRM");
    assert.equal(writer.load(id).current.clock.phase, "FULL_TIME");
    assert.equal(writer.load(id).current.finished, false);
  } finally { page.onDestroy(); }
});

for (const round of [false, true]) {
  test("OFFICIATE reserves room for three wide capitals and keeps kits clear " + (round ? "round" : "rect"), async t => {
    start();
    const id = received("c", 45, "Western Wanderers", "Away Club");
    const assignmentHash = store().load(id).header.contentHash;
    const home = { abbreviation: "WWW", primary: "D94879", secondary: "592889" };
    const away = { abbreviation: "MWM", primary: "511045", secondary: "CE7690" };
    assert.ok(storeMatchPresentation(fs, id, assignmentHash, { matchId: id, assignmentHash, home, away }));
    const [, spec] = await loadPages();
    const before = globalThis.testDeviceInfo;
    const width = round ? 480 : 390;
    globalThis.testDeviceInfo = { width, height: round ? 480 : 450, screenShape: round ? 1 : 0 };
    const page = { ...spec };
    const label = text => liveWidgets().find(n => n.props.text === text)?.props;
    const check = () => {
      for (const [index, kit] of [home, away].entries()) {
        const node = label(kit.abbreviation);
        assert.ok(node, kit.abbreviation);
        // Three Inter Medium W glyphs advance 3.01 em, before rounding.
        const half = 1.51 * node.text_size;
        assert.ok(node.w >= 2 * half + 8, "width must include native text padding");
        const center = node.x + node.w / 2;
        const stripe = liveWidgets().find(n => n.props.color === parseInt(kit.primary, 16)).props;
        assert.ok(index ? stripe.x > center + half : stripe.x + stripe.w < center - half);
        assert.ok(index ? node.x > width / 2 : node.x + node.w < width / 2);
      }
    };
    t.mock.method(Date, "now", () => t0);
    try {
      page.onInit(JSON.stringify({ matchId: id }));
      page.build();
      const names = label("WWW vs MWM");
      assert.ok(names.w >= names.text_size * 7.8);
      tap("KICK-OFF");
      check();
      tap("MWM");
      check();
      tap("START GAME");
      check();
      swipe(GESTURE_LEFT);
      check();
      swipe(GESTURE_RIGHT);
      tap("WWW");
      tap("GOAL");
      assert.ok(label("WWW").w >= 90);
      swipe(GESTURE_RIGHT, 2);
      tap("MWM");
      tap("SUBS");
      check();
      tap("MWM");
      assert.ok(label("MWM").w >= 90);
      assert.equal(store().load(id).seq, 2);
    } finally {
      page.onDestroy();
      globalThis.testDeviceInfo = before;
    }
  });
}

test("missing kit abbreviation keeps the list initials after match selection", async () => {
  start();
  const id = received("b", 45, "Știința Târgu Mureș", "Real Madrid");
  const assignmentHash = store().load(id).header.contentHash;
  assert.ok(storeMatchPresentation(fs, id, assignmentHash, {
    matchId: id, assignmentHash, home: { abbreviation: "  " }, away: { abbreviation: "RMA" },
  }));
  const [, spec] = await loadPages();
  const page = { ...spec };
  try {
    page.onInit(JSON.stringify({ matchId: id }));
    page.build();
    assert.ok(labels().includes("ȘTM vs RMA"));
    tap("KICK-OFF");
    assert.ok(labels().includes("ȘTM") && labels().includes("RMA"));
    tap("ȘTM");
    assert.ok(labels().includes("Kick-off · ȘTM"));
  } finally { page.onDestroy(); }
});

function throughRegulation(id, duration = 45) {
  const writer = store();
  let view = writer.load(id);
  const act = (action, minutes, team, details) => {
    view = writer.perform(id, view, action, t0 + minutes * min, team, undefined, details);
    assert.ok(view.ok, action);
  };
  act("SELECT_KICKOFF", 0, homeTeamId);
  act("START_GAME", 0);
  act("GOAL", 3, homeTeamId, { shirtNumber: 8 });
  act("END_FIRST_HALF", duration + 2);
  act("START_SECOND_HALF", duration + 17);
  act("FULL_TIME", 2 * duration + 20);
  return view;
}

test("only 2 × 45 offers extra time, regardless of score, and only before Finish", async t => {
  start();
  const [, spec] = await loadPages();
  const now = t0 + 150 * min;
  t.mock.method(Date, "now", () => now);
  for (const [digit, minutes] of [["c", 30], ["d", 35], ["e", 45], ["f", 50]]) {
    const id = received(digit, minutes);
    const view = throughRegulation(id, minutes);
    const page = { ...spec };
    page.onInit(JSON.stringify({ matchId: id }));
    page.build();
    try {
      assert.equal(labels().includes("EXTRA TIME"), minutes === 45);
      assert.equal(store().perform(id, view, "START_EXTRA_TIME", now).ok, minutes === 45);
      assert.ok(!rehearsalActions(view.current, now, 252).includes("START_EXTRA_TIME"));
    } finally { page.onDestroy(); }
  }
});

test("extra time keeps UTC anchors, the four event periods, stoppage and final review across sleep", async t => {
  start();
  const id = received("c", 45);
  const state = throughRegulation(id);
  const before = fs.platformFile(file(id, state.seq));
  let now = t0 + 114 * min;
  const startExtra = now;
  const [, spec] = await loadPages();
  t.mock.method(Date, "now", () => now);
  let tick;
  t.mock.method(globalThis, "setInterval", (callback, ms) => {
    if (ms === 500) tick = callback;
    return ms;
  });
  t.mock.method(globalThis, "clearInterval", ms => { if (ms === 500) tick = null; });
  const page = { ...spec };
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  const reopen = () => { page.onHide(); page.onShow(); };
  try {
    assert.ok(labels().includes("2ND HALF ENDED"));
    const begin = callback("EXTRA TIME");
    begin();
    begin();
    assert.equal(store().load(id).seq, state.seq + 1);
    assert.ok(labels().includes("90:00") && labels().includes("EXTRA TIME · 1ST HALF"));
    swipe(GESTURE_RIGHT);
    tap("PAUSE");
    now += 2 * min;
    tap("RESUME");
    swipe(GESTURE_LEFT);
    now += 10 * min;
    reopen();
    assert.ok(labels().includes("100:00"));
    tap("Oaspeți");
    tap("GOAL");
    tap("7");
    tap("✓");
    now += 5 * min;
    tick();
    assert.ok(labels().includes("105:00"));
    now += 18000;
    tick();
    assert.ok(labels().includes("105:18"));
    assert.ok(!labels().some(text => text?.includes("+")));
    swipe(GESTURE_RIGHT);
    tap("END ET 1");
    tap("CONFIRM");
    assert.ok(labels().includes("EXTRA TIME BREAK") && labels().includes("00:00"));
    const whistle = now;
    now += 1700;
    tick();
    assert.ok(labels().includes("00:01"));
    tap("MATCH EVENTS");
    tap("Goals");
    assert.ok(labels().includes("07") && labels().includes("100’"));
    now += 2 * min;
    swipe(GESTURE_RIGHT, 2);
    assert.ok(labels().includes("02:01"));
    now = whistle + 16 * min + 9000;
    reopen();
    assert.ok(labels().includes("16:09"));
    tap("START 2ND HALF");
    assert.ok(labels().includes("105:00") && labels().includes("EXTRA TIME · 2ND HALF"));
    now += min;
    tap("Știința");
    tap("YELLOW CARD");
    tap("8");
    tap("✓");
    tap("SKIP");
    swipe(GESTURE_LEFT);
    assert.ok(labels().includes("CAUTIONS") && labels().includes("106’"));
    swipe(GESTURE_RIGHT, 2);
    tap("SUSPEND");
    tap("SUSPEND");
    now += min;
    tap("RESUME GAME");
    swipe(GESTURE_LEFT);
    now += 14 * min;
    reopen();
    assert.ok(labels().includes("120:00"));
    now += 43000;
    tick();
    assert.ok(labels().includes("120:43"));
    swipe(GESTURE_RIGHT);
    tap("END ET 2");
    tap("CONFIRM");
    reopen();
    assert.ok(labels().includes("120 MIN ENDED") && labels().includes("PENALTY KICKS"));
    assert.ok(!labels().includes("EXTRA TIME"));
    const final = store().load(id);
    assert.equal(final.current.finished, false);
    assert.equal(store().perform(id, final, "START_EXTRA_TIME", now).reason, "action");
    assert.equal(store().exportFinished(id), null);
    tap("FULL TIME");
    swipe(GESTURE_RIGHT);
    tap("FULL TIME");
    tap("CONFIRM");
    reopen();
    assert.ok(labels().includes("1–1") && labels().includes("SYNC MATCH"));
    tap("MATCH EVENTS");
    tap("Disciplinary sanctions");
    assert.ok(labels().includes("106’"));
    const completed = store().load(id);
    assert.deepEqual(completed.current.events.map(e => [e.period, e.time, e.shirtNumber]),
      [[1, "03:00", 8], [3, "100:00", 7], [4, "106:00", 8]]);
    const steps = store().exportFinished(id).steps.map(raw => JSON.parse(raw));
    assert.deepEqual(steps.filter(s => s.action === "START_EXTRA_TIME").map(s => s.at), [startExtra]);
    assert.equal(steps.at(-1).action, "FINISH");
    assert.equal(fs.platformFile(file(id, state.seq)), before);
  } finally { page.onDestroy(); }
});

test("extra period boundaries have independent alerts and enforce the 15 + 30 minute guard", async t => {
  start();
  const id = received("c", 45);
  const s = store();
  const ended = throughRegulation(id);
  const at = ended.current.at;
  const first = s.perform(id, ended, "START_EXTRA_TIME", at);
  assert.equal(rehearsalFace(first.current, at - 1), null);
  assert.equal(rehearsalClockStage(first.current, at + 15 * min), "added");
  assert.equal(rehearsalFace(first.current, at + 16 * min), "105 + 01:00");
  assert.equal(rehearsalClockStage(first.current, at + 45 * min), "limit");
  assert.equal(s.perform(id, first, "END_FIRST_HALF_AT_LIMIT", at + 44 * min).reason, "action");
  const pause = s.perform(id, first, "END_FIRST_HALF_AT_LIMIT", at + 48 * min);
  assert.equal(rehearsalBreakFace(pause.current, at + 48 * min), "00:00");
  const second = s.perform(id, pause, "START_SECOND_HALF", at + 50 * min);
  assert.equal(rehearsalFace(second.current, at + 50 * min), "105:00");
  assert.equal(rehearsalFace(second.current, at + 66 * min), "120 + 01:00");
  const end = s.perform(id, second, "FULL_TIME_AT_LIMIT", at + 96 * min);
  assert.equal(rehearsalFace(end.current, at + 98 * min), "120 + 30:00");
  const [, spec] = await loadPages();
  const page = { ...spec, timeAlerts: new Set(["1:added", "2:added"]) };
  globalThis.forrefHapticModes = [];
  t.after(() => delete globalThis.forrefHapticModes);
  for (let i = 0; i < 2; i++) {
    page.updatePeriodAlert(first.current, at + 15 * min, true);
    page.updatePeriodAlert(second.current, at + 65 * min, true);
  }
  assert.deepEqual(globalThis.forrefHapticModes, [3, 3]);
});

test("right swipe unwinds OFFICIATE one screen at a time without confirming or undoing play", async t => {
  const id = start();
  const [listSpec, spec] = await loadPages();
  const list = { ...listSpec };
  list.onInit();
  list.build();
  swipe(GESTURE_RIGHT);
  assert.equal(backs.length, 1);
  list.onDestroy();
  const page = { ...spec };
  t.mock.method(Date, "now", () => t0);
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  try {
    tap("WARM-UP");
    tap("Intervals");
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("START") && !page.warm.details);
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("KICK-OFF"));
    assert.equal(emitGesture(GESTURE_LEFT), false);
    assert.equal(backs.length, 1);
    tap("KICK-OFF");
    tap("Știința");
    tap("START GAME");
    swipe(GESTURE_LEFT);
    tap("Știința");
    tap("GOAL");
    tap("6");
    swipe(GESTURE_RIGHT);
    assert.equal(page.event.kind, undefined);
    tap("YELLOW CARD");
    tap("6");
    swipe(GESTURE_LEFT);
    tap("TEAM OFFICIAL · NOT LISTED");
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("TEAM OFFICIAL · NOT LISTED"));
    swipe(GESTURE_RIGHT);
    assert.equal(page.event.digits, "6");
    swipe(GESTURE_RIGHT);
    tap("SUBS");
    tap("Oaspeți");
    tap("7");
    tap("✓");
    tap("8");
    tap("✓");
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("IN"));
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("OUT"));
    swipe(GESTURE_RIGHT);
    assert.equal(page.event.mode, "summary");
    swipe(GESTURE_RIGHT);
    assert.equal(page.event.team, homeTeamId);
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("CAUTIONS"));
    assert.equal(store().load(id).seq, 2);
    assert.equal(backs.length, 1);
  } finally { page.onDestroy(); }
});

test("one strong tap follows each recorded event, never a draft, double tap, failed write or replay", async t => {
  const id = start();
  const [, spec] = await loadPages();
  const page = { ...spec };
  t.mock.method(Date, "now", () => t0);
  const modes = globalThis.forrefHapticModes = [];
  const persisted = [];
  const startMotor = Vibrator.prototype.start;
  t.mock.method(Vibrator.prototype, "start", function (...args) {
    persisted.push(store().load(id).current.events.length);
    return startMotor.apply(this, args);
  });
  t.after(() => { page.onDestroy(); delete globalThis.forrefHapticModes; fs.setWriteFailure(null); });
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  tap("INCIDENT");
  tap("Disciplinary");
  tap("Știința");
  tap("Skip details");
  assert.deepEqual(modes, []);
  tap("Confirm observation");
  tap("KICK-OFF");
  tap("Știința");
  tap("START GAME");
  tap("Știința");
  tap("GOAL");
  tap("✓");
  tap("8");
  fs.setWriteFailure(file(id, 4));
  tap("✓");
  fs.setWriteFailure(null);
  assert.deepEqual(modes, [VIBRATOR_SCENE_SHORT_STRONG, VIBRATOR_SCENE_SHORT_STRONG]);
  assert.equal(store().load(id).current.home, 0);
  tap("Știința");
  tap("GOAL");
  tap("8");
  const save = callback("✓");
  save();
  save();
  tap("Oaspeți");
  tap("YELLOW CARD");
  tap("6");
  tap("✓");
  tap("SKIP");
  tap("Știința");
  tap("RED CARD");
  swipe(GESTURE_LEFT);
  tap("TEAM OFFICIAL · NOT LISTED");
  tap("SKIP");
  tap("Știința");
  tap("SUBS");
  tap("Oaspeți");
  tap("6");
  tap("✓");
  tap("9");
  tap("✓");
  assert.equal(modes.length, 5);
  tap("CONFIRM");
  page.onHide();
  page.onShow();
  assert.deepEqual(persisted, [1, 1, 2, 3, 4, 5]);
  assert.deepEqual(modes, Array(6).fill(VIBRATOR_SCENE_SHORT_STRONG));
});

test("event haptic falls back only on rejection and motor failure cannot block a goal", async t => {
  const id = start();
  const [, spec] = await loadPages();
  const page = { ...spec };
  const attempts = [];
  t.mock.method(Vibrator.prototype, "start", function (options) {
    attempts.push(options);
    if (!options) return false;
    throw new Error("motor unavailable");
  });
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  try {
    tap("KICK-OFF");
    tap("Știința");
    tap("START GAME");
    tap("Știința");
    tap("GOAL");
    tap("8");
    tap("✓");
    const fallback = [undefined, { mode: VIBRATOR_SCENE_SHORT_STRONG }];
    assert.deepEqual(attempts, [...fallback, ...fallback]); // Start and the goal.
    assert.equal(store().load(id).current.home, 1);
    assert.ok(labels().includes("1ST HALF"));
  } finally { page.onDestroy(); }
});

test("clock confirmations follow persisted commands, alarms exclude pause, suspension, break and added time", async t => {
  start();
  const id = received("c", 45);
  const [, spec] = await loadPages();
  const { checkMatchAlerts } = await import("../utils/match_alerts.js");
  const page = { ...spec };
  const cues = globalThis.forrefHapticModes = [];
  const alarms = new Map();
  let next = 0, now = t0;
  globalThis.forrefAlarm = {
    set(item) { alarms.set(++next, item); return next; },
    cancel(key) { alarms.delete(key); },
  };
  t.mock.method(Date, "now", () => now);
  t.after(() => {
    fs.setWriteFailure(null);
    page.onDestroy();
    delete globalThis.forrefHapticModes;
    delete globalThis.forrefAlarm;
  });
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  const act = (action, at, cue, team) => {
    now = t0 + at * min;
    const before = page.view;
    page.commit(before, action, team);
    assert.deepEqual(cues.splice(0), cue ? [cue] : [], action);
    page.commit(before, action, team);
    assert.deepEqual(cues, [], "stale " + action);
  };
  act("SELECT_KICKOFF", 0, null, homeTeamId);
  act("START_GAME", 0, 2);
  assert.equal(alarms.get(1).time, (t0 + 45 * min) / 1000);
  fs.setWriteFailure(file(id, 3));
  act("PAUSE", 1, null);
  fs.setWriteFailure(null);
  assert.equal(alarms.size, 1);
  act("PAUSE", 2, 2);
  assert.equal(alarms.size, 0);
  act("RESUME", 5, 2);
  assert.equal(alarms.get(2).time, (t0 + 48 * min) / 1000);
  act("SUSPEND_GAME", 8, 2);
  assert.equal(alarms.size, 0);
  act("RESUME_GAME", 12, 2);
  const end = t0 + 52 * min;
  assert.equal(alarms.get(3).time, end / 1000);
  const current = page.view.current;
  page.onHide();
  checkMatchAlerts(end - 1);
  assert.deepEqual(cues, []);
  checkMatchAlerts(end);
  checkMatchAlerts(end + 1);
  now = end + 500;
  page.onShow();
  page.updatePeriodAlert(current, now, true);
  assert.deepEqual(cues.splice(0), [3]);
  act("END_FIRST_HALF", 53, 4);
  assert.equal(alarms.size, 0);
  act("START_SECOND_HALF", 68, 2);
  now = t0 + 113 * min;
  assert.equal(alarms.get(4).time, now / 1000);
  page.updatePeriodAlert(page.view.current, now - 1, true);
  assert.deepEqual(cues, []);
  page.updatePeriodAlert(page.view.current, now, true);
  checkMatchAlerts(now + 100);
  assert.deepEqual(cues.splice(0), [3]);
  assert.equal(page.view.current.clock.phase, "SECOND_HALF_RUNNING");
  act("FULL_TIME", 116, 4);
  assert.equal(alarms.size, 0);
  act("START_EXTRA_TIME", 118, 2);
  assert.equal(alarms.get(5).time, (t0 + 133 * min) / 1000);
  checkMatchAlerts(t0 + 133 * min);
  page.updatePeriodAlert(page.view.current, t0 + 133 * min, true);
  assert.deepEqual(cues.splice(0), [3], "105:00");
  act("END_FIRST_HALF", 134, 4);
  act("START_SECOND_HALF", 135, 2);
  assert.equal(alarms.get(6).time, (t0 + 150 * min) / 1000);
  page.updatePeriodAlert(page.view.current, t0 + 150 * min, true);
  checkMatchAlerts(t0 + 150 * min);
  assert.deepEqual(cues.splice(0), [3], "120:00");
  act("FULL_TIME", 151, 4);
  act("FINISH", 152, 4);
  assert.equal(alarms.size, 0);
});

test("PRE-MATCH opens only its offline pinned plan and keeps the match clock untouched", async t => {
  const matchId = start();
  const [, spec] = await loadPages();
  const { storeWarmup } = await import("../utils/match_warmup.js");
  const { parseTrainingPlan, trainingHash } = await import("../utils/training_session.js");
  const plan = parseTrainingPlan({
    schema: "forref.training.plan.v1", planId: "dddddddd-dddd-4ddd-8ddd-dddddddddddd",
    revision: 1, name: "Încălzire",
    blocks: [{ id: phone, role: "work", name: "Alergare", durationMs: 180000 }],
  });
  const warmup = { matchId, phoneInstallationId: phone, watchInstallationId: watch };
  assert.ok(storeWarmup(matchId, warmup, plan, trainingHash(plan)));
  const page = { ...spec };
  t.after(() => page.onDestroy());
  page.onInit(JSON.stringify({ matchId }));
  page.build();
  tap("WARM-UP");
  assert.equal(pushes.length, 1);
  assert.equal(pushes[0].url, "page/gt/train-warm/index.page");
  assert.deepEqual(JSON.parse(pushes[0].params), { planId: plan.planId, warmup });
  assert.equal(store().load(matchId).seq, 0);
});

test("150 inventory publishes scoped last clock, score and preferences without advancing the record", async t => {
  const { createWatchSync } = await import("../utils/watch_sync.js");
  const { rehearsalDisplay } = await import("../utils/match_rehearsal.js");
  const id = start();
  const app = { globalData: {} };
  const old = globalThis.getApp;
  globalThis.getApp = () => app;
  t.after(() => { globalThis.getApp = old; });
  const sessionId = "99999999-9999-4999-8999-999999999999";
  assert.ok(createDeviceAssociation(fs).commit(watch, { sessionId, phoneInstallationId: phone, watchInstallationId: watch }));
  const journal = store();
  const selected = journal.perform(id, journal.load(id), "SELECT_KICKOFF", t0, homeTeamId);
  const started = journal.perform(id, selected, "START_GAME", t0 + 100);
  assert.ok(started.ok);
  t.mock.method(Date, "now", () => t0 + 60100);
  const sync = createWatchSync(fs);
  const { peer } = sync.association();
  const prefs = { time:"remaining", half:"continuous", language:"romanian" };
  const sent = [];
  const options = { peer, allocate: () => sessionId, isCurrent: () => true,
    request: async ({ method, params }) => {
      if (method.includes("CONFIGURATION_LIST")) return { ...params, ok: true, disposition: "prepared", matches: [] };
      if (method.includes("TRAINING_PULL")) return { ok:true,requestId:params.requestId,plans:[],hashes:[],remaining:0,inventory:1,preferences:prefs };
      if (method === "WATCH_SNAPSHOT_V1") {
        sent.push(params);
        return {ok:true,requestId:params.requestId,seq:params.seq};
      }
      throw Error(method);
    },
  };
  assert.ok((await sync.run(options)).ok);
  assert.ok((await sync.run(options)).ok);
  assert.deepEqual(sent.map(s => s.seq), [1,2]);
  assert.deepEqual(sent[0].preferences, prefs);
  assert.deepEqual(sent[0].summary, {
    transfers: [], matchesStored: 0, plansStored: 0, sessionsReceived: 0, sessionsPending: 0,
  });
  assert.equal(sent[0].matches[0].status.time,"01:00");
  assert.equal(sent[0].matches[0].status.home,0);
  assert.equal(rehearsalDisplay(started.current, Date.now(), prefs), "29:00");
  assert.equal(rehearsalDisplay(started.current,t0+31*min,prefs),rehearsalFace(started.current,t0+31*min));
  assert.equal(journal.load(id).key, started.key);
});

test("FWATCH 08 uses two full halves with independent pressed labels in EN and RO", async t => {
  await loadPages();
  const { clear, metrics } = await import("../utils/chrome.js");
  const { paintMatchConfirmation } = await import("../utils/rehearsal_master_surface.js");
  const initial = app.globalData;
  const device = globalThis.testDeviceInfo;
  t.after(() => {
    clear();
    app.globalData = initial;
    globalThis.testDeviceInfo = device;
  });
  for (const round of [false, true]) {
    const width = round ? 480 : 390;
    const height = round ? 480 : 450;
    globalThis.testDeviceInfo = { width, height, screenShape: round ? 1 : 0 };
    for (const ro of [false, true]) {
      app.globalData = { display: "A", localeTest: ro ? "ro-RO" : "en-US" };
      clear();
      const calls = [];
      paintMatchConfirmation(metrics(), () => calls.push(0), () => calls.push(1));
      const lines = liveWidgets().filter(n => n.props.text).map(n => n.props);
      const targets = liveWidgets().filter(n => n.props.click_func);
      assert.deepEqual(lines.map(p => p.text), ro ? ["CONFIRMĂ", "ÎNAPOI"] : ["CONFIRM", "BACK"]);
      assert.equal(targets.length, 2);
      const colors = () => lines.map(p => p.color);
      assert.deepEqual(colors(), [0xffffff, 0xffffff]);
      for (const [i, hit] of targets.entries()) {
        const { x, y, w, h } = hit.props;
        assert.deepEqual([x, y, w, h], [0, i * height / 2, width, height / 2]);
        const label = lines[i];
        assert.equal(label.font, "fonts/inter-semibold.ttf");
        assert.equal(label.text_size, round ? 56 : 54);
        assert.equal(label.x + label.w / 2, width / 2);
        assert.ok(Math.abs(label.y + label.h / 2 - (i + 0.5) * height / 2) <= 0.5);
        for (const end of ["out", "up"]) {
          hit.emit("down");
          assert.deepEqual(colors(), i ? [0xffffff, 0x3fc3be] : [0x3fc3be, 0xffffff]);
          hit.emit(end);
          assert.deepEqual(colors(), [0xffffff, 0xffffff]);
        }
        assert.equal(calls.length, i);
        hit.props.click_func();
      }
      assert.deepEqual(calls, [0, 1]);
    }
  }
});

test("Match List recovers from native render failure and reopens the verified match offline", async t => {
  const matchId = start();
  const [list, page] = (await loadPages()).map(spec => Object.create(spec));
  t.after(() => {
    delete globalThis.forrefRejectWidget;
    page.onDestroy();
    list.onDestroy();
  });
  list.onInit();
  list.build();
  list.openReceived(matchId);
  list.onHide();
  const route = passEntry();
  assert.equal(route.url, "page/gt/match-rehearsal/index.page");
  page.onInit(route.params);
  globalThis.forrefRejectWidget = (_, props) => props.text === "KICK-OFF";
  page.build();
  assert.ok(labels().includes("RETRY") && labels().includes("BACK"));
  assert.equal(page.view, null);
  const retry = callback("RETRY");
  delete globalThis.forrefRejectWidget;
  retry();
  assert.equal(page.matchId, matchId);
  assert.ok(labels().includes("KICK-OFF"));
  tap("KICK-OFF");
  retry();
  assert.ok(labels().includes("Știința"));
  assert.equal(store().load(matchId).seq, 0);
});

test("a running match opens from the list without a native loading container, with single-use confirmations", async t => {
  start();
  const matchId = received("c", 45);
  const live = journal(matchId, 2);
  let now = t0 + 45 * min + 1;
  t.mock.method(Date, "now", () => now);
  const [list, page] = (await loadPages()).map(spec => Object.create(spec));
  t.after(() => {
    delete globalThis.forrefRejectWidget;
    page.onDestroy();
    list.onDestroy();
  });
  list.onInit();
  list.build();
  globalThis.forrefRejectWidget = (_, props) => props.modal === 1;
  list.openReceived(matchId);
  assert.deepEqual(labels().filter(Boolean), ["Loading match…"]);
  list.onHide();
  page.onInit(JSON.parse(passEntry().params));
  page.build();
  delete globalThis.forrefRejectWidget;
  assert.equal(page.view.key, live.key);
  assert.ok(labels().includes("45:00"));
  swipe(GESTURE_RIGHT);
  tap("END 1H");
  assert.deepEqual(labels().filter(Boolean), ["CONFIRM", "BACK"]);
  const cancelled = callback("CONFIRM");
  tap("BACK");
  cancelled();
  assert.equal(store().load(matchId).key, live.key);
  tap("END 1H");
  const commit = callback("CONFIRM");
  commit();
  commit();
  assert.equal(store().load(matchId).seq, 3);
  assert.ok(labels().includes("START 2ND HALF"));
  now += 15 * min;
  tap("START 2ND HALF");
  now += 45 * min;
  swipe(GESTURE_RIGHT);
  tap("END GAME");
  tap("CONFIRM");
  assert.equal(store().load(matchId).current.finished, false);
  tap("FINISH");
  tap("BACK");
  assert.equal(store().exportFinished(matchId), null);
  tap("FINISH");
  tap("CONFIRM");
  assert.equal(store().exportFinished(matchId).count, 6);
});

for (const finished of [false, true]) {
  test("159 list releases its native row before routing and reopens offline, finished=" + finished, async t => {
    const id = start();
    const writer = store();
    if (finished) assert.ok(writer.perform(id, throughRegulation(id, 30), "FINISH", t0 + 81 * min).ok);
    const original = writer.load(id);
    const [listSpec, pageSpec] = await loadPages();
    const list = Object.create(listSpec);
    const page = Object.create(pageSpec);
    t.after(() => {
      delete globalThis.forrefDeferTimers;
      delete globalThis.forrefDeferredTimer;
      list.onDestroy();
      page.onDestroy();
    });
    list.onInit();
    list.build();
    const row = liveWidgets().find(node => node.type === "button" && node.props.click_func);
    globalThis.forrefDeferTimers = true;
    row.props.click_func();
    row.props.click_func();
    assert.ok(liveWidgets().includes(row), "never destroy the target in its own callback");
    const retire = globalThis.forrefDeferredTimer;
    retire();
    assert.ok(labels().includes("Loading match…"));
    assert.equal(replaces.length, 0);
    globalThis.forrefDeferredTimer();
    assert.equal(replaces.length, 1);
    assert.equal(pushes.length, 0);
    delete globalThis.forrefDeferTimers;
    list.onHide();
    assert.ok(labels().includes("Loading match…"), "keep the last outgoing frame until replacement");
    assert.equal(list._loadingPanel.timer, null);
    list.onDestroy();
    page.onInit(passEntry().params);
    page.build();
    assert.equal(page.view.key, original.key);
    assert.ok(labels().includes(finished ? "SYNC MATCH" : "KICK-OFF"));
    swipe(GESTURE_RIGHT);
    assert.equal(passEntry().url, "page/gt/select/index.page");
    assert.equal(backs.length, 0);
    page.onDestroy();
    const fresh = Object.create(listSpec);
    fresh.onInit();
    fresh.build();
    assert.ok(liveWidgets().some(node => node.type === "button" && node.props.click_func));
    assert.equal(writer.load(id).key, original.key);
    fresh.onDestroy();
  });
}

test("159 hide cancels the queued route and rejected navigation leaves a usable row", async t => {
  const matchId = start();
  const list = Object.create((await loadPages())[0]);
  t.after(() => {
    delete globalThis.forrefDeferTimers;
    delete globalThis.forrefDeferredTimer;
    delete globalThis.forrefRejectReplace;
    list.onDestroy();
  });
  list.onInit();
  list.build();
  globalThis.forrefDeferTimers = true;
  list.openReceived(matchId);
  list.onHide();
  globalThis.forrefDeferredTimer();
  assert.equal(replaces.length, 0);
  delete globalThis.forrefDeferTimers;
  list.onShow();
  globalThis.forrefRejectReplace = true;
  list.openReceived(matchId);
  assert.equal(replaces.length, 0);
  assert.equal(app.globalData.matchPreview, null);
  delete globalThis.forrefRejectReplace;
  liveWidgets().find(node => node.type === "button" && node.props.click_func).props.click_func();
  assert.equal(replaces.length, 1);
});

test("159 interrupted reader reports failure even after a yield", async t => {
  t.mock.method(Date, "now", () => t0);
  const { readInSlices } = await import("../utils/screen_yield.js");
  globalThis.forrefDeferTimers = true;
  t.after(() => {
    delete globalThis.forrefDeferTimers;
    delete globalThis.forrefDeferredTimer;
  });
  function* interrupted() {
    for (let i = 0; i < 8; i++) yield;
    throw new Error("unavailable");
  }
  let failures = 0;
  readInSlices(interrupted(), () => true, () => assert.fail("partial read"), () => failures++);
  assert.equal(failures, 0);
  globalThis.forrefDeferredTimer();
  assert.equal(failures, 1);
});

test("match entry ignores stale timers, supports cancellation and rejects invalid selections", async t => {
  const matchId = start();
  const [, , spec] = await loadPages();
  const params = JSON.stringify({ matchId, fromList: true });
  const scans = fs.directoryReadCount();
  const writes = fs.fileWriteCount();
  globalThis.forrefDeferTimers = true;
  t.after(() => {
    delete globalThis.forrefDeferTimers;
    delete globalThis.forrefDeferredTimer;
  });
  const open = input => {
    replaces.length = 0;
    const entry = Object.create(spec);
    entry.onInit(input);
    entry.build();
    assert.ok(labels().includes("Loading match…"));
    return entry;
  };
  const entry = open(params);
  const stale = globalThis.forrefDeferredTimer;
  entry.onHide();
  entry.onShow();
  stale();
  assert.equal(replaces.length, 0);
  globalThis.forrefDeferredTimer();
  assert.deepEqual(replaces, [{ url: "page/gt/match-rehearsal/index.page", params }]);
  entry.onDestroy();
  for (const action of ["cancel", "swipe", "invalid", "destroy"]) {
    const hop = open(action === "invalid" ? "{" : params);
    const late = globalThis.forrefDeferredTimer;
    if (action === "swipe") swipe(GESTURE_RIGHT);
    if (action === "cancel") assert.equal(emitKey(KEY_BACK, KEY_EVENT_CLICK), true);
    if (action === "destroy") hop.onDestroy();
    late();
    assert.deepEqual(replaces, action === "destroy" ? [] : [{ url: "page/gt/select/index.page" }]);
    if (action !== "destroy") hop.onDestroy();
  }
  assert.equal(fs.directoryReadCount(), scans);
  assert.equal(fs.fileWriteCount(), writes);
});

test("large roster is evicted during route changes and reread intact on the detail page", async t => {
  start();
  const players = Array.from({ length: 22 }, (_, i) =>
    player("p" + i, i < 11 ? homeTeamId : awayTeamId, "Participant Name " + i, i + 1));
  const id = received("c", 45, "Brașov", "Sibiu", players);
  const original = docs.read(watch, id);
  assert.equal(docs.hasRecent(id), true);
  const [listSpec, pageSpec] = await loadPages();
  const list = Object.create(listSpec);
  const page = Object.create(pageSpec);
  t.after(() => page.onDestroy());
  list.onInit();
  list.build();
  list.openReceived(id);
  list.onDestroy();
  assert.equal(docs.hasRecent(id), false);
  page.onInit(passEntry().params);
  page.build();
  assert.equal(page.view.ok, true);
  assert.ok(labels().includes("KICK-OFF"));
  assert.deepEqual(page.view.header.participants, original.header.participants);
  assert.deepEqual(docs.read(watch, id), original);
});
