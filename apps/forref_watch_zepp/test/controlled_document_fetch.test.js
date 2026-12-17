import { readMatchPresentation, presentationName } from "../utils/match_presentation.js";
import { createReceivedMatchDocuments } from "../utils/received_match_documents.js";
import assert from "node:assert/strict";
import { readFileSync as file } from "node:fs";
import { register } from "node:module";
import test from "node:test";
import { assignmentDigestName, assignmentFileName } from "../utils/assignment_store.js";
import { createControlledDocumentFetch } from "../utils/controlled_document_fetch.js";
import { CONFIGURATION_FETCH, CONFIGURATION_LIST, CONFIGURATION_STORED, MAX_DOCUMENT_BYTES } from "../utils/controlled_document_wire.js";
import { createDeviceAssociation } from "../utils/device_association.js";
import {
  durablePath, PAIR_VISUAL_RECEIPTS_FILE, PAIR_VISUAL_STAGE_FILE, readDurableInstallation, RECEIVED_DOCUMENT_PREFIX,
} from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { buildMatchDocumentV1 } from "../utils/match_document_v1.js";
import { MATCH_REGISTRY_FILE, transferRootName } from "../utils/match_registry.js";
import { dispatchSideRequest, PROVISION_BRIDGE_URL, PROVISION_PAGE_TIMEOUT_MS } from "../utils/provision_bridge.js";
import { sha256Hex } from "../utils/sha256_hex.js";
import { VISUAL_PAIR_ACK, VISUAL_PAIR_POLL } from "../utils/visual_pair_wire.js";
import { createVisualPairStore, pollVisualPair, readVisualPairState, recoverVisualPair, revokeVisualPair } from "../utils/visual_pairing.js";
import * as fs from "./platform/fs_backend.js";
import { liveWidgets, resetWidgets } from "./platform/zos_bundle.js";

const mdl = JSON.parse(file(new URL("./fixtures/mdl_02_match_document.json", import.meta.url), "utf8"));
const { assignmentCanonical } = JSON.parse(file(new URL("./fixtures/mm_02_verified_empty_score.json", import.meta.url), "utf8"));
const { recipientInstallationId: watchInstallationId, issuerInstallationId: phoneInstallationId } = mdl;
const { matchId } = JSON.parse(assignmentCanonical);
const otherMatch = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
const thirdMatch = "cccccccc-cccc-4ccc-8ccc-cccccccccccc";
const otherPhone = "55555555-5555-4555-8555-555555555555";
const newSession = "66666666-6666-4666-8666-666666666666";
const associationId = "33333333-3333-4333-8333-333333333333";
const peer = { phoneInstallationId, watchInstallationId, associationId };
const matches = [
  { matchId, label: "A45 · Șoimii" },
  { matchId: otherMatch, label: "B35 🏟" },
  { matchId: thirdMatch, label: "ABCDEFGHIJKLMNOPQRST · This is an extra long name · cccccc" },
];
const doc = buildMatchDocumentV1(assignmentCanonical);
const write = (name, data) => fs.writeFileSync({ path: durablePath(name), data });
const receipt = ({ sessionId = associationId, phone = phoneInstallationId, watch = watchInstallationId, mode = "pair" } = {}) =>
  JSON.stringify({ sessionId, phoneInstallationId: phone, watchInstallationId: watch, mode }) + "\n";
const stage = ({ sessionId = newSession, phone = otherPhone, watch = watchInstallationId, mode = "replace" } = {}) =>
  JSON.stringify({ sessionId, phoneInstallationId: phone, watchInstallationId: watch, code: "W9Z2A", mode });

function seed() {
  fs.resetPlatformFiles();
  write(INSTALLATION_FILE, watchInstallationId);
  write(PAIR_VISUAL_RECEIPTS_FILE, receipt());
}

function snapshot() {
  return fs.platformPaths().sort().map((path) => [path, fs.platformFile(path)]);
}

