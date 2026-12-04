import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { canonicalAssignmentEnvelopeV2, parseAssignmentEnvelopeV2 } from "../utils/assignment_envelope.js";
import { assignmentDigestName, assignmentFileName, commitVerifiedAssignment } from "../utils/assignment_store.js";
import { openAssignedPreGame } from "../utils/assigned_pre_game.js";
import { historicalTargets, probeHistoricalFile } from "../utils/historical_evidence.js";
import { commitVerified, transferAdmissionName, transferRootName } from "../utils/match_registry.js";
import { createMemoryTextStore } from "../utils/provision_transport.js";
import { canonicalWatchProvisionV1, createMemoryProvisionStore, parseWatchProvisionV1, stageMarker } from "../utils/watch_provision.js";
import { sha256Hex } from "../utils/sha256_hex.js";

const installation = "22222222-2222-4222-8222-222222222222";
const otherInstallation = "33333333-3333-4333-8333-333333333333";
const MINUTE_MS = 60 * 1000;

const matchA = spec("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa", "principal-a", "team-a-home", "North", "team-a-away", "South", 45);
const matchB = spec("bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb", "principal-b", "team-b-home", "East", "team-b-away", "West", 35);
const matchC = spec("cccccccc-cccc-4ccc-8ccc-cccccccccccc", "principal-c", "team-c-home", "Red", "team-c-away", "Blue", 30);

function spec(matchId, principalId, homeTeamId, homeName, awayTeamId, awayName, minutes) {
  return {
    matchId, principalId, writerDeviceId: installation, homeTeamId, homeName, awayTeamId, awayName,
    halfDurationMs: minutes * MINUTE_MS, provisionVersion: 1,
  };
}

function envelopeFor(doc, participants, rules) {
  return canonicalAssignmentEnvelopeV2({
    matchId: doc.matchId,
    recipientInstallationId: doc.writerDeviceId,
    principalId: doc.principalId,
    homeTeamId: doc.homeTeamId,
    homeName: doc.homeName,
    awayTeamId: doc.awayTeamId,
    awayName: doc.awayName,
    halfDurationMs: doc.halfDurationMs,
    participants: participants,
    competitionRules: rules,
  });
}

function memoryAssignment() {
  const files = {};
  return {
    files,
    read(name) {
      if (!Object.prototype.hasOwnProperty.call(files, name)) return { status: "absent", text: "" };
      return { status: "ok", text: files[name] };
    },
    write(name, text) {
      files[name] = text;
      return { ok: true };
    },
  };
}

function world(docs) {
  const provisions = {};
  docs.forEach((doc) => {
    const store = createMemoryProvisionStore();
    const canonical = canonicalWatchProvisionV1(doc);
    store.root = canonical;
    store.admission = stageMarker(sha256Hex(canonical), "WATCH_CONFIG_VERIFIED");
    provisions[transferRootName(doc.matchId)] = store;
  });
  const registry = createMemoryTextStore();
  docs.forEach((doc) => {
    assert.equal(commitVerified(registry, {
      matchId: doc.matchId,
      homeTeamId: doc.homeTeamId,
      homeName: doc.homeName,
      awayTeamId: doc.awayTeamId,
      awayName: doc.awayName,
      halfDurationMs: doc.halfDurationMs,
      contentHash: sha256Hex(canonicalWatchProvisionV1(doc)),
      writerDeviceId: doc.writerDeviceId,
      generation: 1,
      status: "verified",
    }).ok, true);
  });
  const installationStore = createMemoryTextStore();
  installationStore.write(installation);
  const assignments = memoryAssignment();
  const history = {};
  function deps(matchId) {
    return {
      matchId,
      registry,
      installation: installationStore,
      openProvision(rootName, admissionName) {
        if (admissionName !== transferAdmissionName(matchId)) return null;
        return provisions[rootName] || null;
      },
      readAssignment: (name) => assignments.read(name),
      probe: (name) => history[name] ? { status: history[name] } : { status: "absent" },
    };
  }
  return { provisions, assignments, history, deps };
}

