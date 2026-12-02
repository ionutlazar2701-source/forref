import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { commitVerified } from "../utils/match_registry.js";
import { transferAdmissionName, transferRootName } from "../utils/match_registry.js";
import { resolveSelectedMatch } from "../utils/selected_match.js";
import { createMemoryTextStore } from "../utils/provision_transport.js";
import {
  canonicalWatchProvisionV1,
  createMemoryProvisionStore,
  stageMarker,
} from "../utils/watch_provision.js";
import { sha256Hex } from "../utils/sha256_hex.js";

const installation = "22222222-2222-4222-8222-222222222222";
const otherInstallation = "33333333-3333-4333-8333-333333333333";
const MINUTE_MS = 60 * 1000;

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

function arm(store) {
  store.write = () => {
    store.leaked = true;
    return { status: "ok", text: "" };
  };
  store.writeRoot = () => {
    store.leaked = true;
    return { status: "ok", text: "" };
  };
  store.writeAdmission = () => {
    store.leaked = true;
    return { status: "ok", text: "" };
  };
}

function registryFrom(docs) {
  const store = createMemoryTextStore();
  docs.forEach((doc) => {
    const saved = commitVerified(store, {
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
    });
    assert.equal(saved.ok, true);
  });
  arm(store);
  return store;
}

function provisionFor(doc, admissionState) {
  const store = createMemoryProvisionStore();
  const canonical = canonicalWatchProvisionV1(doc);
  store.root = canonical;
  store.admission = stageMarker(sha256Hex(canonical), admissionState || "WATCH_CONFIG_VERIFIED");
  arm(store);
  return store;
}

function harness(docs, extras) {
  const provisions = {};
  const opened = [];
  docs.forEach((doc) => {
    provisions[transferRootName(doc.matchId)] = provisionFor(doc);
  });
  const extra = extras || {};
  Object.keys(extra).forEach((name) => {
    provisions[name] = extra[name];
    arm(provisions[name]);
  });
  const registry = registryFrom(docs);
  const installationStore = createMemoryTextStore();
  installationStore.write(installation);
  arm(installationStore);
  return {
    opened: opened,
    provisions: provisions,
    registry: registry,
    installation: installationStore,
    stores() {
      return [registry, installationStore].concat(Object.keys(provisions).map((name) => provisions[name]));
    },
    resolve(matchId, patch) {
      const deps = {
        matchId: matchId,
        registry: registry,
        installation: installationStore,
        openProvision(rootName, admissionName) {
          opened.push(rootName + "|" + admissionName);
          if (admissionName !== transferAdmissionName(matchId)) return null;
          return provisions[rootName] || null;
        },
      };
      if (patch) patch(deps, provisions);
      return resolveSelectedMatch(deps);
    },
  };
}

function assertNoLeak(box) {
  box.stores().forEach((store) => assert.equal(store.leaked, undefined));
}

test("the resolver module does not reach a writer, a clock fallback, or installation minting", () => {
  const source = readFileSync(new URL("../utils/selected_match.js", import.meta.url), "utf8");
  ["positiveLimit", "REGULATION_HALF_MS", "loadInstallationId", "resolveInstallation", "commitVerified", "writeRoot", "writeAdmission", "performIntent", "match_clock", ".activate(", ".write("].forEach((token) => {
    assert.equal(source.includes(token), false, token);
  });
});

test("matches A, B, and C resolve to their own canonical halves", () => {
  const box = harness([matchA, matchB, matchC]);
  const a = box.resolve(matchA.matchId);
  const b = box.resolve(matchB.matchId);
  const c = box.resolve(matchC.matchId);
  assert.equal(a.ok, true);
  assert.equal(b.ok, true);
  assert.equal(c.ok, true);
  assert.equal(a.context.halfDurationMs, 45 * MINUTE_MS);
  assert.equal(b.context.halfDurationMs, 35 * MINUTE_MS);
  assert.equal(c.context.halfDurationMs, 30 * MINUTE_MS);
  assert.equal(a.context.homeName, "North");
  assert.equal(b.context.homeName, "East");
  assert.equal(c.context.homeName, "Red");
  assert.equal(a.context.principalId, "principal-a");
  assert.equal(b.context.principalId, "principal-b");
  assert.equal(c.context.principalId, "principal-c");
  assert.equal(a.context.contentHash, hashOf(matchA));
  assert.equal(b.context.contentHash, hashOf(matchB));
  assert.equal(c.context.contentHash, hashOf(matchC));
  assert.equal(a.context.writerDeviceId, installation);
  assert.equal(a.context.generation, 1);
  assert.equal(a.context.admissionState, "WATCH_CONFIG_VERIFIED");
  assert.equal(a.context.rootName, transferRootName(matchA.matchId));
  assert.notEqual(a.context.contentHash, b.context.contentHash);
  assert.equal(Object.isFrozen(a), true);
  assert.equal(Object.isFrozen(a.context), true);
  assert.throws(() => {
    a.context.halfDurationMs = 45 * MINUTE_MS;
  });
  assertNoLeak(box);
});

