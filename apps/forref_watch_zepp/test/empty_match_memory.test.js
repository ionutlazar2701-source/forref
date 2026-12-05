import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

import { canonicalAssignmentEnvelopeV2 } from "../utils/assignment_envelope.js";
import { readAssignedMatchScore } from "../utils/assigned_match_score.js";
import {
  assignmentDigestName, assignmentFileName, commitVerifiedAssignment, fileAssignmentStore,
} from "../utils/assignment_store.js";
import {
  initializeEmptyMatchMemory, prepareEmptyMatchMemory, readEmptyMatchMemory,
} from "../utils/empty_match_memory.js";
import { durablePath, resolveInstallation } from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { buildMatchDocumentV1, parseMatchDocumentV1 } from "../utils/match_document_v1.js";
import {
  chooseKickoffTeam, openActivatedLifecycle, resetMatchLifecycleForTests,
  sampleControlledClock, startControlledPreview,
} from "../utils/match_lifecycle.js";
import { commitVerified, transferAdmissionName, transferRootName } from "../utils/match_registry.js";
import { createFileProvisionStore, createMemoryTextStore } from "../utils/provision_transport.js";
import { sha256Hex } from "../utils/sha256_hex.js";
import { canonicalWatchProvisionV1, stageMarker } from "../utils/watch_provision.js";

const writerDeviceId = "22222222-2222-4222-8222-222222222222";
const matches = ["a", "b", "c"].map((letter, index) => ({
  matchId: letter.repeat(8) + "-aaaa-4aaa-8aaa-aaaaaaaaaaaa",
  writerDeviceId,
  recipientInstallationId: writerDeviceId,
  principalId: "referee-" + letter,
  homeTeamId: "home-" + letter,
  awayTeamId: "away-" + letter,
  homeName: "Home " + letter,
  awayName: "Away " + letter,
  halfDurationMs: [45, 35, 30][index] * 60_000,
  participants: null,
  competitionRules: null,
  provisionVersion: 1,
}));
const [a, b, c] = matches;
const unavailableScore = { kind: "ScoreUnavailable" };

function assertInitialScore(projection, expected) {
  assert.equal(projection.kind, "KnownScore");
  assert.deepEqual({ ...projection.goalsByTeam }, expected);
}

function memoryFiles(match) {
  return [
    "forref_assignment_v2." + match.matchId + ".memory",
    "forref_watch_match_memory_v1." + match.matchId + ".frontier",
  ];
}

function diskPath(dir, path) {
  const local = path.startsWith("data://");
  return join(dir, (local ? "data-" : "legacy-") + (local ? path.slice(7) : path));
}

function disk(dir) {
  return {
    readFileSync: ({ path }) => readFileSync(diskPath(dir, path), "utf8"),
    statSync: ({ path }) => statSync(diskPath(dir, path)),
    writeFileSync: ({ path, data }) => writeFileSync(diskPath(dir, path), data, { encoding: "utf8", flush: true }),
    readdirSync: ({ path }) => readdirSync(dir)
      .filter((name) => name.startsWith(path === "data://" ? "data-" : "legacy-"))
      .map((name) => name.slice(path === "data://" ? 5 : 7)),
  };
}