function requestId(index) {
  return "40000000-0000-4000-8000-" + String(index).padStart(12, "0");
}

function prepared(params, fields) {
  return { ok: true, disposition: "prepared", ...params, ...fields };
}

function fetchReply(params, document = doc) {
  return prepared(params, { documentHash: document.documentHash, canonical: document.canonical });
}

const listReply = (params) => prepared(params, { matches });

test("HW-004 corrupt pairing refusal recovers discovery only after a fresh comparison", async () => {
  seed();
  const torn = '{"sessionId":';
  write(PAIR_VISUAL_STAGE_FILE, torn);
  const oldJournal = fs.platformFile(durablePath(PAIR_VISUAL_RECEIPTS_FILE));
  const { fetcher, requests, at } = client();
  assert.equal((await fetcher.list(at(listReply))).reason, "association-conflict");
  assert.equal(requests.length, 0);

  const store = createVisualPairStore(fs);
  assert.ok(recoverVisualPair({ store, watchId: watchInstallationId }).ok);
  assert.equal((await fetcher.list(at(listReply))).reason, "association-absent");
  assert.equal(requests.length, 0);
  const tuple = { sessionId: newSession, phoneInstallationId, watchInstallationId, code: "W9Z2A" };
  let approved = false;
  const options = {
    store, watchId: watchInstallationId,
    request: async ({ method, params }) => {
      if (method === VISUAL_PAIR_POLL) {
        return { ok: true, visual: { ...tuple, mode: "pair", remainingMs: 20000, phase: approved ? "approved" : "compare" } };
      }
      assert.equal(method, VISUAL_PAIR_ACK);
      assert.deepEqual(params, tuple);
      return { ok: true, ...tuple };
    },
  };
  const { comparison } = await pollVisualPair(options);
  assert.equal(comparison.code, tuple.code);
  approved = true;
  assert.equal((await pollVisualPair({ ...options, comparison })).result, "paired");
  const before = snapshot();
  const { catalogue } = await fetcher.list(at(listReply));
  assert.equal(catalogue.associationId, newSession);
  const fetched = await fetcher.fetch({ ...at(fetchReply), offers: catalogue, matchId });
  assert.equal(fetched.verified.document.documentHash, doc.documentHash);
  assert.deepEqual(snapshot(), before);
  assert.equal(fs.platformFile(durablePath(PAIR_VISUAL_STAGE_FILE)), torn);
  assert.equal(fs.platformFile(durablePath(PAIR_VISUAL_RECEIPTS_FILE)), oldJournal);
});

function client(fileSystem = fs) {
  let serial = 0;
  const requests = [];
  const pairStore = createVisualPairStore(fileSystem);
  const fetcher = createControlledDocumentFetch({
    fs: fileSystem, allocate: () => requestId(++serial),
    association(watchId) {
      const installation = readDurableInstallation(fileSystem);
      if (!installation.ok) return { reason: "association-installation" };
      if (installation.id !== watchId) return { reason: "association-mismatch" };
      const pairing = readVisualPairState(pairStore, watchId);
      if (!pairing.ok) return { reason: pairing.evidence === "unreadable" ? "association-unreadable" : "association-conflict" };
      if (pairing.pending) return { reason: "association-pending" };
      if (!pairing.paired) return { reason: pairing.revoked ? "association-revoked" : "association-absent" };
      return { peer: { phoneInstallationId: pairing.paired.phoneInstallationId, watchInstallationId: watchId, associationId: pairing.paired.sessionId } };
    },
  });
  const at = (reply) => ({
    watchId: watchInstallationId, isCurrent: () => true,
    request: async (message) => { requests.push(message); return reply(message.params); },
  });
  return { fetcher, requests, at };
}