test("selecting B after C is stored still resolves B", () => {
  const box = harness([matchA, matchB, matchC]);
  const c = box.resolve(matchC.matchId);
  const b = box.resolve(matchB.matchId);
  assert.equal(c.context.halfDurationMs, 30 * MINUTE_MS);
  assert.equal(b.context.matchId, matchB.matchId);
  assert.equal(b.context.halfDurationMs, 35 * MINUTE_MS);
  assert.equal(b.context.awayName, "West");
  assert.equal(box.opened.includes(transferRootName(matchB.matchId) + "|" + transferAdmissionName(matchB.matchId)), true);
  assert.equal(box.opened.includes("forref_watch_provision_v1.root|forref_watch_provision_v1.admission"), false);
  assertNoLeak(box);
});

test("reloading the stored text resolves the same context", () => {
  const box = harness([matchA, matchB, matchC]);
  const first = box.resolve(matchB.matchId);
  const registry = createMemoryTextStore();
  registry.raw = box.registry.raw;
  arm(registry);
  const installed = createMemoryTextStore();
  installed.raw = installation;
  arm(installed);
  const copies = {};
  [matchA, matchB, matchC].forEach((doc) => {
    const name = transferRootName(doc.matchId);
    const copy = createMemoryProvisionStore();
    copy.root = box.provisions[name].root;
    copy.admission = box.provisions[name].admission;
    arm(copy);
    copies[name] = copy;
  });
  const second = resolveSelectedMatch({
    matchId: matchB.matchId,
    registry: registry,
    installation: installed,
    openProvision(rootName, admissionName) {
      if (admissionName !== transferAdmissionName(matchB.matchId)) return null;
      return copies[rootName] || null;
    },
  });
  assert.deepEqual(second, first);
  assert.equal(second.context.halfDurationMs, 35 * MINUTE_MS);
  assert.equal(registry.leaked, undefined);
  assert.equal(installed.leaked, undefined);
  assertNoLeak(box);
});

test("a missing match id resolves nothing else", () => {
  const box = harness([matchC]);
  const missing = box.resolve("");
  const unknown = box.resolve("bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb");
  assert.equal(missing.reason, "match-id");
  assert.equal(missing.context, null);
  assert.equal(unknown.reason, "not-in-registry");
  assert.equal(unknown.context, null);
  assert.equal(box.opened.length, 0);
  assertNoLeak(box);
});

test("a missing, unreadable, corrupt, or foreign root is refused", () => {
  const box = harness([matchA]);
  const rootName = transferRootName(matchA.matchId);
  box.provisions[rootName].root = null;
  box.provisions[rootName].admission = null;
  const missing = box.resolve(matchA.matchId);
  assert.equal(missing.reason, "root-missing");
  assert.equal(missing.context, null);

  box.provisions[rootName].root = canonicalWatchProvisionV1(matchA);
  box.provisions[rootName].unverifiedRootRead = true;
  const unreadable = box.resolve(matchA.matchId);
  assert.equal(unreadable.reason, "root-unreadable");

  box.provisions[rootName].unverifiedRootRead = false;
  box.provisions[rootName].root = "{";
  const corrupt = box.resolve(matchA.matchId);
  assert.equal(corrupt.reason, "corrupt-root");

  box.provisions[rootName].root = canonicalWatchProvisionV1(matchB);
  box.provisions[rootName].admission = stageMarker(hashOf(matchB), "WATCH_CONFIG_VERIFIED");
  const foreign = box.resolve(matchA.matchId);
  assert.equal(foreign.reason, "match-id");
  assert.equal(foreign.context, null);
  assertNoLeak(box);
});

