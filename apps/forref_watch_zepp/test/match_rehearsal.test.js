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

function received(digit, duration = 30) {
  const matchId = `${digit.repeat(8)}-${digit.repeat(4)}-4${digit.repeat(3)}-8${digit.repeat(3)}-${digit.repeat(12)}`;
  const header = { ...parseAssignmentEnvelopeV2(canonical, true).document, matchId, halfDurationMs: duration * min,
    homeName: "Știința", awayName: "Oaspeți" };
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
  const stale = state;
  act("KICK_OFF", t0);
  assert.equal(s.perform(id, stale, "KICK_OFF", t0).reason, "stale");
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
  const live = s.perform(id, s.load(id), "KICK_OFF", t0);
  const shortWrite = store({ ...fs, writeFileSync(request) { write(request.path, request.data.slice(0, -1)); } });
  assert.equal(shortWrite.perform(id, live, "GOAL", t0 + 1, homeTeamId).reason, "storage");
  assert.equal(store().load(id).reason, "storage");
  const torn = fs.platformFile(file(id, 2));
  assert.equal(s.perform(id, live, "PAUSE", t0 + 1).reason, "storage");
  assert.equal(fs.platformFile(file(id, 2)), torn);
  fs.rmSync({ path: file(id, 2) });
  const paused = s.perform(id, live, "PAUSE", t0 + 1);
  assert.ok(paused.ok);
  const finalEntry = fs.platformFile(file(id, 2));
  write(file(id, 2), finalEntry.replace(String(t0 + 1), String(t0 + 2)));
  assert.equal(store().load(id).reason, "storage");
  write(file(id, 2), finalEntry);
  fs.rmSync({ path: file(id, 1) });
  assert.equal(store().load(id).reason, "storage");
});

register(new URL("./platform/zos_hooks.js", import.meta.url));

test("actual offline page route reaches both halves and Finish and reopens the same score", async (t) => {
  const id = start();
  const pages = [];
  globalThis.Page = (spec) => pages.push(spec);
  globalThis.getApp = () => ({ globalData: {} });
  await import("../page/gt/provision/index.page.js");
  await import("../page/gt/match-rehearsal/index.page.js");
  resetWidgets();
  pushes.splice(0, pushes.length);
  t.mock.method(Date, "now", () => now);
  let now = t0;
  const labels = () => liveWidgets().map(({ props }) => props?.text);
  const tap = (label) => {
    const widget = liveWidgets().find(({ props }) => props?.text === label && props?.click_func);
    assert.ok(widget, `missing ${label} in ${labels().join(" | ")}`);
    return widget.props.click_func();
  };
  const provision = { ...pages[0] };
  provision.onInit();
  provision.build();
  tap("MATCH DOCS");
  tap("RECEIVED MATCHES");
  tap(labels().find((label) => label?.includes("Știința – Oaspeți")));
  tap("OPEN REHEARSAL");
  assert.deepEqual(pushes.at(-1), {
    url: "page/gt/match-rehearsal/index.page", params: JSON.stringify({ matchId: id }),
  });
  provision.onDestroy();

  const open = () => {
    const page = { ...pages[1] };
    page.onInit(pushes.at(-1).params);
    page.build();
    return page;
  };
  let page = open();
  try {
    assert.ok(labels().includes("Practice only · not an official match"));
    tap("KICK OFF");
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
  } finally { page.onDestroy(); }
});
