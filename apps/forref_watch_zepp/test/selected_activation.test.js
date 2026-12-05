import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { activateSelectedMatch } from "../utils/selected_activation.js";
import { commitVerified, readPersistentRequestEvidence, transferRootName } from "../utils/match_registry.js";
import { enableControlledActivation, readControlledActivation } from "../utils/selected_gate.js";
import { createSelectedTransport } from "../utils/selected_transport.js";
import {
  blockedDuringPrepare,
  dispatchSideRequest,
  REPORT_WATCH_ACTIVATED_V1,
  SELECTED_MATCH_PROTOCOL_V1,
  SUBMIT_WATCH_LOCK_V1,
} from "../utils/provision_bridge.js";
import { resolveSelectedMatch } from "../utils/selected_match.js";
import { createMemoryTextStore } from "../utils/provision_transport.js";
import {
  canonicalWatchProvisionV1,
  createMemoryProvisionStore,
  createWatchProvisionAdmission,
  stageMarker,
} from "../utils/watch_provision.js";
import { sha256Hex } from "../utils/sha256_hex.js";

const installation = "22222222-2222-4222-8222-222222222222";
const otherInstallation = "33333333-3333-4333-8333-333333333333";
const MINUTE_MS = 60 * 1000;
const requestA = "44444444-4444-4444-8444-444444444441";
const requestB = "44444444-4444-4444-8444-444444444442";
const requestC = "44444444-4444-4444-8444-444444444443";

const matchA = spec("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa", "principal-a", "team-a-home", "North", "team-a-away", "South", 45);
const matchB = spec("bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb", "principal-b", "team-b-home", "East", "team-b-away", "West", 35);
const matchC = spec("cccccccc-cccc-4ccc-8ccc-cccccccccccc", "principal-c", "team-c-home", "Red", "team-c-away", "Blue", 30);

function spec(matchId, principalId, homeTeamId, homeName, awayTeamId, awayName, minutes) {
  return {
    matchId: matchId,
    principalId: principalId,
    writerDeviceId: installation,
    homeTeamId: homeTeamId,
    homeName: homeName,
    awayTeamId: awayTeamId,
    awayName: awayName,
    halfDurationMs: minutes * MINUTE_MS,
    provisionVersion: 1,
  };
}

function hashOf(doc) {
  return sha256Hex(canonicalWatchProvisionV1(doc));
}

