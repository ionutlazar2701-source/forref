import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

import { openControlledWatchMatchMemory } from "../utils/controlled_match_memory.js";
import { root, entries, matchA, matchB, matchC, binds, options } from "./fixtures/controlled_memory_fixture.js";

function harness(t) {
  const dir = mkdtempSync(join(tmpdir(), "forref-mce-"));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  return {
    dir, path: (suffix) => join(dir, "forref_watch_controlled_match_v1." + root.matchId + "." + suffix),
    open(patch = {}) { return openControlledWatchMatchMemory({ ...options(dir), ...patch }); },
  };
}

function matchEntry(index, match = matchA) {
  const entry = structuredClone(entries[index]);
  entry.record.matchId = match.matchId;
  entry.record.authorityContext.principalId = match.principalId;
  if (entry.record.payload.scoringTeamId) {
    entry.record.payload.scoringTeamId = index === 2 ? match.homeTeamId : match.awayTeamId;
  }
  return entry;
}

function known(result, match, home, away) {
  assert.equal(result.score.kind, "KnownScore");
  assert.deepEqual({ ...result.score.goalsByTeam }, { [match.homeTeamId]: home, [match.awayTeamId]: away });
}

function verified(result) {
  assert.equal(result.status, "local-record-verified", result.reason);
  assert.equal(result.captureStorageCertified, false);
  assert.equal(result.authoritativeCaptureAdmitted, false);
}

function unavailable(result) {
  assert.deepEqual(result.score, { kind: "ScoreUnavailable" });
}

function start(memory, match = matchA) {
  verified(memory.append(matchEntry(0, match)));
  verified(memory.append(matchEntry(1, match)));
}

test("A45 / B35 / C30 histories, replay, restart, and sealed score progression", (t) => {
  const box = harness(t);
  const a = box.open();
  const b = box.open({ matchId: matchB.matchId });
  const c = box.open({ matchId: matchC.matchId });
  unavailable(a.read());
  unavailable(b.read());
  unavailable(c.read());
  const first = a.append(entries[0]);
  verified(first);
  unavailable(first);
  assert.equal(a.append(entries[2]).reason, "sequence-gap");
  const second = a.append(entries[1]);
  verified(second);
  known(second, matchA, 0, 0);
  const home = a.append(entries[2]);
  verified(home);
  known(home, matchA, 1, 0);
  const away = a.append(entries[3]);
  verified(away);
  known(away, matchA, 1, 1);
  const replay = a.append(entries[2]);
  assert.equal(replay.status, "replay");
  known(replay, matchA, 1, 1);

  start(b, matchB);
  verified(b.append(matchEntry(2, matchB)));
  start(c, matchC);
  known(box.open().read(), matchA, 1, 1);
  known(box.open({ matchId: matchB.matchId }).read(), matchB, 1, 0);
  known(box.open({ matchId: matchC.matchId }).read(), matchC, 0, 0);
  assert.equal(readdirSync(box.dir).length, 6);
  assert.equal(b.append(entries[2]).reason, "cross-match");
  assert.equal(box.open({ matchId: undefined }).append(entries[0]).reason, "match-id");
  assert.equal(box.open({ controlled: false }).append(entries[0]).reason, "controlled-only");
});

test("disciplinary subjects, pathways and completed substitution round-trip without affecting score", (t) => {
  const box = harness(t);
  const port = box.open();
  for (const entry of entries) verified(port.append(entry));
  const recovered = box.open().read();
  assert.deepEqual(recovered.entries, entries);
  known(recovered, matchA, 1, 1);
  unavailable(box.open({ subjectBindings: [] }).read());
});

test("rejects shirt numbers, unresolved/ambiguous bindings, unknown reason fields and invalid caution roles", (t) => {
  const box = harness(t);
  const port = box.open();
  for (const entry of entries.slice(0, 4)) verified(port.append(entry));
  const yellow = structuredClone(entries[4]);
  yellow.record.payload.participantId = "10";
  assert.equal(port.append(yellow).reason, "invalid-sporting-payload");
  yellow.record.payload.participantId = "participant-a";
  yellow.record.payload.reason = "dissent";
  assert.equal(port.append(yellow).reason, "invalid-sporting-payload");
  const ambiguous = box.open({
    subjectBindings: [...binds, { ...binds[0], teamId: root.awayTeamId }],
  });
  assert.equal(ambiguous.append(entries[4]).reason, "history-witness-mismatch");
  verified(port.append(entries[4]));
  verified(port.append(entries[5]));
  const sendOff = structuredClone(entries[6]);
  sendOff.record.relationships.pop();
  assert.equal(port.append(sendOff).reason, "invalid-sporting-payload");
  verified(port.append(entries[6]));
});

test("conflicts on reused record ID, intent or sequence and conflicting authority", (t) => {
  const box = harness(t);
  const port = box.open();
  start(port);
  verified(port.append(entries[2]));
  for (const change of [
    (entry) => { entry.record.recordId = "record-3"; },
    (entry) => { entry.captureIntentId = "intent-3"; entry.record.payload.captureIntentId = "intent-3"; },
    (entry) => { entry.record.originSequence = 3; },
    (entry) => { entry.record.authorityContext.principalId = "other-principal"; },
    (entry) => { entry.record.authorityContext.generation = 2; },
    (entry) => { entry.record.originDeviceId = "other-writer"; },
  ]) {
    const candidate = structuredClone(entries[3]);
    change(candidate);
    const result = port.append(candidate);
    assert.equal(result.status, "refused");
    assert.deepEqual(result.score, { kind: "ScoreConflicted" });
    known(port.read(), matchA, 1, 0);
  }
});

