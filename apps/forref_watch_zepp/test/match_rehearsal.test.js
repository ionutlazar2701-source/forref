import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { register } from "node:module";
import test from "node:test";
import { canonicalAssignmentEnvelopeV2, parseAssignmentEnvelopeV2 } from "../utils/assignment_envelope.js";
import { createDeviceAssociation } from "../utils/device_association.js";
import { durablePath, PAIR_VISUAL_STAGE_FILE, readDurableInstallation } from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { buildMatchDocumentV1 } from "../utils/match_document_v1.js";
import { createMatchRehearsal, rehearsalBreakFace, rehearsalFace } from "../utils/match_rehearsal.js";
import { installMatchTelemetry } from "../utils/telemetry.js";
import { createReceivedMatchDocuments } from "../utils/received_match_documents.js";
import { disciplineReasons, PARTICIPANT, RED, REHEARSAL_LAW12_VERSION, TEAM_OFFICIAL, YELLOW } from "../utils/rehearsal_discipline.js";
import { sha256Hex } from "../utils/sha256_hex.js";
import * as fs from "./platform/fs_backend.js";
import { backs, emitGesture, emitKey, GESTURE_LEFT, GESTURE_RIGHT, KEY_EVENT_CLICK, KEY_EVENT_LONG_PRESS, KEY_SHORTCUT, liveWidgets, pushes, resetWidgets } from "./platform/zos_bundle.js";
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
    state = s.perform(id, state, action, at, team);
    assert.ok(state.ok, `${action}: ${state.reason}`);
  };
  assert.equal(s.perform(id, state, "FINISH", t0).reason, "action");
  assert.equal(s.perform(id, state, "START_GAME", t0).reason, "action");
  assert.equal(s.perform(id, state, "KICK_OFF", t0).reason, "action");
  assert.equal(s.perform(id, state, "GOAL", t0, homeTeamId).reason, "action");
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
  assert.equal(s.perform(id, state, "GOAL", t0 + min, "not-a-team").reason, "action");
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
  assert.equal(s.perform(id, reopened, "GOAL", t0 + 74 * min, homeTeamId).reason, "action");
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
  assert.equal(shortWrite.perform(id, live, "GOAL", t0 + 1, homeTeamId).reason, "storage");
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
  assert.ok(s.perform(id, live, "GOAL", t0 + min, awayTeamId).ok);
  const reopened = store().load(id);
  assert.deepEqual([reopened.current.home, reopened.current.away], [0, 1]);
  assert.equal(s.perform(id, reopened, "SELECT_KICKOFF", t0 + min, homeTeamId).reason, "action");
  assert.equal(fs.platformFile(file(id, 1)), bytes);
});

register(new URL("./platform/zos_hooks.js", import.meta.url));

let pages;
async function loadPages() {
  if (!pages) {
    pages = [];
    globalThis.Page = (spec) => pages.push(spec);
    await import("../page/gt/select/index.page.js");
    await import("../page/gt/match-rehearsal/index.page.js");
  }
  resetWidgets();
  pushes.splice(0, pushes.length);
  return pages;
}

const app = { globalData: {} };
globalThis.getApp = () => app;