test("Side Service posts exact versioned list/fetch packets and preserves only prepared/refused envelopes", async () => {
  const posts = [];
  let reply;
  const adapter = async (options) => {
    assert.equal(options.url, PROVISION_BRIDGE_URL);
    assert.equal(options.method, "POST");
    assert.deepEqual(options.headers, {
      "Content-Type": "application/json",
      ...(JSON.parse(options.body).operation === "configuration.fetch" ? { "X-Forref-Match-Presentation": "1" } : {}),
    });
    posts.push(JSON.parse(options.body));
    return reply;
  };
  const list = { method: CONFIGURATION_LIST, protocolVersion: 1, route: "configuration", params: { requestId: requestId(1), ...peer } };
  const fetch = { ...list, method: CONFIGURATION_FETCH, params: { requestId: requestId(2), ...peer, matchId } };
  reply = { status: 200, text: async () => JSON.stringify(listReply(list.params)) };
  assert.deepEqual(await dispatchSideRequest(list, adapter), listReply(list.params));
  reply = { status: 200, body: fetchReply(fetch.params) };
  assert.deepEqual(await dispatchSideRequest(fetch, adapter), fetchReply(fetch.params));
  const refusal = { ok: false, disposition: "refused", reason: "association" };
  reply = { status: 409, body: JSON.stringify(refusal) };
  assert.deepEqual(await dispatchSideRequest(fetch, adapter), refusal);
  reply = { status: 409, body: fetchReply(fetch.params) };
  assert.equal((await dispatchSideRequest(fetch, adapter)).reason, "http-refusal");
  assert.deepEqual(posts, [
    { protocolVersion: 1, operation: "configuration.list", ...list.params },
    ...Array.from({ length: 3 }, () => ({ protocolVersion: 1, operation: "configuration.fetch", ...fetch.params })),
  ]);
  for (const [invalid, reason] of [
    [{ ...list, protocolVersion: "1" }, "protocol-version"],
    [{ ...fetch, route: "pair" }, "operation"],
    [{ ...list, params: { ...list.params, matchId } }, "message"],
    [{ ...list, params: { ...list.params, phoneInstallationId: watchInstallationId } }, "message"],
    [{ ...list, params: { ...list.params, associationId: associationId + "\n" } }, "message"],
    [{ ...fetch, params: { ...fetch.params, matchId: matchId.toUpperCase() } }, "message"],
    [{ ...fetch, params: list.params }, "message"],
    [{ ...fetch, params: { ...fetch.params, durable: true } }, "message"],
  ]) {
    const replied = await dispatchSideRequest(invalid, () => assert.fail("invalid method must not fetch"));
    assert.deepEqual(replied, { ok: false, disposition: "refused", reason });
  }
});

test("only exact local storage can report the current fetch, and lost replies keep the copy", async () => {
  seed();
  const { fetcher, at, requests } = client();
  const { catalogue } = await fetcher.list(at(listReply));
  const fetched = await fetcher.fetch({ ...at(fetchReply), offers: catalogue, matchId });
  const path = durablePath(RECEIVED_DOCUMENT_PREFIX + matchId + ".json");
  const store = (documents, reply) => fetcher.retainAndReport(fetched, { ...at(reply), documents });
  const torn = createReceivedMatchDocuments({ ...fs, writeFileSync() {} });
  assert.deepEqual(await store(torn, assert.fail), { stored: false, reported: false });
  assert.equal(requests.length, 2);
  const documents = createReceivedMatchDocuments(fs);
  const ack = (params) => ({ ...params, ok: true, disposition: "stored" });
  const pending = { stored: true, reported: false };
  assert.deepEqual(await store(documents, () => { throw Error("offline"); }), pending);
  const saved = fs.platformFile(path);
  assert.equal(JSON.parse(saved).canonical, doc.canonical);
  const report = requests.at(-1);
  assert.equal(report.method, CONFIGURATION_STORED);
  assert.deepEqual(report.params, { ...requests[1].params, documentHash: doc.documentHash });
  for (const change of [{ associationId: newSession }, { requestId: requestId(99) },
    { matchId: otherMatch }, { documentHash: "a".repeat(64) }, { disposition: "prepared" }, { saved: true }]) {
    assert.deepEqual(await store(documents, (params) => ({ ...ack(params), ...change })), pending);
    const invalid = await dispatchSideRequest(report, () => ({ status: 200, body: { ...ack(report.params), ...change } }));
    assert.equal(invalid.ok, false);
  }
  assert.deepEqual(await store(documents, ack), { stored: true, reported: true });
  assert.equal(fs.platformFile(path), saved);
  const count = requests.length;
  fetcher.invalidate();
  assert.deepEqual(await store(documents, ack), { stored: false, reported: false });
  assert.equal(requests.length, count);
});

