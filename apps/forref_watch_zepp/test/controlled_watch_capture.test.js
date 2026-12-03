import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

import { openControlledWatchCapture } from "../utils/controlled_watch_capture.js";
import { captureOptions, catalogue, commands, dissent, official, participant } from "./fixtures/controlled_capture_fixture.js";
import { matchB, root } from "./fixtures/controlled_memory_fixture.js";

function fixture(t) {
  const dir = mkdtempSync(join(tmpdir(), "forref-capture-"));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  let index = 0;
  return {
    dir,
    file: (suffix) => join(dir, "forref_watch_controlled_capture_v1." + root.matchId + "." + suffix),
    options() { return captureOptions(dir, "instance-" + (++index)); },
    open(patch) { return openControlledWatchCapture({ ...this.options(), ...patch }); },
  };
}

function submit(port, command) {
  const result = port.submit(port.createDraft(command));
  assert.equal(result.status, "Confirmed", result.reason);
  assert.equal(result.authoritativeCaptureAdmitted, false);
  assert.equal(result.captureStorageCertified, false);
  return result;
}

function start(port) {
  submit(port, commands.match);
  submit(port, commands.period);
}

function score(port, home, away) {
  assert.deepEqual({ ...port.read().score.goalsByTeam }, { [root.homeTeamId]: home, [root.awayTeamId]: away });
}

function failOnce(fs, suffix, mode) {
  const { openSync, writeSync, closeSync } = fs;
  let targetFd;
  let failed = false;
  fs.openSync = (request) => {
    const target = !failed && request.path.endsWith(suffix);
    if (target && mode === "open") {
      failed = true;
      throw new Error("fixture write refused");
    }
    const fd = openSync(request);
    if (target) targetFd = fd;
    return fd;
  };
  fs.writeSync = ({ fd, buffer }) => {
    if (!failed && fd === targetFd && mode === "partial") {
      failed = true;
      return writeSync({ fd, buffer: buffer.slice(0, 7) });
    }
    return writeSync({ fd, buffer });
  };
  fs.closeSync = ({ fd }) => {
    const code = closeSync({ fd });
    if (!failed && fd === targetFd && mode === "lost") {
      failed = true;
      return -1;
    }
    return code;
  };
  return fs;
}

test("abandoned drafts remain ephemeral and refusals do not poison verified score", (t) => {
  const box = fixture(t);
  const port = box.open();
  assert.equal(box.open({ exclusiveWriter: false }).read().recovery, "closed");
  assert.equal(port.read().score.kind, "ScoreUnavailable");
  port.createDraft(commands.match);
  assert.equal(box.open().recover().status, "Refused");
  assert.deepEqual(readdirSync(box.dir), []);
  assert.equal(port.submit(port.createDraft(commands.homeGoal)).status, "Refused");
  start(port);
  score(port, 0, 0);
  const draft = port.createDraft(commands.homeGoal);
  const home = port.submit(draft);
  assert.equal(home.status, "Confirmed");
  assert.equal(box.open().submit(draft).status, "ValidReplay");
  assert.equal(port.submit({ ...draft, command: commands.awayGoal }).status, "Refused");
  score(port, 1, 0);
  const b = box.open({ matchId: matchB.matchId });
  assert.equal(b.submit(draft).status, "Refused");
  assert.equal(b.read().score.kind, "ScoreUnavailable");
  submit(port, commands.awayGoal);
  score(box.open(), 1, 1);
});