function world() {
  const provisions = {};
  [matchA, matchB, matchC].forEach((doc) => {
    const store = createMemoryProvisionStore();
    const canonical = canonicalWatchProvisionV1(doc);
    store.root = canonical;
    store.admission = stageMarker(sha256Hex(canonical), "WATCH_CONFIG_VERIFIED");
    provisions[transferRootName(doc.matchId)] = store;
  });
  const registry = createMemoryTextStore();
  [matchA, matchB, matchC].forEach((doc) => {
    assert.equal(commitVerified(registry, {
      matchId: doc.matchId,
      homeTeamId: doc.homeTeamId,
      homeName: doc.homeName,
      awayTeamId: doc.awayTeamId,
      awayName: doc.awayName,
      halfDurationMs: doc.halfDurationMs,
      contentHash: hashOf(doc),
      writerDeviceId: doc.writerDeviceId,
      generation: 1,
      status: "verified",
    }).ok, true);
  });
  const installationStore = createMemoryTextStore();
  installationStore.write(installation);
  const evidence = {
    [matchA.matchId]: { requestId: requestA, contentHash: hashOf(matchA), installationId: installation, generation: 1 },
    [matchB.matchId]: { requestId: requestB, contentHash: hashOf(matchB), installationId: installation, generation: 1 },
    [matchC.matchId]: { requestId: requestC, contentHash: hashOf(matchC), installationId: installation, generation: 1 },
  };
  const phone = {
    locks: [],
    reports: [],
    failLocks: 0,
    failReports: 0,
    lockReply: null,
    reportReply: null,
    async request(body) {
      if (body.operation === "selected-lock") {
        if (this.failLocks > 0) {
          this.failLocks -= 1;
          const error = new Error("transport");
          error.reason = "transport";
          throw error;
        }
        this.locks.push(body);
        if (this.lockReply) return this.lockReply(body);
        return {
          disposition: "locked",
          durable: true,
          reason: "lock",
          matchId: body.matchId,
          contentHash: body.contentHash,
          installationId: body.installationId,
          requestId: body.requestId,
          generation: 1,
        };
      }
      if (this.failReports > 0) {
        this.failReports -= 1;
        const error = new Error("transport");
        error.reason = "transport";
        throw error;
      }
      this.reports.push(body);
      if (this.reportReply) return this.reportReply(body);
      return {
        disposition: "recorded",
        reason: "",
        matchId: body.matchId,
        contentHash: body.contentHash,
        installationId: body.installationId,
        requestId: body.requestId,
        principalId: body.principalId,
        generation: 1,
      };
    },
  };
  function deps(match, patch) {
    const value = {
      controlled: true,
      matchId: match.matchId,
      latestMatchId: matchC.matchId,
      registry: registry,
      installation: installationStore,
      transportEnabled: true,
      readRequestEvidence(matchId) {
        return evidence[matchId] || null;
      },
      openProvision(rootName, admissionName) {
        if (admissionName !== rootName.replace(/\.root$/, ".admission")) return null;
        return provisions[rootName] || null;
      },
      request(body) {
        return phone.request(body);
      },
    };
    if (patch) patch(value, provisions, evidence, phone);
    return value;
  }
  return { provisions: provisions, evidence: evidence, phone: phone, deps: deps, registry: registry, installation: installationStore };
}

function marker(doc) {
  return stageMarker(hashOf(doc), "WATCH_ACTIVATED");
}

test("the controlled activation path stays off the operational side service", () => {
  const side = readFileSync(new URL("../app-side/index.js", import.meta.url), "utf8");
  const source = readFileSync(new URL("../utils/selected_activation.js", import.meta.url), "utf8");
  const provision = readFileSync(new URL("../page/gt/provision/index.page.js", import.meta.url), "utf8");
  const select = readFileSync(new URL("../page/gt/select/index.page.js", import.meta.url), "utf8");
  const live = readFileSync(new URL("../page/gt/live/index.page.js", import.meta.url), "utf8");
  const hub = readFileSync(new URL("../page/gt/hub/index.page.js", import.meta.url), "utf8");
  assert.equal(side.includes("blockedDuringPrepare"), true);
  assert.equal(side.includes("activateSelectedMatch"), false);
  assert.equal(side.includes("selected_activation"), false);
  assert.equal(provision.includes("activateSelectedMatch"), false);
  assert.equal(select.includes("activateSelectedMatch"), false);
  assert.equal(live.includes("activateSelectedMatch"), false);
  assert.equal(hub.includes("activateSelectedMatch"), false);
  assert.equal(source.includes("match_clock"), false);
  assert.equal(source.includes("positiveLimit"), false);
  assert.equal(source.includes('operation: "lock"'), false);
  assert.equal(blockedDuringPrepare(SUBMIT_WATCH_LOCK_V1), true);
  assert.equal(blockedDuringPrepare(REPORT_WATCH_ACTIVATED_V1), true);
});