test("gateway rejects malformed UTF-8 and bounds the canonical string by UTF-8 bytes", async () => {
  const params = { requestId: requestId(1), ...peer, matchId };
  const request = { method: CONFIGURATION_FETCH, protocolVersion: 1, route: "configuration", params };
  const raw = Buffer.from(JSON.stringify(fetchReply(params)));
  const invalid = Buffer.from(raw);
  invalid[raw.indexOf(Buffer.from("Ș"))] = 0xc0;
  const body = (bytes) => () => ({ status: 200, arrayBuffer: async () => bytes });
  assert.deepEqual(await dispatchSideRequest(request, body(raw)), fetchReply(params));
  assert.equal((await dispatchSideRequest(request, body(invalid))).reason, "configuration-response");
  const oversized = fetchReply(params, { ...doc, canonical: "🏟".repeat(MAX_DOCUMENT_BYTES / 4) + "x" });
  assert.ok(oversized.canonical.length < MAX_DOCUMENT_BYTES);
  assert.equal((await dispatchSideRequest(request, () => ({ status: 200, body: JSON.stringify(oversized) }))).reason, "configuration-response");
  const atLimit = { ...oversized, canonical: oversized.canonical.slice(0, -1) };
  assert.deepEqual(await dispatchSideRequest(request, () => ({ status: 200, body: JSON.stringify(atLimit) })), atLimit);
  const replacement = { ...atLimit, canonical: "\ufffd" };
  assert.equal((await dispatchSideRequest(request, () => ({ status: 200, body: JSON.stringify(replacement) }))).reason, "configuration-response");
  assert.deepEqual(await dispatchSideRequest(request, () => ({
    status: 200, body: JSON.stringify(replacement).replace("\ufffd", "\\ufffd"),
  })), replacement);
});

test("Watch requires current, confirmed durable VPC evidence before listing and rechecks it after replies", async () => {
  for (const [corrupt, reason] of [
    [() => fs.rmSync({ path: durablePath(INSTALLATION_FILE) }), "association-installation"],
    [() => write(INSTALLATION_FILE, "broken"), "association-installation"],
    [() => write(INSTALLATION_FILE, otherPhone), "association-mismatch"],
    [() => fs.rmSync({ path: durablePath(PAIR_VISUAL_RECEIPTS_FILE) }), "association-absent"],
    [() => write(PAIR_VISUAL_RECEIPTS_FILE, receipt({ watch: otherPhone })), "association-conflict"],
    [() => write(PAIR_VISUAL_RECEIPTS_FILE, receipt().slice(0, -4)), "association-conflict"],
    [() => write(PAIR_VISUAL_STAGE_FILE, "corrupt"), "association-conflict"],
    [() => write(PAIR_VISUAL_STAGE_FILE, stage()), "association-pending"],
    [() => write(PAIR_VISUAL_STAGE_FILE, stage({ phone: phoneInstallationId, mode: "upgrade" })), "association-pending"],
  ]) {
    seed();
    corrupt();
    const before = snapshot();
    const { fetcher, at, requests } = client();
    assert.equal((await fetcher.list(at(listReply))).reason, reason);
    assert.equal(requests.length, 0);
    assert.deepEqual(snapshot(), before);
  }
  seed();
  const unreadable = client({ ...fs, readFileSync(options) {
    if (options.path === durablePath(PAIR_VISUAL_RECEIPTS_FILE)) throw new Error("storage exception with private path");
    return fs.readFileSync(options);
  } });
  assert.equal((await unreadable.fetcher.list(unreadable.at(listReply))).reason, "association-unreadable");
  assert.equal(unreadable.requests.length, 0);
  seed();
  const { fetcher, at } = client();
  const moved = await fetcher.list(at((params) => {
    write(PAIR_VISUAL_RECEIPTS_FILE, receipt() + receipt({ sessionId: newSession, phone: otherPhone, mode: "replace" }));
    return listReply(params);
  }));
  assert.equal(moved.reason, "association-mismatch");
  const fresh = await fetcher.list(at(listReply));
  assert.equal(fresh.catalogue.associationId, newSession);
  assert.equal(fresh.catalogue.phoneInstallationId, otherPhone);
});

