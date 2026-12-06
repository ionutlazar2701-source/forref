import assert from "node:assert/strict";
import * as fs from "node:fs";
import { register } from "node:module";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import {
  durablePath, PAIR_VISUAL_RECEIPTS_FILE, PAIR_VISUAL_RECOVERY_PREFIX, PAIR_VISUAL_STAGE_FILE, resolveInstallation,
} from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { dispatchSideRequest, PAIR_ADMISSION_FILE, PAIR_CORRELATION_FILE, PAIR_ROOT_FILE, PROVISION_BRIDGE_URL } from "../utils/provision_bridge.js";
import { VISUAL_PAIR_ACK, VISUAL_PAIR_POLL, VISUAL_PAIR_RECONCILE, visualIdentity } from "../utils/visual_pair_wire.js";
import {
  createVisualPairStore, pollVisualPair, readVisualPairState, recoverVisualPair, revokeVisualPair, verifyVisualPair,
} from "../utils/visual_pairing.js";
import { createVpcDiagnostic } from "../utils/vpc_diagnostic.js";
import { platformFile, platformPaths, resetPlatformFiles, setOpenOverride, writeFileSync } from "./platform/fs_backend.js";
import { liveWidgets, resetWidgets } from "./platform/zos_bundle.js";

const watchId = "11111111-1111-4111-8111-111111111111";
const phoneId = "22222222-2222-4222-8222-222222222222";
const otherPhone = "55555555-5555-4555-8555-555555555555";
const tuple = {
  sessionId: "33333333-3333-4333-8333-333333333333",
  phoneInstallationId: phoneId,
  watchInstallationId: watchId,
  code: "W9Z2A",
};
const newer = {
  ...tuple, sessionId: "44444444-4444-4444-8444-444444444444", code: "BR8TV",
};

function offer(binding = tuple, phase = "approved", mode = "pair", remainingMs = 60000) {
  return { ok: true, visual: { ...binding, phase, mode, remainingMs } };
}

function confirmed(binding = tuple) {
  return { ok: true, ...binding };
}

function reconciled(params, revoked = params.revoked) {
  return { ok: true, disposition: "verified", ...visualIdentity(params), revoked };
}