function fixture(t) {
  const dir = mkdtempSync(join(tmpdir(), "forref-empty-history-"));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const fs = disk(dir);
  const put = (name, data) => fs.writeFileSync({ path: durablePath(name), data });
  const remove = (name) => rmSync(diskPath(dir, durablePath(name)), { force: true });
  const canonical = (match) => canonicalAssignmentEnvelopeV2(match);
  const setRoot = (match) => {
    const root = canonicalWatchProvisionV1(match);
    put(transferRootName(match.matchId), root);
    put(transferAdmissionName(match.matchId), stageMarker(sha256Hex(root), "WATCH_CONFIG_VERIFIED"));
  };
  const transfer = (match) =>
    commitVerifiedAssignment(fileAssignmentStore(fs), canonical(match), writerDeviceId);
  const prepare = (match) => prepareEmptyMatchMemory({ fs, canonicalAssignment: canonical(match) });
  const assign = (match) => {
    const prepared = prepare(match);
    assert.equal(prepared.status, "Prepared", prepared.reason);
    setRoot(match);
    assert.equal(transfer(match).reason, "committed");
    return prepared.receipt;
  };
  const init = (match, receipt) => initializeEmptyMatchMemory({ fs, matchId: match.matchId, receipt });
  const withFault = (overrides, run) => {
    const original = Object.fromEntries(Object.keys(overrides).map((key) => [key, fs[key]]));
    Object.assign(fs, overrides);
    try {
      return run();
    } finally {
      Object.assign(fs, original);
    }
  };
  const read = (match, port = fs) => readEmptyMatchMemory({ fs: port, matchId: match.matchId });
  const score = (match, port = fs) => readAssignedMatchScore({ fs: port, matchId: match.matchId });
  put(INSTALLATION_FILE, writerDeviceId);
  return { dir, fs, put, remove, canonical, setRoot, transfer, prepare, assign, init, read, score, withFault };
}

test("parsing or replaying a document cannot replace missing Watch continuity", (t) => {
  const box = fixture(t);
  const receipt = box.assign(a);
  assert.equal(box.init(a, receipt).status, "VerifiedEmpty");
  const document = buildMatchDocumentV1(box.canonical(a));
  const [, frontier] = memoryFiles(a);
  const replay = () => parseMatchDocumentV1(document.canonical, {
    expectedRecipientInstallationId: writerDeviceId,
  });
  box.remove(frontier);
  assert.ok(replay());
  assert.notEqual(box.read(a).status, "VerifiedEmpty");
  assert.deepEqual(box.score(a), unavailableScore);
  assert.notEqual(box.prepare(a).status, "Prepared");
  assert.throws(() => box.fs.statSync({ path: durablePath(frontier) }), { code: "ENOENT" });

  // The issuer's Genesis is not a replacement for the missing frontier.
  box.put(frontier, document.genesis.canonical);
  assert.ok(replay());
  assert.equal(box.read(a).status, "OutcomeUnknown");
  assert.deepEqual(box.score(a), unavailableScore);
  assert.notEqual(box.prepare(a).status, "Prepared");
  assert.equal(box.fs.readFileSync({ path: durablePath(frontier) }), document.genesis.canonical);
});