test("volatile comparison retains active documents; a later revoke invalidates an in-flight fetch and the prior selection", async () => {
  seed();
  const store = createVisualPairStore(fs);
  const { fetcher, at, requests } = client();
  const before = snapshot();
  const comparison = await pollVisualPair({ store, watchId: watchInstallationId, request: async () => ({
    ok: true, visual: { ...JSON.parse(stage()), phase: "compare", remainingMs: 60000 },
  }) });
  assert.equal(comparison.result, "pair-compare");
  assert.deepEqual(snapshot(), before);
  const { catalogue } = await fetcher.list(at(listReply));
  assert.equal(catalogue.associationId, associationId);
  const moved = await fetcher.fetch({ ...at((params) => {
    assert.equal(revokeVisualPair({ store, watchId: watchInstallationId }).ok, true);
    return fetchReply(params);
  }), offers: catalogue, matchId });
  assert.equal(moved.reason, "association-revoked");
  assert.equal((await fetcher.fetch({ ...at(fetchReply), offers: catalogue, matchId })).reason, "association-revoked");
  assert.equal((await fetcher.list(at(listReply))).reason, "association-revoked");
  assert.equal(requests.length, 2);
  assert.deepEqual(snapshot().filter(([path]) => !path.endsWith(PAIR_VISUAL_RECEIPTS_FILE)),
    before.filter(([path]) => !path.endsWith(PAIR_VISUAL_RECEIPTS_FILE)));
});

test("phone association refusals are distinct and invalidate previous offers without a Watch write", async () => {
  for (const [reason, displayed] of [
    ["association", "association-mismatch"],
    ["association-revoked", "association-revoked"],
    ["association-storage", "association-phone-evidence"],
  ]) {
    seed();
    const before = snapshot();
    const { fetcher, at, requests } = client();
    const { catalogue } = await fetcher.list(at(listReply));
    const refused = await fetcher.fetch({
      ...at(() => ({ ok: false, disposition: "refused", reason })), offers: catalogue, matchId,
    });
    assert.equal(refused.reason, displayed);
    assert.equal((await fetcher.fetch({ ...at(fetchReply), offers: catalogue, matchId })).reason, "selection");
    assert.equal(requests.length, 2);
    assert.deepEqual(snapshot(), before);
  }
});

