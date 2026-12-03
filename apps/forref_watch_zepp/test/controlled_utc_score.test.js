import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

import {
  CONTROLLED_UTC_SCORE_VERSION, openControlledUtcScoreMatch, openControlledWatchMatch,
} from "../utils/controlled_watch_capture.js";
import { CONTROLLED_MATCH_NAMESPACE, CONTROLLED_UTC_SCORE_NAMESPACE } from "../utils/controlled_match_memory.js";
import { matchA, matchB } from "./fixtures/controlled_memory_fixture.js";
import { unifiedMatchFixture } from "./fixtures/controlled_unified_match_fixture.js";
import { utcScoreFixture } from "./fixtures/controlled_utc_score_fixture.js";

function fixture(t) {
  const dir = mkdtempSync(join(tmpdir(), "forref-utc-score-"));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  return {
    dir, ...utcScoreFixture(dir, matchA),
    path(suffix, match = matchA) { return join(dir, CONTROLLED_UTC_SCORE_NAMESPACE + match.matchId + "." + suffix); },
  };
}

function assertClosed(view) {
  assert.equal(view.officialFirstHalfAuthorized, false);
  assert.equal(view.authoritativeCaptureAdmitted, false);
  assert.equal(view.captureStorageCertified, false);
  assert.equal(view.elapsedTimeCertified, false);
}

function assertNoClock(result) {
  assertClosed(result);
  assert.equal(result.attachment, null);
  assert.deepEqual(result.elapsedTime, { status: "unavailable" });
}

function assertScore(view, home, away) {
  assertClosed(view);
  assert.deepEqual(view.elapsedTime, { status: "unavailable" });
  assert.equal(view.score.kind, "KnownScore");
  assert.deepEqual({ ...view.score.goalsByTeam }, { [matchA.homeTeamId]: home, [matchA.awayTeamId]: away });
  assertNoClock(view.start);
}

function rows(path) {
  return readFileSync(path, "utf8").trimEnd().split("\n").map(JSON.parse);
}

function failOpenOnce(fs, suffix, at) {
  let index = 0;
  return {
    ...fs,
    openSync(args) {
      if (args.path.endsWith(suffix) && ++index === at) throw new Error("audit interruption");
      return fs.openSync(args);
    },
  };
}

function snapshot(dir) {
  return readdirSync(dir).sort().map((name) => [name, readFileSync(join(dir, name), "utf8")]);
}

test("UTC declaration proves score and never elapsed time or official phase, including after process restart", (t) => {
  const box = fixture(t);
  const port = openControlledUtcScoreMatch(box.deps);
  assert.equal(port.version, CONTROLLED_UTC_SCORE_VERSION);
  const before = port.read();
  assert.equal(before.start.status, "NotStarted");
  assert.equal(before.start.declarationEvidence, null);
  assertNoClock(before.start);
  assert.deepEqual(before.score, { kind: "ScoreUnavailable" });
  const home = port.createGoalDraft(matchA.homeTeamId);
  assert.equal(home.fixtureVersion, port.version);
  assert.equal(port.submitGoal(home).reason, "verified-start-required");

  const started = port.commitKickOff(box.declaration);
  assert.equal(started.status, "VerifiedStart");
  assertNoClock(started);
  assert.deepEqual(started.declarationEvidence, {
    kind: box.declaration.kind, capturedAtUtc: box.declaration.capturedAtUtc,
    evidenceId: started.declarationEvidence.evidenceId,
    matchStartedRecordId: started.declarationEvidence.matchStartedRecordId,
    periodStartedRecordId: started.declarationEvidence.periodStartedRecordId,
    temporalTrust: "controlled-chronology-verified",
  });
  assertScore(port.read(), 0, 0);
  assert.equal(port.submitGoal(home).status, "Confirmed");
  assertScore(port.read(), 1, 0);
  assert.equal(port.submitGoal(home).status, "ValidReplay");
  const away = port.createGoalDraft(matchA.awayTeamId);
  assert.equal(port.submitGoal(away).status, "Confirmed");
  assertScore(port.read(), 1, 1);

  const entries = rows(box.path("journal"));
  const [match, period] = entries.map(({ record }) => record);
  assert.deepEqual(entries.map(({ record }) => record.originSequence), [1, 2, 3, 4]);
  assert.deepEqual(period.relationships, [{ kind: "CAUSAL", targetRecordId: match.recordId }]);
  assert.deepEqual(period.temporalContext.evidenceIds, [started.declarationEvidence.evidenceId]);
  assert.deepEqual(entries.slice(0, 2).map(({ record }) => record.recordedAt),
    [box.declaration.capturedAtUtc, box.declaration.capturedAtUtc]);
  assert.doesNotMatch(readFileSync(box.path("ledger"), "utf8"), /monotonicElapsedMs|continuityDomainId/);
  const dartFixture = JSON.parse(readFileSync(new URL("./fixtures/controlled_utc_score_records.json", import.meta.url), "utf8"));
  assert.deepEqual({ declarationEvidence: started.declarationEvidence, entries }, dartFixture);

  const bytes = snapshot(box.dir);
  const runtime = new URL("../utils/controlled_watch_capture.js", import.meta.url).href;
  const helper = new URL("./fixtures/controlled_utc_score_fixture.js", import.meta.url).href;
  const child = spawnSync(process.execPath, ["--input-type=module", "-e", `
    import { openControlledUtcScoreMatch } from ${JSON.stringify(runtime)};
    import { utcScoreFixture } from ${JSON.stringify(helper)};
    const { deps, declaration } = utcScoreFixture(process.argv[1]);
    const port = openControlledUtcScoreMatch(deps);
    process.stdout.write(JSON.stringify({ replay: port.commitKickOff(declaration), view: port.read() }));
  `, box.dir], { encoding: "utf8" });
  assert.equal(child.status, 0, child.stderr);
  const { replay, view } = JSON.parse(child.stdout);
  assert.equal(replay.status, "ValidReplay");
  assertNoClock(replay);
  assert.deepEqual(replay.declarationEvidence, started.declarationEvidence);
  assertScore(view, 1, 1);
  assert.deepEqual(snapshot(box.dir), bytes);
});