for (const [part, fault, recoverable] of [
  ["ledger", "open", true],
  ["journal", "open", true],
  ["journal", "partial", false],
  ["witness", "open", true],
  ["witness", "partial", false],
  ["witness", "lost", true],
]) {
  test(part + " " + fault + " publishes explicit uncertainty and reuses the intent", (t) => {
    const box = fixture(t);
    const original = box.open();
    start(original);
    const draft = original.createDraft(commands.homeGoal);
    const failed = box.open({ fs: failOnce(box.options().fs, "." + part, fault) });
    const first = failed.submit(draft);
    assert.equal(first.status, "OutcomeUnknown");
    const recreated = box.open();
    if (part === "ledger") {
      score(recreated, 0, 0);
      assert.equal(recreated.read().pending, null);
    } else {
      assert.equal(recreated.read().score.kind, "ScoreUnavailable");
      assert.equal(recreated.read().pending.captureIntentId, draft.captureIntentId);
      assert.equal(recreated.submit(recreated.createDraft(commands.awayGoal)).status, "OutcomeUnknown");
    }
    const recovered = part === "ledger" ? recreated.submit(draft) : recreated.recover();
    if (recoverable) {
      assert.ok(["Confirmed", "ValidReplay"].includes(recovered.status), recovered.reason);
      assert.equal(recovered.recordId, first.recordId);
      assert.equal(recreated.submit(draft).status, "ValidReplay");
      score(recreated, 1, 0);
    } else {
      assert.equal(recovered.status, "OutcomeUnknown");
      assert.equal(recreated.submit(draft).status, "OutcomeUnknown");
      assert.equal(recreated.read().score.kind, "ScoreUnavailable");
    }
  });
}

test("validated reason survives a complete sanction with a lost receipt acknowledgement", (t) => {
  const box = fixture(t);
  const port = box.open();
  start(port);
  const fs = box.options().fs;
  const close = fs.closeSync;
  const open = fs.openSync;
  let frontierCount = 0;
  let failFd;
  fs.openSync = (request) => {
    const fd = open(request);
    if (request.path.endsWith(".frontier") && ++frontierCount === 2) failFd = fd;
    return fd;
  };
  fs.closeSync = (request) => {
    const code = close(request);
    return request.fd === failFd ? -1 : code;
  };
  const draft = port.createDraft({ ...commands.yellow, reason: dissent });
  const uncertain = box.open({ fs }).submit(draft);
  assert.equal(uncertain.status, "OutcomeUnknown");
  const recreated = box.open();
  assert.equal(recreated.submit(draft).status, "ValidReplay");
  assert.deepEqual(recreated.read().reasons, [{
    status: "recorded", matchId: root.matchId, recordId: uncertain.recordId, ...dissent,
  }]);
  assert.equal(recreated.read().discipline.standingCautions[0].standingCount, 1);
});

test("later reason is idempotent and a valid-prefix reason rollback is detected", (t) => {
  const box = fixture(t);
  const port = box.open();
  start(port);
  const yellow = submit(port, commands.yellow);
  const original = readFileSync(box.file("journal"), "utf8");
  const priorLedger = readFileSync(box.file("ledger"), "utf8");
  assert.equal(port.read().reasons[0].status, "pending");
  assert.equal(port.annotate(yellow.recordId, { ...dissent, catalogueVersion: "other" }).status, "Refused");
  assert.equal(port.annotate(yellow.recordId, dissent).status, "Confirmed");
  assert.equal(box.open().annotate(yellow.recordId, dissent).status, "ValidReplay");
  assert.equal(port.annotate(yellow.recordId, { ...dissent, code: "RECKLESS" }).reason, "reason-conflict");
  assert.equal(readFileSync(box.file("journal"), "utf8"), original);
  writeFileSync(box.file("ledger"), priorLedger);
  assert.equal(box.open().read().recovery, "outcome-unknown");
});

test("prior receipts expose coordinated rollback of both sporting files", (t) => {
  const box = fixture(t);
  const port = box.open();
  start(port);
  const journal = readFileSync(box.file("journal"), "utf8");
  const witness = readFileSync(box.file("witness"), "utf8");
  submit(port, commands.homeGoal);
  writeFileSync(box.file("journal"), journal);
  writeFileSync(box.file("witness"), witness);
  assert.equal(box.open().read().reason, "history-frontier-mismatch");
  assert.equal(box.open().read().score.kind, "ScoreUnavailable");
});

