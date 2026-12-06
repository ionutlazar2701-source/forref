import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { register } from "node:module";
import test from "node:test";
import { canonicalAssignmentEnvelopeV2, parseAssignmentEnvelopeV2 } from "../utils/assignment_envelope.js";
import { checkDevice, connectDevice, createDeviceAssociation } from "../utils/device_association.js";
import {
  DEVICE_ASSOCIATION_FILE, durablePath, PAIR_VISUAL_STAGE_FILE, RECEIVED_DOCUMENT_PREFIX, resolveInstallation,
} from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { buildMatchDocumentV1 } from "../utils/match_document_v1.js";
import { dispatchSideRequest } from "../utils/provision_bridge.js";
import { VISUAL_PAIR_ACK, VISUAL_PAIR_POLL, visualIdentity } from "../utils/visual_pair_wire.js";
import { createReceivedMatchDocuments } from "../utils/received_match_documents.js";
import * as fs from "./platform/fs_backend.js";
import { liveWidgets, resetWidgets } from "./platform/zos_bundle.js";

const tuples = {
  sessionId: "33333333-3333-4333-8333-333333333333",
  watchInstallationId: "22222222-2222-4222-8222-222222222222",
  phoneInstallationId: "11111111-1111-4111-8111-111111111111",
  code: "W9Z2A",
};
const watchId = tuples.watchInstallationId;
const path = durablePath(DEVICE_ASSOCIATION_FILE);
const historical = durablePath(PAIR_VISUAL_STAGE_FILE);
const write = (target, data) => fs.writeFileSync({ path: target, data });

test("exact v2 approval writes once, ACK loss replays, and offline revocation survives reopen", async () => {
  fs.resetPlatformFiles();
  write(historical, "pending evidence");
  let writes = 0;
  const store = createDeviceAssociation({ ...fs, writeFileSync(request) {
    assert.equal(request.path, path);
    writes++;
    fs.writeFileSync(request);
  } });
  let phase = "compare";
  let lose = true;
  const options = {
    store, watchId, isCurrent: () => true,
    request: (message) => dispatchSideRequest(message, async ({ body }) => {
      const { protocolVersion, operation, ...params } = JSON.parse(body);
      assert.equal(protocolVersion, 2);
      if (operation === "pair.visual.poll") {
        assert.deepEqual(params, phase === "compare" ? { watchInstallationId: watchId } : tuples);
        assert.equal(fs.platformFile(path), null);
        return { status: 200, body: { ok: true, disposition: "prepared", visual: { ...tuples, phase, remainingMs: 20000 } } };
      }
      if (operation === "pair.visual.ack") {
        assert.deepEqual(params, visualIdentity(tuples));
        assert.equal(store.read(watchId).status, "paired");
        if (lose) {
          lose = false;
          throw new Error("transport");
        }
      } else {
        assert.equal(operation, "pair.visual.reconcile");
        assert.equal(params.revoked, true);
      }
      return { status: 200, body: { ok: true, disposition: "verified", ...params } };
    }),
  };
  const { comparison } = await connectDevice(options);
  assert.equal(comparison.tuple.code, tuples.code);
  assert.equal(writes, 0);
  phase = "approved";
  const lost = await connectDevice({ ...options, comparison });
  assert.equal(lost.comparison.approved, true);
  assert.equal((await connectDevice({ ...options, comparison: lost.comparison })).result, "paired");
  assert.equal(writes, 1);
  assert.equal(fs.platformFile(path).includes(tuples.code), false);
  assert.equal(fs.platformFile(historical), "pending evidence");
  assert.deepEqual(createDeviceAssociation(fs).read(watchId).tuple, visualIdentity(tuples));
  assert.equal(store.revoke(watchId, visualIdentity(tuples)), true);
  assert.equal(store.commit(watchId, tuples), false, "retired ID cannot be recommitted");
  const restarted = createDeviceAssociation(fs);
  assert.equal(restarted.read(watchId).status, "revoked");
  assert.equal((await checkDevice({ ...options, store: restarted })).result, "pair-unpaired");
});

