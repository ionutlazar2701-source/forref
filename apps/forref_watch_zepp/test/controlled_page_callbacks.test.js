import assert from "node:assert/strict";
import { register } from "node:module";
import test from "node:test";
import { durablePath } from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { bindLifecyclePage, resetMatchLifecycleForTests } from "../utils/match_lifecycle.js";
import { MATCH_REGISTRY_FILE, commitVerified, transferAdmissionName, transferRootName } from "../utils/match_registry.js";
import { createMemoryTextStore } from "../utils/provision_transport.js";
import { resetControlledMatchHost } from "../utils/controlled_match_host.js";
import { canonicalWatchProvisionV1, stageMarker } from "../utils/watch_provision.js";
import { sha256Hex } from "../utils/sha256_hex.js";
import { matchA, matchB } from "./fixtures/controlled_memory_fixture.js";
import { resetPageSessionsForTests } from "../utils/page_session.js";
import { platformFile, platformPaths, resetPlatformFiles, setFailJournal, setFailSettled, writeFileSync } from "./platform/fs_backend.js";
import { liveWidgets, pushes, resetWidgets } from "./platform/zos_bundle.js";

register(new URL("./platform/zos_hooks.js", import.meta.url));

globalThis.__forrefPages = [];
globalThis.Page = (spec) => {
  globalThis.__forrefPages.push(spec);
};
globalThis.getApp = () => {
  if (!globalThis.__forrefApp) globalThis.__forrefApp = { globalData: {} };
  return globalThis.__forrefApp;
};

const SAMPLE = {
  available: true,
  intentId: "deliberate-start-1",
  capturedAt: "2026-10-02T12:00:00.000Z",
  continuityDomainId: "fixture-boot-1",
  monotonicElapsedMs: 42321,
};

let device;
let toss;
let goal;
let live;

function put(name, data) {
  writeFileSync({ path: durablePath(name), data: data });
}

function admit(registry, doc) {
  const provision = canonicalWatchProvisionV1(doc);
  const hash = sha256Hex(provision);
  const committed = commitVerified(registry, {
    matchId: doc.matchId,
    homeTeamId: doc.homeTeamId,
    homeName: doc.homeName,
    awayTeamId: doc.awayTeamId,
    awayName: doc.awayName,
    halfDurationMs: doc.halfDurationMs,
    contentHash: hash,
    writerDeviceId: doc.writerDeviceId,
    generation: 1,
    status: "verified",
  });
  assert.equal(committed.ok, true, committed.reason);
  put(transferRootName(doc.matchId), provision);
  put(transferAdmissionName(doc.matchId), stageMarker(hash, "WATCH_ACTIVATED"));
}

function seed() {
  resetPlatformFiles();
  resetWidgets();
  pushes.splice(0, pushes.length);
  resetMatchLifecycleForTests();
  resetControlledMatchHost();
  resetPageSessionsForTests();
  const registry = createMemoryTextStore();
  admit(registry, matchA);
  admit(registry, matchB);
  put(INSTALLATION_FILE, matchA.writerDeviceId);
  put(MATCH_REGISTRY_FILE, registry.raw);
}

function phaseOf(matchId) {
  const text = platformFile(durablePath("forref_watch_lifecycle_v1." + matchId + ".txt"));
  return text ? JSON.parse(text).clock.phase : "";
}

function texts() {
  return liveWidgets().map((node) => (node.props ? node.props.text : "")).filter(Boolean);
}

function button(label) {
  const found = liveWidgets().filter((node) => node.props && node.props.text === label && typeof node.props.click_func === "function");
  assert.ok(found.length > 0, "missing " + label + " among " + texts().join(" | "));
  return found[found.length - 1].props.click_func;
}

function press(label) {
  const action = button(label);
  action();
  return action;
}

function draftPath() {
  return durablePath("forref_watch_controlled_goal_draft_v1." + matchA.matchId + ".txt");
}

function draftFile() {
  const text = platformFile(draftPath());
  return text ? JSON.parse(text) : null;
}

function memoryJournal() {
  return platformPaths().some((path) => path.indexOf("controlled_match_memory") >= 0 && path.endsWith(".journal"));
}

test.before(async () => {
  device = await import("../utils/match_lifecycle_device.js");
  await import("../page/gt/toss/index.page.js");
  await import("../page/gt/goal/index.page.js");
  await import("../page/gt/match-live/index.page.js");
  toss = globalThis.__forrefPages[0];
  goal = globalThis.__forrefPages[1];
  live = globalThis.__forrefPages[2];
});