const labels = () => liveWidgets().map(({ props }) => props?.text);
function callback(label) {
  const widget = liveWidgets().find(({ props }) => props?.text === label && props?.click_func);
  assert.ok(widget, `missing ${label} in ${labels().join(" | ")}`);
  return widget.props.click_func;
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
  const [selectSpec, pageSpec] = await loadPages();
  t.mock.method(Date, "now", () => t0 + 100);
  const sessionId = "99999999-9999-4999-8999-999999999999";
  assert.ok(createDeviceAssociation(fs).commit(watch, { sessionId, phoneInstallationId: phone, watchInstallationId: watch }));
  let connected = 0;
  let requests = 0;
  let replyMode = "mismatch";
  const oldData = app.globalData;
  app.globalData = {};
  globalThis.testAppPlugin = () => ({
    onCreate() {
      connected++;
      this.globalData.messaging = {
        onCall() {},
        disConnect() {},
        async request({ params }) {
          requests++;
          const { steps: _, offset: __, ...binding } = params;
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
    assert.ok(!labels().includes("Sync Rehearsal"));
    swipe(GESTURE_RIGHT);
    tap("FINISH");
    tap("FINISH");
    assert.ok(labels().includes("Sync Rehearsal"));
    assert.ok(!labels().includes("Remove from Watch"));
    assert.equal(connected, 0, "offline finish never opens the link");
    tap("Sync Rehearsal");
    await settle();
    assert.ok(!labels().includes("Finished & synchronized"));
    assert.ok(!labels().includes("Remove from Watch"));
    replyMode = "received";
    tap("Sync Rehearsal");
    await settle();
    assert.ok(labels().includes("Finished & synchronized"));
    page.onHide();
    page.onShow();
    assert.ok(labels().includes("Finished & synchronized"));
    tap("Remove from Watch");
    const beforeCancel = requests;
    tap("cancel");
    assert.equal(requests, beforeCancel);
    assert.equal(docs.read(watch, id).status, "read");
    replyMode = "offline";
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
    assert.equal(docs.read(watch, other).status, "read");
    assert.equal(readDurableInstallation(fs).id, watch);
    assert.equal(createDeviceAssociation(fs).read(watch).tuple.sessionId, sessionId);
  } finally {
    page.onDestroy();
    delete globalThis.testAppPlugin;
    app.globalData = oldData;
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
    assert.ok(labels().includes("~0.15 km  HR 142 bpm  GPS OK"));
    tap("KICK OFF");
    tap("Știința");
    swipe(GESTURE_RIGHT);
    tap("START GAME");
    tap("START GAME");
    swipe(GESTURE_LEFT, 2);
    tap("Știința");
    assert.ok(labels().includes("YELLOW CARD"));
    assert.ok(labels().some((label) => label?.includes("HR 142 bpm") && label?.includes("GPS OK")));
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

test("live carousel swipes stay on the match and swipe-left remains Back before kick-off", async () => {
  const id = start();
  const [, spec] = await loadPages();
  const page = { ...spec };
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  try {
    assert.equal(emitGesture(GESTURE_LEFT), false);
    assert.equal(backs.length, 0);
    assert.ok(labels().includes("PRE-GAME"));
    tap("KICK OFF");
    tap("Știința");
    assert.ok(labels().includes("LIVE MATCH"));
    swipe(GESTURE_LEFT);
    assert.ok(labels().includes("SANCTIONS"));
    assert.ok(labels().includes("NO SANCTIONS YET"));
    assert.equal(emitGesture(GESTURE_LEFT), true);
    assert.ok(labels().includes("SANCTIONS"));
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("LIVE MATCH"));
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("MATCH CONTROLS"));
    assert.equal(emitGesture(GESTURE_RIGHT), true);
    assert.ok(labels().includes("START GAME"));
    assert.equal(backs.length, 0);
    tap("START GAME");
    tap("START GAME");
    tap("SUSPEND GAME");
    assert.equal(emitGesture(GESTURE_LEFT), false);
    assert.ok(labels().includes("CONFIRM SUSPEND GAME"));
    tap("SUSPEND GAME");
    assert.ok(labels().some((label) => label?.includes("MATCH SUSPENDED")));
    swipe(GESTURE_LEFT, 2);
    assert.ok(liveWidgets().some(({ props }) => props?.text === "Știința" && props.click_func));
    swipe(GESTURE_RIGHT, 2);
    tap("RESUME GAME");
    assert.ok(labels().some((label) => label?.startsWith("1ST HALF ·")));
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
    tap("cancel");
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
    tap("cancel");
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
  assert.ok(labels().includes("MATCHES LIST"));
  assert.ok(labels().includes("B35  ·  Iași · PRACTICE"));
  assert.ok(labels().includes("A45  ·  Brașov · PRACTICE"));
  assert.ok(labels().includes("Alba  ·  Târgu Mureș · PRACTICE"));
  assert.equal(labels().includes("NEXT"), false);
  assert.equal(labels().includes("PREVIOUS"), false);
  tap("Știința  ·  Oaspeți · PRACTICE");
  assert.deepEqual(pushes.at(-1), {
    url: "page/gt/match-rehearsal/index.page", params: JSON.stringify({ matchId: id }),
  });
  const open = () => {
    const page = { ...rehearsalSpec };
    page.onInit(pushes.at(-1).params);
    page.build();
    return page;
  };
  let page = open();
  try {
    assert.ok(labels().includes("— km  HR OFF  GPS OFF"));
    assert.ok(labels().includes("PRE-GAME"));
    assert.ok(labels().includes("Practice only · not an official match"));
    assert.ok(!labels().includes("START GAME"));
    tap("WARM-UP");
    tap("START WARM-UP");
    now += 3 * min;
    tap("STOP WARM-UP");
    assert.ok(labels().includes("03:00"));
    tap("BACK");
    tap("INCIDENTS");
    assert.ok(labels().includes("RECORDING UNAVAILABLE"));
    tap("BACK");
    assert.equal(store().load(id).seq, 0);
    tap("KICK OFF");
    assert.ok(labels().includes("COIN TOSS"));
    assert.ok(labels().includes("WHICH TEAM TAKES THE FIRST-HALF KICK-OFF?"));
    const cancelled = callback("Oaspeți");
    tap("cancel");
    tap("KICK OFF");
    cancelled();
    assert.equal(store().load(id).seq, 0);
    tap("Știința");
    assert.equal(store().load(id).current.kickoffTeamId, homeTeamId);
    assert.ok(labels().includes("LIVE MATCH"));
    assert.ok(labels().includes("0–0"));
    assert.ok(!labels().includes("1ST HALF · READY · 00:00"));
    assert.ok(labels().includes("START GAME"));
    assert.ok(labels().every((label) => !/score unavailable|score unverified/i.test(label || "")));
    assert.ok(!labels().includes("GOAL"));
    now += 2 * min;
    page.onDestroy();
    page = open();
    swipe(GESTURE_RIGHT);
    assert.ok(labels().includes("START GAME"));
    assert.ok(!labels().includes("1ST HALF · READY · 00:00"));
    assert.ok(labels().includes("START GAME"));
    tap("START GAME");
    tap("START GAME");
    swipe(GESTURE_LEFT);
    assert.ok(labels().includes("Știința 0 – 0 Oaspeți"));
    assert.ok(labels().includes("— km  HR OFF  GPS OFF"));
    assert.ok(labels().includes("1ST HALF · 00:00"));
    assert.ok(labels().includes("Practice only · not an official match"));
    assert.ok(!labels().includes("START GAME"));
    now += min;
    swipe(GESTURE_LEFT);
    tap("Știința");
    tap("GOAL");
    swipe(GESTURE_RIGHT, 2);
    tap("END 1ST HALF");
    tap("END 1ST HALF");
    page.onDestroy();
    page = open();
    swipe(GESTURE_RIGHT);
    tap("START 2ND HALF");
    now += min;
    swipe(GESTURE_LEFT, 2);
    tap("Oaspeți");
    tap("GOAL");
    swipe(GESTURE_RIGHT, 2);
    tap("FULL TIME");
    tap("FULL TIME");
    assert.ok(labels().some((label) => label?.startsWith("FULL TIME ·")));
    tap("FINISH");
    tap("FINISH");
    page.onDestroy();
    page = open();
    assert.ok(labels().includes("Știința 1 – 1 Oaspeți"));
    assert.ok(labels().some((label) => label?.startsWith("COMPLETED ·")));
    assert.equal(labels().includes("KICK OFF"), false);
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
    tap("KICK OFF");
    tap("Știința");
    assert.ok(!liveWidgets().some(({ props }) => props?.text === "Știința" && props.click_func));
    swipe(GESTURE_RIGHT);
    tap("START GAME");
    tap("START GAME");
    swipe(GESTURE_LEFT, 2);
    tap("Știința");
    assert.ok(labels().includes("TEAM EVENTS"));
    tap("YELLOW CARD");
    assert.ok(labels().includes("SELECT RECIPIENT"));
    assert.ok(!labels().includes("#4 Marin"));
    assert.ok(labels().includes("#15 Fănică"));
    assert.equal(labels().includes("NEXT"), false);
    tap("#15 Fănică");
    assert.ok(labels().includes("SELECT LAW 12 REASON"));
    assert.ok(!labels().includes("Serious foul play"));
    const staleReason = callback("Dissent by word or action");
    tap("BACK");
    assert.ok(labels().includes("#15 Fănică"));
    staleReason();
    assert.equal(store().load(id).seq, 2);
    tap("#15 Fănică");
    now += 5 * min;
    const commit = callback("Dissent by word or action");
    commit();
    commit();
    assert.ok(labels().includes("SANCTIONS"));
    assert.ok(labels().includes("Last practice card: YELLOW CARD · Dissent by word or action"));
    tap("Oaspeți");
    tap("RED CARD");
    assert.ok(!labels().includes("#15 Fănică"));
    tap("TEAM OFFICIAL · NOT LISTED");
    assert.ok(labels().includes("Delaying opponents' restart"));
    assert.ok(!labels().includes("Serious foul play"));
    assert.ok(labels().includes("Physical or aggressive behaviour"));
    tap("Physical or aggressive behaviour");
    page.onDestroy();
    page = open();
    assert.ok(labels().includes("Știința 0 – 0 Oaspeți"));
    assert.ok(labels().includes("1ST HALF · 05:00"));
    swipe(GESTURE_LEFT);
    assert.ok(labels().includes("Last practice card: RED CARD · Physical or aggressive behaviour"));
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
  app.globalData = { display: "A", localeTest: "ro-RO" };
  const page = { ...spec };
  page.onInit(JSON.stringify({ matchId: id }));
  page.build();
  try {
    swipe(GESTURE_LEFT);
    tap("Oaspeți");
    tap("CARTONAȘ ROȘU");
    tap("#4 Bălan");
    assert.ok(labels().includes("ALEGE MOTIVUL · LEGEA 12"));
    tap("Fault grosolan");
    assert.equal(s.load(id).current.lastDiscipline.discipline.code, "P_SERIOUS_FOUL");
  } finally {
    page.onDestroy();
    app.globalData = {};
  }
});

test("Half-time counts down from 15:00 independently and reviews only first-half events by team and type", async (t) => {
  start();
  const id = received("b", 35, "Știința", "Oaspeți", [player("h4", homeTeamId, "Bălan", 4)]);
  const s = store();
  let state = s.load(id);
  const act = (action, at, team, card) => {
    state = s.perform(id, state, action, at, team, card);
    assert.ok(state.ok, state.reason);
  };
  act("SELECT_KICKOFF", t0, homeTeamId);
  act("START_GAME", t0);
  act("GOAL", t0 + min, awayTeamId);
  for (let minute = 2; minute <= 6; minute++) act("GOAL", t0 + minute * min, homeTeamId);
  act("DISCIPLINE", t0 + 7 * min, homeTeamId, reason(YELLOW, PARTICIPANT, "h4", "P_DISSENT"));
  const whistle = t0 + 36 * min;
  assert.equal(rehearsalBreakFace(state.current, whistle), null);

  const [, spec] = await loadPages();
  let now = whistle - min;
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
  const advance = (label, at) => {
    const widget = liveWidgets().find(({ props }) => props?.text === label);
    assert.ok(widget, label);
    widget.setProperty = (_, text) => { widget.props.text = text; };
    assert.equal(typeof tick, "function");
    now = at;
    tick();
  };
  let page = open();
  try {
    swipe(GESTURE_RIGHT);
    tap("END 1ST HALF");
    assert.ok(!labels().some((label) => label?.startsWith("BREAK REMAINING")));
    now = whistle;
    tap("END 1ST HALF");
    swipe(GESTURE_LEFT);
    assert.ok(labels().includes("— km  HR OFF  GPS OFF"));
    assert.ok(labels().includes("HALF-TIME"));
    assert.ok(labels().includes("BREAK REMAINING · 15:00"));
    assert.ok(labels().includes("MATCH CLOCK · 35 + 01:00"));
    advance("BREAK REMAINING · 15:00", whistle + 999);
    assert.ok(labels().includes("BREAK REMAINING · 15:00"));
    advance("BREAK REMAINING · 15:00", whistle + 1000);
    assert.ok(labels().includes("BREAK REMAINING · 14:59"));
    assert.ok(labels().includes("MATCH CLOCK · 35 + 01:00"));
    assert.equal(store().load(id).seq, 10, "ticking adds no entries");

    swipe(GESTURE_RIGHT);
    tap("FIRST-HALF EVENTS");
    assert.ok(labels().includes("HALF-TIME"));
    tap("Goals (5) · HOME · Știința");
    assert.ok(labels().includes("02:00 · GOAL"));
    assert.ok(labels().includes("06:00 · GOAL"));
    assert.ok(!labels().includes("01:00 · GOAL"));
    assert.equal(labels().includes("NEXT"), false);
    advance("BREAK REMAINING · 14:59", whistle + 3 * min);
    assert.ok(labels().includes("BREAK REMAINING · 12:00"));
    tap("BACK");
    tap("Goals (1) · AWAY · Oaspeți");
    assert.ok(labels().includes("01:00 · GOAL"));
    assert.ok(!labels().includes("02:00 · GOAL"));
    tap("BACK");
    tap("Cards (1) · HOME · Știința");
    for (const cardLine of ["07:00 · YELLOW CARD", "#4 Bălan", "Dissent by word or action"]) {
      assert.ok(labels().includes(cardLine));
    }
    tap("BACK");
    tap("Cards (0) · AWAY · Oaspeți");
    assert.ok(labels().includes("No events recorded"));
    tap("BACK");
    tap("BACK");
    swipe(GESTURE_LEFT, 2);
    tap("Oaspeți");
    tap("RED CARD");
    tap("TEAM OFFICIAL · NOT LISTED");
    tap("Delaying opponents' restart");
    assert.ok(labels().includes("BREAK REMAINING · 12:00"));

    const beforeRestart = store().load(id);
    assert.equal(beforeRestart.current.firstHalfEvents.length, 7);
    assert.equal(rehearsalBreakFace(beforeRestart.current, whistle - 1), null);
    page.onHide();
    assert.equal(tick, null);
    page.onDestroy();
    now = whistle + 14 * min + 59_000;
    page = open();
    assert.ok(labels().includes("BREAK REMAINING · 00:01"));
    swipe(GESTURE_RIGHT);
    tap("FIRST-HALF EVENTS");
    assert.ok(labels().includes("Cards (0) · AWAY · Oaspeți"), "halftime card is not a first-half event");
    advance("BREAK REMAINING · 00:01", whistle + 15 * min);
    assert.ok(labels().includes("BREAK REMAINING · 00:00"));
    assert.equal(tick, null);
    now += 5 * min;
    tap("BACK");
    swipe(GESTURE_LEFT);
    assert.ok(labels().includes("BREAK REMAINING · 00:00"));
    assert.ok(labels().includes("MATCH CLOCK · 35 + 01:00"));
    swipe(GESTURE_RIGHT);
    const unchanged = store().load(id);
    assert.equal(unchanged.key, beforeRestart.key);
    assert.equal(unchanged.current.clock.phase, "HALF_TIME");
    tap("START 2ND HALF");
    assert.ok(labels().includes("2ND HALF · 35:00"));
    assert.ok(!labels().includes("BREAK REMAINING · 00:00"));
    state = store().load(id);
    assert.equal(rehearsalBreakFace(state.current, now), null);
    act("GOAL", now + min, awayTeamId);
    assert.equal(state.current.firstHalfEvents.length, 7);
  } finally { page.onDestroy(); }
});

test("A paused first half starts the break at the whistle and can resume play before expiry", () => {
  const id = start();
  const s = store();
  let state = s.load(id);
  for (const [action, at, team] of [
    ["SELECT_KICKOFF", t0, homeTeamId], ["START_GAME", t0], ["PAUSE", t0 + min],
    ["END_FIRST_HALF", t0 + 2 * min],
  ]) {
    state = s.perform(id, state, action, at, team);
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
  assert.equal(writer.perform(id, view, "GOAL", t0 + 70 * min, homeTeamId).reason, "action");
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
  const goal = writer.perform(id, live, "GOAL", t0 + min, homeTeamId);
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
  assert.equal(writer.perform(id, reopened, "GOAL", t0 + min, homeTeamId).reason, "action");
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
  const execId = "dddddddd-dddd-4ddd-8ddd-dddddddddddd";
  const active = "eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee";
  assert.ok(saveTrainingExecution(endTraining(startTraining(plan, execId, t0), t0 + min, "completed")));
  assert.ok(saveTrainingExecution(startTraining(plan, active, t0)));
  const methods = [];
  let offered = true;
  let spec;
  globalThis.Page = (value) => { spec = value; };
  await import("../page/gt/sync/index.page.js");
  const page = Object.create(spec);
  const original = app.globalData;
  app.globalData = {};
  globalThis.testAppPlugin = () => ({
    onCreate() {
      this.globalData.messaging = {
        onCall() {}, disConnect() {},
        async request({ method, params }) {
          methods.push(method);
          if (method.startsWith("WATCH_TRANSPORT_REHEARSAL")) {
            const { steps, offset, ...binding } = params;
            assert.equal(JSON.parse(steps.at(-1)).action, "EMERGENCY_FINISH");
            return { ...binding, ok: true, disposition: "received", next: params.count };
          }
          if (method.includes("CONFIGURATION_LIST")) return {
            ...params, ok: true, disposition: "prepared", matches: [{ matchId: incoming, label: "Fixture" }],
          };
          if (method.includes("CONFIGURATION_FETCH")) return {
            ...params, ok: true, disposition: "prepared", canonical: document.canonical, documentHash: document.documentHash,
          };
          if (method.includes("TRAINING_PULL")) return {
            ok: true, plans: offered ? [plan] : [], hashes: offered ? [trainingHash(parseTrainingPlan(plan))] : [],
          };
          if (method.includes("TRAINING_STORED")) {
            offered = false;
            return { ok: true, stored: true, planId: params.planId, revision: params.revision };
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
  });
  page.build();
  const stale = callback("SYNC WITH PHONE");
  stale();
  stale();
  await new Promise((resolve) => setImmediate(resolve));
  assert.ok(labels().includes("SYNC COMPLETE"), labels().join(" | "));
  assert.equal(methods.length, 6);
  assert.equal(docs.read(watch, incoming).status, "read");
  assert.ok(store().inspectArchived(id).current.finished);
  assert.equal(trainingPlan(plan.planId).name, plan.name);
  assert.equal(trainingExecution(execId), null);
  assert.ok(trainingExecution(active));
  tap("SYNC WITH PHONE");
  await new Promise((resolve) => setImmediate(resolve));
  assert.ok(labels().includes("SYNC COMPLETE"));
  assert.equal(methods.filter((method) => method.includes("TRAINING_RESULT")).length, 1);
  assert.equal(methods.filter((method) => method.startsWith("WATCH_TRANSPORT_REHEARSAL")).length, 1);
});
