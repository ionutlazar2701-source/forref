import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { readAssignedMatchScore } from "../utils/assigned_match_score.js";
import { readEmptyMatchMemory } from "../utils/empty_match_memory.js";
import { durablePath } from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { createMemoryTextStore } from "../utils/provision_transport.js";
import {
  commitVerified,
  readMatchRegistry,
  transferRootName,
} from "../utils/match_registry.js";
import { canonicalAssignmentEnvelopeV2 } from "../utils/assignment_envelope.js";
import { GET_WATCH_PROVISION_V1, receiveMatch } from "../utils/provision_bridge.js";
import { canonicalWatchProvisionV1 } from "../utils/watch_provision.js";
import { sha256Hex } from "../utils/sha256_hex.js";
import { platformFile, platformPaths, readFileSync as watchRead, resetPlatformFiles, statSync, writeFileSync } from "./platform/fs_backend.js";

const installation = "22222222-2222-4222-8222-222222222222";
const requestA = "44444444-4444-4444-8444-444444444444";
const requestB = "55555555-5555-4555-8555-555555555555";

function entry(name, matchId, hash) {
  return {
    matchId: matchId,
    homeTeamId: "team-" + name.toLowerCase() + "-home",
    homeName: name,
    awayTeamId: "team-" + name.toLowerCase() + "-away",
    awayName: name + " Away",
    halfDurationMs: 2700000,
    contentHash: hash,
    writerDeviceId: installation,
    generation: 1,
    status: "verified",
  };
}

function document(matchId, home, away, minutes) {
  return {
    matchId: matchId,
    principalId: "ref-1",
    writerDeviceId: installation,
    homeTeamId: "team-" + home.toLowerCase(),
    homeName: home,
    awayTeamId: "team-" + away.toLowerCase(),
    awayName: away,
    halfDurationMs: minutes * 60000,
    provisionVersion: 1,
  };
}

test("a verified match is kept and a second match does not replace it", () => {
  const store = createMemoryTextStore();
  const hashA = "ab".repeat(32);
  const hashB = "cd".repeat(32);
  const first = commitVerified(store, entry("Alpha", "match-aaaa-1111", hashA));
  assert.equal(first.ok, true);
  assert.equal(first.wrote, true);
  const replay = commitVerified(store, entry("Alpha", "match-aaaa-1111", hashA));
  assert.equal(replay.ok, true);
  assert.equal(replay.wrote, false);
  assert.equal(replay.reason, "replay");
  const second = commitVerified(store, entry("Beta", "match-bbbb-2222", hashB));
  assert.equal(second.ok, true);
  assert.equal(second.matches.length, 2);
  const conflict = commitVerified(store, entry("Alpha", "match-aaaa-1111", hashB));
  assert.equal(conflict.ok, false);
  assert.equal(conflict.reason, "conflict");
  assert.equal(readMatchRegistry(store).matches.length, 2);
  assert.equal(readMatchRegistry(store).matches[0].homeName, "Alpha");
  const broken = createMemoryTextStore();
  broken.write("{");
  const kept = commitVerified(broken, entry("Alpha", "match-aaaa-1111", hashA));
  assert.equal(kept.ok, false);
  assert.equal(broken.read().text, "{");
  const failing = createMemoryTextStore();
  commitVerified(failing, entry("Alpha", "match-aaaa-1111", hashA));
  failing.write = () => ({ status: "unverified" });
  const stored = failing.read().text;
  const failed = commitVerified(failing, entry("Beta", "match-bbbb-2222", hashB));
  assert.equal(failed.reason, "registry-write");
  assert.equal(failing.read().text, stored);
  assert.equal(transferRootName("match-aaaa-1111"), "forref_watch_transfer_v1.match-aaaa-1111.root");
  assert.equal(transferRootName("../etc"), "");
});