test("Watch requires an explicit current list selection and validates every reply binding and MDL-02 encoding", async () => {
  seed();
  const { fetcher, at, requests } = client();
  const before = snapshot();
  for (const change of [
    { phoneInstallationId: otherPhone },
    { watchInstallationId: otherPhone },
    { associationId: newSession },
    { requestId: requestId(99) },
    { durable: true },
    { matches: [...matches, { matchId: newSession, label: "Unlisted" }] },
    { matches: [matches[0], matches[0]] },
    { matches: [{ ...matches[0], participant: "not a label" }] },
  ]) {
    assert.equal((await fetcher.list(at((params) => ({ ...listReply(params), ...change })))).reason, "configuration-response");
  }
  const { catalogue } = await fetcher.list(at(listReply));
  assert.ok(catalogue);
  const count = requests.length;
  assert.equal((await fetcher.fetch({ ...at(fetchReply), offers: catalogue })).reason, "selection");
  assert.equal((await fetcher.fetch({ ...at(fetchReply), offers: { ...catalogue }, matchId })).reason, "selection");
  assert.equal((await fetcher.fetch({ ...at(fetchReply), offers: catalogue, matchId: newSession })).reason, "selection");
  assert.equal(requests.length, count);
  const changedMatch = buildMatchDocumentV1(assignmentCanonical.replace(matchId, otherMatch));
  const changedRecipient = buildMatchDocumentV1(assignmentCanonical.replace(watchInstallationId, otherPhone));
  const rehash = (canonical) => ({ canonical, documentHash: sha256Hex(canonical) });
  for (const bad of [changedMatch, changedRecipient,
    rehash(doc.canonical + "\n"),
    rehash(doc.canonical.replace("Ș", "\\u0218")),
    rehash(doc.canonical.replace('"records":[]', '"records":[{}]')),
    rehash(doc.canonical.replace('"records":[]', '"records":[],"records":[]')),
    { ...doc, documentHash: "a".repeat(64) },
  ]) {
    const rejected = await fetcher.fetch({ ...at((params) => fetchReply(params, bad)), offers: catalogue, matchId });
    assert.equal(rejected.reason, "document");
    assert.equal(rejected.verified, undefined);
  }
  const result = await fetcher.fetch({ ...at(fetchReply), offers: catalogue, matchId });
  assert.deepEqual(result.verified, { ...peer, matchId, document: doc });
  assert.equal(result.verified.document.documentHash, mdl.vectors[0].documentHash);
  const previous = requests.at(-1).params;
  assert.equal((await fetcher.fetch({ ...at(() => fetchReply(previous)), offers: catalogue, matchId })).reason, "configuration-response");
  assert.equal((await fetcher.fetch({
    ...at((params) => ({ ...fetchReply(params), matchId: otherMatch })), offers: catalogue, matchId,
  })).reason, "configuration-response");
  const astral = buildMatchDocumentV1(mdl.vectors[1].headerCanonical.replace("match/🏟", matchId));
  assert.ok((await fetcher.fetch({ ...at((params) => fetchReply(params, astral)), offers: catalogue, matchId })).verified);
  assert.deepEqual(snapshot(), before);
});

test("Watch refuses retained legacy evidence only for the selected scope and rechecks before returning", async () => {
  for (const [name, data] of [
    [assignmentFileName(matchId), assignmentCanonical],
    [assignmentFileName(matchId), "corrupt"],
    [assignmentDigestName(matchId), doc.genesis.assignmentHash],
    [transferRootName(matchId), "retained-root"],
    [MATCH_REGISTRY_FILE, "{broken-legacy-registry"],
  ]) {
    seed();
    write(name, data);
    const { fetcher, at, requests } = client();
    const before = snapshot();
    const { catalogue } = await fetcher.list(at(listReply));
    const rejected = await fetcher.fetch({ ...at(fetchReply), offers: catalogue, matchId });
    assert.match(rejected.reason, /^legacy-/);
    assert.equal(requests.length, 1);
    assert.deepEqual(snapshot(), before);
  }
  seed();
  write(assignmentFileName(otherMatch), "unrelated");
  const { fetcher, at } = client();
  const { catalogue } = await fetcher.list(at(listReply));
  assert.ok((await fetcher.fetch({ ...at(fetchReply), offers: catalogue, matchId })).verified);
  const rejected = await fetcher.fetch({ ...at((params) => {
    write(assignmentFileName(matchId), assignmentCanonical);
    return fetchReply(params);
  }), offers: catalogue, matchId });
  assert.equal(rejected.reason, "legacy-scope");
  assert.equal(fs.platformFile(durablePath(assignmentFileName(matchId))), assignmentCanonical);
});

register(new URL("./platform/zos_hooks.js", import.meta.url));