test("invalid admission evidence is refused", () => {
  const box = harness([matchA]);
  const store = box.provisions[transferRootName(matchA.matchId)];
  store.admission = null;
  assert.equal(box.resolve(matchA.matchId).reason, "admission-missing");

  store.admission = "v=1\nhash=" + hashOf(matchA) + "\nstate=WATCH_CONFIG_VERIFIED";
  assert.equal(box.resolve(matchA.matchId).reason, "admission-invalid");

  store.admission = stageMarker("ab".repeat(32), "WATCH_CONFIG_VERIFIED");
  assert.equal(box.resolve(matchA.matchId).reason, "admission-invalid");

  store.admission = stageMarker(hashOf(matchA), "WATCH_ACTIVATED");
  const activated = box.resolve(matchA.matchId);
  assert.equal(activated.ok, true);
  assert.equal(activated.context.admissionState, "WATCH_ACTIVATED");
  assert.equal(activated.context.matchId, matchA.matchId);
  assert.equal(activated.context.contentHash, hashOf(matchA));
  assert.equal(activated.context.writerDeviceId, installation);
  assert.equal(activated.context.principalId, "principal-a");
  assert.equal(activated.context.generation, 1);
  assert.equal(activated.context.halfDurationMs, 45 * MINUTE_MS);

  store.admission = stageMarker("ab".repeat(32), "WATCH_ACTIVATED");
  const markerOnly = box.resolve(matchA.matchId);
  assert.equal(markerOnly.ok, false);
  assert.equal(markerOnly.context, null);

  store.unverifiedRootRead = false;
  store.readAdmission = () => ({ status: "unverified" });
  store.admission = stageMarker(hashOf(matchA), "WATCH_CONFIG_VERIFIED");
  assert.equal(box.resolve(matchA.matchId).reason, "admission-unreadable");
  assertNoLeak(box);
});

test("conflicting hash, writer, installation, and generation are refused", () => {
  const box = harness([matchA, matchB]);
  const store = box.provisions[transferRootName(matchA.matchId)];
  const other = Object.assign({}, matchA, { halfDurationMs: 30 * MINUTE_MS });
  store.root = canonicalWatchProvisionV1(other);
  store.admission = stageMarker(hashOf(other), "WATCH_CONFIG_VERIFIED");
  const hash = box.resolve(matchA.matchId);
  assert.equal(hash.reason, "hash");
  assert.equal(hash.context, null);

  store.root = canonicalWatchProvisionV1(matchA);
  store.admission = stageMarker(hashOf(matchA), "WATCH_CONFIG_VERIFIED");
  const moved = Object.assign({}, matchA, { writerDeviceId: otherInstallation });
  store.root = canonicalWatchProvisionV1(moved);
  store.admission = stageMarker(hashOf(moved), "WATCH_CONFIG_VERIFIED");
  assert.equal(box.resolve(matchA.matchId).reason, "installation-identity");

  const registryWriter = JSON.parse(box.registry.raw);
  registryWriter.matches[0].writerDeviceId = otherInstallation;
  box.registry.raw = JSON.stringify(registryWriter);
  store.root = canonicalWatchProvisionV1(matchA);
  store.admission = stageMarker(hashOf(matchA), "WATCH_CONFIG_VERIFIED");
  assert.equal(box.resolve(matchA.matchId).reason, "writer");

  const generated = JSON.parse(canonicalWatchProvisionV1(matchB));
  generated.authority.generation = 2;
  store.root = canonicalWatchProvisionV1(matchA);
  const rootB = box.provisions[transferRootName(matchB.matchId)];
  rootB.root = JSON.stringify(generated);
  rootB.admission = stageMarker(hashOf(matchB), "WATCH_CONFIG_VERIFIED");
  const generation = box.resolve(matchB.matchId);
  assert.equal(generation.reason, "generation");
  assert.equal(generation.context, null);

  const row = JSON.parse(box.registry.raw);
  row.matches[1].generation = 2;
  box.registry.raw = JSON.stringify(row);
  rootB.root = canonicalWatchProvisionV1(matchB);
  rootB.admission = stageMarker(hashOf(matchB), "WATCH_CONFIG_VERIFIED");
  assert.equal(box.resolve(matchB.matchId).reason, "registry-corrupt");
  assertNoLeak(box);
});

