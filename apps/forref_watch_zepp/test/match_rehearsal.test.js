import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { register } from "node:module";
import test from "node:test";
import { canonicalAssignmentEnvelopeV2, parseAssignmentEnvelopeV2 } from "../utils/assignment_envelope.js";
import { durablePath, PAIR_VISUAL_STAGE_FILE, readDurableInstallation } from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { buildMatchDocumentV1 } from "../utils/match_document_v1.js";
import { createMatchRehearsal, rehearsalFace } from "../utils/match_rehearsal.js";
import { createReceivedMatchDocuments } from "../utils/received_match_documents.js";
import { sha256Hex } from "../utils/sha256_hex.js";
import * as fs from "./platform/fs_backend.js";
import { liveWidgets, pushes, resetWidgets } from "./platform/zos_bundle.js";

const canonical = JSON.parse(readFileSync(new URL("./fixtures/mm_02_verified_empty_score.json", import.meta.url))).assignmentCanonical;
const { recipientInstallationId: watch, homeTeamId, awayTeamId } = parseAssignmentEnvelopeV2(canonical, true).document;
const phone = "11111111-1111-4111-8111-111111111111";
const docs = createReceivedMatchDocuments(fs);
const t0 = 1700000000000;
const min = 60000;
const file = (matchId, seq) => durablePath(`forref_rehearsal_v1.${matchId}.${String(seq).padStart(3, "0")}.json`);
const write = (path, data) => fs.writeFileSync({ path, data });

function received(digit, duration = 30, homeName = "Știința", awayName = "Oaspeți") {
  const matchId = `${digit.repeat(8)}-${digit.repeat(4)}-4${digit.repeat(3)}-8${digit.repeat(3)}-${digit.repeat(12)}`;
  const header = { ...parseAssignmentEnvelopeV2(canonical, true).document, matchId, halfDurationMs: duration * min,
    homeName, awayName };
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
  write(file(id, 3), finalEntry.replace(String(t0 + 1), String(t0 + 2)));
  assert.equal(store().load(id).reason, "storage");
  write(file(id, 3), finalEntry);
  fs.rmSync({ path: file(id, 1) });
  assert.equal(store().load(id).reason, "storage");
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

test("Matches List → Pre-Game → Coin Toss → Live 0–0 → Start Game; offline Finish reopens 1–1", async (t) => {
  const id = start();
  const b35 = received("b", 35, "B35", "Iași");
  const a45 = received("c", 45, "A45", "Brașov");
  const extra = received("d", 30, "Alba", "Târgu Mureș");
  const pages = [];
  globalThis.Page = (spec) => pages.push(spec);
  globalThis.getApp = () => ({ globalData: {} });
  await import("../page/gt/select/index.page.js");
  await import("../page/gt/match-rehearsal/index.page.js");
  resetWidgets();
  pushes.splice(0, pushes.length);
  t.mock.method(Date, "now", () => now);
  let now = t0;
  const labels = () => liveWidgets().map(({ props }) => props?.text);
  const callback = (label) => {
    const widget = liveWidgets().find(({ props }) => props?.text === label && props?.click_func);
    assert.ok(widget, `missing ${label} in ${labels().join(" | ")}`);
    return widget.props.click_func;
  };
  const tap = (label) => callback(label)();
  const selector = { ...pages[0] };
  selector.onInit();
  selector.build();
  assert.ok(labels().includes("MATCHES LIST"));
  assert.ok(labels().includes("B35  ·  Iași · PRACTICE"));
  assert.ok(labels().includes("A45  ·  Brașov · PRACTICE"));
  tap("NEXT");
  assert.ok(labels().includes("Alba  ·  Târgu Mureș · PRACTICE"));
  tap("PREVIOUS");
  tap("Știința  ·  Oaspeți · PRACTICE");
  assert.deepEqual(pushes.at(-1), {
    url: "page/gt/match-rehearsal/index.page", params: JSON.stringify({ matchId: id }),
  });
  const open = () => {
    const page = { ...pages[1] };
    page.onInit(pushes.at(-1).params);
    page.build();
    return page;
  };
  let page = open();
  try {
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
    assert.ok(labels().includes("1ST HALF · READY · 00:00"));
    assert.ok(labels().every((label) => !/score unavailable|score unverified/i.test(label || "")));
    assert.ok(!labels().includes("GOAL"));
    now += 2 * min;
    page.onDestroy();
    page = open();
    assert.ok(labels().includes("START GAME"));
    assert.ok(labels().includes("1ST HALF · READY · 00:00"));
    tap("START GAME");
    assert.ok(labels().includes("Știința 0 – 0 Oaspeți"));
    assert.ok(labels().includes("1ST HALF · 00:00"));
    assert.ok(labels().includes("Practice only · not an official match"));
    assert.ok(!labels().includes("START GAME"));
    now += min;
    tap("GOAL");
    tap("Știința");
    tap("END 1ST HALF");
    tap("END 1ST HALF");
    page.onDestroy();
    page = open();
    tap("START 2ND HALF");
    now += min;
    tap("GOAL");
    tap("Oaspeți");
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