test("Provision ignores old pairing, stores exact selected bytes once, and opens the retained copy offline", async () => {
  let page;
  globalThis.Page = (spec) => { page = spec; };
  const app = { globalData: {} };
  globalThis.getApp = () => app;
  await import("../page/gt/provision/index.page.js");
  seed();
  resetWidgets();
  const visit = { ...page };
  visit.onInit();
  visit.build();
  const labels = () => liveWidgets().map(({ props }) => props?.text);
  const action = (label) => {
    const button = liveWidgets().find(({ type, props }) => type === "button" && props?.text === label);
    assert.ok(button, "missing " + label);
    return button.props.click_func;
  };
  let before;
  const requests = [];
  let fail = true;
  let deferred;
  let held = false;
  app.globalData.linkSocketVisit = visit._visit;
  app.globalData.messaging = {
    onCall() {},
    request(message, { timeout }) {
      assert.equal(timeout, PROVISION_PAGE_TIMEOUT_MS);
      requests.push(message);
      return dispatchSideRequest(message, async ({ body }) => {
        const { protocolVersion, operation, ...params } = JSON.parse(body);
        assert.equal(protocolVersion, 1);
        if (operation === "configuration.list") return { status: 200, body: JSON.stringify(listReply(params)) };
        if (operation === "configuration.stored") {
          assert.equal(params.documentHash, doc.documentHash);
          return { status: 200, body: { ...params, ok: true, disposition: "stored" } };
        }
        assert.equal(operation, "configuration.fetch");
        assert.equal(params.matchId, matchId);
        if (fail) {
          fail = false;
          throw new Error("deadline");
        }
        if (held) await new Promise((resolve) => { deferred = resolve; });
        return { status: 200, body: JSON.stringify(fetchReply(params)) };
      });
    },
  };
  const logs = [];
  const log = console.log;
  console.log = (...parts) => logs.push(parts.join(" "));
  try {
    assert.ok(action("PHONE CONNECTION"));
    assert.ok(action("RECEIVE"));
    action("MATCH DOCS")();
    assert.equal(requests.length, 0);
    await action("LIST PHONE OFFERS")();
    assert.equal(requests.length, 0, "legacy receipt must not authorize");
    assert.ok(createDeviceAssociation(fs).commit(watchInstallationId, { ...peer, sessionId: associationId }));
    before = snapshot();
    await action("LIST PHONE OFFERS")();
    assert.deepEqual(requests.map(({ method }) => method), [CONFIGURATION_LIST]);
    assert.ok(action("2. B35 🏟"));
    assert.ok(action("3. ABCDEFGHIJKLMNOPQRST…· cccccc"));
    await action("1. A45 · Șoimii")();
    assert.ok(labels().includes("Configuration stored on Watch"));
    assert.deepEqual(requests[1], requests[2], "retry is the exact scoped request");
    assert.deepEqual(requests.map(({ method }) => method), [CONFIGURATION_LIST, CONFIGURATION_FETCH, CONFIGURATION_FETCH, CONFIGURATION_STORED]);
    assert.ok(action("2. B35 🏟"));
    const storedPath = durablePath(RECEIVED_DOCUMENT_PREFIX + matchId + ".json");
    const stored = fs.platformFile(storedPath);
    assert.equal(JSON.parse(stored).canonical, doc.canonical);
    await action("LIST PHONE OFFERS")();
    await action("1. A45 · Șoimii")();
    const verified = logs.filter((line) => line.startsWith("FORREF_HW004 hop=watch op=fetch stage=verified "));
    assert.equal(verified.length, 2);
    for (let i = 0; i < verified.length; i += 1) {
      const { requestId: id } = requests.filter((request) => request.method === CONFIGURATION_STORED)[i].params;
      assert.match(verified[i], new RegExp(
        `reason=ok match=${matchId} request=${id} elapsed_ms=\\d+ bytes=${Buffer.byteLength(doc.canonical)} hash=${doc.documentHash}$`,
      ));
    }
    assert.ok(logs.some((line) => line.startsWith("FORREF_HW004 hop=side op=fetch stage=http-transport reason=")));
    assert.ok(logs.some((line) => line.startsWith("FORREF_HW004 hop=watch op=fetch stage=rpc reason=reply ")));
    assert.deepEqual(snapshot().filter(([path]) => path !== storedPath), before);
    assert.equal(fs.platformFile(storedPath), stored);
    assert.equal(labels().some((label) => /kick.off|activate/i.test(label || "")), false);
    assert.equal(logs.some((line) => line.includes(assignmentCanonical) || line.includes("Șoimii") || line.includes("referee-a-Ș")), false);

    held = true;
    await action("LIST PHONE OFFERS")();
    let pending = action("1. A45 · Șoimii")();
    await new Promise((resolve) => setImmediate(resolve));
    action("BACK")();
    assert.ok(action("PHONE CONNECTION"));
    action("MATCH DOCS")();
    await action("LIST PHONE OFFERS")();
    deferred();
    await pending;
    assert.ok(labels().includes("Select a match to verify"));
    pending = action("1. A45 · Șoimii")();
    await new Promise((resolve) => setImmediate(resolve));
    visit.onDestroy();
    deferred();
    await pending;
    assert.equal(labels().includes("Configuration stored on Watch"), false);
    assert.ok(logs.some((line) => line.startsWith("FORREF_HW004 hop=watch op=fetch stage=reply-correlation reason=stale ")));
    assert.deepEqual(snapshot().filter(([path]) => path !== storedPath), before);
    assert.ok(requests.every(({ method }) => [CONFIGURATION_LIST, CONFIGURATION_FETCH, CONFIGURATION_STORED].includes(method)));
    assert.equal(requests.filter(({ method }) => method === CONFIGURATION_STORED).length, 2);

    resetWidgets();
    const restart = { ...page };
    restart.onInit();
    restart.build();
    const received = requests.length;
    action("MATCH DOCS")();
    action("RECEIVED MATCHES")();
    liveWidgets().find(({ type, props }) => type === "button" && props?.text.startsWith("1. ")).props.click_func();
    assert.ok(labels().includes("Configuration only · read-only"));
    assert.equal(requests.length, received);
    restart.onDestroy();
  } finally {
    console.log = log;
  }
});

