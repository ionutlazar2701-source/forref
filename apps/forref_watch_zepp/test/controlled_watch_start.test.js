import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

import { openControlledWatchStart } from "../utils/controlled_watch_start.js";
import { matchA, matchB, matchC } from "./fixtures/controlled_memory_fixture.js";
import { startFixture } from "./fixtures/controlled_start_fixture.js";

function harness(t, match = matchA) {
  const dir = mkdtempSync(join(tmpdir(), "forref-start-"));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const { deps, declaration } = startFixture(dir, match);
  return {
    dir, deps, declaration,
    path: (suffix) => join(dir, "forref_watch_controlled_start_v1." + match.matchId + "." + suffix),
    open(patch) { return openControlledWatchStart({ ...deps, ...patch }); },
  };
}

function fault(fs, suffix, index, mode) {
  const { openSync, writeSync, closeSync } = fs;
  let opens = 0;
  let targetFd;
  return {
    ...fs,
    openSync(request) {
      const match = request.path.endsWith(suffix) && ++opens === index;
      if (match && mode === "before") throw Object.assign(new Error("interrupted"), { code: "EIO" });
      const fd = openSync(request);
      targetFd = match ? fd : undefined;
      return fd;
    },
    writeSync(request) {
      return writeSync(request.fd === targetFd && mode === "torn"
        ? { ...request, buffer: request.buffer.slice(0, 9) } : request);
    },
    closeSync(request) {
      const result = closeSync(request);
      return request.fd === targetFd && mode === "lost" ? -1 : result;
    },
  };
}

function verify(result, match, declaration) {
  assert.ok(["VerifiedStart", "ValidReplay"].includes(result.status), result.reason);
  assert.deepEqual(result.attachment.anchor, {
    ...declaration.anchor, evidenceId: result.attachment.anchor.evidenceId,
  });
  assert.equal(result.attachment.matchId, match.matchId);
  assert.equal(result.attachment.contentHash, declaration.contentHash);
  assert.equal(result.attachment.writerDeviceId, match.writerDeviceId);
  assert.equal(result.attachment.principalId, match.principalId);
  assert.equal(result.attachment.generation, 1);
  assert.equal(result.attachment.periodIndex, 1);
  assert.equal(result.attachment.halfDurationMs, match.halfDurationMs);
  assert.equal(result.attachment.continuity, "unassessed");
  assert.equal(result.attachment.temporalTrust, "controlled-declaration-verified");
  assert.equal(result.officialFirstHalfAuthorized, false);
  assert.equal(result.captureStorageCertified, false);
  assert.equal(result.authoritativeCaptureAdmitted, false);
  assert.equal(result.receiptCount, 2);
  assert.equal(result.recordsVerified, 2);
  assert.equal(result.score.kind, "KnownScore");
  assert.deepEqual({ ...result.score.goalsByTeam }, { [match.homeTeamId]: 0, [match.awayTeamId]: 0 });
}

function withheld(result) {
  assert.equal(result.officialFirstHalfAuthorized, false);
  assert.equal(result.attachment, null);
  assert.deepEqual(result.score, { kind: "ScoreUnavailable" });
}

test("45/35/30 fixtures retain canonical identity and replay one causal start pair", (t) => {
  for (const match of [matchA, matchB, matchC]) {
    const box = harness(t, match);
    const port = box.open();
    assert.equal(port.read().status, "NotStarted");
    withheld(port.read());
    const verified = port.commitKickOff(box.declaration);
    verify(verified, match, box.declaration);
    const replay = box.open().commitKickOff(box.declaration);
    assert.equal(replay.status, "ValidReplay");
    assert.deepEqual(replay.attachment, verified.attachment);
    const entries = readFileSync(box.path("journal"), "utf8").trimEnd().split("\n").map(JSON.parse);
    if (match === matchA) {
      const fixture = JSON.parse(readFileSync(new URL("./fixtures/controlled_start_pair.json", import.meta.url), "utf8"));
      assert.deepEqual({ entries, attachment: verified.attachment, score: { ...verified.score, goalsByTeam: {
        ...verified.score.goalsByTeam,
      } } }, fixture);
    }
    assert.equal(entries.length, 2);
    assert.deepEqual(entries[1].record.relationships, [{ kind: "CAUSAL", targetRecordId: entries[0].record.recordId }]);
    assert.deepEqual(entries[1].record.temporalContext.evidenceIds, [verified.attachment.anchor.evidenceId]);
    assert.equal(port.commitKickOff({ ...box.declaration, intentId: "different" }).reason, "declaration-conflict");
    const wrong = startFixture(box.dir, match === matchA ? matchB : matchA);
    assert.equal(openControlledWatchStart(wrong.deps).commitKickOff(box.declaration).status, "Refused");
  }
});

