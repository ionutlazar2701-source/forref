import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

import { openControlledWatchCapture, openControlledWatchMatch } from "../utils/controlled_watch_capture.js";
import { openControlledWatchStart } from "../utils/controlled_watch_start.js";
import { LAW12_REPORT_CATALOGUE } from "../utils/law12_report_catalogue.js";
import { matchA, matchB, matchC } from "./fixtures/controlled_memory_fixture.js";
import { unifiedMatchFixture } from "./fixtures/controlled_unified_match_fixture.js";

function fixture(t) {
  const dir = mkdtempSync(join(tmpdir(), "forref-unified-"));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  return {
    dir,
    file: (match, suffix) => join(dir, "forref_watch_controlled_match_memory_v1." + match.matchId + "." + suffix),
    forMatch: (match) => unifiedMatchFixture(dir, match),
  };
}

function totals(port, match, home, away) {
  const { score } = port.read();
  assert.equal(score.kind, "KnownScore");
  assert.deepEqual({ ...score.goalsByTeam }, { [match.homeTeamId]: home, [match.awayTeamId]: away });
}

function failWrite(fs, suffix, index, mode) {
  let count = 0;
  let targetFd;
  return {
    ...fs,
    openSync(request) {
      const match = request.path.endsWith(suffix) && ++count === index;
      if (match && mode === "before") throw Object.assign(new Error("write interrupted"), { code: "EIO" });
      const fd = fs.openSync(request);
      targetFd = match ? fd : undefined;
      return fd;
    },
    writeSync(request) {
      return fs.writeSync(mode === "torn" && request.fd === targetFd
        ? { ...request, buffer: request.buffer.slice(0, 10) } : request);
    },
  };
}

test("one sequence admits only post-start goals and replays the original start across processes", (t) => {
  const box = fixture(t);
  const a = box.forMatch(matchA);
  const b = box.forMatch(matchB);
  const c = box.forMatch(matchC);
  const port = openControlledWatchMatch(a.deps);
  assert.equal(port.read().start.status, "NotStarted");
  assert.equal(port.read().identity.halfDurationMs, 45 * 60_000);
  assert.equal(port.read().identity.authorityScope, "MAIN_REFEREE");
  assert.equal(port.read().score.kind, "ScoreUnavailable");
  const home = port.createGoalDraft(matchA.homeTeamId);
  assert.equal(port.submitGoal(home).reason, "verified-start-required");
  assert.deepEqual(readdirSync(box.dir), []);
  const started = port.commitKickOff(a.declaration);
  assert.equal(started.status, "VerifiedStart");
  assert.equal(started.officialFirstHalfAuthorized, false);
  assert.equal(started.captureStorageCertified, false);
  assert.equal(started.attachment.continuity, "unassessed");
  totals(port, matchA, 0, 0);
  assert.equal(port.submitGoal(home).status, "Confirmed");
  totals(port, matchA, 1, 0);
  const away = port.createGoalDraft(matchA.awayTeamId);
  assert.equal(port.submitGoal(away).status, "Confirmed");
  assert.equal(port.submitGoal(away).status, "ValidReplay");
  assert.equal(port.submitGoal({ ...away, command: { type: "GOAL", teamId: matchA.homeTeamId } }).reason, "capture-intent-conflict");
  assert.equal(port.submitGoal({ ...away, command: { type: "MATCH_STARTED" } }).reason, "goal-only");
  totals(port, matchA, 1, 1);

  const runtime = new URL("../utils/controlled_watch_capture.js", import.meta.url).href;
  const helper = new URL("./fixtures/controlled_unified_match_fixture.js", import.meta.url).href;
  const child = spawnSync(process.execPath, ["--input-type=module", "-e", `
    import { openControlledWatchCapture, openControlledWatchMatch } from ${JSON.stringify(runtime)};
    import { unifiedMatchFixture } from ${JSON.stringify(helper)};
    const { deps, declaration } = unifiedMatchFixture(process.argv[1]);
    const port = openControlledWatchMatch(deps);
    process.stdout.write(JSON.stringify({ replay: port.commitKickOff(declaration), view: port.read() }));
  `, box.dir], { encoding: "utf8" });
  assert.equal(child.status, 0, child.stderr);
  const { replay, view } = JSON.parse(child.stdout);
  assert.equal(replay.status, "ValidReplay");
  assert.deepEqual(replay.attachment, started.attachment);
  assert.deepEqual(view.score.goalsByTeam, { [matchA.homeTeamId]: 1, [matchA.awayTeamId]: 1 });
  assert.equal(port.recoverStart().status, "VerifiedStart");
  assert.equal(port.submitGoal({ ...home, captureIntentId: a.declaration.intentId }).reason, "capture-intent-conflict");

  const records = readFileSync(box.file(matchA, "journal"), "utf8").trimEnd().split("\n").map(JSON.parse);
  const dartFixture = JSON.parse(readFileSync(new URL("./fixtures/controlled_unified_records.json", import.meta.url), "utf8"));
  assert.deepEqual(records, dartFixture);
  assert.deepEqual(records.map(({ record }) => record.originSequence), [1, 2, 3, 4]);
  assert.deepEqual(records.map(({ record }) => record.payload.semanticType), ["MATCH_STARTED", "PERIOD_STARTED", "GOAL", "GOAL"]);
  assert.equal(records[1].record.relationships[0].targetRecordId, started.attachment.matchStartedRecordId);

  const bPort = openControlledWatchMatch(b.deps);
  const cPort = openControlledWatchMatch(c.deps);
  assert.equal(bPort.read().score.kind, "ScoreUnavailable");
  assert.equal(bPort.commitKickOff(a.declaration).status, "Refused");
  assert.equal(bPort.commitKickOff(b.declaration).attachment.halfDurationMs, 35 * 60_000);
  assert.equal(bPort.submitGoal(home).status, "Refused");
  totals(bPort, matchB, 0, 0);
  assert.equal(cPort.commitKickOff(c.declaration).attachment.halfDurationMs, 30 * 60_000);
  totals(cPort, matchC, 0, 0);
  totals(port, matchA, 1, 1);
});