test("duplicate and ambiguous registry entries are refused", () => {
  const box = harness([matchA, matchB]);
  const body = JSON.parse(box.registry.raw);
  body.matches.push(Object.assign({}, body.matches[0]));
  box.registry.raw = JSON.stringify(body);
  const duplicate = box.resolve(matchA.matchId);
  assert.equal(duplicate.reason, "registry-ambiguous");
  assert.equal(duplicate.context, null);

  const again = harness([matchA, matchB, matchC]);
  const rows = JSON.parse(again.registry.raw);
  rows.matches.push(Object.assign({}, rows.matches[1]));
  again.registry.raw = JSON.stringify(rows);
  const ambiguous = again.resolve(matchA.matchId);
  assert.equal(ambiguous.reason, "registry-ambiguous");
  assert.equal(again.opened.length, 0);

  const hashed = harness([matchA, matchB]);
  const shared = JSON.parse(hashed.registry.raw);
  shared.matches[1].contentHash = shared.matches[0].contentHash;
  hashed.registry.raw = JSON.stringify(shared);
  assert.equal(hashed.resolve(matchB.matchId).reason, "registry-ambiguous");
  assertNoLeak(box);
  assertNoLeak(again);
  assertNoLeak(hashed);
});

test("an invalid half duration stays unresolved", () => {
  const box = harness([matchA]);
  const store = box.provisions[transferRootName(matchA.matchId)];
  const broken = JSON.parse(canonicalWatchProvisionV1(matchA));
  broken.clock.halfDurationMs = 0;
  store.root = JSON.stringify(broken);
  const zero = box.resolve(matchA.matchId);
  assert.equal(zero.reason, "half-duration");
  assert.equal(zero.context, null);

  delete broken.clock.halfDurationMs;
  store.root = JSON.stringify(broken);
  assert.equal(box.resolve(matchA.matchId).reason, "corrupt-root");

  const drifted = Object.assign({}, matchA, { halfDurationMs: 30 * MINUTE_MS });
  store.root = canonicalWatchProvisionV1(drifted);
  store.admission = stageMarker(hashOf(drifted), "WATCH_CONFIG_VERIFIED");
  const mismatch = box.resolve(matchA.matchId);
  assert.equal(mismatch.reason, "hash");
  assert.equal(mismatch.context, null);
  assertNoLeak(box);
});

test("a registry duration that differs from the canonical document is refused", () => {
  const box = harness([matchB]);
  const body = JSON.parse(box.registry.raw);
  body.matches[0].halfDurationMs = 45 * MINUTE_MS;
  body.matches[0].contentHash = hashOf(matchB);
  box.registry.raw = JSON.stringify(body);
  const result = box.resolve(matchB.matchId);
  assert.equal(result.reason, "half-duration");
  assert.equal(result.context, null);
  assertNoLeak(box);
});

test("team identity, team name, and principal failures are refused", () => {
  const box = harness([matchA]);
  const store = box.provisions[transferRootName(matchA.matchId)];
  const renamed = Object.assign({}, matchA, { homeName: "Other" });
  store.root = canonicalWatchProvisionV1(renamed);
  store.admission = stageMarker(hashOf(renamed), "WATCH_CONFIG_VERIFIED");
  const body = JSON.parse(box.registry.raw);
  body.matches[0].contentHash = hashOf(renamed);
  box.registry.raw = JSON.stringify(body);
  assert.equal(box.resolve(matchA.matchId).reason, "team-name");

  const reidentified = Object.assign({}, matchA, { awayTeamId: "team-a-other" });
  store.root = canonicalWatchProvisionV1(reidentified);
  store.admission = stageMarker(hashOf(reidentified), "WATCH_CONFIG_VERIFIED");
  body.matches[0].contentHash = hashOf(reidentified);
  box.registry.raw = JSON.stringify(body);
  assert.equal(box.resolve(matchA.matchId).reason, "team-id");

  const generic = JSON.parse(canonicalWatchProvisionV1(matchA));
  generic.teams.home.teamId = "HOME";
  store.root = JSON.stringify(generic);
  assert.equal(box.resolve(matchA.matchId).reason, "team-id");

  const unprincipled = JSON.parse(canonicalWatchProvisionV1(matchA));
  unprincipled.authority.principalId = "";
  store.root = JSON.stringify(unprincipled);
  assert.equal(box.resolve(matchA.matchId).reason, "principal");
  assertNoLeak(box);
});

