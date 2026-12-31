import { readMatchPresentation } from "../utils/match_presentation.js";
import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "node:fs";
import { register } from "node:module";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { readAssignedMatchScore } from "../utils/assigned_match_score.js";
import { assignmentDigestName, assignmentFileName } from "../utils/assignment_store.js";
import { readEmptyMatchMemory } from "../utils/empty_match_memory.js";
import { durablePath } from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { MATCH_REGISTRY_FILE, transferAdmissionName, transferRootName } from "../utils/match_registry.js";
import { sha256Hex } from "../utils/sha256_hex.js";
import { canonicalWatchProvisionV1 } from "../utils/watch_provision.js";
import { canonicalAssignmentEnvelopeV2 } from "../utils/assignment_envelope.js";
import {
  acceptVerified,
  ACK_WATCH_CONFIG_VERIFIED_V1,
  GET_WATCH_PROVISION_V1,
  receiveMatch,
  TRANSFER_CORRELATION_FILE,
  transferPresentation,
} from "../utils/provision_bridge.js";
import { readFileSync as watchRead, resetPlatformFiles, statSync as watchStat, writeFileSync as watchWrite } from "./platform/fs_backend.js";
import { liveWidgets } from "./platform/zos_bundle.js";

const installation = "22222222-2222-4222-8222-222222222222";
const requestId = "44444444-4444-4444-8444-444444444444";
const matchId = "77777777-7777-4777-8777-777777777777";
const anchorName = "forref_assignment_v2." + matchId + ".memory";
const frontierName = "forref_watch_match_memory_v1." + matchId + ".frontier";
const scopeFiles = [transferRootName(matchId), transferAdmissionName(matchId), assignmentFileName(matchId),
  assignmentDigestName(matchId), anchorName, frontierName].map(durablePath);

function document() {
  return {
    matchId: matchId,
    principalId: "ref-1",
    writerDeviceId: installation,
    homeTeamId: "team-north",
    homeName: "North",
    awayTeamId: "team-south",
    awayName: "South",
    halfDurationMs: 2700000,
    provisionVersion: 1,
  };
}