test("successive receives keep A45, B35 and C30 memory and score isolated", async () => {
  resetPlatformFiles();
  const assignmentFs = { readFileSync: watchRead, statSync, writeFileSync };
  writeFileSync({ path: durablePath(INSTALLATION_FILE), data: installation });
  const registry = createMemoryTextStore();
  const requestStore = createMemoryTextStore();
  const ids = ["aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa", "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb", "cccccccc-cccc-4ccc-8ccc-cccccccccccc"];
  const names = ["Alpha", "Beta", "Gamma"];
  const awayNames = ["South", "North", "West"];
  const minutes = [45, 35, 30];
  const received = [];
  let fresh = 0;
  const freshIds = [requestA, requestB, "66666666-6666-4666-8666-666666666666"];
  for (let i = 0; i < ids.length; i += 1) {
    const doc = document(ids[i], names[i], awayNames[i], minutes[i]);
    const canonical = canonicalWatchProvisionV1(doc);
    const hash = sha256Hex(canonical);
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
    const assignmentHash = sha256Hex(assignment);
    const verified = await receiveMatch({
      attempts: 1,
      loadInstallation: () => ({ ok: true, id: installation, reason: "" }),
      requestStore: requestStore,
      allocate: () => freshIds[fresh++],
      assignmentFs,
      registry: registry,
      request: (message) => {
        if (message.method === GET_WATCH_PROVISION_V1) {
          return Promise.resolve({
            disposition: "prepared",
            schema: "forref.watch-provision.v1",
            matchId: ids[i],
            contentHash: hash,
            installationId: installation,
            requestId: message.params.requestId,
            generation: 1,
            canonical: canonical,
            homeName: names[i],
            awayName: awayNames[i],
            saved: false,
            d1Certified: false,
            assignment: assignment,
            assignmentHash: assignmentHash,
            principalId: doc.principalId,
            recipientInstallationId: installation,
          });
        }
        return Promise.resolve({
          disposition: "verified",
          reason: "",
          matchId: ids[i],
          contentHash: hash,
          installationId: installation,
          requestId: message.params.requestId,
          generation: 1,
          saved: false,
          durable: false,
          d1Certified: false,
          assignmentHash: message.params.assignmentHash,
          principalId: message.params.principalId,
          recipientInstallationId: message.params.recipientInstallationId,
        });
      },
    });
    assert.equal(verified.result, "config-verified");
    assert.equal(verified.homeName, names[i]);
    assert.equal(verified.minutes, minutes[i]);
    assert.equal(verified.durable, false);
    assert.equal(verified.matchMemory.status, "VerifiedEmpty");
    assert.deepEqual(verified.matchMemory.identity, {
      matchId: ids[i], assignmentHash, writerInstallationId: installation, principalId: doc.principalId, generation: 1,
    });
    assert.deepEqual(verified.matchMemory.frontier, { originSequence: 0, recordCount: 0 });
    assert.equal(verified.score.kind, "KnownScore");
    assert.deepEqual({ ...verified.score.goalsByTeam }, { [doc.homeTeamId]: 0, [doc.awayTeamId]: 0 });
    received.push(verified);
  }
  const listed = readMatchRegistry(registry);
  assert.equal(listed.ok, true);
  assert.equal(listed.matches.length, 3);
  assert.equal(new Set(received.map(({ matchMemory }) => matchMemory.memoryId)).size, 3);
  for (let i = 0; i < ids.length; i += 1) {
    const scope = { fs: assignmentFs, matchId: ids[i] };
    assert.equal(platformFile(durablePath(transferRootName(ids[i]))).includes(names[i]), true);
    assert.deepEqual(readEmptyMatchMemory(scope), received[i].matchMemory);
    assert.deepEqual(readAssignedMatchScore(scope), received[i].score);
  }
  assert.equal(platformPaths().some((path) => path.endsWith(".journal")), false);
  const page = readFileSync(new URL("../page/gt/select/index.page.js", import.meta.url), "utf8");
  assert.equal(page.includes("readOperationalCatalogue"), true);
  assert.equal(page.includes("readMatchRegistry"), false);
  assert.equal(page.includes('t("officiateTitle")'), true);
  assert.equal(page.includes("configVerified"), true);
  assert.equal(page.includes('t("fixture")'), false);
  assert.equal(page.includes("SUBMIT_WATCH_LOCK_V1"), false);
  assert.equal(page.includes("runHandshake"), false);
});