test("a first verified assignment establishes durable metadata only and reopens after process restart", (t) => {
  const box = fixture(t);
  assert.equal(box.read(a).status, "Unavailable");
  const preparation = box.prepare(a);
  assert.equal(preparation.status, "Prepared");
  const { receipt } = preparation;
  assert.equal(box.prepare(a).reason, "preparation-exists");
  assert.equal(box.init(a, receipt).status, "Unavailable");
  box.setRoot(a);
  assert.equal(box.transfer(a).reason, "committed");
  assert.deepEqual(box.read(a), { status: "Unavailable", reason: "memory-unestablished" });
  assert.equal(box.init(a, { ...receipt }).reason, "fresh-assignment-required");

  const before = readdirSync(box.dir).sort();
  const result = box.init(a, receipt);
  const identity = {
    matchId: a.matchId,
    assignmentHash: sha256Hex(box.canonical(a)),
    writerInstallationId: writerDeviceId,
    principalId: a.principalId,
    generation: 1,
  };
  assert.deepEqual(result, {
    status: "VerifiedEmpty",
    memoryId: sha256Hex(JSON.stringify({
      schema: "forref.empty-match-memory.v1", identity, frontier: { originSequence: 0, recordCount: 0 },
    })),
    identity,
    frontier: { originSequence: 0, recordCount: 0 },
    teamBindings: { homeTeamId: a.homeTeamId, awayTeamId: a.awayTeamId },
  });
  assert.deepEqual(readdirSync(box.dir).filter((name) => !before.includes(name)).sort(),
    memoryFiles(a).map((name) => "data-" + name).sort());
  assert.deepEqual(box.init(a, box.transfer(a)), result);
  assertInitialScore(box.score(a), { [a.homeTeamId]: 0, [a.awayTeamId]: 0 });
  const scopedScore = { fs: box.fs, matchId: a.matchId, assignmentHash: identity.assignmentHash };
  assertInitialScore(readAssignedMatchScore(scopedScore), { [a.homeTeamId]: 0, [a.awayTeamId]: 0 });
  assert.deepEqual(readAssignedMatchScore({
    ...scopedScore, assignmentHash: sha256Hex(box.canonical(b)),
  }), unavailableScore);

  const runtime = new URL("../utils/empty_match_memory.js", import.meta.url).href;
  const scoreRuntime = new URL("../utils/assigned_match_score.js", import.meta.url).href;
  const child = spawnSync(process.execPath, ["--input-type=module", "-e", `
    import { readFileSync, statSync } from "node:fs";
    import { join } from "node:path";
    import { readEmptyMatchMemory } from ${JSON.stringify(runtime)};
    import { readAssignedMatchScore } from ${JSON.stringify(scoreRuntime)};
    const diskPath = ${diskPath.toString()};
    const disk = ${disk.toString()};
    const [dir, matchId] = process.argv.slice(1);
    const input = { fs: disk(dir), matchId };
    process.stdout.write(JSON.stringify({
      memory: readEmptyMatchMemory(input),
      score: readAssignedMatchScore(input),
    }));
  `, box.dir, a.matchId], { encoding: "utf8" });
  assert.equal(child.status, 0, child.stderr);
  const reopened = JSON.parse(child.stdout);
  assert.deepEqual(reopened.memory, result);
  assertInitialScore(reopened.score, { [a.homeTeamId]: 0, [a.awayTeamId]: 0 });
});

test("A, B and C verify independently and another match cannot use the receipt", (t) => {
  const box = fixture(t);
  const receipts = matches.map((match) => box.assign(match));
  assert.equal(box.init(b, receipts[0]).reason, "fresh-assignment-required");
  const results = matches.map((match, index) => box.init(match, receipts[index]));
  assert.deepEqual(results.map((result) => result.status), ["VerifiedEmpty", "VerifiedEmpty", "VerifiedEmpty"]);
  assert.equal(new Set(results.map((result) => result.memoryId)).size, 3);

  const frontier = box.fs.readFileSync({ path: durablePath(memoryFiles(a)[1]) });
  box.put(memoryFiles(b)[1], frontier);
  assert.equal(box.read(b).status, "OutcomeUnknown");
  assert.deepEqual(box.read(a), results[0]);
  assert.deepEqual(box.read(c), results[2]);
});

test("missing established frontier or witness never permits recreation on assignment replay", (t) => {
  const box = fixture(t);
  const original = box.assign(a);
  assert.equal(box.init(a, original).status, "VerifiedEmpty");
  const [witness, frontier] = memoryFiles(a);
  const savedWitness = box.fs.readFileSync({ path: durablePath(witness) });

  box.remove(witness);
  assert.equal(box.read(a).status, "OutcomeUnknown");
  assert.equal(box.init(a, box.transfer(a)).status, "OutcomeUnknown");
  box.put(witness, savedWitness);
  box.remove(frontier);
  assert.equal(box.read(a).status, "OutcomeUnknown");
  assert.equal(box.init(a, original).status, "OutcomeUnknown");

  box.remove(witness);
  assert.equal(box.read(a).status, "Unavailable");
  assert.equal(box.init(a, original).reason, "fresh-assignment-required");
  assert.equal(box.init(a, box.transfer(a)).reason, "fresh-assignment-required");
  for (const name of [witness, frontier]) {
    assert.throws(() => box.fs.readFileSync({ path: durablePath(name) }), { code: "ENOENT" });
  }
});