test("W05 a verified fetch refreshes a legacy copy without changing its bytes", async () => {
  seed();
  const { fetcher, at } = client();
  const documents = createReceivedMatchDocuments(fs);
  const { catalogue } = await fetcher.list(at(listReply));
  const options = { offers: catalogue, matchId };
  const legacy = await fetcher.fetch({ ...at(fetchReply), ...options });
  assert.equal(documents.retain(legacy.verified), true);
  const path = durablePath(RECEIVED_DOCUMENT_PREFIX + matchId + ".json");
  const before = fs.platformFile(path);
  const assignmentHash = doc.genesis.assignmentHash;
  const matchPresentation = {
    matchId, assignmentHash, date: "2026-12-15", kickoffMinutes: 1140,
    home: { abbreviation: "BVB", primary: "000000", secondary: "FFD600" },
    away: { abbreviation: "RMA", primary: "FFFFFF", secondary: "AF3BAA" },
  };
  const current = await fetcher.fetch({ ...options, ...at(params => ({ ...fetchReply(params), matchPresentation })) });
  assert.equal(documents.retain(current.verified), true);
  assert.equal(fs.platformFile(path), before);
  assert.deepEqual(readMatchPresentation(fs, matchId, assignmentHash), matchPresentation);
  assert.equal(readMatchPresentation(fs, matchId, "0".repeat(64)), null);
  const name = presentationName(matchId);
  write(name, fs.platformFile(durablePath(name)).replace("RMA", "BAD"));
  assert.equal(readMatchPresentation(fs, matchId, assignmentHash), null);
  assert.equal(documents.read(watchInstallationId, matchId).document.canonical, doc.canonical);
});