test("reconciliation preserves labels and reason and survives interrupted confirmation", (t) => {
  const box = fixture(t);
  const port = box.open();
  start(port);
  assert.deepEqual(port.resolveSubject({ kind: "PARTICIPANT", id: "10" }), { status: "unresolved" });
  const observed = port.createDraft(commands.observation);
  const observation = port.observe(observed);
  assert.equal(observation.status, "Confirmed");
  assert.equal(box.open().observe(observed).status, "ValidReplay");
  assert.equal(port.read().discipline.status, "unavailable");
  assert.equal(port.read().observations[0].labels.subject, "shirt #10");
  assert.deepEqual(port.read().observations[0].temporalEvidence, commands.observation.temporalEvidence);
  const draft = port.createDraft(commands.yellow);
  const faulted = box.open({ fs: failOnce(box.options().fs, ".witness", "open") });
  const unclear = faulted.reconcile(observation.observationId, draft);
  assert.equal(unclear.status, "OutcomeUnknown");
  const reopened = box.open();
  assert.equal(reopened.read().observations[0].reconciliation.status, "pending");
  assert.equal(reopened.read().pending.reasonState.code, dissent.code);
  assert.equal(reopened.reconcile(observation.observationId, draft).status, "Confirmed");
  assert.equal(reopened.reconcile(observation.observationId, draft).status, "ValidReplay");
  assert.equal(reopened.reconcile(observation.observationId, reopened.createDraft(commands.yellow)).status, "Refused");
  assert.deepEqual(reopened.read().observations[0].reconciliation, {
    status: "reconciled", recordId: unclear.recordId,
  });
  assert.equal(reopened.read().discipline.standingCautions[0].standingCount, 1);
  assert.equal(reopened.read().reasons[0].code, dissent.code);
});

test("fresh process sees the second caution workflow without synthesizing a send-off", (t) => {
  const box = fixture(t);
  const port = box.open();
  start(port);
  const first = submit(port, commands.yellow);
  const second = submit(port, commands.yellow);
  const runtime = new URL("../utils/controlled_watch_capture.js", import.meta.url).href;
  const helper = new URL("./fixtures/controlled_capture_fixture.js", import.meta.url).href;
  const child = spawnSync(process.execPath, ["--input-type=module", "-e", `
    import { openControlledWatchCapture } from ${JSON.stringify(runtime)};
    import { captureOptions } from ${JSON.stringify(helper)};
    process.stdout.write(JSON.stringify(openControlledWatchCapture(captureOptions(process.argv[1])).read()));
  `, box.dir], { encoding: "utf8" });
  assert.equal(child.status, 0, child.stderr);
  const { discipline } = JSON.parse(child.stdout);
  assert.deepEqual(discipline.sendOffs, []);
  assert.deepEqual(discipline.standingCautions[0], {
    subject: participant, standingCount: 2, activeCautionSurface: true, secondCautionSituation: true,
    standingCautionRecordIds: [first.recordId, second.recordId], pendingSendOff: true,
    firstCautionRecordId: first.recordId, secondCautionRecordId: second.recordId,
  });
  const restarted = box.open();
  const command = {
    type: "SEND_OFF", subject: participant, reason: null, pathway: "SECOND_CAUTION",
    firstCautionRecordId: first.recordId, secondCautionRecordId: second.recordId,
  };
  submit(restarted, command);
  assert.equal(box.open().read().discipline.standingCautions[0].pendingSendOff, false);
  assert.equal(box.open().submit(restarted.createDraft(command)).status, "Refused");
  submit(restarted, commands.direct);
  assert.deepEqual(restarted.read().discipline.sendOffs.map((row) => row.pathway), ["SECOND_CAUTION", "DIRECT"]);
});

test("catalogue enforces sanction and subject scope; substitution asserts explicit completion", (t) => {
  const box = fixture(t);
  const port = box.open();
  start(port);
  const reckless = { code: "RECKLESS", catalogueVersion: catalogue.version };
  assert.equal(port.submit(port.createDraft({ ...commands.yellow, subject: official, reason: reckless })).status, "Refused");
  assert.equal(port.submit(port.createDraft({ ...commands.direct, reason: dissent })).status, "Refused");
  const command = {
    type: "SUBSTITUTION", teamId: root.awayTeamId, outgoingId: "participant-b", incomingId: "participant-c",
  };
  assert.equal(port.submit(port.createDraft({ ...command, prepared: true })).status, "Refused");
  submit(port, command);
  score(port, 0, 0);
});