test("stale, unmatched, unobserved, and failed-read-back approvals cannot ACK", async () => {
  fs.resetPlatformFiles();
  const now = () => 1000;
  const approve = { ok: true, disposition: "prepared", visual: { ...tuples, phase: "approved", remainingMs: 10000 } };
  const options = {
    store: createDeviceAssociation(fs), watchId, now, isCurrent: () => true,
    request: async ({ method }) => {
      assert.equal(method, VISUAL_PAIR_POLL);
      return approve;
    },
  };
  assert.equal((await connectDevice(options)).result, "pair-new-code");
  assert.equal((await connectDevice({
    ...options, comparison: { tuple: { ...tuples, phoneInstallationId: "55555555-5555-4555-8555-555555555555" }, deadline: 5000 },
  })).result, "pair-new-code");
  let active = true;
  const comparison = { tuple: tuples, deadline: 5000 };
  const late = await connectDevice({
    ...options, comparison, isCurrent: () => active,
    request: async () => { active = false; return approve; },
  });
  assert.equal(late.result, "pair-kept");
  assert.equal((await connectDevice({ ...options, comparison: { ...comparison, deadline: 1000 } })).result, "pair-expired");
  assert.equal(fs.platformFile(path), null);
  const store = createDeviceAssociation({ ...fs, writeFileSync({ path: name, data }) { write(name, data + "tail"); } });
  assert.equal((await connectDevice({ ...options, comparison, store })).result, "pair-failed");
  assert.equal(store.read(watchId).status, "uncertain");
  assert.equal(createDeviceAssociation(fs).read(watchId).status, "uncertain");
  assert.equal(resolveInstallation(fs).ok, false, "retained association must prevent replacement identity");
});

test("v1 approval is not v2 consent and cancelled replacement leaves the current record intact", async () => {
  fs.resetPlatformFiles();
  const store = createDeviceAssociation(fs);
  assert.equal(store.commit(watchId, tuples), true);
  const before = fs.platformFile(path);
  const candidate = {
    ...tuples, phoneInstallationId: "55555555-5555-4555-8555-555555555555",
    sessionId: "66666666-6666-4666-8666-666666666666", code: "M6R9K",
  };
  const options = { store, watchId, isCurrent: () => true };
  const mixed = await connectDevice({ ...options, request: (message) => dispatchSideRequest(message, async () => ({
    status: 200, body: { ok: true, visual: { ...candidate, mode: "replace", phase: "compare", remainingMs: 20000 } },
  })) });
  assert.equal(mixed.result, "pair-new-code");
  let visible = true;
  const { comparison } = await connectDevice({
    ...options,
    request: async () => ({ ok: true, disposition: "prepared", visual: { ...candidate, phase: "compare", remainingMs: 20000 } }),
  });
  assert.equal((await connectDevice({
    ...options, comparison, isCurrent: () => visible,
    request: async ({ method }) => {
      assert.equal(method, VISUAL_PAIR_POLL);
      visible = false;
      return { ok: true, disposition: "prepared", visual: { ...candidate, phase: "approved", remainingMs: 20000 } };
    },
  })).result, "pair-kept");
  assert.equal(fs.platformFile(path), before);
  assert.equal((await connectDevice({
    ...options, comparison, request: async ({ method, params }) => method === VISUAL_PAIR_POLL
      ? { ok: true, disposition: "prepared", visual: { ...candidate, phase: "approved", remainingMs: 20000 } }
      : { ok: true, disposition: "verified", ...params },
  })).result, "paired");
  assert.deepEqual(store.read(watchId).tuple, visualIdentity(candidate));
  assert.equal(store.revoke(watchId, tuples), false);
});

const { assignmentCanonical } = JSON.parse(readFileSync(new URL("./fixtures/mm_02_verified_empty_score.json", import.meta.url), "utf8"));
const document0 = parseAssignmentEnvelopeV2(assignmentCanonical, true).document;
function fixture(half, digit) {
  const matchId = `${digit.repeat(8)}-${digit.repeat(4)}-4${digit.repeat(3)}-8${digit.repeat(3)}-${digit.repeat(12)}`;
  const document = buildMatchDocumentV1(canonicalAssignmentEnvelopeV2({ ...document0, matchId, halfDurationMs: half * 60000 }));
  return { ...visualIdentity(tuples), matchId, document };
}