test("interrupted and torn writes preserve uncertainty and retained bytes", (t) => {
  const box = fixture(t);
  const first = box.assign(a);
  const failed = box.withFault({ writeFileSync() { throw new Error("interrupted"); } },
    () => box.init(a, first));
  assert.deepEqual(failed, { status: "OutcomeUnknown", reason: "memory-write" });
  assert.equal(box.read(a).status, "Unavailable");
  assert.equal(box.init(a, first).reason, "fresh-assignment-required");

  const second = box.assign(b);
  const [witness, frontier] = memoryFiles(b);
  const write = box.fs.writeFileSync;
  const torn = box.withFault({
    writeFileSync(input) {
      write(input.path === durablePath(frontier) ? { ...input, data: input.data.slice(0, 20) } : input);
    },
  }, () => box.init(b, second));
  assert.equal(torn.reason, "memory-readback");
  const witnessBytes = box.fs.readFileSync({ path: durablePath(witness) });
  const brokenBytes = box.fs.readFileSync({ path: durablePath(frontier) });
  assert.equal(box.read(b, disk(box.dir)).status, "OutcomeUnknown");
  assert.equal(box.init(b, second).status, "OutcomeUnknown");
  assert.equal(box.fs.readFileSync({ path: durablePath(witness) }), witnessBytes);
  assert.equal(box.fs.readFileSync({ path: durablePath(frontier) }), brokenBytes);

  const third = box.assign(c);
  const lostWitnessAck = box.withFault({
    writeFileSync(input) {
      write(input);
      return -1;
    },
  }, () => box.init(c, third));
  assert.equal(lostWitnessAck.reason, "memory-write");
  assert.equal(box.read(c).status, "OutcomeUnknown");
});

test("lost acknowledgement after the exact pair lands is verified on reopen", (t) => {
  const box = fixture(t);
  const receipt = box.assign(a);
  const [, frontier] = memoryFiles(a);
  const write = box.fs.writeFileSync;
  const lostAck = box.withFault({
    writeFileSync(input) {
      write(input);
      if (input.path === durablePath(frontier)) throw new Error("lost acknowledgement");
    },
  }, () => box.init(a, receipt));
  assert.equal(lostAck.status, "OutcomeUnknown");
  assert.equal(box.read(a, disk(box.dir)).status, "VerifiedEmpty");
});

test("unreadable absence and historical artifacts never become first-use proof", (t) => {
  const box = fixture(t);
  const digest = durablePath(assignmentDigestName(a.matchId));
  const read = box.fs.readFileSync;
  const stat = box.fs.statSync;
  const ambiguous = box.withFault({
    readFileSync(input) {
      if (input.path === digest) throw Object.assign(new Error("read failure"), { code: "EIO" });
      return read(input);
    },
    statSync(input) {
      if (input.path === digest) return undefined;
      return stat(input);
    },
  }, () => box.prepare(a));
  assert.equal(ambiguous.reason, "scope-not-proven-new");

  box.put(assignmentFileName(b.matchId), "");
  assert.equal(box.prepare(b).reason, "scope-not-proven-new");

  const receipt = box.assign(c);
  const historical = "forref_watch_controlled_goal_draft_v1." + c.matchId + ".txt";
  box.put(historical, "retained intent");
  assert.equal(box.init(c, receipt).reason, "sporting-evidence-present");
  assert.equal(box.fs.readFileSync({ path: durablePath(historical) }), "retained intent");
});