test("a stale START GAME keeps its ticket and does not invent a start", () => {
  seed();
  const marked = device.designateDeviceMatch(matchA.matchId);
  assert.equal(marked.ok, true, marked.reason);
  toss.build();
  press("Nord");
  press("START GAME");
  assert.ok(texts().includes("TIME UNASSESSED"));
  assert.equal(device.resumeDeviceLifecycle().view.phase, "READY");
  assert.equal(platformFile(durablePath("forref_watch_controlled_declaration_v1." + matchA.matchId + ".txt")), null);
  const stale = press("START GAME");
  bindLifecyclePage(device.resumeDeviceLifecycle().ticket);
  stale();
  assert.ok(texts().includes("MATCH STATE UNCERTAIN"));
  assert.equal(device.resumeDeviceLifecycle().view.phase, "READY");
  assert.equal(memoryJournal(), false);
});

test("the live team button carries the painted ticket into goal confirmation", () => {
  seed();
  running();
  live.build();
  const painted = device.resumeDeviceLifecycle().ticket;
  press("Nord");
  assert.equal(pushes.length, 1);
  const params = JSON.parse(pushes[0].params);
  assert.equal(params.teamId, matchA.homeTeamId);
  assert.equal(params.ticket.page, painted.page);
  assert.equal(params.ticket.nonce, painted.nonce);
  const stale = press("Nord");
  bindLifecyclePage(device.resumeDeviceLifecycle().ticket);
  stale();
  const late = JSON.parse(pushes[pushes.length - 1].params);
  assert.equal(late.ticket.page, params.ticket.page);
  goal.onInit(JSON.stringify(late));
  goal.build();
  press("GOAL");
  assert.ok(texts().includes("MATCH STATE UNCERTAIN"));
  assert.equal(draftFile(), null);
  live.onDestroy();
});

test("confirming the same goal callback twice records one goal", () => {
  seed();
  const started = running();
  goal.onInit(JSON.stringify({ teamId: matchA.homeTeamId, ticket: started.ticket }));
  goal.build();
  press("GOAL");
  const intent = draftFile().captureIntentId;
  const confirm = press("CONFIRM GOAL");
  confirm();
  assert.ok(texts().includes("1–0"));
  assert.equal(device.readDeviceControlledScore(matchA.matchId).score.home, 1);
  assert.equal(draftFile().captureIntentId, intent);
  assert.equal(draftFile().admission, "settled");
});

test("an interrupted goal is recovered from the original draft after restart", () => {
  seed();
  const started = running();
  goal.onInit(JSON.stringify({ teamId: matchA.homeTeamId, ticket: started.ticket }));
  goal.build();
  press("GOAL");
  const intent = draftFile().captureIntentId;
  setFailJournal(true);
  press("CONFIRM GOAL");
  assert.equal(texts().includes("1–0"), false);
  assert.equal(draftFile().captureIntentId, intent);
  assert.equal(draftFile().admission, "submitted");
  const replay = device.beginDeviceControlledStart(started.ticket, null);
  assert.equal(replay.status, "ValidReplay");
  const during = device.readDeviceControlledScore(matchA.matchId);
  if (during.pendingEvent) assert.equal(during.pendingEvent.captureIntentId, intent);
  assert.notEqual(during.score.kind === "KnownScore" && during.score.home === 1, true);
  setFailJournal(false);
  resetControlledMatchHost();
  resetMatchLifecycleForTests();
  const resumed = device.bindDevicePage(device.openDeviceLifecycle(matchA.matchId));
  assert.equal(resumed.ok, true, resumed.reason);
  goal.onInit(JSON.stringify({ teamId: matchA.homeTeamId, ticket: resumed.ticket }));
  goal.build();
  if (texts().includes("RECOVER EVENT")) {
    press("RECOVER EVENT");
  } else {
    press("GOAL");
    assert.equal(draftFile().captureIntentId, intent);
    press("CONFIRM GOAL");
  }
  assert.ok(texts().includes("1–0"), texts().join(" | "));
  assert.equal(device.readDeviceControlledScore(matchA.matchId).score.home, 1);
  assert.equal(draftFile().captureIntentId, intent);
});