test("interrupted UTC start preserves chronology and the causal record identities", (t) => {
  const box = fixture(t);
  const faulted = openControlledUtcScoreMatch({ ...box.deps, fs: failOpenOnce(box.deps.fs, ".witness", 2) });
  const failure = faulted.commitKickOff(box.declaration);
  assert.equal(failure.status, "OutcomeUnknown");
  assertNoClock(failure);
  assert.equal(failure.declarationEvidence, null);
  const reopened = openControlledUtcScoreMatch(box.deps);
  const before = reopened.read();
  assert.equal(before.start.receiptCount, 1);
  assert.equal(before.start.declarationEvidence, null);
  assert.deepEqual(before.score, { kind: "ScoreUnavailable" });
  assert.equal(reopened.submitGoal(reopened.createGoalDraft(matchA.homeTeamId)).reason, "start-pending");
  assert.equal(reopened.commitKickOff({
    ...box.declaration, capturedAtUtc: "2026-10-02T12:06:00.000Z",
  }).reason, "declaration-conflict");
  const journal = readFileSync(box.path("journal"), "utf8");
  const recovered = reopened.recoverStart();
  assert.equal(recovered.status, "VerifiedStart");
  assertNoClock(recovered);
  assert.equal(recovered.declarationEvidence.capturedAtUtc, box.declaration.capturedAtUtc);
  assert.equal(readFileSync(box.path("journal"), "utf8"), journal);
  assertScore(reopened.read(), 0, 0);
});

test("interrupted goal leaves the declaration intact, withholds score and recovers only the original goal", (t) => {
  const box = fixture(t);
  const faithful = openControlledUtcScoreMatch(box.deps);
  const started = faithful.commitKickOff(box.declaration);
  assert.equal(started.status, "VerifiedStart");
  const goal = faithful.createGoalDraft(matchA.homeTeamId);
  const faulted = openControlledUtcScoreMatch({ ...box.deps, fs: failOpenOnce(box.deps.fs, ".journal", 1) });
  const failed = faulted.submitGoal(goal);
  assert.equal(failed.status, "OutcomeUnknown");
  assertClosed(failed);
  const reopened = openControlledUtcScoreMatch(box.deps);
  const pending = reopened.read();
  assert.equal(pending.pendingEvent.captureIntentId, goal.captureIntentId);
  assert.deepEqual(pending.score, { kind: "ScoreUnavailable" });
  assert.deepEqual(reopened.recoverStart().declarationEvidence, started.declarationEvidence);
  assert.deepEqual(reopened.read().score, { kind: "ScoreUnavailable" });
  const recovered = reopened.recoverEvent();
  assert.equal(recovered.status, "Confirmed");
  assert.equal(recovered.recordId, failed.recordId);
  assert.equal(reopened.submitGoal(goal).status, "ValidReplay");
  assertScore(reopened.read(), 1, 0);
});