test("the v1 reader still accepts a historical document and rejects the v2 envelope", () => {
  const canonical = canonicalWatchProvisionV1(matchA);
  assert.equal(parseWatchProvisionV1(canonical).document.matchId, matchA.matchId);
  const assignment = envelopeFor(matchA, null, null);
  assert.equal(parseWatchProvisionV1(assignment).reason, "schema");
  assert.equal(parseAssignmentEnvelopeV2(assignment).document.participants, null);
  assert.equal(parseAssignmentEnvelopeV2(assignment).document.competitionRules, null);
  const empty = envelopeFor(matchA, [], null);
  assert.deepEqual(parseAssignmentEnvelopeV2(empty).document.participants, []);
  assert.notEqual(empty, assignment);
});

test("verified matches A, B, and C open Pre-Game offline without activation", () => {
  const box = world([matchA, matchB, matchC]);
  [matchA, matchB, matchC].forEach((doc) => {
    const saved = commitVerifiedAssignment(box.assignments, envelopeFor(doc, [], { rulesetId: "ifab", additionalPlayingPhase: "UNRESOLVED", penaltyShootOutAfterMatchEnd: false }), installation);
    assert.equal(saved.reason, "committed");
  });
  const again = commitVerifiedAssignment(box.assignments, envelopeFor(matchA, [], { rulesetId: "ifab", additionalPlayingPhase: "UNRESOLVED", penaltyShootOutAfterMatchEnd: false }), installation);
  assert.equal(again.reason, "replay");
  const names = Object.keys(box.assignments.files);
  assert.equal(names.filter((name) => name.endsWith(".txt")).length, 3);
  assert.equal(names.filter((name) => name.endsWith(".digest")).length, 3);
  const opened = [matchA, matchB, matchC].map((doc) => openAssignedPreGame(box.deps(doc.matchId)));
  assert.deepEqual(opened.map((item) => item.ok), [true, true, true]);
  assert.deepEqual(opened.map((item) => item.view.halfDurationMs), [45 * MINUTE_MS, 35 * MINUTE_MS, 30 * MINUTE_MS]);
  assert.equal(opened[0].view.homeName, "North");
  assert.equal(opened[0].view.matchId, matchA.matchId);
  assert.equal(opened[0].view.activated, false);
  assert.equal(opened[1].view.homeName, "East");
  assert.equal(opened[2].view.awayName, "Blue");
  const restarted = openAssignedPreGame(box.deps(matchB.matchId));
  assert.equal(restarted.view.halfDurationMs, 35 * MINUTE_MS);
  const source = readFileSync(new URL("../utils/assigned_pre_game.js", import.meta.url), "utf8");
  assert.equal(source.includes("startControlledActivation"), false);
  assert.equal(source.includes("WATCH_ACTIVATED"), false);
  assert.equal(source.includes("lifecycleOwner"), false);
  const select = readFileSync(new URL("../page/gt/select/index.page.js", import.meta.url), "utf8");
  const paint = select.slice(select.indexOf("paint()"), select.indexOf("openMatch(matchId)"));
  assert.equal(paint.includes("controlledActivate"), false);
  assert.equal(paint.includes("openAssignedPreGame"), false);
  assert.equal(select.includes('t("openMatch")'), true);
});

test("a wrong recipient and a conflicting assignment are refused", () => {
  const box = world([matchA]);
  const canonical = envelopeFor(matchA, null, null);
  assert.equal(commitVerifiedAssignment(box.assignments, canonical, otherInstallation).reason, "recipient");
  assert.equal(commitVerifiedAssignment(box.assignments, canonical, installation).reason, "committed");
  const other = envelopeFor({ ...matchA, halfDurationMs: 40 * MINUTE_MS }, null, null);
  assert.equal(commitVerifiedAssignment(box.assignments, other, installation).reason, "conflict");
  assert.equal(box.assignments.files[assignmentFileName(matchA.matchId)], canonical);
  const opened = openAssignedPreGame(box.deps(matchA.matchId));
  assert.equal(opened.view.halfDurationMs, 45 * MINUTE_MS);
  assert.equal(opened.view.participantsSupplied, false);
});