for (const [file, index, mode, canRecover] of [
  ["ledger", 1, "before", true],
  ["ledger", 1, "torn", false],
  ["frontier", 1, "lost", true],
  ["journal", 1, "before", true],
  ["journal", 1, "torn", false],
  ["witness", 1, "before", true],
  ["journal", 2, "before", true],
  ["journal", 2, "torn", false],
  ["witness", 2, "before", true],
  ["witness", 2, "torn", false],
  ["ledger", 2, "before", true],
  ["ledger", 3, "before", true],
  ["frontier", 3, "lost", true],
]) {
  test(file + " write " + index + " " + mode + " preserves original identity and evidence", (t) => {
    const box = harness(t);
    const result = box.open({ fs: fault(box.deps.fs, "." + file, index, mode) }).commitKickOff(box.declaration);
    assert.equal(result.status, "OutcomeUnknown");
    withheld(result);
    const restarted = box.open();
    if (file === "journal" && mode === "before" && index === 2) {
      assert.equal(restarted.read().status, "IncompleteStart");
      assert.equal(restarted.read().recordsVerified, 1);
      withheld(restarted.read());
    }
    const before = restarted.read();
    const recovery = before.status === "NotStarted" ? restarted.commitKickOff(box.declaration) : restarted.recover();
    if (canRecover) {
      verify(recovery, matchA, box.declaration);
      verify(restarted.commitKickOff(box.declaration), matchA, box.declaration);
      assert.equal(readFileSync(box.path("journal"), "utf8").trimEnd().split("\n").length, 2);
    } else {
      assert.equal(recovery.status, "OutcomeUnknown");
      withheld(recovery);
    }
  });
}

test("rewritten anchor, missing evidence and readable sporting rollback cannot publish", (t) => {
  const box = harness(t);
  const interrupted = box.open({ fs: fault(box.deps.fs, ".journal", 2, "before") });
  withheld(interrupted.commitKickOff(box.declaration));
  const port = box.open();
  const afterFirst = [readFileSync(box.path("journal")), readFileSync(box.path("witness"))];
  assert.equal(port.commitKickOff({
    ...box.declaration, anchor: { ...box.declaration.anchor, monotonicElapsedMs: 999_999 },
  }).reason, "declaration-conflict");
  verify(port.recover(), matchA, box.declaration);
  const firstLedger = readFileSync(box.path("ledger"), "utf8");
  writeFileSync(box.path("ledger"), firstLedger.replace("fixture-boot-1", "fixture-boot-2"));
  withheld(port.read());
  writeFileSync(box.path("ledger"), firstLedger);
  writeFileSync(box.path("journal"), afterFirst[0]);
  writeFileSync(box.path("witness"), afterFirst[1]);
  assert.equal(port.read().reason, "start-frontier-mismatch");
  withheld(port.recover());
  rmSync(box.path("ledger"));
  withheld(port.recover());
});

test("missing and foreign declaration evidence leaves all files absent", (t) => {
  const box = harness(t);
  for (const declaration of [
    { ...box.declaration, anchor: null },
    { ...box.declaration, anchor: { ...box.declaration.anchor, monotonicElapsedMs: -1 } },
    { ...box.declaration, contentHash: "other-hash" },
  ]) assert.equal(box.open().commitKickOff(declaration).status, "Refused");
  assert.equal(box.open({ exclusiveWriter: false }).commitKickOff(box.declaration).status, "Refused");
  assert.deepEqual(readdirSync(box.dir), []);
});

test("read-back failure after complete period keeps the same original anchor on fresh process recovery", (t) => {
  const box = harness(t);
  const fs = box.deps.fs;
  let reads = 0;
  const faulted = {
    ...fs,
    readFileSync(request) {
      const text = fs.readFileSync(request);
      if (request.path.endsWith(".witness") && text.length === 130 && ++reads === 2) {
        throw Object.assign(new Error("read-back lost"), { code: "EIO" });
      }
      return text;
    },
  };
  withheld(box.open({ fs: faulted }).commitKickOff(box.declaration));
  const runtime = new URL("../utils/controlled_watch_start.js", import.meta.url).href;
  const fixture = new URL("./fixtures/controlled_start_fixture.js", import.meta.url).href;
  const child = spawnSync(process.execPath, ["--input-type=module", "-e", `
    import { openControlledWatchStart } from ${JSON.stringify(runtime)};
    import { startFixture } from ${JSON.stringify(fixture)};
    const { deps } = startFixture(process.argv[1]);
    process.stdout.write(JSON.stringify(openControlledWatchStart(deps).recover()));
  `, box.dir], { encoding: "utf8" });
  assert.equal(child.status, 0, child.stderr);
  verify(JSON.parse(child.stdout), matchA, box.declaration);
});


test("one process owner refuses a competing start while the intent write is in flight", (t) => {
  const box = harness(t);
  const original = box.deps.fs;
  const rival = box.open();
  let competing;
  const fs = {
    ...original,
    openSync(request) {
      competing ??= rival.commitKickOff({ ...box.declaration, intentId: "rival" });
      return original.openSync(request);
    },
  };
  verify(box.open({ fs }).commitKickOff(box.declaration), matchA, box.declaration);
  assert.equal(competing.reason, "writer-busy");
  assert.equal(readFileSync(box.path("journal"), "utf8").trimEnd().split("\n").length, 2);
});

test("complete rollback of every experimental file has no independent local witness", (t) => {
  const box = harness(t);
  const started = box.open().commitKickOff(box.declaration);
  verify(started, matchA, box.declaration);
  for (const name of readdirSync(box.dir)) rmSync(join(box.dir, name));
  const reopened = box.open().read();
  assert.equal(reopened.status, "NotStarted");
  withheld(reopened);
  // A production store must defeat this case before official acknowledgement.
});