for (const [part, mode, canRecover] of [
  ["journal", "before", true],
  ["witness", "before", true],
  ["journal", "torn", false],
]) {
  test("interrupted second start " + part + " " + mode + " withholds score and attachment", (t) => {
    const box = fixture(t);
    const { deps, declaration } = box.forMatch(matchA);
    const faulted = openControlledWatchMatch({ ...deps, fs: failWrite(deps.fs, "." + part, 2, mode) });
    assert.equal(faulted.commitKickOff(declaration).status, "OutcomeUnknown");
    const reopened = openControlledWatchMatch(deps);
    assert.equal(reopened.read().start.attachment, null);
    assert.equal(reopened.read().score.kind, "ScoreUnavailable");
    assert.equal(reopened.submitGoal(reopened.createGoalDraft(matchA.homeTeamId)).reason, "start-pending");
    assert.equal(reopened.recoverEvent().status, "Refused");
    const recovered = reopened.recoverStart();
    assert.equal(recovered.status, canRecover ? "VerifiedStart" : "OutcomeUnknown");
    if (canRecover) {
      assert.equal(recovered.attachment.anchor.monotonicElapsedMs, declaration.anchor.monotonicElapsedMs);
      totals(reopened, matchA, 0, 0);
    }
  });
}

for (const file of ["journal", "witness"]) {
  test("pending goal " + file + " failure is owned by event recovery, not start recovery", (t) => {
    const box = fixture(t);
    const { deps, declaration } = box.forMatch(matchA);
    const port = openControlledWatchMatch(deps);
    const started = port.commitKickOff(declaration);
    assert.equal(started.status, "VerifiedStart");
    const goal = port.createGoalDraft(matchA.homeTeamId);
    const faulted = openControlledWatchMatch({ ...deps, fs: failWrite(deps.fs, "." + file, 1, "before") });
    assert.equal(faulted.submitGoal(goal).status, "OutcomeUnknown");
    const reopened = openControlledWatchMatch(deps);
    assert.equal(reopened.read().pendingEvent.captureIntentId, goal.captureIntentId);
    assert.equal(reopened.read().score.kind, "ScoreUnavailable");
    const before = readFileSync(box.file(matchA, "journal"), "utf8");
    const recovery = reopened.recoverStart();
    assert.equal(recovery.status, file === "journal" ? "VerifiedStart" : "OutcomeUnknown");
    if (file === "journal") assert.deepEqual(recovery.attachment, started.attachment);
    assert.equal(readFileSync(box.file(matchA, "journal"), "utf8"), before);
    assert.equal(reopened.recoverEvent().status, "Confirmed");
    assert.equal(reopened.submitGoal(goal).status, "ValidReplay");
    totals(reopened, matchA, 1, 0);
    assert.deepEqual(reopened.commitKickOff(declaration).attachment, started.attachment);
  });
}