test("the UTC and monotonic fixture histories, declarations, draft identities and writer scopes stay separate", (t) => {
  const box = fixture(t);
  const original = unifiedMatchFixture(box.dir, matchA);
  const mono = openControlledWatchMatch(original.deps);
  const utc = openControlledUtcScoreMatch(box.deps);
  assert.equal(mono.commitKickOff(box.declaration).reason, "invalid-declaration");
  for (const extra of [{ continuityDomainId: "made-up" }, { monotonicElapsedMs: 0 }, { capturedAtUtc: 0 }]) {
    assert.equal(utc.commitKickOff({ ...box.declaration, ...extra }).reason, "invalid-declaration");
  }
  assert.equal(utc.commitKickOff(original.declaration).reason, "invalid-declaration");
  assert.deepEqual(readdirSync(box.dir), []);
  const monoStart = mono.commitKickOff(original.declaration);
  assert.equal(monoStart.status, "VerifiedStart");
  assert.equal(monoStart.attachment.anchor.monotonicElapsedMs, original.declaration.anchor.monotonicElapsedMs);
  assert.deepEqual(utc.read().score, { kind: "ScoreUnavailable" });
  const utcStart = utc.commitKickOff(box.declaration);
  assert.equal(utcStart.status, "VerifiedStart");
  assert.notEqual(utcStart.declarationEvidence.matchStartedRecordId, monoStart.attachment.matchStartedRecordId);
  const monoDraft = mono.createGoalDraft(matchA.homeTeamId);
  const utcDraft = utc.createGoalDraft(matchA.homeTeamId);
  assert.equal(utcDraft.captureIntentId, monoDraft.captureIntentId);
  assert.equal(mono.submitGoal(utcDraft).reason, "draft-scope-mismatch");
  assert.equal(utc.submitGoal(monoDraft).reason, "draft-scope-mismatch");
  const monoGoal = mono.submitGoal(monoDraft);
  const utcGoal = utc.submitGoal(utcDraft);
  assert.equal(monoGoal.status, "Confirmed");
  assert.equal(utcGoal.status, "Confirmed");
  assert.notEqual(monoGoal.recordId, utcGoal.recordId);
  const monoPath = join(box.dir, CONTROLLED_MATCH_NAMESPACE + matchA.matchId + ".journal");
  assert.equal(rows(monoPath).length, 3);
  assert.equal(rows(box.path("journal")).length, 3);

  const another = utcScoreFixture(box.dir, matchB);
  const otherPort = openControlledUtcScoreMatch(another.deps);
  assert.equal(otherPort.commitKickOff(box.declaration).reason, "invalid-declaration");
  assert.deepEqual(otherPort.read().score, { kind: "ScoreUnavailable" });
  assertScore(utc.read(), 1, 0);
});

test("verified UTC score is withheld on lost chronology evidence even when both sporting records survive", (t) => {
  const box = fixture(t);
  const port = openControlledUtcScoreMatch(box.deps);
  assert.equal(port.commitKickOff(box.declaration).status, "VerifiedStart");
  const journal = readFileSync(box.path("journal"), "utf8");
  const path = box.path("ledger");
  const modified = readFileSync(path, "utf8").replace(box.declaration.capturedAtUtc, "2026-10-02T15:00:00.000Z");
  writeFileSync(path, modified);
  const view = port.read();
  assert.equal(view.start.status, "OutcomeUnknown");
  assertNoClock(view.start);
  assert.equal(view.start.declarationEvidence, null);
  assert.deepEqual(view.score, { kind: "ScoreUnavailable" });
  assert.equal(port.recoverStart().status, "OutcomeUnknown");
  assert.equal(readFileSync(box.path("journal"), "utf8"), journal);
});

test("lost goal acknowledgement replays the original branded draft when no pending event survives", (t) => {
  const box = fixture(t);
  const port = openControlledUtcScoreMatch(box.deps);
  assert.equal(port.commitKickOff(box.declaration).status, "VerifiedStart");
  const goal = port.createGoalDraft(matchA.homeTeamId);
  let frontierOpens = 0;
  let receiptFd;
  const { fs } = box.deps;
  const faulted = openControlledUtcScoreMatch({ ...box.deps, fs: {
    ...fs,
    openSync(args) {
      const fd = fs.openSync(args);
      if (args.path.endsWith(".frontier") && ++frontierOpens === 2) receiptFd = fd;
      return fd;
    },
    closeSync(args) {
      const result = fs.closeSync(args);
      return args.fd === receiptFd ? -1 : result;
    },
  } });
  const uncertain = faulted.submitGoal(goal);
  assert.equal(uncertain.status, "OutcomeUnknown");
  const reopened = openControlledUtcScoreMatch(box.deps);
  assert.equal(reopened.read().pendingEvent, null);
  const replay = reopened.submitGoal(goal);
  assert.equal(replay.status, "ValidReplay");
  assert.equal(replay.recordId, uncertain.recordId);
  assertScore(reopened.read(), 1, 0);
  assert.equal(rows(box.path("journal")).length, 3);
});