test("retransfer after deleting v2 configuration and memory cannot make a new preparation", (t) => {
  const box = fixture(t);
  const receipt = box.assign(a);
  assert.equal(box.init(a, receipt).status, "VerifiedEmpty");
  memoryFiles(a).forEach(box.remove);
  box.remove(assignmentFileName(a.matchId));
  box.remove(assignmentDigestName(a.matchId));
  assert.equal(box.prepare(a).reason, "scope-not-proven-new");
  const replay = box.transfer(a);
  assert.equal(replay.ok, true);
  assert.equal(box.init(a, replay).reason, "fresh-assignment-required");
  assert.equal(box.read(a).status, "Unavailable");
});

test("preparation cannot authorize another filesystem with the same assignment", (t) => {
  const first = fixture(t);
  const second = fixture(t);
  const authorization = first.assign(a);
  second.setRoot(a);
  second.transfer(a);
  assert.equal(second.init(a, authorization).reason, "fresh-assignment-required");
  assert.equal(first.init(a, authorization).status, "VerifiedEmpty");
});

test("preparation binds the exact assignment and the verified installation", (t) => {
  const box = fixture(t);
  const { receipt } = box.prepare(a);
  box.setRoot(a);
  box.transfer({ ...a, participants: [] });
  assert.equal(box.init(a, receipt).reason, "fresh-assignment-required");

  box.put(INSTALLATION_FILE, "33333333-3333-4333-8333-333333333333");
  assert.equal(box.prepare(b).reason, "installation-mismatch");
  assert.equal(box.read(a).status, "Unavailable");
});

test("a verified frontier stays bound to assignment bytes and exact readable metadata", (t) => {
  const box = fixture(t);
  assert.equal(box.init(a, box.assign(a)).status, "VerifiedEmpty");
  const [, frontier] = memoryFiles(a);
  const raw = {
    ...box.fs,
    readFileSync(input) {
      const text = box.fs.readFileSync(input);
      if (input.path === durablePath(frontier)) return Uint8Array.from(text, (value) => value.charCodeAt(0)).buffer;
      return text;
    },
    statSync: () => undefined,
  };
  assert.equal(box.read(a, raw).status, "VerifiedEmpty");
  const original = box.fs.readFileSync({ path: durablePath(frontier) });
  box.put(frontier, original + "\x00");
  assert.equal(box.read(a, raw).status, "OutcomeUnknown");
  box.put(frontier, original);

  const changed = box.canonical({ ...a, participants: [] });
  box.put(assignmentFileName(a.matchId), changed);
  box.put(assignmentDigestName(a.matchId), sha256Hex(changed));
  assert.equal(box.read(a).status, "OutcomeUnknown");

  box.remove(INSTALLATION_FILE);
  assert.equal(box.read(a).status, "Unavailable");
  box.remove(transferRootName(a.matchId));
  box.remove(transferAdmissionName(a.matchId));
  box.remove(assignmentFileName(a.matchId));
  box.remove(assignmentDigestName(a.matchId));
  box.remove(memoryFiles(a)[0]);
  const identity = resolveInstallation(box.fs);
  assert.equal(identity.case, "recovery");
  assert.equal(identity.created, false);
});

test("the verified score matches exact Watch-issued evidence shared with Dart", (t) => {
  const box = fixture(t);
  const match = { ...a, principalId: "referee-a-Ș" };
  const fixturePath = new URL("./fixtures/mm_02_verified_empty_score.json", import.meta.url);
  const expected = JSON.parse(readFileSync(fixturePath, "utf8"));
  const receipt = box.assign(match);
  assert.deepEqual(box.score(match), unavailableScore);
  assert.equal(box.init(match, receipt).status, "VerifiedEmpty");

  const [witness, frontier] = memoryFiles(match);
  const evidence = {
    assignmentCanonical: assignmentFileName(match.matchId),
    assignmentHash: assignmentDigestName(match.matchId),
    memoryWitness: witness,
    emptyFrontier: frontier,
  };
  for (const [field, name] of Object.entries(evidence)) {
    assert.equal(box.fs.readFileSync({ path: durablePath(name) }), expected[field], field);
  }
  assertInitialScore(box.score(match), expected.expectedGoalsByTeam);
});