test("a torn application frontier cannot submit an event or lose the reason silently", (t) => {
  const box = fixture(t);
  const port = box.open();
  start(port);
  const bytes = readFileSync(box.file("journal"), "utf8");
  const faulted = box.open({ fs: failOnce(box.options().fs, ".frontier", "partial") });
  const draft = port.createDraft({ ...commands.yellow, reason: dissent });
  assert.equal(faulted.submit(draft).status, "OutcomeUnknown");
  assert.match(readFileSync(box.file("ledger"), "utf8"), /DISSENT/);
  const restarted = box.open();
  assert.equal(restarted.recover().status, "OutcomeUnknown");
  assert.equal(restarted.submission(draft.captureIntentId).status, "OutcomeUnknown");
  assert.equal(readFileSync(box.file("journal"), "utf8"), bytes);
});

test("a different complete sporting tail cannot borrow the persisted submission", (t) => {
  const box = fixture(t);
  const port = box.open();
  start(port);
  const goal = port.createDraft(commands.homeGoal);
  const faulted = box.open({ fs: failOnce(box.options().fs, ".witness", "open") });
  assert.equal(faulted.submit(goal).status, "OutcomeUnknown");
  const raw = readFileSync(box.file("journal"), "utf8");
  const mismatch = raw.replace(root.homeTeamId, root.awayTeamId);
  writeFileSync(box.file("journal"), mismatch);
  assert.equal(box.open().recover().status, "OutcomeUnknown");
  assert.equal(readFileSync(box.file("journal"), "utf8"), mismatch);
  assert.equal(box.open().read().score.kind, "ScoreUnavailable");
});

test("application record capacity preserves exactly the verified frontier", (t) => {
  const box = fixture(t);
  const port = box.open();
  start(port);
  for (let index = 2; index < 256; index += 1) submit(port, commands.homeGoal);
  const prior = readdirSync(box.dir).map((name) => [name, readFileSync(join(box.dir, name), "utf8")]);
  assert.equal(port.submit(port.createDraft(commands.awayGoal)).reason, "history-capacity");
  for (const [name, bytes] of prior) assert.equal(readFileSync(join(box.dir, name), "utf8"), bytes);
  score(box.open(), 254, 0);
});

test("a missing receipt restores the exact goal and lookup never appends", (t) => {
  const box = fixture(t);
  const port = box.open();
  start(port);
  const draft = port.createDraft(commands.homeGoal);
  const fs = box.options().fs;
  const open = fs.openSync;
  let ledgerWrites = 0;
  fs.openSync = (request) => {
    if (request.path.endsWith(".ledger") && ++ledgerWrites === 2) throw new Error("receipt interrupted");
    return open(request);
  };
  const failed = box.open({ fs }).submit(draft);
  assert.equal(failed.status, "OutcomeUnknown");
  const recreated = box.open();
  assert.equal(recreated.read().score.kind, "ScoreUnavailable");
  assert.equal(recreated.submission(draft.captureIntentId).status, "OutcomeUnknown");
  const journal = readFileSync(box.file("journal"), "utf8");
  const valid = recreated.recover();
  assert.equal(valid.status, "ValidReplay");
  assert.equal(valid.recordId, failed.recordId);
  assert.equal(readFileSync(box.file("journal"), "utf8"), journal);
  assert.equal(recreated.submission(draft.captureIntentId).status, "ValidReplay");
  score(recreated, 1, 0);
});

test("contradictory witnessed history conflicts while a rejected competing intent leaves score intact", (t) => {
  const box = fixture(t);
  const port = box.open();
  start(port);
  const draft = port.createDraft(commands.homeGoal);
  assert.equal(port.submit(draft).status, "Confirmed");
  assert.equal(port.submit({ ...draft, command: commands.awayGoal }).status, "Refused");
  score(port, 1, 0);

  // Duplicate the original row and its corresponding witness. Each frame
  // passes its checksum; the immutable record and sequence still conflict.
  for (const suffix of ["journal", "witness"]) {
    const file = box.file(suffix);
    const bytes = readFileSync(file, "utf8");
    const last = bytes.trimEnd().split("\n").at(-1);
    writeFileSync(file, bytes + last + "\n");
  }
  const reloaded = box.open().read();
  assert.equal(reloaded.score.kind, "ScoreConflicted");
  assert.equal(reloaded.discipline.status, "conflicted");
  assert.equal(reloaded.recovery, "outcome-unknown");
});
