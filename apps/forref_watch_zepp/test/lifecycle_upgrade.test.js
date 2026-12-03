import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { durablePath } from "../utils/installation_continuity.js";
import { LIFECYCLE_OWNER_FILE, lifecycleFileName, openActivatedLifecycle, resetMatchLifecycleForTests } from "../utils/match_lifecycle.js";
import { commitVerified, transferRootName } from "../utils/match_registry.js";
import { createMemoryTextStore } from "../utils/provision_transport.js";
import { sha256Hex } from "../utils/sha256_hex.js";
import { canonicalWatchProvisionV1, createMemoryProvisionStore, stageMarker } from "../utils/watch_provision.js";

const fixture = JSON.parse(readFileSync(new URL("./fixtures/lifecycle_upgrade_039_040.json", import.meta.url), "utf8"));
const installation = "22222222-2222-4222-8222-222222222222";
const matchA = spec("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa", "principal-a", "team-a-home", "North", "team-a-away", "South", 45);
const matchB = spec("bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb", "principal-b", "team-b-home", "East", "team-b-away", "West", 35);

function spec(matchId, principalId, homeTeamId, homeName, awayTeamId, awayName, minutes) {
  return {
    matchId: matchId,
    principalId: principalId,
    writerDeviceId: installation,
    homeTeamId: homeTeamId,
    homeName: homeName,
    awayTeamId: awayTeamId,
    awayName: awayName,
    halfDurationMs: minutes * 60000,
    provisionVersion: 1,
  };
}

function hashOf(doc) {
  return sha256Hex(canonicalWatchProvisionV1(doc));
}

function zeppFs(seed, mode) {
  const files = Object.assign({}, seed || {});
  return {
    files: files,
    statSync({ path }) {
      if (!Object.prototype.hasOwnProperty.call(files, path)) return undefined;
      const value = files[path];
      if (value == null) return { size: 4 };
      if (typeof value === "string") return { size: Buffer.byteLength(value) };
      return { size: value.byteLength || value.length || 0 };
    },
    readFileSync({ path }) {
      if (!Object.prototype.hasOwnProperty.call(files, path)) return undefined;
      const value = files[path];
      if (value == null) return undefined;
      if (mode === "string") return value;
      const bytes = Buffer.from(String(value), "utf8");
      const buffer = new ArrayBuffer(bytes.byteLength);
      new Uint8Array(buffer).set(bytes);
      return buffer;
    },
    writeFileSync({ path, data }) {
      files[path] = String(data);
    },
  };
}

function world(fs) {
  const provisions = {};
  [matchA, matchB].forEach((doc) => {
    const store = createMemoryProvisionStore();
    const canonical = canonicalWatchProvisionV1(doc);
    store.root = canonical;
    store.admission = stageMarker(sha256Hex(canonical), "WATCH_ACTIVATED");
    provisions[transferRootName(doc.matchId)] = store;
  });
  const registry = createMemoryTextStore();
  [matchA, matchB].forEach((doc) => {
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
  return {
    fs: fs,
    input(match) {
      return {
        matchId: match.matchId,
        registry: registry,
        installation: installationStore,
        openProvision(rootName, admissionName) {
          if (admissionName !== rootName.replace(/\.root$/, ".admission")) return null;
          return provisions[rootName] || null;
        },
        fs: fs,
      };
    },
  };
}

function place(fs, saved) {
  fs.files[durablePath(lifecycleFileName(matchA.matchId))] = saved.life;
  fs.files[durablePath(LIFECYCLE_OWNER_FILE)] = saved.owner;
}

test("1.0.39 and 1.0.40 records reopen through the Zepp filesystem contract", () => {
  ["opened039", "running039", "opened040", "running040"].forEach((name) => {
    ["buffer", "string"].forEach((mode) => {
      resetMatchLifecycleForTests();
      const fs = zeppFs({}, mode);
      const box = world(fs);
      place(fs, fixture[name]);
      const before = fs.files[durablePath(lifecycleFileName(matchA.matchId))];
      const opened = openActivatedLifecycle(box.input(matchA));
      assert.equal(opened.ok, true, name + " " + mode + " " + opened.diagnostic);
      assert.equal(opened.view.phase, name.indexOf("running") === 0 ? "FIRST_HALF_RUNNING" : "READY");
      assert.equal(opened.view.officialMatchStarted, false);
      assert.equal(fs.files[durablePath(lifecycleFileName(matchA.matchId))], before);
      resetMatchLifecycleForTests();
      const hub = openActivatedLifecycle(box.input(matchA));
      assert.equal(hub.ok, true, "hub " + name);
      assert.equal(hub.view.phase, opened.view.phase);
    });
  });
});

test("an untouched activated match opens and historical evidence is not replaced", () => {
  resetMatchLifecycleForTests();
  const fs = zeppFs({}, "buffer");
  const box = world(fs);
  place(fs, fixture.running040);
  const before = fs.files[durablePath(lifecycleFileName(matchA.matchId))];
  const other = openActivatedLifecycle(box.input(matchB));
  assert.equal(other.reason, "lifecycle-held");
  assert.equal(fs.files[durablePath(lifecycleFileName(matchB.matchId))], undefined);
  assert.equal(fs.files[durablePath(lifecycleFileName(matchA.matchId))], before);

  resetMatchLifecycleForTests();
  const fresh = zeppFs({}, "buffer");
  const clean = world(fresh);
  const created = openActivatedLifecycle(clean.input(matchB));
  assert.equal(created.ok, true);
  assert.equal(created.view.phase, "READY");
  assert.equal(fresh.files[durablePath(lifecycleFileName(matchA.matchId))], undefined);
});

test("empty, failed, and contradictory lifecycle evidence is not overwritten", () => {
  resetMatchLifecycleForTests();
  const fs = zeppFs({}, "buffer");
  const box = world(fs);
  const life = durablePath(lifecycleFileName(matchA.matchId));
  const owner = durablePath(LIFECYCLE_OWNER_FILE);
  fs.files[owner] = matchA.matchId;
  fs.files[life] = "";
  const empty = openActivatedLifecycle(box.input(matchA));
  assert.equal(empty.diagnostic, "record-empty");
  assert.equal(fs.files[life], "");

  fs.files[life] = "not-json";
  const corrupt = openActivatedLifecycle(box.input(matchA));
  assert.equal(corrupt.diagnostic, "record-corrupt");
  assert.equal(fs.files[life], "not-json");

  fs.files[life] = null;
  const failed = openActivatedLifecycle(box.input(matchA));
  assert.equal(failed.diagnostic, "record-unreadable");
  assert.equal(fs.files[life], null);

  delete fs.files[life];
  const missing = openActivatedLifecycle(box.input(matchA));
  assert.equal(missing.diagnostic, "owner-without-record");
  assert.equal(fs.files[life], undefined);

  fs.files[life] = fixture.opened040.life.replace(fixture.opened040.life.slice(fixture.opened040.life.indexOf("95f53d4"), fixture.opened040.life.indexOf("95f53d4") + 64), "a".repeat(64));
  const kept = fs.files[life];
  const identity = openActivatedLifecycle(box.input(matchA));
  assert.equal(identity.diagnostic, "identity-contentHash");
  assert.equal(fs.files[life], kept);
});