test("a current goal is refused after full time", () => {
  seed();
  const started = running();
  let ticket = started.ticket;
  const utc = started.view.openStartUtc;
  const command = (intent, at, confirmed) => {
    const result = device.commandDeviceLifecycle(matchA.matchId, intent, at, ticket, confirmed);
    assert.equal(result.ok, true, result.reason + " " + intent);
    ticket = result.ticket;
  };
  goal.onInit(JSON.stringify({ teamId: matchA.homeTeamId, ticket: started.ticket }));
  goal.build();
  const armed = button("GOAL");
  command("END_FIRST_HALF", utc + 1000, true);
  command("START_SECOND_HALF", utc + 2000, false);
  command("FULL_TIME", utc + 3000, true);
  armed();
  assert.ok(texts().includes("MATCH STATE UNCERTAIN"));
  assert.equal(draftFile(), null);
  goal.onInit(JSON.stringify({ teamId: matchA.homeTeamId, ticket: ticket }));
  goal.build();
  assert.equal(texts().includes("CONFIRM GOAL"), false);
  assert.equal(draftFile(), null);
  assert.equal(device.readDeviceControlledScore(matchA.matchId).score.kind, "KnownScore");
  assert.equal(device.readDeviceControlledScore(matchA.matchId).score.home, 0);
});

test("an obsolete START cannot begin the other match", () => {
  seed();
  const marked = device.designateDeviceMatch(matchA.matchId);
  assert.equal(marked.ok, true, marked.reason);
  toss.build();
  press("Nord");
  const startA = button("START GAME");
  toss.onDestroy();
  startA();
  assert.equal(phaseOf(matchA.matchId), "READY");
  assert.equal(platformFile(durablePath("forref_watch_controlled_declaration_v1." + matchA.matchId + ".txt")), null);
  const switched = device.openDeviceLifecycle(matchB.matchId);
  assert.equal(switched.ok, true, switched.reason);
  toss.build();
  startA();
  assert.equal(phaseOf(matchA.matchId), "READY");
  assert.equal(phaseOf(matchB.matchId), "READY");
  assert.equal(memoryJournal(), false);
});

test("a goal armed before pause cannot score after resume", () => {
  seed();
  const started = running();
  goal.onInit(JSON.stringify({ teamId: matchA.homeTeamId, ticket: started.ticket }));
  goal.build();
  const armed = button("GOAL");
  let ticket = started.ticket;
  const utc = started.view.openStartUtc;
  ["PAUSE", "RESUME"].forEach((intent, index) => {
    const result = device.commandDeviceLifecycle(matchA.matchId, intent, utc + 1000 * (index + 1), ticket, false);
    assert.equal(result.ok, true, result.reason + " " + intent);
    ticket = result.ticket;
  });
  goal.build();
  armed();
  assert.equal(draftFile(), null);
  assert.ok(texts().includes("MATCH STATE UNCERTAIN"));
  goal.onInit(JSON.stringify({ teamId: matchA.homeTeamId, ticket: ticket }));
  goal.build();
  press("GOAL");
  assert.equal(draftFile().admission, "open");
  assert.equal(draftFile().command.teamId, matchA.homeTeamId);
  press("CANCEL GOAL");
  assert.equal(draftFile().admission, "cancelled");
  assert.equal(device.readDeviceControlledScore(matchA.matchId).score.home, 0);
});

test("a lost home acknowledgement is not retried as an away goal", () => {
  seed();
  const started = running();
  goal.onInit(JSON.stringify({ teamId: matchA.homeTeamId, ticket: started.ticket }));
  goal.build();
  press("GOAL");
  const intent = draftFile().captureIntentId;
  setFailSettled(true);
  press("CONFIRM GOAL");
  setFailSettled(false);
  assert.equal(device.readDeviceControlledScore(matchA.matchId).score.home, 1);
  assert.equal(draftFile().command.teamId, matchA.homeTeamId);
  assert.equal(draftFile().admission, "submitted");
  resetControlledMatchHost();
  resetMatchLifecycleForTests();
  const resumed = device.bindDevicePage(device.openDeviceLifecycle(matchA.matchId));
  assert.equal(resumed.ok, true, resumed.reason);
  goal.onInit(JSON.stringify({ teamId: matchA.awayTeamId, ticket: resumed.ticket }));
  goal.build();
  press("GOAL");
  assert.ok(texts().includes("Nord"), texts().join(" | "));
  assert.equal(texts().includes("Sud"), false);
  assert.equal(draftFile().captureIntentId, intent);
  press("RECOVER EVENT");
  assert.equal(device.readDeviceControlledScore(matchA.matchId).score.home, 1);
  assert.equal(draftFile().admission, "settled");
  assert.equal(draftFile().captureIntentId, intent);
});

function running() {
  const marked = device.designateDeviceMatch(matchA.matchId);
  assert.equal(marked.ok, true, marked.reason);
  const chosen = device.chooseDeviceKickoff(matchA.matchId, matchA.homeTeamId, marked.ticket);
  assert.equal(chosen.ok, true, chosen.reason);
  const started = device.beginDeviceControlledStart(chosen.ticket, SAMPLE);
  assert.equal(started.ok, true, started.reason);
  return started;
}