function assignmentCanonical() {
  const doc = document();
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

function preparedBody() {
  const canonical = canonicalWatchProvisionV1(document());
  const assignment = assignmentCanonical();
  return {
    disposition: "prepared",
    schema: "forref.watch-provision.v1",
    matchId: matchId,
    contentHash: sha256Hex(canonical),
    installationId: installation,
    requestId: requestId,
    generation: 1,
    canonical: canonical,
    homeName: "North",
    awayName: "South",
    saved: false,
    d1Certified: false,
    assignment: assignment,
    assignmentHash: sha256Hex(assignment),
    principalId: document().principalId,
    recipientInstallationId: installation,
  };
}

function verifiedBody(hash, message) {
  const params = message && message.params ? message.params : {};
  return {
    disposition: "verified",
    reason: "",
    matchId: matchId,
    contentHash: hash,
    installationId: installation,
    requestId: requestId,
    generation: 1,
    saved: false,
    durable: false,
    d1Certified: false,
    assignmentHash: params.assignmentHash,
    principalId: params.principalId,
    recipientInstallationId: params.recipientInstallationId,
  };
}

function diskPath(dir, path) {
  return path.startsWith("data://") ? join(dir, "data-" + path.slice(7)) : join(dir, "legacy-" + path);
}

function disk(dir) {
  return {
    readFileSync: ({ path }) => readFileSync(diskPath(dir, path), "utf8"),
    statSync: ({ path }) => statSync(diskPath(dir, path)),
    writeFileSync: ({ path, data }) => writeFileSync(diskPath(dir, path), data, { encoding: "utf8", flush: true }),
  };
}

function fixture(t) {
  const dir = mkdtempSync(join(tmpdir(), "forref-mm03a-"));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const writes = [];
  const fs = disk(dir);
  fs.writeFileSync({ path: durablePath(INSTALLATION_FILE), data: installation });
  const write = fs.writeFileSync;
  fs.writeFileSync = (request) => {
    writes.push(request.path);
    return write(request);
  };
  return { dir, fs, writes, scope: { fs, matchId } };
}

function textStore(fs, name) {
  const path = durablePath(name);
  return {
    read() {
      try {
        return { status: "ok", text: fs.readFileSync({ path }) };
      } catch (error) {
        if (error.code !== "ENOENT") throw error;
        return { status: "absent" };
      }
    },
    write(text) {
      fs.writeFileSync({ path, data: text });
      return this.read();
    },
  };
}

function receive(fs, request, attempts = 1) {
  return receiveMatch({
    attempts,
    loadInstallation: () => ({ ok: true, id: installation, reason: "" }),
    requestStore: textStore(fs, TRANSFER_CORRELATION_FILE),
    registry: textStore(fs, MATCH_REGISTRY_FILE),
    allocate: () => requestId,
    assignmentFs: fs,
    request,
  });
}

function assertKnownZero(score) {
  assert.equal(score.kind, "KnownScore");
  assert.deepEqual({ ...score.goalsByTeam }, { "team-north": 0, "team-south": 0 });
}

test("the watch verifies empty memory before ACK, retries lost ACK and reopens after process restart", async (t) => {
  const hash = sha256Hex(canonicalWatchProvisionV1(document()));
  assert.equal(transferPresentation({
    ok: false,
    stage: "transport",
    category: "transport",
  }, 1, 3).done, false);
  const assignment = assignmentCanonical();
  assert.equal(acceptVerified(verifiedBody(hash, { params: {
    assignmentHash: sha256Hex(assignment),
    principalId: "ref-1",
    recipientInstallationId: installation,
  } }), {
    matchId: matchId,
    contentHash: hash,
    installationId: installation,
    requestId: requestId,
    assignmentHash: sha256Hex(assignment),
    principalId: "ref-1",
    recipientInstallationId: installation,
  }).ok, true);
  assert.equal(acceptVerified(verifiedBody("ab"), {
    matchId: matchId,
    contentHash: hash,
    installationId: installation,
    requestId: requestId,
  }).reason, "binding");

  const box = fixture(t);
  const calls = [];
  const verified = await receive(box.fs, (message) => {
    assert.equal(message.protocolVersion, 1);
    assert.equal(message.route, "configuration");
    calls.push(message.method);
    assert.equal(message.params.requestId, requestId);
    if (calls.length === 1) return Promise.reject(new Error("socket hang up"));
    if (message.method === GET_WATCH_PROVISION_V1) return preparedBody();
    assert.equal(message.method, ACK_WATCH_CONFIG_VERIFIED_V1);
    assert.equal(readEmptyMatchMemory(box.scope).status, "VerifiedEmpty");
    assertKnownZero(readAssignedMatchScore(box.scope));
    if (calls.length === 3) return Promise.reject(new Error("socket hang up"));
    return verifiedBody(hash, message);
  }, 3);
  assert.equal(verified.result, "config-verified");
  assert.equal(verified.homeName, "North");
  assert.equal(verified.awayName, "South");
  assert.equal(verified.minutes, 45);
  assert.equal(verified.contentHash, hash);
  assert.equal(verified.durable, false);
  assert.deepEqual(verified.matchMemory.frontier, { originSequence: 0, recordCount: 0 });
  assertKnownZero(verified.score);
  assert.deepEqual(box.writes.filter((path) => path.includes(matchId)), scopeFiles);
  assert.deepEqual(calls, [
    GET_WATCH_PROVISION_V1, GET_WATCH_PROVISION_V1, ACK_WATCH_CONFIG_VERIFIED_V1,
    GET_WATCH_PROVISION_V1, ACK_WATCH_CONFIG_VERIFIED_V1,
  ]);
  const expectedFiles = [...scopeFiles, ...[INSTALLATION_FILE, TRANSFER_CORRELATION_FILE, MATCH_REGISTRY_FILE].map(durablePath)];
  assert.deepEqual(readdirSync(box.dir).sort(), expectedFiles.map((path) => "data-" + path.slice(7)).sort());

  const memoryModule = new URL("../utils/empty_match_memory.js", import.meta.url).href;
  const scoreModule = new URL("../utils/assigned_match_score.js", import.meta.url).href;
  const child = spawnSync(process.execPath, ["--input-type=module", "-e", `
    import { readFileSync, statSync } from "node:fs";
    import { join } from "node:path";
    import { readEmptyMatchMemory } from ${JSON.stringify(memoryModule)};
    import { readAssignedMatchScore } from ${JSON.stringify(scoreModule)};
    const diskPath = ${diskPath};
    const disk = ${disk};
    const [dir, matchId] = process.argv.slice(1);
    const scope = { fs: disk(dir), matchId };
    process.stdout.write(JSON.stringify({
      memory: readEmptyMatchMemory(scope),
      score: readAssignedMatchScore(scope),
    }));
  `, box.dir, matchId], { encoding: "utf8" });
  assert.equal(child.status, 0, child.stderr);
  const reopened = JSON.parse(child.stdout);
  assert.deepEqual(reopened.memory, verified.matchMemory);
  assertKnownZero(reopened.score);

  const again = await receive(box.fs, (message) => {
    assert.equal(message.params.requestId, requestId);
    return message.method === GET_WATCH_PROVISION_V1 ? preparedBody() : verifiedBody(hash, message);
  });
  assert.equal(again.result, "config-verified");
  assert.equal(again.requestId, requestId);
  assert.deepEqual(again.matchMemory, verified.matchMemory);
  assert.deepEqual(box.writes.filter((path) => path.includes(matchId)), scopeFiles);

  const conflict = await receive(box.fs, (message) =>
    message.method === GET_WATCH_PROVISION_V1 ? preparedBody() : verifiedBody("deadbeef", message));
  assert.equal(conflict.result, "conflict");
  assert.deepEqual(box.writes.filter((path) => path.includes(matchId)), scopeFiles);
});

test("interrupted memory initialization refuses ACK and leaves the torn frontier for recovery", async (t) => {
  const box = fixture(t);
  const write = box.fs.writeFileSync;
  box.fs.writeFileSync = (request) => {
    if (request.path !== durablePath(frontierName)) return write(request);
    write({ ...request, data: request.data.slice(0, 24) });
    return -1;
  };
  const offer = (message) => {
    assert.equal(message.method, GET_WATCH_PROVISION_V1);
    return preparedBody();
  };
  const first = await receive(box.fs, offer);
  assert.equal(first.ok, false);
  assert.equal(first.reason, "match-memory:memory-write");
  assert.equal(first.result, "storage");
  assert.equal(readEmptyMatchMemory(box.scope).status, "OutcomeUnknown");
  assert.deepEqual(readAssignedMatchScore(box.scope), { kind: "ScoreUnavailable" });
  assert.equal(readFileSync(diskPath(box.dir, durablePath(assignmentFileName(matchId))), "utf8"), assignmentCanonical());

  const restartedFs = disk(box.dir);
  restartedFs.writeFileSync = () => assert.fail("interrupted scope must remain untouched");
  const again = await receive(restartedFs, offer);
  assert.equal(again.ok, false);
  assert.equal(again.reason, "match-memory:memory-evidence-missing-or-conflicting");
});

test("read-only recovery verifies a complete frontier after a lost write result", async (t) => {
  const box = fixture(t);
  const write = box.fs.writeFileSync;
  box.fs.writeFileSync = (request) => {
    write(request);
    if (request.path === durablePath(frontierName)) throw new Error("write result lost");
  };
  const first = await receive(box.fs, (message) => {
    assert.equal(message.method, GET_WATCH_PROVISION_V1);
    return preparedBody();
  });
  assert.equal(first.ok, false);
  assert.equal(first.reason, "match-memory:memory-write");

  const restartedFs = disk(box.dir);
  const resumedWrite = restartedFs.writeFileSync;
  restartedFs.writeFileSync = (request) => {
    assert.equal(scopeFiles.includes(request.path), false);
    return resumedWrite(request);
  };
  const replay = await receive(restartedFs, (message) => {
    assert.equal(message.params.requestId, requestId);
    return message.method === GET_WATCH_PROVISION_V1 ? preparedBody() : verifiedBody(preparedBody().contentHash, message);
  });
  assert.equal(replay.ok, true);
  assert.equal(replay.matchMemory.status, "VerifiedEmpty");
  assertKnownZero(replay.score);
});

test("retransfer never recreates missing established memory", async (t) => {
  const box = fixture(t);
  const offer = preparedBody();
  const first = await receive(box.fs, (message) =>
    message.method === GET_WATCH_PROVISION_V1 ? offer : verifiedBody(offer.contentHash, message));
  assert.equal(first.ok, true);

  const retryOffer = (message) => {
    assert.equal(message.method, GET_WATCH_PROVISION_V1);
    return offer;
  };
  for (const name of [anchorName, frontierName]) rmSync(diskPath(box.dir, durablePath(name)));
  const lostMemory = await receive(box.fs, retryOffer);
  assert.equal(lostMemory.reason, "match-memory:memory-unestablished");
  assert.deepEqual(readAssignedMatchScore(box.scope), { kind: "ScoreUnavailable" });
  assert.deepEqual(box.writes.filter((path) => path.includes(matchId)), scopeFiles);

  for (const path of scopeFiles.slice(0, 4)) rmSync(diskPath(box.dir, path));
  rmSync(diskPath(box.dir, durablePath(TRANSFER_CORRELATION_FILE)));
  const retainedRegistry = await receive(box.fs, retryOffer);
  assert.equal(retainedRegistry.reason, "match-memory:scope-not-proven-new");
  assert.deepEqual(box.writes.filter((path) => path.includes(matchId)), scopeFiles);
});

test("the Watch provision callback verifies A45 and displays the actual failure gate", { timeout: 5000 }, async (t) => {
  resetPlatformFiles();
  watchWrite({ path: durablePath(INSTALLATION_FILE), data: installation });
  const scope = { fs: { readFileSync: watchRead, statSync: watchStat }, matchId };
  const calls = [];
  let mode = "fresh";
  const globalData = {
    messaging: {
      onCall() {},
      request(message) {
        calls.push(message.method);
        const offer = preparedBody();
        if (message.method === GET_WATCH_PROVISION_V1) {
          offer.requestId = message.params.requestId;
          if (mode === "retained") offer.contentHash = "a".repeat(64);
          if (mode === "missing") delete offer.assignment;
          if (mode === "binding") delete offer.assignmentHash;
          if (mode === "incomplete") {
            const parsed = JSON.parse(offer.assignment);
            parsed.participants = [{ participantId: "p1", teamId: "team-north", name: null }];
            offer.assignment = JSON.stringify(parsed);
            offer.assignmentHash = sha256Hex(offer.assignment);
          }
          return offer;
        }
        assert.equal(message.method, ACK_WATCH_CONFIG_VERIFIED_V1);
        assert.equal(readEmptyMatchMemory(scope).status, "VerifiedEmpty");
        const reply = { ...verifiedBody(offer.contentHash, message), requestId: message.params.requestId };
        if (mode === "ack") delete reply.recipientInstallationId;
        return reply;
      },
    },
  };
  const pages = [];
  globalThis.Page = (page) => pages.push(page);
  globalThis.getApp = () => ({ globalData });
  t.after(() => {
    delete globalThis.Page;
    delete globalThis.getApp;
  });
  register(new URL("./platform/zos_hooks.js", import.meta.url));
  await import("../page/gt/provision/index.page.js");
  const page = pages[0];
  page.onInit();
  globalData.linkSocketVisit = globalData.linkVisit;
  page.build();
  const finish = page.finishPrepare.bind(page);
  const receive = () => new Promise((resolve) => {
    calls.length = 0;
    page.finishPrepare = (kept, view, transfer) => {
      finish(kept, view, transfer);
      resolve(view);
    };
    page.receiveMatch();
  });
  const result = await receive();
  assert.equal(result.result, "config-verified");
  assertKnownZero(readAssignedMatchScore(scope));
  assert.deepEqual(calls, [GET_WATCH_PROVISION_V1, ACK_WATCH_CONFIG_VERIFIED_V1]);

  const originalScope = scopeFiles.map((path) => watchRead({ path }));
  for (const [failure, gate, reason, ack] of [
    ["retained", "retained", "binding", false],
    ["missing", "pending-v2", "assignment-missing", false],
    ["binding", "pending-v2", "assignment-binding", false],
    ["incomplete", "pending-v2", "participants", false],
    ["ack", "ack-v2", "binding", true],
  ]) {
    mode = failure;
    const refused = await receive();
    assert.equal(refused.ok, false, failure);
    assert.equal(refused.gate, gate, failure);
    assert.equal(refused.reason, reason, failure);
    const labels = liveWidgets().map((node) => node.props.text);
    assert.ok(labels.includes(gate), failure);
    assert.ok(labels.includes(reason), failure);
    if (failure !== "incomplete") {
      assert.equal(refused.result, "conflict");
      assert.ok(labels.includes("Stored match kept"));
    }
    assert.equal(calls.includes(ACK_WATCH_CONFIG_VERIFIED_V1), ack);
    assert.deepEqual(scopeFiles.map((path) => watchRead({ path })), originalScope);
  }
  mode = "replay";
  assert.equal((await receive()).result, "config-verified");
  assert.equal(page._view.diagnostic, null);
  assert.deepEqual(scopeFiles.map((path) => watchRead({ path })), originalScope);
});

test("W05 verified assignment retains both kit colors and keeps the sporting score unchanged", async t => {
  const box = fixture(t);
  const body = preparedBody();
  const matchPresentation = {
    matchId, assignmentHash: body.assignmentHash, date: "2026-01-30", kickoffMinutes: 0,
    home: { abbreviation: "NTH", primary: "FFC000", secondary: "000000" },
    away: { abbreviation: "STH", primary: null, secondary: "0044EE" },
  };
  const result = await receive(box.fs, message => message.method === GET_WATCH_PROVISION_V1
    ? { ...body, matchPresentation } : verifiedBody(body.contentHash, message));
  assert.equal(result.result, "config-verified");
  assertKnownZero(result.score);
  assert.deepEqual(readMatchPresentation(box.fs, matchId, body.assignmentHash), matchPresentation);
});