test("selecting B after C was transferred activates only B", async () => {
  const box = world();
  const closed = await activateSelectedMatch(box.deps(matchB, (value) => {
    value.controlled = false;
  }));
  assert.equal(closed.reason, "prepare-only");
  assert.equal(closed.activated, false);

  const activated = await activateSelectedMatch(box.deps(matchB));
  assert.equal(activated.ok, true);
  assert.equal(activated.stage, "reported");
  assert.equal(activated.activated, true);
  assert.equal(activated.reported, true);
  assert.equal(activated.matchId, matchB.matchId);
  assert.equal(activated.contentHash, hashOf(matchB));
  assert.equal(activated.writerDeviceId, installation);
  assert.equal(activated.principalId, "principal-b");
  assert.equal(activated.generation, 1);
  assert.equal(activated.requestId, requestB);
  assert.equal(activated.admissionState, "WATCH_ACTIVATED");
  assert.equal(box.phone.locks.length, 1);
  assert.equal(box.phone.locks[0].matchId, matchB.matchId);
  assert.equal(box.phone.locks[0].operation, "selected-lock");
  assert.notEqual(box.phone.locks[0].matchId, matchC.matchId);
  assert.equal(box.provisions[transferRootName(matchB.matchId)].admission, marker(matchB));
  assert.equal(box.provisions[transferRootName(matchA.matchId)].admission.includes("WATCH_CONFIG_VERIFIED"), true);
  assert.equal(box.provisions[transferRootName(matchC.matchId)].admission.includes("WATCH_CONFIG_VERIFIED"), true);

  const restarted = resolveSelectedMatch(box.deps(matchB, (value) => {
    value.transportEnabled = false;
  }));
  assert.equal(restarted.ok, true);
  assert.equal(restarted.context.admissionState, "WATCH_ACTIVATED");
  assert.equal(restarted.context.halfDurationMs, 35 * MINUTE_MS);
  const offline = await activateSelectedMatch(box.deps(matchB, (value) => {
    value.transportEnabled = false;
  }));
  assert.equal(offline.activated, true);
  assert.equal(offline.reported, false);
  assert.equal(offline.stage, "report");
  assert.equal(box.provisions[transferRootName(matchB.matchId)].admission, marker(matchB));

  const replay = await activateSelectedMatch(box.deps(matchB));
  assert.equal(replay.ok, true);
  assert.equal(replay.stage, "reported");
  assert.equal(replay.requestId, requestB);
  assert.equal(box.phone.locks.length, 1);
  assert.equal(box.provisions[transferRootName(matchA.matchId)].admission.includes("WATCH_ACTIVATED"), false);
  assert.equal(box.provisions[transferRootName(matchC.matchId)].admission.includes("WATCH_ACTIVATED"), false);
});

test("lost lock, lost report, and a late cross-match response do not fork activation", async () => {
  const box = world();
  box.phone.failLocks = 1;
  const recovered = await activateSelectedMatch(box.deps(matchB));
  assert.equal(recovered.stage, "reported");
  assert.equal(box.phone.locks.length, 1);
  assert.equal(box.provisions[transferRootName(matchB.matchId)].admission, marker(matchB));

  const fresh = world();
  fresh.phone.failLocks = 2;
  const unproven = await activateSelectedMatch(fresh.deps(matchB));
  assert.equal(unproven.activated, false);
  assert.equal(unproven.authority, "unproven");
  assert.equal(unproven.reason, "transport");
  assert.equal(fresh.provisions[transferRootName(matchB.matchId)].admission.includes("WATCH_CONFIG_VERIFIED"), true);

  const uncertain = world();
  uncertain.phone.lockReply = () => ({
    disposition: "refused",
    durable: false,
    reason: "lock-unproven",
    authority: "unproven",
  });
  const held = await activateSelectedMatch(uncertain.deps(matchB));
  assert.equal(held.reason, "lock-unproven");
  assert.equal(held.authority, "unproven");
  assert.equal(held.activated, false);
  assert.equal(uncertain.provisions[transferRootName(matchB.matchId)].admission.includes("WATCH_CONFIG_VERIFIED"), true);

  const dropped = world();
  dropped.phone.failReports = 1;
  const local = await activateSelectedMatch(dropped.deps(matchB));
  assert.equal(local.activated, true);
  assert.equal(local.reported, false);
  assert.equal(dropped.provisions[transferRootName(matchB.matchId)].admission, marker(matchB));
  const again = await activateSelectedMatch(dropped.deps(matchB));
  assert.equal(again.reported, true);
  assert.equal(dropped.provisions[transferRootName(matchB.matchId)].admission, marker(matchB));

  const crossed = world();
  crossed.phone.lockReply = () => ({
    disposition: "locked",
    durable: true,
    reason: "lock",
    matchId: matchA.matchId,
    contentHash: hashOf(matchA),
    installationId: installation,
    requestId: requestA,
    generation: 1,
  });
  const foreign = await activateSelectedMatch(crossed.deps(matchB));
  assert.equal(foreign.activated, false);
  assert.equal(foreign.reason, "binding");
  assert.equal(crossed.provisions[transferRootName(matchB.matchId)].admission.includes("WATCH_CONFIG_VERIFIED"), true);
  assert.equal(crossed.provisions[transferRootName(matchA.matchId)].admission.includes("WATCH_CONFIG_VERIFIED"), true);
});

