import test from "node:test";
import assert from "node:assert/strict";
import { register } from "node:module";
import { canonicalAssignmentEnvelopeV2 } from "../utils/assignment_envelope.js";
import { assignmentDigestName, assignmentFileName } from "../utils/assignment_store.js";
import { durablePath } from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { forgetMatchList } from "../utils/match_list_view.js";
import { transferAdmissionName, transferRootName } from "../utils/match_registry.js";
import { canonicalWatchProvisionV1, stageMarker } from "../utils/watch_provision.js";
import { sha256Hex } from "../utils/sha256_hex.js";
import { directoryReadCount, resetPlatformFiles, writeFileSync } from "./platform/fs_backend.js";
import { liveWidgets, resetWidgets } from "./platform/zos_bundle.js";

const installation = "22222222-2222-4222-8222-222222222222";
const hook = register(new URL("./platform/zos_hooks.js", import.meta.url));
const matchB = {
  matchId: "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb",
  principalId: "principal-b",
  writerDeviceId: installation,
  homeTeamId: "team-b-home",
  homeName: "East",
  awayTeamId: "team-b-away",
  awayName: "West",
  halfDurationMs: 35 * 60 * 1000,
  provisionVersion: 1,
};

function put(name, text) {
  writeFileSync({ path: durablePath(name), data: text, options: { encoding: "utf8" } });
}

function seed(doc) {
  const assignment = canonicalAssignmentEnvelopeV2({
    matchId: doc.matchId,
    recipientInstallationId: installation,
    principalId: doc.principalId,
    homeTeamId: doc.homeTeamId,
    homeName: doc.homeName,
    awayTeamId: doc.awayTeamId,
    awayName: doc.awayName,
    halfDurationMs: doc.halfDurationMs,
    participants: null,
    competitionRules: null,
  });
  const canonical = canonicalWatchProvisionV1(doc);
  put(transferRootName(doc.matchId), canonical);
  put(transferAdmissionName(doc.matchId), stageMarker(sha256Hex(canonical), "WATCH_CONFIG_VERIFIED"));
  put(assignmentFileName(doc.matchId), assignment);
  put(assignmentDigestName(doc.matchId), sha256Hex(assignment));
}

function texts() {
  return liveWidgets().map((node) => node.props && node.props.text).filter((text) => typeof text === "string");
}

let pages;
async function openPages() {
  resetPlatformFiles();
  resetWidgets();
  forgetMatchList();
  globalThis.forrefDeferTimers = false;
  globalThis.forrefDeferredTimer = null;
  if (!pages) {
    pages = [];
    globalThis.Page = (page) => { pages.push(page); };
    globalThis.getApp = () => ({ globalData: {} });
    await hook;
    await import("../page/gt/select/index.page.js");
    await import("../page/gt/settings/index.page.js");
  }
  return pages.map((page) => Object.create(page));
}

test("the matches list paints before the directory read and the first show reads once", async () => {
  const [select] = await openPages();
  put(INSTALLATION_FILE, installation);
  seed(matchB);
  globalThis.forrefDeferTimers = true;
  globalThis.forrefTimerCalls = 0;
  try {
    const before = directoryReadCount();
    select.onInit();
    select.build();
    select.onShow();
    assert.equal(globalThis.forrefTimerCalls, 1);
    assert.equal(directoryReadCount(), before);
    const shell = texts();
    assert.equal(shell.includes("OFFICIATE"), true);
    assert.equal(shell.includes("LOADING MATCHES"), true);
    assert.equal(shell.some((label) => label.includes("East")), false);
    globalThis.forrefDeferredTimer();
    const loaded = directoryReadCount();
    assert.equal(loaded > before, true);
    assert.equal(texts().includes("E") && texts().includes("W"), true);
    assert.equal(texts().includes("LOADING MATCHES"), false);
    select.onShow();
    assert.equal(globalThis.forrefTimerCalls, 2);
    assert.equal(directoryReadCount(), loaded);

    const again = Object.create(Object.getPrototypeOf(select));
    again.onInit();
    again.build();
    assert.equal(texts().includes("E") && texts().includes("W"), true);
    assert.equal(texts().includes("LOADING MATCHES"), false);
    assert.equal(directoryReadCount(), loaded);
  } finally {
    globalThis.forrefDeferTimers = false;
    globalThis.forrefDeferredTimer = null;
    forgetMatchList();
  }
});

test("a shown matches list does not read the directory again", async () => {
  const [select] = await openPages();
  put(INSTALLATION_FILE, installation);
  seed(matchB);
  select.onInit();
  const before = directoryReadCount();
  select.build();
  const once = directoryReadCount();
  select.onShow();
  assert.equal(directoryReadCount(), once);
  assert.equal(once > before, true);
  assert.equal(texts().includes("E") && texts().includes("W"), true);
});

test("assigned match shows Loading before checking admission and clears it on return", async (t) => {
  const [select] = await openPages();
  put(INSTALLATION_FILE, installation);
  seed(matchB);
  select.onInit();
  select.build();
  globalThis.forrefDeferTimers = true;
  t.after(() => {
    select.onDestroy();
    globalThis.forrefDeferTimers = false;
    globalThis.forrefDeferredTimer = null;
  });
  select.openMatch(matchB.matchId);
  assert.deepEqual(texts().slice(-2), ["LOADING", "East – West"]);
  assert.ok(!texts().includes("OPEN MATCH"));
  globalThis.forrefDeferredTimer();
  assert.ok(!texts().includes("LOADING"));
  assert.ok(texts().includes("OPEN MATCH"));
  select.showList();
  assert.ok(texts().includes("E"));
});

test("settings paints the menu before the activation file is read", async () => {
  const pages = await openPages();
  const settings = pages[1];
  globalThis.forrefDeferTimers = true;
  globalThis.forrefDeferredTimer = null;
  try {
    settings.build();
    const shell = texts();
    assert.equal(shell.includes("SETTINGS"), true);
    assert.equal(shell.includes("PROVISION"), true);
    assert.equal(shell.includes("ACTIVATION TEST READING"), true);
    assert.equal(shell.includes("ACTIVATION TEST OFF"), false);
    globalThis.forrefDeferredTimer();
    const ready = texts();
    assert.equal(ready.includes("SETTINGS"), true);
    assert.equal(ready.includes("ACTIVATION TEST OFF"), true);
    assert.equal(ready.includes("ACTIVATION TEST READING"), false);
  } finally {
    globalThis.forrefDeferTimers = false;
    globalThis.forrefDeferredTimer = null;
  }
});