test("legacy start history is isolated and only one unified mutation writer can run", (t) => {
  const box = fixture(t);
  const { deps, declaration } = box.forMatch(matchA);
  assert.equal(openControlledWatchStart(deps).commitKickOff(declaration).status, "VerifiedStart");
  const oldCapture = openControlledWatchCapture({ ...deps, catalogue: LAW12_REPORT_CATALOGUE });
  for (const command of [{ type: "MATCH_STARTED" }, { type: "PERIOD_STARTED" }, { type: "GOAL", teamId: matchA.homeTeamId }]) {
    assert.equal(oldCapture.submit(oldCapture.createDraft(command)).status, "Confirmed");
  }
  const diagnosticPath = join(box.dir, "forref_watch_goal_journal_v1.journal");
  writeFileSync(diagnosticPath, "old-controls");
  const legacy = readdirSync(box.dir).map((name) => [name, readFileSync(join(box.dir, name), "utf8")]);
  const reopened = openControlledWatchMatch(deps);
  assert.equal(reopened.read().start.status, "NotStarted");
  assert.equal(reopened.read().score.kind, "ScoreUnavailable");
  let nested;
  const draft = reopened.createGoalDraft(matchA.homeTeamId);
  const fs = {
    ...deps.fs,
    openSync(request) {
      nested ??= reopened.submitGoal(draft);
      return deps.fs.openSync(request);
    },
  };
  assert.equal(openControlledWatchMatch({ ...deps, fs }).commitKickOff(declaration).status, "VerifiedStart");
  assert.equal(nested.reason, "writer-busy");
  for (const [name, bytes] of legacy) assert.equal(readFileSync(join(box.dir, name), "utf8"), bytes);
});

test("old configuration, a different writer and missing exclusivity cannot open a unified writer", (t) => {
  const box = fixture(t);
  const { deps, declaration } = box.forMatch(matchA);
  assert.equal(openControlledWatchMatch({ ...deps, exclusiveWriter: false }).commitKickOff(declaration).status, "Refused");
  const { openProvision } = deps;
  const verified = openControlledWatchMatch({
    ...deps,
    openProvision(...args) {
      const base = openProvision(...args);
      const read = base.readAdmission();
      return { ...base, readAdmission: () => ({ ...read, text: read.text.replace("WATCH_ACTIVATED", "WATCH_CONFIG_VERIFIED") }) };
    },
  });
  assert.equal(verified.commitKickOff(declaration).reason, "activation-required");
  const wrongWriter = openControlledWatchMatch({
    ...deps, installation: { read: () => ({ status: "ok", text: "33333333-3333-4333-8333-333333333333" }) },
  });
  assert.equal(wrongWriter.read().score.kind, "ScoreUnavailable");
  assert.deepEqual(readdirSync(box.dir), []);
});


test("a missing goal receipt replays only the goal and a rolled-back sporting pair is withheld", (t) => {
  const box = fixture(t);
  const { deps, declaration } = box.forMatch(matchA);
  const port = openControlledWatchMatch(deps);
  const started = port.commitKickOff(declaration);
  const prior = ["journal", "witness"].map((suffix) => {
    const path = box.file(matchA, suffix);
    return [path, readFileSync(path, "utf8")];
  });
  const goal = port.createGoalDraft(matchA.homeTeamId);
  const faulted = openControlledWatchMatch({ ...deps, fs: failWrite(deps.fs, ".ledger", 2, "before") });
  assert.equal(faulted.submitGoal(goal).status, "OutcomeUnknown");
  const reopened = openControlledWatchMatch(deps);
  assert.equal(reopened.read().score.kind, "ScoreUnavailable");
  assert.deepEqual(reopened.commitKickOff(declaration).attachment, started.attachment);
  const afterGoal = readFileSync(box.file(matchA, "journal"), "utf8");
  assert.equal(reopened.recoverEvent().status, "ValidReplay");
  assert.equal(readFileSync(box.file(matchA, "journal"), "utf8"), afterGoal);
  totals(reopened, matchA, 1, 0);

  for (const [path, bytes] of prior) writeFileSync(path, bytes);
  assert.equal(reopened.read().score.kind, "ScoreUnavailable");
  assert.equal(reopened.recoverStart().reason, "history-frontier-mismatch");
  assert.equal(reopened.recoverEvent().status, "OutcomeUnknown");
  for (const [path, bytes] of prior) assert.equal(readFileSync(path, "utf8"), bytes);
});