test("a pairing fixture and an enrollment fixture are refused", () => {
  const pair = spec("dddddddd-dddd-4ddd-8ddd-dddddddddddd", "principal-pair", "forref-pair-home", "Pair Home", "forref-pair-away", "Pair Away", 45);
  const box = harness([pair, matchC]);
  const refused = box.resolve(pair.matchId);
  assert.equal(refused.reason, "fixture");
  assert.equal(refused.context, null);
  assert.equal(box.opened.length, 0);
  assert.equal(box.resolve(matchC.matchId).context.halfDurationMs, 30 * MINUTE_MS);

  const enroll = Object.assign({}, matchA, {
    principalId: "principal-enroll",
    homeTeamId: "forref-enroll-home",
    homeName: "Enroll Home",
    awayTeamId: "forref-enroll-away",
    awayName: "Enroll Away",
  });
  const hidden = harness([matchA]);
  const enrolledRoot = canonicalWatchProvisionV1(enroll);
  hidden.provisions[transferRootName(matchA.matchId)].root = enrolledRoot;
  hidden.provisions[transferRootName(matchA.matchId)].admission = stageMarker(hashOf(enroll), "WATCH_CONFIG_VERIFIED");
  assert.equal(hidden.resolve(matchA.matchId).reason, "fixture");
  assertNoLeak(box);
  assertNoLeak(hidden);
});

test("registry corruption and an unreadable installation are refused", () => {
  const box = harness([matchA]);
  box.registry.raw = "{";
  assert.equal(box.resolve(matchA.matchId).reason, "registry-corrupt");
  box.registry.failRead = true;
  assert.equal(box.resolve(matchA.matchId).reason, "registry-unreadable");
  box.registry.failRead = false;
  box.registry.raw = JSON.stringify({ v: 1, matches: [] });
  assert.equal(box.resolve(matchA.matchId).reason, "not-in-registry");

  const fresh = harness([matchB]);
  fresh.installation.raw = "not-a-uuid";
  assert.equal(fresh.resolve(matchB.matchId).reason, "installation-corrupt");
  fresh.installation.raw = "";
  assert.equal(fresh.resolve(matchB.matchId).reason, "installation-missing");
  fresh.installation.failRead = true;
  assert.equal(fresh.resolve(matchB.matchId).reason, "installation-unreadable");
  assertNoLeak(box);
  assertNoLeak(fresh);
});

test("a throwing or malformed installation read is refused without a write", () => {
  const kept = installation;
  function refused(read) {
    const box = harness([matchA, matchB]);
    const before = box.installation.raw;
    box.installation.read = read;
    const result = box.resolve(matchA.matchId);
    assert.equal(result.ok, false);
    assert.equal(result.reason, "installation-unreadable");
    assert.equal(result.context, null);
    assert.equal(box.opened.length, 0);
    assert.equal(box.installation.raw, before);
    assert.equal(before, kept);
    assertNoLeak(box);
    return result;
  }
  refused(() => {
    throw new Error("adapter");
  });
  refused(() => null);
  refused(() => 45);
  refused(() => ({ status: "ok", text: 45 * 60 * 1000 }));
  refused(() => ({
    status: "ok",
    get text() {
      throw new Error("torn");
    },
  }));
});

test("resolution leaves a historical root unread and unwritten", () => {
  const historical = createMemoryProvisionStore();
  historical.root = canonicalWatchProvisionV1(matchA);
  historical.admission = stageMarker(hashOf(matchA), "WATCH_CONFIG_VERIFIED");
  const box = harness([matchB, matchC], { "forref_watch_provision_v1.root": historical });
  const resolved = box.resolve(matchB.matchId);
  assert.equal(resolved.ok, true);
  assert.equal(resolved.context.halfDurationMs, 35 * MINUTE_MS);
  assert.equal(box.opened.some((name) => name.indexOf("forref_watch_provision_v1") >= 0), false);
  assert.equal(historical.root, canonicalWatchProvisionV1(matchA));
  assertNoLeak(box);
});