test("A45/B35/C30 retain exact Unicode documents independently, are immutable, and never write sporting files", () => {
  fs.resetPlatformFiles();
  const legacySport = durablePath("forref_watch_goal_example.journal");
  write(legacySport, "original sporting evidence");
  const copies = [fixture(45, "a"), fixture(35, "b"), fixture(30, "c")];
  const base = createReceivedMatchDocuments(fs);
  for (const copy of copies) assert.equal(base.retain(copy), true);
  const reopened = createReceivedMatchDocuments({ ...fs, writeFileSync: () => assert.fail("not a first write") });
  assert.deepEqual(reopened.ids(), copies.map((copy) => copy.matchId));
  copies.forEach((copy, i) => {
    const stored = reopened.read(watchId, copy.matchId);
    assert.equal(stored.header.halfDurationMs / 60000, [45, 35, 30][i]);
    assert.equal(stored.document.canonical, copy.document.canonical);
    assert.equal(stored.header.homeName, document0.homeName);
    assert.equal(reopened.retain(copy), true);
  });
  const altered = fixture(35, "a");
  assert.equal(reopened.retain(altered), false);
  assert.equal(reopened.retain({ ...copies[0], matchId: copies[1].matchId }), false);
  assert.equal(reopened.read(tuples.phoneInstallationId, copies[0].matchId).status, "uncertain");
  const corrupt = durablePath(RECEIVED_DOCUMENT_PREFIX + copies[0].matchId + ".json");
  write(corrupt, "{");
  assert.equal(reopened.retain(copies[0]), false);
  assert.equal(fs.platformFile(corrupt), "{");
  assert.equal(reopened.read(watchId, copies[1].matchId).header.halfDurationMs / 60000, 35);
  assert.equal(fs.platformFile(legacySport), "original sporting evidence");
  assert.equal(fs.platformPaths().length, 4);
});

register(new URL("./platform/zos_hooks.js", import.meta.url));

test("actual pairing controls compare, verify, and unpair without openSync or historical mutations", async () => {
  let page;
  const app = { globalData: {} };
  globalThis.Page = (spec) => { page = spec; };
  globalThis.getApp = () => app;
  await import("../page/gt/provision/index.page.js");
  fs.resetPlatformFiles();
  write(durablePath(INSTALLATION_FILE), watchId);
  write(historical, "incomplete legacy stage");
  fs.setOpenOverride(() => assert.fail("pairing must not open a descriptor"));
  resetWidgets();
  const visit = { ...page };
  visit.onInit();
  visit.build();
  let polls = 0;
  let requests = 0;
  app.globalData.linkSocketVisit = visit._visit;
  app.globalData.messaging = { onCall() {}, async request({ protocolVersion, method, params }) {
    requests++;
    assert.equal(protocolVersion, 2);
    if (method === VISUAL_PAIR_POLL) {
      return { ok: true, disposition: "prepared", visual: { ...tuples, phase: ++polls === 1 ? "compare" : "approved", remainingMs: 20000 } };
    }
    if (method === VISUAL_PAIR_ACK) assert.equal(params.code, undefined);
    return { ok: true, disposition: "verified", ...params };
  } };
  const labels = () => liveWidgets().map(({ props }) => props?.text);
  const press = (label) => liveWidgets().find(({ props }) => props?.text === label)?.props.click_func();
  try {
    press("PHONE CONNECTION");
    await press("PAIR PHONE");
    assert.ok(labels().includes(tuples.code));
    assert.equal(fs.platformFile(path), null);
    // Trigger the same periodic callback without waiting for a real timer.
    await visit.confirmPairing(visit._pairing);
    assert.ok(labels().includes("Phone paired"));
    await press("VERIFY CONNECTION");
    assert.ok(labels().includes("Connection verified"));
    press("UNPAIR PHONE");
    press("CONFIRM UNPAIR");
    assert.equal(requests, 4);
    assert.equal(createDeviceAssociation(fs).read(watchId).status, "revoked");
    assert.equal(fs.platformFile(historical), "incomplete legacy stage");
  } finally {
    visit.onDestroy();
  }
});