test("corruption and an incompatible history on A leave B and C open", () => {
  const box = world([matchA, matchB, matchC]);
  [matchA, matchB, matchC].forEach((doc) => {
    commitVerifiedAssignment(box.assignments, envelopeFor(doc, null, null), installation);
  });
  box.assignments.files[assignmentFileName(matchA.matchId)] = "{not-json";
  box.history["forref_watch_controlled_utc_score_declaration_v1." + matchC.matchId + ".txt"] = "present";
  const before = box.history["forref_watch_controlled_utc_score_declaration_v1." + matchC.matchId + ".txt"];
  assert.equal(openAssignedPreGame(box.deps(matchA.matchId)).reason, "assignment-corrupt");
  assert.equal(openAssignedPreGame(box.deps(matchB.matchId)).ok, true);
  assert.equal(openAssignedPreGame(box.deps(matchC.matchId)).reason, "incompatible-history");
  assert.equal(box.history["forref_watch_controlled_utc_score_declaration_v1." + matchC.matchId + ".txt"], before);
  assert.equal(openAssignedPreGame(box.deps(matchB.matchId)).view.homeName, "East");
});

test("a missing v2 assignment is not opened as a historical v1 configuration", () => {
  const box = world([matchA]);
  const missing = openAssignedPreGame(box.deps(matchA.matchId));
  assert.equal(missing.ok, false);
  assert.equal(missing.reason, "historical-v1");
  const hash = sha256Hex(canonicalWatchProvisionV1(matchA));
  const shifted = envelopeFor({ ...matchA, principalId: "principal-other" }, [{ participantId: "p-1", teamId: matchA.homeTeamId, name: null }], null);
  box.assignments.files[assignmentFileName(matchA.matchId)] = shifted;
  const conflict = openAssignedPreGame(box.deps(matchA.matchId));
  assert.equal(conflict.reason, "conflict");
  assert.equal(sha256Hex(canonicalWatchProvisionV1(matchA)), hash);
  assert.equal(box.provisions[transferRootName(matchA.matchId)].root, canonicalWatchProvisionV1(matchA));
});

test("actual sporting filenames block only that match and stay byte-for-byte", () => {
  const box = world([matchA, matchB]);
  [matchA, matchB].forEach((doc) => {
    commitVerifiedAssignment(box.assignments, envelopeFor(doc, null, null), installation);
  });
  const journal = historicalTargets(matchA.matchId).scoped.filter((name) => name.endsWith(".journal"))[0];
  const witness = historicalTargets(matchA.matchId).scoped.filter((name) => name.endsWith(".witness"))[0];
  const ledger = historicalTargets(matchA.matchId).scoped.filter((name) => name.endsWith(".ledger"))[0];
  box.history[journal] = "present";
  box.history[witness] = "present";
  box.history[ledger] = "present";
  const before = box.history[journal];
  assert.equal(openAssignedPreGame(box.deps(matchA.matchId)).reason, "incompatible-history");
  assert.equal(openAssignedPreGame(box.deps(matchB.matchId)).ok, true);
  assert.equal(box.history[journal], before);
  delete box.history[journal];
  delete box.history[witness];
  delete box.history[ledger];
  box.history[historicalTargets(matchA.matchId).global[0]] = "unreadable";
  assert.equal(openAssignedPreGame(box.deps(matchB.matchId)).reason, "history-unreadable");
  assert.equal(box.history[historicalTargets(matchA.matchId).global[0]], "unreadable");
});

test("changed participants are refused while the v1 hash and digest stay", () => {
  const box = world([matchA, matchB, matchC]);
  const original = envelopeFor(matchA, [], null);
  assert.equal(commitVerifiedAssignment(box.assignments, original, installation).reason, "committed");
  [matchB, matchC].forEach((doc) => {
    assert.equal(commitVerifiedAssignment(box.assignments, envelopeFor(doc, [], null), installation).reason, "committed");
  });
  const digestName = assignmentDigestName(matchA.matchId);
  const digest = box.assignments.files[digestName];
  const v1 = box.provisions[transferRootName(matchA.matchId)].root;
  const v1Hash = sha256Hex(v1);
  const changed = envelopeFor(matchA, [{ participantId: "p-9", teamId: matchA.homeTeamId, name: "Nine" }], {
    rulesetId: "ifab",
    additionalPlayingPhase: "UNRESOLVED",
    penaltyShootOutAfterMatchEnd: false,
  });
  box.assignments.files[assignmentFileName(matchA.matchId)] = changed;
  const refused = openAssignedPreGame(box.deps(matchA.matchId));
  assert.equal(refused.ok, false);
  assert.equal(refused.reason, "conflict");
  assert.equal(box.assignments.files[digestName], digest);
  assert.equal(box.provisions[transferRootName(matchA.matchId)].root, v1);
  assert.equal(sha256Hex(v1), v1Hash);
  assert.equal(openAssignedPreGame(box.deps(matchB.matchId)).view.halfDurationMs, 35 * MINUTE_MS);
  assert.equal(openAssignedPreGame(box.deps(matchC.matchId)).view.halfDurationMs, 30 * MINUTE_MS);
});