test("bad identity, ambiguous evidence, and a bad marker do not activate", async () => {
  const unknownBox = world();
  const unknown = await activateSelectedMatch(unknownBox.deps(matchB, (value) => {
    value.matchId = "not-a-match";
  }));
  assert.equal(unknown.activated, false);
  assert.equal(unknownBox.phone.locks.length, 0);

  const hashBox = world();
  const hash = await activateSelectedMatch(hashBox.deps(matchB, (value, provisions, evidence) => {
    evidence[matchB.matchId] = Object.assign({}, evidence[matchB.matchId], { contentHash: "a".repeat(64) });
  }));
  assert.equal(hash.reason, "content-hash");
  assert.equal(hash.activated, false);
  assert.equal(hashBox.phone.locks.length, 0);

  const writerBox = world();
  const writer = await activateSelectedMatch(writerBox.deps(matchB, (value, provisions, evidence) => {
    evidence[matchB.matchId] = Object.assign({}, evidence[matchB.matchId], { installationId: otherInstallation });
  }));
  assert.equal(writer.reason, "writer");
  assert.equal(writerBox.phone.locks.length, 0);

  const generationBox = world();
  const generation = await activateSelectedMatch(generationBox.deps(matchB, (value, provisions, evidence) => {
    evidence[matchB.matchId] = Object.assign({}, evidence[matchB.matchId], { generation: 2 });
  }));
  assert.equal(generation.reason, "generation");

  const ambiguousBox = world();
  const ambiguous = await activateSelectedMatch(ambiguousBox.deps(matchB, (value) => {
    value.readRequestEvidence = () => ({ ambiguous: true });
  }));
  assert.equal(ambiguous.reason, "transfer-ambiguous");
  assert.equal(ambiguousBox.phone.locks.length, 0);

  const correlationBox = world();
  const sent = await activateSelectedMatch(correlationBox.deps(matchB, (value) => {
    value.request = async (body) => {
      if (body.operation === "selected-lock") {
        return { disposition: "refused", durable: false, reason: "request-correlation", authority: "refused" };
      }
      return { disposition: "recorded", matchId: body.matchId, contentHash: body.contentHash };
    };
  }));
  assert.equal(sent.reason, "request-correlation");
  assert.equal(sent.activated, false);
  assert.equal(correlationBox.provisions[transferRootName(matchB.matchId)].admission.includes("WATCH_ACTIVATED"), false);

  const corruptBox = world();
  corruptBox.provisions[transferRootName(matchB.matchId)].admission = "not-a-marker";
  const corrupt = await activateSelectedMatch(corruptBox.deps(matchB));
  assert.equal(corrupt.activated, false);
  assert.equal(corrupt.ok, false);
  assert.equal(corruptBox.phone.locks.length, 0);

  const readback = world();
  readback.provisions[transferRootName(matchB.matchId)].failAdmissionWrite = true;
  const failed = await activateSelectedMatch(readback.deps(matchB));
  assert.equal(failed.activated, false);
  assert.equal(failed.reason, "activation-write");
  assert.equal(readback.provisions[transferRootName(matchB.matchId)].admission.includes("WATCH_CONFIG_VERIFIED"), true);

  const conflict = world();
  conflict.phone.lockReply = (body) => ({
    disposition: "locked",
    durable: true,
    reason: "lock",
    matchId: body.matchId,
    contentHash: "b".repeat(64),
    installationId: installation,
    requestId: body.requestId,
    generation: 1,
  });
  const mismatched = await activateSelectedMatch(conflict.deps(matchB));
  assert.equal(mismatched.activated, false);
  assert.equal(conflict.provisions[transferRootName(matchB.matchId)].admission.includes("WATCH_CONFIG_VERIFIED"), true);

  const rules = world();
  rules.phone.lockReply = () => ({
    disposition: "refused",
    durable: false,
    reason: "rules-uncertain",
    authority: "refused",
  });
  const uncertainRules = await activateSelectedMatch(rules.deps(matchB));
  assert.equal(uncertainRules.reason, "rules-uncertain");
  assert.equal(uncertainRules.activated, false);
  assert.equal(rules.provisions[transferRootName(matchA.matchId)].admission.includes("WATCH_ACTIVATED"), false);
  assert.equal(rules.provisions[transferRootName(matchC.matchId)].admission.includes("WATCH_ACTIVATED"), false);

  const late = world();
  late.phone.reportReply = (body) => ({
    disposition: "recorded",
    reason: "",
    matchId: body.matchId,
    contentHash: body.contentHash,
    installationId: otherInstallation,
    requestId: requestA,
    principalId: body.principalId,
    generation: 2,
  });
  const delayed = await activateSelectedMatch(late.deps(matchB));
  assert.equal(delayed.activated, true);
  assert.equal(delayed.reported, false);
  assert.equal(delayed.reason, "request-correlation");
  assert.equal(late.provisions[transferRootName(matchB.matchId)].admission, marker(matchB));
  assert.equal(late.provisions[transferRootName(matchA.matchId)].admission.includes("WATCH_ACTIVATED"), false);

  const planted = world();
  const store = planted.provisions[transferRootName(matchB.matchId)];
  store.admission = marker(matchB);
  const conflicted = createWatchProvisionAdmission(store).activate(installation, {
    contentHash: "b".repeat(64),
    writerDeviceId: installation,
    generation: 1,
    durable: true,
  });
  assert.equal(conflicted.reason, "conflicting-activation");
  assert.equal(store.admission, marker(matchB));
  assert.equal(planted.provisions[transferRootName(matchA.matchId)].admission.includes("WATCH_ACTIVATED"), false);
});