function disk(t) {
  const dir = fs.mkdtempSync(join(tmpdir(), "forref-visual-pair-"));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const path = (value) => join(dir, value.replace(/^data:\/\//, ""));
  const adapter = {
    O_WRONLY: fs.constants.O_WRONLY, O_CREAT: fs.constants.O_CREAT, O_APPEND: fs.constants.O_APPEND,
    openSync({ path: name, flag }) { return fs.openSync(path(name), flag); },
    writeSync({ fd, buffer }) { return fs.writeSync(fd, new Uint8Array(buffer)); },
    closeSync({ fd }) { fs.closeSync(fd); return 0; },
    readFileSync({ path: name }) { return fs.readFileSync(path(name), "utf8"); },
    statSync({ path: name }) { return fs.statSync(path(name)); },
    rmSync({ path: name }) { fs.rmSync(path(name)); },
    writeFileSync({ path: name, data }) { fs.writeFileSync(path(name), data); },
    readdirSync() { return fs.readdirSync(dir); },
  };
  return { adapter, read: (name) => fs.readFileSync(path(name), "utf8"), files: () => fs.readdirSync(dir).sort() };
}

test("the side forwards only versioned and explicitly paired poll/ACK packets", async () => {
  const posts = [];
  const request = (method, params, extra) => ({ method, params, route: "pair", protocolVersion: 1, ...extra });
  let response = { status: 200, text: async () => JSON.stringify(offer(tuple, "compare")) };
  const fetch = async (options) => {
    assert.equal(options.url, PROVISION_BRIDGE_URL);
    assert.equal(options.method, "POST");
    posts.push(JSON.parse(options.body));
    return response;
  };
  const poll = request(VISUAL_PAIR_POLL, { watchInstallationId: watchId });
  assert.deepEqual(await dispatchSideRequest(poll, fetch), offer(tuple, "compare"));
  response = { status: 200, body: JSON.stringify(confirmed()) };
  assert.deepEqual(await dispatchSideRequest(request(VISUAL_PAIR_ACK, tuple), fetch), confirmed());
  response = { status: 409, body: { disposition: "refused", ok: false, reason: "session-expired" } };
  assert.deepEqual(await dispatchSideRequest(request(VISUAL_PAIR_POLL, tuple), fetch), { ok: false, reason: "session-expired" });
  assert.equal((await dispatchSideRequest({ ...poll, route: "configuration" }, fetch)).reason, "operation");
  assert.equal((await dispatchSideRequest({ ...poll, protocolVersion: 2 }, fetch)).reason, "protocol-version");
  assert.equal((await dispatchSideRequest(request(VISUAL_PAIR_ACK, { ...tuple, generation: 1 }), fetch)).reason, "message");
  assert.equal((await dispatchSideRequest(request(VISUAL_PAIR_POLL, { ...tuple, code: "BIO04" }), fetch)).reason, "message");
  assert.equal((await dispatchSideRequest(request(VISUAL_PAIR_ACK, { ...tuple, code: "W9Z2A\n" }), fetch)).reason, "message");
  assert.deepEqual(posts, [
    { protocolVersion: 1, operation: "pair.visual.poll", watchInstallationId: watchId },
    { protocolVersion: 1, operation: "pair.visual.ack", ...tuple },
    { protocolVersion: 1, operation: "pair.visual.poll", ...tuple },
  ]);
  response = { status: 200, body: { disposition: "prepared", canonical: "legacy" } };
  assert.equal((await dispatchSideRequest(poll, fetch)).reason, "visual-response");
});

test("reconciliation wire requires its dedicated operation, exact tuple and boolean, and strips sanitized refusal metadata", async () => {
  const params = { ...visualIdentity(tuple), revoked: false };
  const packet = { method: VISUAL_PAIR_RECONCILE, protocolVersion: 1, route: "pair", params };
  const calls = [];
  let response = { status: 200, body: JSON.stringify(reconciled(params, true)) };
  const request = async ({ body }) => { calls.push(JSON.parse(body)); return response; };
  assert.deepEqual(await dispatchSideRequest(packet, request), reconciled(params, true));
  assert.deepEqual(calls, [{ protocolVersion: 1, operation: "pair.visual.reconcile", ...params }]);
  for (const [invalid, reason] of [
    [{ ...packet, params: { ...params, code: tuple.code } }, "message"],
    [{ ...packet, params: { ...params, revoked: "true" } }, "message"],
    [{ ...packet, route: "diagnostic" }, "operation"],
    [{ ...packet, protocolVersion: 2 }, "protocol-version"],
  ]) {
    assert.deepEqual(await dispatchSideRequest(invalid, () => assert.fail("not a legacy method")), { ok: false, reason });
  }
  for (const body of [
    reconciled(newer, true),
    { ...reconciled(params), saved: false },
    { ...reconciled(params), disposition: "prepared" },
    { ...reconciled(params), revoked: "true" },
  ]) {
    response = { status: 200, body };
    assert.equal((await dispatchSideRequest(packet, request)).reason, "visual-response");
  }
  response = { status: 200, body: reconciled(params, false) };
  assert.equal((await dispatchSideRequest({ ...packet, params: { ...params, revoked: true } }, request)).reason, "visual-response");
  response = { status: 409, body: { ok: false, reason: "association-revoked", extra: tuple } };
  assert.deepEqual(await dispatchSideRequest(packet, request), { ok: false, reason: "association-revoked" });
  response = { status: 409, body: { ok: false, reason: "private identifier\n" } };
  assert.deepEqual(await dispatchSideRequest(packet, request), { ok: false, reason: "http-refusal" });
});

test("compare never writes; ACK follows exact file read-back and restart replays lost reply", async (t) => {
  const { adapter, read, files } = disk(t);
  const store = createVisualPairStore(adapter);
  const at = { store, watchId, now: () => 10 };
  for (const name of [PAIR_CORRELATION_FILE, PAIR_ROOT_FILE, PAIR_ADMISSION_FILE, INSTALLATION_FILE]) {
    adapter.writeFileSync({ path: durablePath(name), data: name === INSTALLATION_FILE ? watchId : "legacy-" + name });
  }
  const comparison = await pollVisualPair({ ...at, request: async ({ method, params }) => {
    assert.equal(method, VISUAL_PAIR_POLL);
    assert.deepEqual(params, { watchInstallationId: watchId });
    return offer(tuple, "compare", "upgrade");
  } });
  assert.equal(comparison.result, "pair-compare");
  assert.equal(files().length, 4);
  let sends = 0;
  const lost = await pollVisualPair({ ...at, comparison: comparison.comparison, request: async ({ method, params }) => {
    if (method === VISUAL_PAIR_POLL) return offer(tuple, "approved", "upgrade");
    sends += 1;
    assert.deepEqual(params, tuple);
    assert.equal(read(PAIR_VISUAL_STAGE_FILE), JSON.stringify({ ...tuple, mode: "upgrade" }));
    assert.equal(readVisualPairState(createVisualPairStore(adapter), watchId).paired, null);
    throw new Error("RPC reply lost");
  } });
  assert.equal(lost.result, "phone-unreachable");
  assert.equal(sends, 1);
  // A fresh store simulates restart: no in-memory comparison or deadline.
  const resumedStore = createVisualPairStore({ ...adapter, writeFileSync: () => assert.fail("stage must not be rewritten") });
  const resumed = await pollVisualPair({ ...at, store: resumedStore, request: async ({ method, params }) => {
    assert.deepEqual(params, tuple);
    return method === VISUAL_PAIR_POLL ? offer(tuple, "approved", "upgrade", 0) : confirmed();
  } });
  assert.equal(resumed.result, "paired");
  const durable = readVisualPairState(createVisualPairStore(adapter), watchId);
  assert.equal(durable.paired.phoneInstallationId, phoneId);
  assert.equal(durable.pending, null);
  assert.equal(files().includes(PAIR_VISUAL_STAGE_FILE), false);
  assert.equal(read(PAIR_VISUAL_RECEIPTS_FILE).includes(tuple.code), false);
  for (const name of [PAIR_CORRELATION_FILE, PAIR_ROOT_FILE, PAIR_ADMISSION_FILE]) assert.equal(read(name), "legacy-" + name);
  assert.equal(resolveInstallation(adapter).id, watchId);
  const confirmedBytes = read(PAIR_VISUAL_RECEIPTS_FILE);
  const duplicate = await pollVisualPair({ ...at, request: async ({ method }) => {
    assert.equal(method, VISUAL_PAIR_POLL);
    return offer(tuple, "approved", "upgrade");
  } });
  assert.equal(duplicate.reason, "visual-replay");
  assert.equal(read(PAIR_VISUAL_RECEIPTS_FILE), confirmedBytes);
});

test("mismatch, expiry, cancellation and non-exact stage/ACK do not pair", async (t) => {
  const { adapter, files } = disk(t);
  const store = createVisualPairStore(adapter);
  let time = 10;
  const at = { store, watchId, now: () => time };
  const comparison = await pollVisualPair({ ...at, request: async () => offer(tuple, "compare", "pair", 20) });
  const step = (reply) => pollVisualPair({ ...at, comparison: comparison.comparison, request: async ({ method }) => {
    assert.equal(method, VISUAL_PAIR_POLL);
    return reply;
  } });
  assert.equal((await step(offer({ ...tuple, code: newer.code }))).reason, "visual-binding");
  assert.equal((await step(offer(tuple, "approved", "replace"))).reason, "visual-binding");
  assert.equal((await step({ ok: false, reason: "candidate" })).result, "pair-failed");
  assert.equal((await step({ ok: false, reason: "cancelled" })).result, "pair-expired");
  time = 30;
  assert.equal((await pollVisualPair({ ...at, comparison: comparison.comparison, request: async () => assert.fail("expired") })).reason, "expired");
  assert.equal((await pollVisualPair({ ...at, request: async () => offer(tuple, "approved", "pair", 0) })).reason, "expired");
  assert.deepEqual(files(), []);
  const torn = createVisualPairStore({ ...adapter, writeFileSync(request) {
    adapter.writeFileSync({ ...request, data: request.data.slice(0, -2) });
  } });
  const failed = await pollVisualPair({ ...at, store: torn, request: async ({ method }) => {
    assert.equal(method, VISUAL_PAIR_POLL);
    return offer();
  } });
  assert.equal(failed.reason, "pair-storage");
  assert.equal(readVisualPairState(store, watchId).ok, false);

  adapter.rmSync({ path: durablePath(PAIR_VISUAL_STAGE_FILE) });
  const badAck = await pollVisualPair({ ...at, request: async ({ method }) => method === VISUAL_PAIR_POLL ? offer() : confirmed(newer) });
  assert.equal(badAck.reason, "ack-binding");
  assert.equal(readVisualPairState(store, watchId).paired, null);
  const expiredStage = await pollVisualPair({ ...at, request: async ({ method, params }) => {
    assert.equal(method, VISUAL_PAIR_POLL);
    assert.deepEqual(params, tuple);
    return { ok: false, reason: "session-expired" };
  } });
  assert.equal(expiredStage.result, "pair-expired");
  assert.equal(readVisualPairState(store, watchId).pending, null);
});

test("restart after receipt and before stage cleanup does not re-ACK or mint identity", async (t) => {
  const { adapter, files } = disk(t);
  const interrupted = createVisualPairStore({ ...adapter, rmSync: () => { throw new Error("interrupted"); } });
  const result = await pollVisualPair({ store: interrupted, watchId,
    request: async ({ method }) => method === VISUAL_PAIR_POLL ? offer() : confirmed() });
  assert.equal(result.result, "paired");
  assert.equal(files().includes(PAIR_VISUAL_STAGE_FILE), true);
  const readback = readVisualPairState(createVisualPairStore(adapter), watchId);
  assert.equal(readback.pending, null);
  assert.equal(readback.paired.sessionId, tuple.sessionId);
  assert.equal(resolveInstallation(adapter).reason, "lost-identity-state");
  assert.equal(files().includes(INSTALLATION_FILE), false);
});

test("non-replace cannot change the prior phone; approved replacement retains old association bytes", async (t) => {
  const { adapter, read } = disk(t);
  const store = createVisualPairStore(adapter);
  const at = { store, watchId };
  const next = { ...newer, phoneInstallationId: otherPhone };
  const first = await pollVisualPair({ ...at, request: async ({ method }) => method === VISUAL_PAIR_POLL ? offer() : confirmed() });
  assert.equal(first.result, "paired");
  const earlier = read(PAIR_VISUAL_RECEIPTS_FILE);
  for (const mode of ["pair", "upgrade"]) {
    assert.equal((await pollVisualPair({ ...at, request: async ({ method }) => {
      assert.equal(method, VISUAL_PAIR_POLL);
      return offer(next, "approved", mode);
    } })).reason, "replace-required");
  }
  const waiting = await pollVisualPair({ ...at, request: async () => offer(next, "compare", "replace") });
  assert.equal(waiting.result, "pair-compare");
  assert.equal(read(PAIR_VISUAL_RECEIPTS_FILE), earlier);
  const replacement = await pollVisualPair({ ...at, comparison: waiting.comparison, request: async ({ method }) => {
    assert.equal(read(PAIR_VISUAL_RECEIPTS_FILE), earlier);
    return method === VISUAL_PAIR_POLL ? offer(next, "approved", "replace") : confirmed(next);
  } });
  assert.equal(replacement.result, "paired");
  assert.equal(read(PAIR_VISUAL_RECEIPTS_FILE).startsWith(earlier), true);
  assert.equal(readVisualPairState(store, watchId).paired.phoneInstallationId, otherPhone);
});

test("a bound short receipt write replays only the missing suffix after restart", async (t) => {
  const { adapter, read } = disk(t);
  const first = await pollVisualPair({ store: createVisualPairStore(adapter), watchId,
    request: async ({ method }) => method === VISUAL_PAIR_POLL ? offer() : confirmed() });
  assert.equal(first.result, "paired");
  const earlier = read(PAIR_VISUAL_RECEIPTS_FILE);
  const short = createVisualPairStore({ ...adapter, writeSync({ fd, buffer }) {
    return fs.writeSync(fd, new Uint8Array(buffer).subarray(0, buffer.byteLength - 1));
  } });
  const { comparison } = await pollVisualPair({ store: short, watchId, request: async () => offer(newer, "compare", "upgrade") });
  const result = await pollVisualPair({ store: short, watchId, comparison,
    request: async ({ method }) => method === VISUAL_PAIR_POLL ? offer(newer, "approved", "upgrade") : confirmed(newer) });
  assert.equal(result.reason, "pair-storage");
  const interrupted = read(PAIR_VISUAL_RECEIPTS_FILE);
  assert.equal(interrupted.startsWith(earlier), true);
  const reopened = createVisualPairStore(adapter);
  const before = readVisualPairState(reopened, watchId);
  assert.equal(before.paired.sessionId, tuple.sessionId);
  assert.equal(before.pending.sessionId, newer.sessionId);
  const replay = await pollVisualPair({ store: reopened, watchId, request: async ({ method, params }) => {
    assert.deepEqual(params, newer);
    return method === VISUAL_PAIR_POLL ? offer(newer, "approved", "upgrade", 0) : confirmed(newer);
  } });
  assert.equal(replay.result, "paired");
  assert.equal(read(PAIR_VISUAL_RECEIPTS_FILE), interrupted + "\n");
  assert.equal(readVisualPairState(reopened, watchId).paired.sessionId, newer.sessionId);
});

test("a torn confirmation without the staged identity stays quarantined", async (t) => {
  const { adapter, read } = disk(t);
  const store = createVisualPairStore(adapter);
  store.writeStage(JSON.stringify({ ...tuple, mode: "pair" }));
  const torn = '{"sessionId":"';
  adapter.writeFileSync({ path: durablePath(PAIR_VISUAL_RECEIPTS_FILE), data: torn });
  const result = await pollVisualPair({ store, watchId, request: async () => assert.fail("unbound tail must not replay") });
  assert.equal(result.reason, "pair-storage");
  assert.equal(read(PAIR_VISUAL_RECEIPTS_FILE), torn);
});

test("offline unpair retains a tombstone through restart and gates a fresh comparison for either phone", async (t) => {
  for (const nextPhone of [phoneId, otherPhone]) {
    const { adapter, read } = disk(t);
    const first = createVisualPairStore(adapter);
    const next = { ...newer, phoneInstallationId: nextPhone };
    const request = async ({ method }) => method === VISUAL_PAIR_POLL ? offer() : confirmed();
    assert.equal((await pollVisualPair({ store: first, watchId, request })).result, "paired");
    const active = { store: first, watchId };
    assert.equal((await pollVisualPair({ ...active, request: async () => offer(next, "compare") })).reason, "replace-required");
    const staleComparison = await pollVisualPair({
      ...active, request: async () => offer(next, "compare", "replace"),
    });
    const old = read(PAIR_VISUAL_RECEIPTS_FILE);
    const protectedFiles = [INSTALLATION_FILE, PAIR_ROOT_FILE, "forref_watch_match_memory_v1.test", "forref_assignment_v2.test"];
    for (const name of protectedFiles) adapter.writeFileSync({ path: durablePath(name), data: "kept-" + name });
    const stale = readVisualPairState(first, watchId);
    assert.equal(revokeVisualPair({ store: first, watchId, expected: stale }).result, "pair-unpaired");
    assert.equal((await pollVisualPair({ ...active, comparison: staleComparison.comparison,
      request: async () => assert.fail("stale comparison must not poll"),
    })).reason, "visual-binding");
    const journal = read(PAIR_VISUAL_RECEIPTS_FILE);
    assert.equal(journal, old + JSON.stringify({ ...visualIdentity(tuple), revoked: true }) + "\n");
    const store = createVisualPairStore(adapter);
    const cold = readVisualPairState(store, watchId);
    assert.equal(cold.paired, null);
    assert.deepEqual(cold.revoked, visualIdentity(tuple));
    const at = { store, watchId };
    const publish = { ...visualIdentity(tuple), revoked: true };
    assert.equal((await verifyVisualPair({ ...at, request: async ({ method, params }) => {
      assert.equal(method, VISUAL_PAIR_RECONCILE);
      assert.deepEqual(params, publish);
      return reconciled(params);
    } })).result, "pair-revocation-verified");
    let compare = false;
    const pair = async ({ method, params }) => {
      if (method === VISUAL_PAIR_RECONCILE) {
        assert.deepEqual(params, publish);
        return { ok: false, reason: "association-mismatch" };
      }
      if (method === VISUAL_PAIR_POLL) return offer(next, compare ? "compare" : "approved");
      assert.deepEqual(params, next);
      return confirmed(next);
    };
    assert.equal((await pollVisualPair({ ...at, request: pair })).reason, "comparison-required");
    compare = true;
    const { comparison } = await pollVisualPair({ ...at, request: pair });
    assert.equal(readVisualPairState(store, watchId).paired, null);
    compare = false;
    assert.equal((await pollVisualPair({ ...at, request: pair, comparison })).result, "paired");
    assert.equal(readVisualPairState(store, watchId).paired.phoneInstallationId, nextPhone);
    assert.equal(revokeVisualPair({ ...at, expected: stale }).ok, false);
    assert.equal(read(PAIR_VISUAL_RECEIPTS_FILE).startsWith(journal), true);
    for (const name of protectedFiles) assert.equal(read(name), "kept-" + name);
  }
});

test("verification replays only the exact pending stage after restart and never restores a late association", async (t) => {
  const { adapter, read } = disk(t);
  const store = createVisualPairStore(adapter);
  const at = { store, watchId };
  const pending = await pollVisualPair({ ...at, request: async ({ method }) => {
    if (method === VISUAL_PAIR_POLL) return offer();
    throw new Error("offline after staging");
  } });
  assert.equal(pending.result, "phone-unreachable");
  const cold = { store: createVisualPairStore(adapter), watchId };
  const methods = [];
  const recovered = await verifyVisualPair({ ...cold, request: async ({ method, params }) => {
    methods.push(method);
    assert.deepEqual(params, tuple);
    return method === VISUAL_PAIR_POLL ? offer(tuple, "approved", "pair", 0) : confirmed();
  } });
  assert.deepEqual(methods, [VISUAL_PAIR_POLL, VISUAL_PAIR_ACK]);
  assert.equal(recovered.result, "paired");
  const before = read(PAIR_VISUAL_RECEIPTS_FILE);
  assert.equal((await verifyVisualPair({ ...cold, request: async ({ method, params }) => {
    assert.equal(method, VISUAL_PAIR_RECONCILE);
    assert.deepEqual(params, { ...visualIdentity(tuple), revoked: false });
    return reconciled(newer, true);
  } })).ok, false);
  assert.equal(read(PAIR_VISUAL_RECEIPTS_FILE), before);
  let current = true;
  assert.equal((await verifyVisualPair({ ...cold, isCurrent: () => current, request: async ({ params }) => {
    current = false;
    return reconciled(params, true);
  } })).reason, "closed");
  assert.equal(read(PAIR_VISUAL_RECEIPTS_FILE), before);
  assert.equal((await verifyVisualPair({ ...cold, request: async ({ params }) => {
    assert.equal(revokeVisualPair(cold).ok, true);
    return reconciled(params);
  } })).ok, false);
  assert.equal(readVisualPairState(cold.store, watchId).paired, null);
});

test("read-back is required for local or remotely reported revocation", async (t) => {
  const { adapter, read } = disk(t);
  const store = createVisualPairStore(adapter);
  const at = { store, watchId };
  assert.equal((await pollVisualPair({ ...at, request: async ({ method }) =>
    method === VISUAL_PAIR_POLL ? offer() : confirmed() })).ok, true);
  const before = read(PAIR_VISUAL_RECEIPTS_FILE);
  const noWrite = { store: createVisualPairStore({ ...adapter, writeSync: () => 0 }), watchId };
  assert.equal(revokeVisualPair(noWrite).ok, false);
  assert.equal(read(PAIR_VISUAL_RECEIPTS_FILE), before);
  assert.equal(readVisualPairState(store, watchId).paired.sessionId, tuple.sessionId);
  assert.equal((await verifyVisualPair({ ...noWrite, request: async ({ params }) => reconciled(params, true) })).ok, false);
  assert.equal((await verifyVisualPair({ ...at, request: async ({ params }) => reconciled(params, true) })).result,
    "pair-revocation-verified");
  assert.deepEqual(readVisualPairState(createVisualPairStore(adapter), watchId).revoked, visualIdentity(tuple));
});

test("confirmed recovery quarantines old bytes and an interrupted recovery, then requires a new comparison", async (t) => {
  const { adapter, read, files } = disk(t);
  const writes = [
    [INSTALLATION_FILE, watchId],
    [PAIR_VISUAL_RECEIPTS_FILE, '{"sessionId":"partial"'],
    [PAIR_VISUAL_STAGE_FILE, "old stage bytes"],
    ["forref_watch_match_memory_v1.test", "match bytes"],
  ];
  for (const [name, data] of writes) adapter.writeFileSync({ path: durablePath(name), data });
  const at = { store: createVisualPairStore(adapter), watchId };
  assert.equal((await verifyVisualPair({ ...at, request: async () => assert.fail("corrupt cannot query") })).ok, false);
  const torn = { store: createVisualPairStore({ ...adapter, writeFileSync(options) {
    adapter.writeFileSync({ ...options, data: options.data.slice(0, -2) });
  } }), watchId };
  assert.equal(recoverVisualPair(torn).ok, false);
  const abandoned = files().find((name) => name.startsWith(PAIR_VISUAL_RECOVERY_PREFIX));
  const abandonedBytes = read(abandoned);
  assert.equal(readVisualPairState(at.store, watchId).ok, false);
  assert.equal(recoverVisualPair(at).result, "pair-recovered");
  const cold = { store: createVisualPairStore(adapter), watchId };
  assert.equal(readVisualPairState(cold.store, watchId).paired, null);
  assert.equal((await pollVisualPair({ ...cold, request: async () => offer() })).reason, "comparison-required");
  const { comparison } = await pollVisualPair({ ...cold, request: async () => offer(newer, "compare") });
  const complete = await pollVisualPair({ ...cold, comparison, request: async ({ method }) =>
    method === VISUAL_PAIR_POLL ? offer(newer) : confirmed(newer) });
  assert.equal(complete.result, "paired");
  assert.equal(readVisualPairState(cold.store, watchId).paired.sessionId, newer.sessionId);
  assert.equal(read(abandoned), abandonedBytes);
  for (const [name, data] of writes) assert.equal(read(name), data);
  adapter.rmSync({ path: durablePath(INSTALLATION_FILE) });
  assert.equal(resolveInstallation(adapter).reason, "lost-identity-state");
});

test("staged diagnostic preserves exact RPCs, filesystem operations, parser results and return status", async (t) => {
  const stagePath = durablePath(PAIR_VISUAL_STAGE_FILE);
  const receiptPath = durablePath(PAIR_VISUAL_RECEIPTS_FILE);
  const initialStage = JSON.stringify({ ...tuple, mode: "upgrade" });
  const expectedReceipt = JSON.stringify({ ...visualIdentity(tuple), mode: "upgrade" }) + "\n";
  const torn = expectedReceipt.slice(0, 70);
  const privateError = "must-not-log-" + tuple.code;
  const cases = [
    ["success", "-", "-"],
    ["torn", "-", "-"],
    ["busy-owner", "D01", "closed"],
    ["ownership-changed", "D01", "closed"],
    ["stage-unreadable", "D02", "conflict"],
    ["transport-down", "D05", "transport"],
    ["mode-mismatch", "D05", "visual-binding"],
    ["terminal", "D05", "session-expired"],
    ["terminal-torn", "D05", "session-expired"],
    ["unknown", "D05", "peer-refusal"],
    ["ack-mismatch", "D06", "ack-binding"],
    ["concurrent-edit", "D07", "evidence-changed"],
    ["open-throws", "D08", "open-exception"],
    ["open-invalid", "D08", "descriptor-invalid"],
    ["write-throws", "D09", "write-exception"],
    ["short-write", "D09", "write-count"],
    ["close-result", "D10", "close-result"],
    ["array-read", "D11", "append-read-shape"],
    ["typed-read", "D11", "append-read-shape"],
    ["read-throws", "D11", "append-read-shape"],
    ["plain-object-read", "D11", "append-read-shape"],
    ["stale-read", "D12", "append-read-suffix"],
    ["prefix-overwrite", "D12", "receipt-exactness"],
    ["stage-torn-after-write", "D13", "parsed-association"],
    ["cleanup-throws", "D14", "remove-exception"],
  ];
  async function attempt(scenario, trace) {
    const { adapter, read, files } = disk(t);
    adapter.writeFileSync({ path: stagePath, data: scenario === "stage-unreadable" ? "??" : initialStage });
    if (scenario === "torn" || scenario === "terminal-torn") adapter.writeFileSync({ path: receiptPath, data: torn });
    adapter.writeFileSync({ path: durablePath(PAIR_CORRELATION_FILE), data: "historical" });
    const transcript = [];
    let writing = false;
    let readsAfter = 0;
    let owns = scenario !== "busy-owner";
    const fs = {
      ...adapter,
      readFileSync(args) {
        transcript.push(["read", args]);
        if (writing && args.path === receiptPath && ++readsAfter === 1) {
          if (scenario === "array-read") return new TextEncoder().encode(expectedReceipt).buffer;
          if (scenario === "typed-read") return new TextEncoder().encode(expectedReceipt);
          if (scenario === "plain-object-read") return { data: expectedReceipt };
          if (scenario === "stale-read") return "";
          if (scenario === "read-throws") throw new Error(privateError);
        }
        return adapter.readFileSync(args);
      },
      statSync(args) { transcript.push(["stat", args]); return adapter.statSync(args); },
      writeFileSync(args) { transcript.push(["stage-write", args]); return adapter.writeFileSync(args); },
      openSync(args) {
        transcript.push(["open", args]);
        if (scenario === "open-throws") throw new Error(privateError);
        if (scenario === "open-invalid") return { descriptor: privateError };
        return adapter.openSync(args);
      },
      writeSync(args) {
        const content = Buffer.from(args.buffer).toString();
        transcript.push(["write", args.options, content]);
        writing = true;
        if (scenario === "write-throws") throw new Error(privateError);
        if (scenario === "short-write") {
          const short = args.buffer.slice(0, 70);
          return adapter.writeSync({ ...args, buffer: short });
        }
        return adapter.writeSync(args);
      },
      closeSync(args) {
        transcript.push(["close"]);
        const code = adapter.closeSync(args);
        if (scenario === "close-result") return undefined;
        if (scenario === "prefix-overwrite") adapter.writeFileSync({ path: receiptPath, data: "{}\n" + expectedReceipt });
        if (scenario === "stage-torn-after-write") adapter.writeFileSync({ path: stagePath, data: "??" });
        return code;
      },
      rmSync(args) {
        transcript.push(["rm", args]);
        if (scenario === "cleanup-throws") throw new Error(privateError);
        return adapter.rmSync(args);
      },
    };
    const request = async (packet) => {
      transcript.push(["rpc", packet]);
      if (packet.method === VISUAL_PAIR_POLL) {
        if (scenario === "ownership-changed") owns = false;
        if (scenario === "transport-down") throw new Error(privateError);
        if (scenario === "terminal" || scenario === "terminal-torn") return { ok: false, reason: "session-expired" };
        if (scenario === "unknown") return { ok: false, reason: "private-reason-never-log" };
        return offer(tuple, "approved", scenario === "mode-mismatch" ? "replace" : "upgrade", 0);
      }
      if (scenario === "concurrent-edit") adapter.writeFileSync({ path: stagePath, data: "changed" });
      return confirmed(scenario === "ack-mismatch" ? newer : tuple);
    };
    const result = await verifyVisualPair({ store: createVisualPairStore(fs), watchId, request, isCurrent: () => owns, trace });
    return { result, transcript, files: Object.fromEntries(files().map((name) => [name, read(name)])) };
  }
  for (const [scenario, stage, reason] of cases) {
    const log = [];
    const trace = createVpcDiagnostic((line) => log.push(line));
    const without = await attempt(scenario);
    const withTrace = await attempt(scenario, trace);
    assert.deepEqual(withTrace, without, scenario);
    const summary = trace.summary();
    assert.equal(summary.failed, stage, scenario);
    assert.equal(summary.reason, reason, scenario);
    assert.ok(log.length > 0 && log.every((line) => line.startsWith("FORREF_VPC_DIAG ")), scenario);
    for (const value of [...Object.values(tuple), "private-reason-never-log", stagePath, receiptPath]) {
      assert.ok(!log.join("\n").includes(value), scenario);
    }
    if (scenario === "short-write") {
      assert.equal(summary.requested, expectedReceipt.length);
      assert.equal(summary.written, 70);
      assert.equal(withTrace.files[PAIR_VISUAL_RECEIPTS_FILE], torn);
    }
    if (scenario === "success" || scenario === "torn") {
      assert.equal(summary.final, "paired");
      assert.equal(withTrace.files[PAIR_VISUAL_RECEIPTS_FILE], expectedReceipt);
      assert.equal(withTrace.files[PAIR_VISUAL_STAGE_FILE], undefined);
      assert.equal(withTrace.transcript.filter(([op]) => op === "rpc").length, 2);
      assert.equal(withTrace.transcript.filter(([op]) => op === "write").length, 1);
      assert.equal(withTrace.transcript.filter(([op]) => op === "stage-write").length, 0);
    }
    if (scenario === "terminal-torn" || scenario === "transport-down") {
      assert.equal(withTrace.files[PAIR_VISUAL_STAGE_FILE], initialStage);
      assert.equal(withTrace.files[PAIR_VISUAL_RECEIPTS_FILE], scenario === "terminal-torn" ? torn : undefined);
      assert.equal(withTrace.transcript.filter(([op]) => op === "rpc").length, 1);
      assert.ok(!withTrace.transcript.some(([op]) => op === "rm" || op === "write" || op === "stage-write"));
    }
    assert.equal(withTrace.files[PAIR_CORRELATION_FILE], "historical");
  }
  assert.deepEqual(await attempt("success", createVpcDiagnostic(() => { throw new Error(privateError); })), await attempt("success"));
});

register(new URL("./platform/zos_hooks.js", import.meta.url));

test("provision button shows compare only, then paired after ACK; a late poll on exit cannot stage", async () => {
  let page;
  globalThis.Page = (spec) => { page = spec; };
  const app = { globalData: {} };
  globalThis.getApp = () => app;
  await import("../page/gt/provision/index.page.js");
  const labels = () => liveWidgets().map(({ props }) => props && props.text);
  const action = (label) => liveWidgets().find(({ props }) => props?.text === label)?.props.click_func;
  const press = (label = "PAIR PHONE") => action(label)();
  const drain = () => new Promise((resolve) => setImmediate(resolve));
  const methods = [];
  function open(request, seed) {
    if (seed) {
      resetPlatformFiles();
      writeFileSync({ path: durablePath(INSTALLATION_FILE), data: watchId });
      writeFileSync({ path: durablePath(PAIR_CORRELATION_FILE), data: "legacy" });
    }
    resetWidgets();
    const visit = { ...page };
    visit.onInit();
    visit.build();
    app.globalData.linkSocketVisit = visit._visit;
    app.globalData.messaging = { onCall() {}, request };
    press("PHONE CONNECTION");
    return visit;
  }
  let pollCount = 0;
  const visit = open(async ({ method }) => {
    methods.push(method);
    if (method === VISUAL_PAIR_POLL) return offer(tuple, ++pollCount === 1 ? "compare" : "approved");
    assert.equal(labels().includes("Phone paired"), false);
    return confirmed();
  }, true);
  press();
  await drain();
  assert.ok(labels().includes(tuple.code));
  assert.ok(labels().includes("Confirm on phone"));
  assert.equal(platformFile(durablePath(PAIR_VISUAL_STAGE_FILE)), null);
  press();
  await drain();
  assert.ok(labels().includes("Phone paired"));
  assert.equal(labels().includes(tuple.code), false);
  assert.equal(platformFile(durablePath(PAIR_CORRELATION_FILE)), "legacy");
  assert.deepEqual(methods, [VISUAL_PAIR_POLL, VISUAL_PAIR_POLL, VISUAL_PAIR_ACK]);
  visit.onDestroy();
  const restarted = open(() => assert.fail("loading paired state must not call the phone"), false);
  assert.ok(labels().includes("Phone paired"));
  assert.equal(labels().includes("Connection verified"), false);
  restarted.onDestroy();

  let releaseApproval;
  const activeReceipt = platformFile(durablePath(PAIR_VISUAL_RECEIPTS_FILE));
  const cancel = open(({ method }) => {
    assert.equal(method, VISUAL_PAIR_POLL);
    if (!releaseApproval) return new Promise((resolve) => {
      releaseApproval = () => resolve(offer(newer, "compare", "upgrade"));
    });
    return new Promise((resolve) => {
      releaseApproval = () => resolve(offer(newer, "approved", "upgrade"));
    });
  }, false);
  const comparing = press();
  releaseApproval();
  await comparing;
  assert.ok(labels().includes("Phone paired"));
  const approving = press();
  press("CLOSE COMPARISON");
  releaseApproval();
  await approving;
  assert.ok(labels().includes("Comparison closed on watch"));
  assert.ok(labels().includes("Phone paired"));
  assert.equal(platformFile(durablePath(PAIR_VISUAL_RECEIPTS_FILE)), activeReceipt);
  assert.equal(platformFile(durablePath(PAIR_VISUAL_STAGE_FILE)), null);
  cancel.onDestroy();

  let requests = 0;
  const offline = open(async () => { requests++; throw new Error("offline"); }, false);
  const receiptPath = durablePath(PAIR_VISUAL_RECEIPTS_FILE);
  const receipt = platformFile(receiptPath);
  await press("VERIFY CONNECTION");
  assert.ok(labels().includes("Phone unreachable"));
  assert.ok(labels().includes("Phone paired"));
  press("UNPAIR PHONE");
  assert.ok(labels().includes("Disconnect here, even offline?"));
  assert.equal(platformFile(receiptPath), receipt);
  const staleConfirm = action("CONFIRM UNPAIR");
  press("BACK");
  press("UNPAIR PHONE");
  staleConfirm();
  assert.equal(platformFile(receiptPath), receipt);
  press("CONFIRM UNPAIR");
  assert.ok(labels().includes("Phone unpaired on watch"));
  assert.equal(requests, 1);
  press("BACK");
  press("MATCH DOCS");
  await press("LIST PHONE OFFERS");
  assert.ok(labels().includes("Pairing revoked · pair again"));
  assert.equal(requests, 1);
  press("PHONE CONNECTION");
  assert.ok(labels().includes("Phone unpaired on watch"));
  offline.onDestroy();

  const corrupt = "corrupt Watch pairing";
  writeFileSync({ path: receiptPath, data: corrupt });
  const recover = open(async () => assert.fail("recovery needs no network"), false);
  assert.ok(labels().includes("Watch pairing data incomplete or conflicting"));
  press("RECOVER PAIRING");
  assert.equal(platformFile(receiptPath), corrupt);
  press("CONFIRM RECOVERY");
  assert.ok(labels().includes("No visual pairing"));
  assert.ok(action("PAIR PHONE"));
  assert.equal(platformFile(receiptPath), corrupt);
  assert.equal(platformFile(durablePath(PAIR_CORRELATION_FILE)), "legacy");
  recover.onDestroy();

  let reply;
  const closed = open(() => new Promise((resolve) => { reply = resolve; }), true);
  press();
  closed.onDestroy();
  reply(offer());
  await drain();
  assert.equal(platformFile(durablePath(PAIR_VISUAL_STAGE_FILE)), null);

  const diagnosticRequests = [];
  writeFileSync({ path: durablePath(PAIR_VISUAL_STAGE_FILE), data: JSON.stringify({ ...tuple, mode: "upgrade" }) });
  const pending = open(async ({ method }) => {
    diagnosticRequests.push(method);
    return offer(tuple, "approved", "replace", 0);
  }, false);
  await press("VERIFY CONNECTION");
  press("VPC DIAGNOSTIC");
  assert.ok(labels().includes("Last pass: D03"));
  assert.ok(labels().includes("First failure: D05"));
  assert.ok(labels().includes("visual-binding"));
  assert.ok(labels().includes("Bytes: requested / written: - / -"));
  assert.ok(labels().includes("Final pairing: pending"));
  assert.ok(!labels().includes(tuple.code));
  assert.deepEqual(diagnosticRequests, [VISUAL_PAIR_POLL]);
  assert.equal(platformFile(durablePath(PAIR_VISUAL_RECEIPTS_FILE)), null);
  assert.equal(platformFile(durablePath(PAIR_VISUAL_STAGE_FILE)), JSON.stringify({ ...tuple, mode: "upgrade" }));
  pending.onDestroy();

  const stagePath = durablePath(PAIR_VISUAL_STAGE_FILE);
  const pendingBytes = platformFile(stagePath);
  const requestsR2 = [];
  const r2 = open(async ({ method }) => {
    requestsR2.push(method);
    return method === VISUAL_PAIR_POLL ? offer(tuple, "approved", "upgrade", 0) : confirmed();
  }, false);
  const opens = [];
  setOpenOverride(({ path }) => { opens.push(path); if (path === receiptPath) return -39; });
  press("VPC DIAGNOSTIC");
  press("FS QUALIFICATION");
  assert.deepEqual(opens, [], "opening either diagnostic screen does not open files");
  press("BACK");
  press("BACK");
  await press("VERIFY CONNECTION");
  press("VPC DIAGNOSTIC");
  assert.ok(labels().includes("Last pass: D07"));
  assert.ok(labels().includes("First failure: D08"));
  assert.ok(labels().includes("D08 number · err -39"));
  assert.ok(labels().includes("flag 7 (W 1 C 2 A 4)"));
  assert.ok(labels().includes("Final pairing: pending"));
  assert.deepEqual(opens, [receiptPath]);
  assert.deepEqual(requestsR2, [VISUAL_PAIR_POLL, VISUAL_PAIR_ACK]);
  assert.equal(platformFile(receiptPath), null);
  assert.equal(platformFile(stagePath), pendingBytes);

  press("FS QUALIFICATION");
  press("RUN SCRATCH TESTS");
  assert.ok(labels().includes("FS QUALIFICATION 1/6"));
  assert.ok(labels().includes("Existing · pass · number / -"));
  assert.ok(labels().includes("W 4/4 · C 0 · R string · P true · E true"));
  press("NEXT CASE");
  assert.ok(labels().includes("relative · O_WRONLY C A"));
  assert.equal(opens.length, 11);
  assert.ok(opens.slice(1).every((path) => path.includes("forref_hw004_r2_scratch_")));
  assert.ok(platformPaths().every((path) => !path.includes("forref_hw004_r2_scratch_")));
  assert.equal(platformFile(receiptPath), null);
  assert.equal(platformFile(stagePath), pendingBytes);
  assert.deepEqual(requestsR2, [VISUAL_PAIR_POLL, VISUAL_PAIR_ACK]);
  r2.onDestroy();
});