test("ledger-only and frontier-only history is detected and left untouched", () => {
  const box = world([matchA, matchB]);
  [matchA, matchB].forEach((doc) => {
    commitVerifiedAssignment(box.assignments, envelopeFor(doc, [], null), installation);
  });
  const names = historicalTargets(matchA.matchId).scoped;
  const utcLedger = "forref_watch_controlled_utc_score_v1." + matchA.matchId + ".ledger";
  const startFrontier = "forref_watch_controlled_start_v1." + matchA.matchId + ".frontier";
  const memoryLedger = "forref_watch_controlled_match_memory_v1." + matchA.matchId + ".ledger";
  const experimentalFrontier = "forref_watch_controlled_match_v1." + matchA.matchId + ".frontier";
  assert.equal(names.includes(utcLedger), true);
  assert.equal(names.includes(startFrontier), true);
  assert.equal(names.includes(memoryLedger), true);
  assert.equal(names.includes(experimentalFrontier), true);
  box.history[utcLedger] = "present";
  assert.equal(openAssignedPreGame(box.deps(matchA.matchId)).reason, "incompatible-history");
  assert.equal(openAssignedPreGame(box.deps(matchB.matchId)).ok, true);
  box.history[utcLedger] = "not-a-ledger\n";
  const files = { ["data://" + utcLedger]: "not-a-ledger\n", ["data://" + startFrontier]: "" };
  const fs = {
    readFileSync({ path }) {
      if (!Object.prototype.hasOwnProperty.call(files, path)) {
        throw new Error("ENOENT: " + path);
      }
      return files[path];
    },
    statSync({ path }) {
      if (!Object.prototype.hasOwnProperty.call(files, path)) throw new Error("ENOENT: " + path);
      return { size: files[path].length };
    },
  };
  assert.equal(probeHistoricalFile(fs, utcLedger).status, "corrupt");
  assert.equal(probeHistoricalFile(fs, startFrontier).status, "empty");
  assert.equal(probeHistoricalFile(fs, memoryLedger).status, "absent");
  files["data://" + utcLedger] = "not-a-ledger\n";
  assert.equal(files["data://" + utcLedger], "not-a-ledger\n");
  const unreadable = {
    readFileSync() { throw new Error("EIO"); },
    statSync() { throw new Error("EIO"); },
  };
  assert.equal(probeHistoricalFile(unreadable, utcLedger).status, "unreadable");
});

test("an interrupted assignment write retries the same canonical", () => {
  const files = {};
  let fail = true;
  const store = {
    read(name) {
      if (!Object.prototype.hasOwnProperty.call(files, name)) return { status: "absent", text: "" };
      return { status: "ok", text: files[name] };
    },
    write(name, text) {
      if (fail) return { ok: false };
      files[name] = text;
      return { ok: true };
    },
  };
  const canonical = envelopeFor(matchA, null, null);
  assert.equal(commitVerifiedAssignment(store, canonical, installation).reason, "assignment-readback");
  assert.equal(Object.prototype.hasOwnProperty.call(files, assignmentFileName(matchA.matchId)), false);
  fail = false;
  assert.equal(commitVerifiedAssignment(store, canonical, installation).reason, "committed");
  assert.equal(files[assignmentFileName(matchA.matchId)], canonical);
  assert.equal(commitVerifiedAssignment(store, canonical, installation).reason, "replay");
  assert.equal(files[assignmentFileName(matchA.matchId)], canonical);
});