test("request evidence comes from the per-match registry", async () => {
  const box = world();
  const registry = box.registry;
  const saved = commitVerified(registry, {
    matchId: matchB.matchId,
    homeTeamId: matchB.homeTeamId,
    homeName: matchB.homeName,
    awayTeamId: matchB.awayTeamId,
    awayName: matchB.awayName,
    halfDurationMs: matchB.halfDurationMs,
    contentHash: hashOf(matchB),
    writerDeviceId: installation,
    requestId: requestB,
    generation: 1,
    status: "verified",
  });
  assert.equal(saved.reason, "request-evidence");
  assert.equal(saved.wrote, false);
  const evidence = readPersistentRequestEvidence(registry, matchB.matchId);
  assert.equal(evidence.ok, false);
  assert.equal(evidence.reason, "request-correlation");
  const fresh = createMemoryTextStore();
  assert.equal(commitVerified(fresh, {
    matchId: matchB.matchId,
    homeTeamId: matchB.homeTeamId,
    homeName: matchB.homeName,
    awayTeamId: matchB.awayTeamId,
    awayName: matchB.awayName,
    halfDurationMs: matchB.halfDurationMs,
    contentHash: hashOf(matchB),
    writerDeviceId: installation,
    requestId: requestB,
    generation: 1,
    status: "verified",
  }).ok, true);
  const migrated = commitVerified(fresh, {
    matchId: matchB.matchId,
    homeTeamId: matchB.homeTeamId,
    homeName: matchB.homeName,
    awayTeamId: matchB.awayTeamId,
    awayName: matchB.awayName,
    halfDurationMs: matchB.halfDurationMs,
    contentHash: hashOf(matchB),
    writerDeviceId: installation,
    requestId: requestA,
    generation: 1,
    status: "verified",
  });
  assert.equal(migrated.reason, "conflict");
  assert.equal(readPersistentRequestEvidence(fresh, matchB.matchId).requestId, requestB);
  const activated = await activateSelectedMatch({
    controlled: true,
    matchId: matchB.matchId,
    latestMatchId: matchC.matchId,
    registry: fresh,
    installation: box.installation,
    transportEnabled: true,
    openProvision: box.deps(matchB).openProvision,
    request: box.deps(matchB).request,
  });
  assert.equal(activated.stage, "reported");
  assert.equal(activated.requestId, requestB);
  assert.equal(box.phone.locks[0].requestId, requestB);
  assert.equal(blockedDuringPrepare(SELECTED_MATCH_PROTOCOL_V1), false);
  assert.equal(blockedDuringPrepare(SUBMIT_WATCH_LOCK_V1), true);
  assert.equal(blockedDuringPrepare(REPORT_WATCH_ACTIVATED_V1), true);
  assert.equal(readControlledActivation(() => ({ status: "ok", text: "controlled\n" })), true);
  assert.equal(readControlledActivation(() => ({ status: "ok", text: "open" })), false);
  const selectPage = readFileSync(new URL("../page/gt/select/index.page.js", import.meta.url), "utf8");
  assert.equal(selectPage.includes("_activation"), false);
  assert.equal(selectPage.includes("resolveSelectedMatch"), false);
  assert.equal(selectPage.includes("openAssignedPreGame"), true);
  assert.equal(selectPage.includes("readOperationalCatalogue"), true);
  assert.equal(selectPage.includes("admissionActivated"), false);
  assert.equal(selectPage.includes("activationReported"), false);
  assert.equal(selectPage.includes("activationUncertain"), false);
  const settings = readFileSync(new URL("../page/gt/settings/index.page.js", import.meta.url), "utf8");
  assert.equal(settings.includes("enableControlledActivation"), true);
  assert.equal(settings.includes("settings-activation-gate"), true);
  assert.equal(settings.slice(settings.indexOf("build() {")).includes("enableControlledActivation"), false);
  const files = {};
  const fs = {
    readFileSync(request) {
      if (!Object.prototype.hasOwnProperty.call(files, request.path)) throw new Error("ENOENT: not found");
      return files[request.path];
    },
    writeFileSync(request) {
      files[request.path] = request.data;
    },
  };
  const enabled = enableControlledActivation(fs);
  assert.equal(enabled.status, "controlled");
  assert.equal(files["data://forref_controlled_activation_v1.txt"], "controlled");
  files["data://forref_watch_match_registry_v1.txt"] = "kept";
  const again = enableControlledActivation(fs);
  assert.equal(again.status, "controlled");
  assert.equal(files["data://forref_watch_match_registry_v1.txt"], "kept");
  const broken = enableControlledActivation({
    writeFileSync() {
      throw new Error("full");
    },
    readFileSync() {
      throw new Error("full");
    },
  });
  assert.equal(broken.status, "unverified");
  await assert.rejects(() => createSelectedTransport({ controlled: false, post() {} })({ operation: "selected-lock" }));
  await assert.rejects(() => createSelectedTransport({ controlled: true, post() {} })({ operation: "lock" }));
  let fetched = false;
  const blocked = await dispatchSideRequest({
    method: SELECTED_MATCH_PROTOCOL_V1,
    params: { operation: "selected-lock" },
  }, () => {
    fetched = true;
    return Promise.resolve({ status: 200, text: "{}" });
  });
  assert.equal(blocked.reason, "prepare-only");
  assert.equal(fetched, false);
});