test("missing and uncertain initialization proof never publishes digits", (t) => {
  const box = fixture(t);
  const receipt = box.assign(a);
  assert.deepEqual(box.score(a), unavailableScore);

  const [, frontier] = memoryFiles(a);
  const frontierPath = durablePath(frontier);
  const write = box.fs.writeFileSync;
  const torn = box.withFault({
    writeFileSync(input) {
      write(input.path === frontierPath ? { ...input, data: input.data.slice(0, 20) } : input);
    },
  }, () => box.init(a, receipt));
  assert.equal(torn.status, "OutcomeUnknown");
  assert.deepEqual(box.score(a), unavailableScore);
  box.remove(frontier);
  assert.deepEqual(box.score(a), unavailableScore);
});

test("another match or a changed assignment cannot reuse the initial score proof", (t) => {
  const box = fixture(t);
  assert.equal(box.init(a, box.assign(a)).status, "VerifiedEmpty");
  box.assign(b);
  assertInitialScore(box.score(a), { [a.homeTeamId]: 0, [a.awayTeamId]: 0 });
  assert.deepEqual(box.score(b), unavailableScore);

  const [witnessA, frontierA] = memoryFiles(a);
  const [witnessB, frontierB] = memoryFiles(b);
  box.put(witnessB, box.fs.readFileSync({ path: durablePath(witnessA) }));
  box.put(frontierB, box.fs.readFileSync({ path: durablePath(frontierA) }));
  assert.deepEqual(box.score(b), unavailableScore);

  const changed = { ...a, homeTeamId: "other-home-a" };
  const changedCanonical = box.canonical(changed);
  box.setRoot(changed);
  box.put(assignmentFileName(changed.matchId), changedCanonical);
  box.put(assignmentDigestName(changed.matchId), sha256Hex(changedCanonical));
  assert.deepEqual(box.score(changed), unavailableScore);
});

test("an unverified clock checkpoint does not change the verified initial score", (t) => {
  resetMatchLifecycleForTests();
  t.after(resetMatchLifecycleForTests);
  const box = fixture(t);
  assert.equal(box.init(a, box.assign(a)).status, "VerifiedEmpty");

  const root = transferRootName(a.matchId);
  const marker = transferAdmissionName(a.matchId);
  const contentHash = sha256Hex(canonicalWatchProvisionV1(a));
  box.put(marker, stageMarker(contentHash, "WATCH_ACTIVATED"));
  const registry = createMemoryTextStore();
  const installation = createMemoryTextStore();
  installation.write(writerDeviceId);
  assert.equal(commitVerified(registry, {
    ...a, contentHash, generation: 1, status: "verified",
  }).ok, true);
  const admission = {
    registry,
    installation,
    openProvision: (requestedRoot, requestedMarker) => requestedRoot === root && requestedMarker === marker
      ? createFileProvisionStore(box.fs, durablePath(root), durablePath(marker))
      : null,
  };
  const opened = openActivatedLifecycle({ ...admission, fs: box.fs, matchId: a.matchId });
  assert.equal(opened.ok, true, opened.reason);
  const chosen = chooseKickoffTeam(box.fs, a.matchId, a.homeTeamId, opened.ticket, admission);
  assert.equal(chosen.ok, true, chosen.reason);
  const utc = 1_700_000_000_000;
  const preview = startControlledPreview(box.fs, a.matchId, utc, chosen.ticket, admission);
  assert.equal(preview.ok, true, preview.reason);
  const unknown = sampleControlledClock(box.fs, a.matchId, utc - 1, preview.ticket);
  assert.equal(unknown.ok, true, unknown.reason);
  assert.equal(unknown.view.integrity, "TIME_UNKNOWN");
  assert.equal(unknown.view.officialMatchStarted, false);
  assertInitialScore(box.score(a), { [a.homeTeamId]: 0, [a.awayTeamId]: 0 });
});