test("write refusal before a byte is written can retry with the same identity", (t) => {
  const box = harness(t);
  start(box.open());
  const fs = options(box.dir).fs;
  fs.openSync = () => { throw new Error("storage full"); };
  const failed = box.open({ fs }).append(entries[2]);
  assert.equal(failed.reason, "unverified-write");
  unavailable(failed);
  known(box.open().read(), matchA, 0, 0);
  verified(box.open().append(entries[2]));
});

for (const part of ["journal", "witness"]) {
  test("short " + part + " write survives restart as untrusted history", (t) => {
    const box = harness(t);
    start(box.open());
    const fs = options(box.dir).fs;
    const write = fs.writeSync;
    const open = fs.openSync;
    let shortFd;
    fs.openSync = (request) => {
      const fd = open(request);
      shortFd = request.path.endsWith("." + part) ? fd : undefined;
      return fd;
    };
    fs.writeSync = ({ fd, buffer }) => write({ fd, buffer: fd === shortFd ? buffer.slice(0, 10) : buffer });
    const attempted = box.open({ fs }).append(entries[2]);
    assert.equal(attempted.reason, "unverified-write");
    unavailable(attempted);
    const restarted = box.open();
    assert.equal(restarted.read().status, "refused");
    unavailable(restarted.read());
    assert.equal(restarted.append(entries[2]).status, "refused");
  });
}

test("full journal write before witness write failure never publishes a score", (t) => {
  const box = harness(t);
  start(box.open());
  const fs = options(box.dir).fs;
  const open = fs.openSync;
  fs.openSync = (request) => {
    if (request.path.endsWith(".witness")) throw new Error("write interrupted");
    return open(request);
  };
  unavailable(box.open({ fs }).append(entries[2]));
  assert.equal(box.open().read().reason, "history-witness-mismatch");
});

test("byte mutation, valid-prefix truncation, cleared files and read failure fail closed", (t) => {
  const box = harness(t);
  const port = box.open();
  start(port);
  verified(port.append(entries[2]));
  const path = box.path("journal");
  const original = readFileSync(path, "utf8");
  for (const raw of [
    original.replace("fixture-evidence-3", "fixture-evidence-9"),
    original.split("\n").slice(0, 2).join("\n") + "\n",
    "",
  ]) {
    writeFileSync(path, raw);
    assert.equal(port.read().status, "refused");
    unavailable(port.read());
    assert.equal(port.append(entries[3]).status, "refused");
  }
  writeFileSync(path, original);
  const fs = options(box.dir).fs;
  fs.readFileSync = () => { throw new Error("EIO"); };
  unavailable(box.open({ fs }).read());
  known(port.read(), matchA, 1, 0);
});

test("legacy diagnostic files are ignored and preserved", (t) => {
  const box = harness(t);
  const legacy = join(box.dir, "forref_watch_goal_journal_v1.journal");
  writeFileSync(legacy, "legacy-bytes");
  unavailable(box.open().read());
  start(box.open());
  assert.equal(readFileSync(legacy, "utf8"), "legacy-bytes");
});


test("a fresh process rebuilds the score from the same files", (t) => {
  const box = harness(t);
  const port = box.open();
  for (const entry of entries) verified(port.append(entry));
  const fixture = new URL("./fixtures/controlled_memory_fixture.js", import.meta.url).href;
  const memory = new URL("../utils/controlled_match_memory.js", import.meta.url).href;
  const child = spawnSync(process.execPath, ["--input-type=module", "-e", `
    import { options } from ${JSON.stringify(fixture)};
    import { openControlledWatchMatchMemory } from ${JSON.stringify(memory)};
    const result = openControlledWatchMatchMemory(options(process.argv[1])).read();
    process.stdout.write(JSON.stringify(result));
  `, box.dir], { encoding: "utf8" });
  assert.equal(child.status, 0, child.stderr);
  const result = JSON.parse(child.stdout);
  assert.deepEqual(result.entries, entries);
  known(result, matchA, 1, 1);
});

test("read-back catches earlier byte changes even when both appends report success", (t) => {
  const box = harness(t);
  start(box.open());
  const fs = options(box.dir).fs;
  const write = fs.writeSync;
  let writes = 0;
  fs.writeSync = (request) => {
    const written = write(request);
    if (++writes === 2) {
      const journal = readFileSync(box.path("journal"), "utf8");
      writeFileSync(box.path("journal"), journal.replace("fixture-evidence-1", "fixture-evidence-9"));
    }
    return written;
  };
  const failed = box.open({ fs }).append(entries[2]);
  assert.equal(failed.reason, "unverified-read-back");
  unavailable(failed);
  unavailable(box.open().read());
});

test("copying a journal and witness to a different match cannot seed a score", (t) => {
  const box = harness(t);
  start(box.open());
  for (const suffix of ["journal", "witness"]) {
    const source = box.path(suffix);
    writeFileSync(source.replace(matchA.matchId, matchB.matchId), readFileSync(source));
  }
  const b = box.open({ matchId: matchB.matchId });
  assert.equal(b.read().reason, "history-witness-mismatch");
  unavailable(b.read());
  known(box.open().read(), matchA, 0, 0);
});

test("ambiguous participant binding cannot admit a Yellow in an otherwise valid stream", (t) => {
  const box = harness(t);
  const port = box.open({
    subjectBindings: [...binds, { ...binds[0], teamId: root.awayTeamId }],
  });
  for (const entry of entries.slice(0, 4)) verified(port.append(entry));
  assert.equal(port.append(entries[4]).reason, "invalid-sporting-payload");
  known(port.read(), matchA, 1, 1);
});
