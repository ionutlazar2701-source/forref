import test from "node:test";
import assert from "node:assert/strict";
import { register } from "node:module";
import { canonicalAssignmentEnvelopeV2 } from "../utils/assignment_envelope.js";
import { assignmentDigestName, assignmentFileName } from "../utils/assignment_store.js";
import { durablePath } from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { LIFECYCLE_OWNER_FILE } from "../utils/match_lifecycle.js";
import { MATCH_REGISTRY_FILE, transferAdmissionName, transferRootName } from "../utils/match_registry.js";
import { canonicalWatchProvisionV1, stageMarker } from "../utils/watch_provision.js";
import { sha256Hex } from "../utils/sha256_hex.js";
import { platformFile, resetPlatformFiles, writeFileSync } from "./platform/fs_backend.js";
import { liveWidgets, pushes, resetWidgets } from "./platform/zos_bundle.js";

const installation = "22222222-2222-4222-8222-222222222222";
const hook = register(new URL("./platform/zos_hooks.js", import.meta.url));

const matchA = spec("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa", "principal-a", "team-a-home", "North", "team-a-away", "South", 45);
const matchB = spec("bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb", "principal-b", "team-b-home", "East", "team-b-away", "West", 35);
const matchC = spec("cccccccc-cccc-4ccc-8ccc-cccccccccccc", "principal-c", "team-c-home", "Red", "team-c-away", "Blue", 30);

function spec(matchId, principalId, homeTeamId, homeName, awayTeamId, awayName, minutes) {
  return {
    matchId, principalId, writerDeviceId: installation, homeTeamId, homeName, awayTeamId, awayName,
    halfDurationMs: minutes * 60 * 1000, provisionVersion: 1,
  };
}

function put(name, text) {
  writeFileSync({ path: durablePath(name), data: text, options: { encoding: "utf8" } });
}

function seed(doc, assignmentText) {
  const canonical = canonicalWatchProvisionV1(doc);
  put(transferRootName(doc.matchId), canonical);
  put(transferAdmissionName(doc.matchId), stageMarker(sha256Hex(canonical), "WATCH_CONFIG_VERIFIED"));
  put(assignmentFileName(doc.matchId), assignmentText);
  if (assignmentText.includes("forref.assignment.v2")) {
    put(assignmentDigestName(doc.matchId), sha256Hex(assignmentText));
  }
}

function envelope(doc) {
  return canonicalAssignmentEnvelopeV2({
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
}

function texts() {
  return liveWidgets().map((node) => node.props && node.props.text).filter((text) => typeof text === "string");
}

function click(label) {
  const node = liveWidgets().find((item) => item.props && item.props.text === label && typeof item.props.click_func === "function");
  assert.ok(node, label);
  node.props.click_func();
}

test("select and hub callbacks stay on the selected match", async () => {
  resetPlatformFiles();
  pushes.splice(0, pushes.length);
  resetWidgets();
  const pages = [];
  globalThis.Page = (page) => { pages.push(page); };
  globalThis.getApp = () => ({ globalData: {} });
  await hook;
  await import("../page/gt/select/index.page.js");
  await import("../page/gt/hub/index.page.js");
  put(INSTALLATION_FILE, installation);
  put(MATCH_REGISTRY_FILE, "{");
  put(LIFECYCLE_OWNER_FILE, matchA.matchId);
  seed(matchA, "{not-json");
  seed(matchB, envelope(matchB));
  seed(matchC, envelope(matchC));
  const ownerBefore = platformFile(durablePath(LIFECYCLE_OWNER_FILE));
  const pathsBefore = new Set();

  const select = pages[0];
  select.onInit();
  select.build();
  const listed = texts();
  assert.equal(listed.some((label) => label.includes("East")), true);
  assert.equal(listed.some((label) => label.includes("Red")), true);
  assert.equal(listed.some((label) => label.includes("North")), false);
  click("East  ·  West");
  click("OPEN MATCH");
  assert.equal(pushes.length, 1);
  assert.equal(pushes[0].url, "page/gt/hub/index.page");
  assert.equal(JSON.parse(pushes[0].params).matchId, matchB.matchId);
  const pushed = pushes.length;
  select.enter(matchA.matchId);
  assert.equal(pushes.length, pushed);
  assert.equal(select._code, "assignment-corrupt");

  const hub = pages[1];
  hub.onInit(JSON.stringify({ matchId: matchB.matchId }));
  hub.build();
  const hubText = texts();
  assert.equal(hubText.includes("East"), true);
  assert.equal(hubText.includes("West"), true);
  assert.equal(hubText.includes("North"), false);
  assert.equal(hubText.includes("South"), false);
  for (const path of []) pathsBefore.add(path);
  const beforePaths = platformFile(durablePath(LIFECYCLE_OWNER_FILE));
  click("WARM-UP");
  click("PRE-GAME INCIDENT");
  click("KICK OFF");
  assert.equal(pushes.length, pushed);
  assert.equal(texts().includes("SESSION ACTIONS ARE NOT OPEN ON THIS SCREEN."), true);
  assert.equal(platformFile(durablePath(LIFECYCLE_OWNER_FILE)), ownerBefore);
  assert.equal(beforePaths, ownerBefore);
  assert.equal(platformFile(durablePath(LIFECYCLE_OWNER_FILE)), matchA.matchId);
});
