import assert from "node:assert/strict";
import { mkdirSync, mkdtempSync, readdirSync, readFileSync as nodeRead, statSync as nodeStat, writeFileSync as nodeWrite } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

import { sha256Hex } from "../utils/sha256_hex.js";
import { stageMarker } from "../utils/watch_provision.js";
import { CONTROLLED_MATCH_NAMESPACE, CONTROLLED_UTC_SCORE_NAMESPACE } from "../utils/controlled_match_memory.js";
import { CONTROLLED_UTC_SCORE_VERSION, openControlledWatchMatch } from "../utils/controlled_watch_capture.js";
import { matchA, options } from "./fixtures/controlled_memory_fixture.js";
import { unifiedMatchFixture } from "./fixtures/controlled_unified_match_fixture.js";
import { probeTimeSources, startSampleFromProbe } from "../utils/device_time_probe.js";
import {
  beginControlledGoal,
  cancelControlledGoal,
  confirmControlledGoal,
  controlledLifecycleCommand,
  designateControlledMatch,
  readControlledScore,
  recoverControlledEvent,
  recoverControlledStart,
  resetControlledMatchHost,
  startControlledMatch,
} from "../utils/controlled_match_host.js";
import {
  bindLifecyclePage,
  chooseKickoffTeam,
  openActivatedLifecycle,
  resetMatchLifecycleForTests,
  startControlledPreview,
} from "../utils/match_lifecycle.js";

const STAMP = "2026-10-02T12:00:00.000Z";

function hybrid(dir, baseFs) {
  const life = join(dir, "lifecycle");
  mkdirSync(life, { recursive: true });
  return {
    ...baseFs,
    writeFileSync({ path, data }) {
      const remote = String(path).startsWith("data://");
      const name = remote ? String(path).slice("data://".length) : path;
      nodeWrite(join(remote ? life : dir, name), data);
    },
    readFileSync(request) {
      if (String(request.path).startsWith("data://")) {
        return nodeRead(join(life, String(request.path).slice("data://".length)), "utf8");
      }
      return baseFs.readFileSync(request);
    },
    statSync(request) {
      if (String(request.path).startsWith("data://")) {
        return nodeStat(join(life, String(request.path).slice("data://".length)));
      }
      return baseFs.statSync(request);
    },
  };
}

function world() {
  resetMatchLifecycleForTests();
  resetControlledMatchHost();
  const dir = mkdtempSync(join(tmpdir(), "forref-live-"));
  const base = options(dir);
  const fs = hybrid(dir, base.fs);
  const openProvision = (rootName) => {
    const store = base.openProvision(rootName);
    if (!store) return null;
    const text = store.readRoot().text;
    return {
      readRoot: () => ({ status: "ok", text: text }),
      readAdmission: () => ({ status: "ok", text: stageMarker(sha256Hex(text), "WATCH_ACTIVATED") }),
    };
  };
  const ctx = {
    matchId: matchA.matchId,
    lifecycleFs: fs,
    sportingFs: fs,
    registry: base.registry,
    installation: base.installation,
    openProvision: openProvision,
    fixtureRecordedAt: () => "2026-10-02T12:05:00.000Z",
  };
  const admission = { registry: ctx.registry, installation: ctx.installation, openProvision: ctx.openProvision };
  return { dir, fs, ctx, admission };
}

function kickoff(box) {
  const designated = designateControlledMatch(box.ctx);
  assert.equal(designated.ok, true, designated.reason);
  const chosen = chooseKickoffTeam(box.fs, box.ctx.matchId, matchA.homeTeamId, designated.ticket, box.admission);
  assert.equal(chosen.ok, true, chosen.reason);
  return chosen;
}

function begin(box, ticket, stamp = STAMP) {
  return startControlledMatch(box.ctx, ticket, stamp);
}

function journal(box) {
  return box.fs.readFileSync({ path: CONTROLLED_UTC_SCORE_NAMESPACE + box.ctx.matchId + ".journal" });
}

function designation(box) {
  return JSON.parse(box.fs.readFileSync({ path: "data://forref_watch_controlled_utc_score_designation_v1.txt" }));
}

test("an activated match shows no score until the UTC declaration verifies", () => {
  const box = world();
  const opened = kickoff(box);
  const score = readControlledScore(box.ctx);
  assert.equal(score.score.kind, "ScoreUnavailable");
  assert.equal(score.elapsedTime.status, "unavailable");
  assert.equal(opened.view.phase, "READY");
  const blocked = startControlledMatch(box.ctx, opened.ticket, "");
  assert.equal(blocked.ok, false);
  assert.equal(blocked.blocker, "utc-absent");
  assert.equal(opened.view.phase, "READY");
});

test("a UTC-only start shows 0-0 and goals reach 1-1 without changing the clock", () => {
  const box = world();
  const opened = kickoff(box);
  const started = begin(box, opened.ticket);
  assert.equal(started.ok, true, started.reason);
  assert.equal(started.status, "VerifiedStart");
  assert.equal(started.attachment, null);
  assert.equal(started.elapsedTime.status, "unavailable");
  assert.equal(started.officialPeriodStarted, false);
  assert.equal(started.score.home, 0);
  assert.equal(started.score.away, 0);
  assert.equal(started.view.phase, "READY");
  assert.equal(started.view.openStartUtc, null);
  assert.notEqual(started.declarationEvidence.matchStartedRecordId, started.declarationEvidence.periodStartedRecordId);
  const home = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  assert.equal(home.ok, true, home.reason);
  assert.equal(home.draft.fixtureVersion, CONTROLLED_UTC_SCORE_VERSION);
  const first = confirmControlledGoal(box.ctx, started.ticket, home.draft);
  assert.equal(first.status, "Confirmed");
  assert.equal(first.score.text, "1–0");
  const repeated = confirmControlledGoal(box.ctx, started.ticket, home.draft);
  assert.equal(repeated.status, "ValidReplay");
  assert.equal(repeated.score.home, 1);
  const away = beginControlledGoal(box.ctx, started.ticket, matchA.awayTeamId);
  const second = confirmControlledGoal(box.ctx, started.ticket, away.draft);
  assert.equal(second.status, "Confirmed");
  assert.equal(second.score.away, 1);
  assert.equal(second.score.text, "1–1");
  const before = journal(box);
  resetControlledMatchHost();
  resetMatchLifecycleForTests();
  const resumed = bindLifecyclePage(openActivatedLifecycle({ ...box.ctx, fs: box.fs }).ticket);
  const replay = begin(box, resumed, STAMP);
  assert.equal(replay.status, "ValidReplay");
  assert.equal(replay.score.home, 1);
  assert.equal(replay.score.away, 1);
  assert.equal(journal(box), before);
  assert.equal(replay.view.phase, "READY");
});

test("start recovery leaves a pending goal untouched and a lost acknowledgement is not a second goal", () => {
  const box = world();
  const opened = kickoff(box);
  const started = begin(box, opened.ticket);
  const home = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  const original = box.fs.writeFileSync.bind(box.fs);
  const originalOpen = box.fs.openSync.bind(box.fs);
  let journalOpens = 0;
  box.fs.openSync = (args) => {
    if (String(args.path).endsWith(".journal") && ++journalOpens === 1) throw new Error("interrupted");
    return originalOpen(args);
  };
  const failed = confirmControlledGoal(box.ctx, started.ticket, home.draft);
  assert.equal(failed.ok, false);
  box.fs.openSync = originalOpen;
  const during = readControlledScore(box.ctx);
  assert.equal(during.pendingEvent.captureIntentId, home.draft.captureIntentId);
  assert.notEqual(during.score.kind === "KnownScore" && during.score.home === 1, true);
  const recoveredStart = recoverControlledStart(box.ctx, started.ticket);
  assert.equal(recoveredStart.ok, true, recoveredStart.reason);
  assert.equal(recoveredStart.pendingEvent.captureIntentId, home.draft.captureIntentId);
  assert.notEqual(recoveredStart.score.kind === "KnownScore" && recoveredStart.score.home === 1, true);
  const goal = recoverControlledEvent(box.ctx, started.ticket, home.draft);
  assert.equal(goal.status, "Confirmed");
  assert.equal(goal.score.home, 1);

  const again = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  box.fs.writeFileSync = (request) => {
    if (String(request.data || "").indexOf("\"admission\":\"settled\"") >= 0) throw new Error("lost-ack");
    return original(request);
  };
  const lost = confirmControlledGoal(box.ctx, started.ticket, again.draft);
  assert.equal(lost.ok, false);
  assert.equal(lost.status, "Confirmed");
  assert.equal(lost.pendingEvent, null);
  assert.equal(lost.score.home, 2);
  const serial = designation(box).intentSerial;
  box.fs.writeFileSync = original;
  resetControlledMatchHost();
  resetMatchLifecycleForTests();
  const ticket = bindLifecyclePage(openActivatedLifecycle({ ...box.ctx, fs: box.fs }).ticket);
  const retry = beginControlledGoal(box.ctx, ticket, matchA.awayTeamId);
  assert.equal(retry.teamId, matchA.homeTeamId);
  assert.equal(retry.draft.captureIntentId, again.draft.captureIntentId);
  assert.equal(retry.draft.fixtureVersion, CONTROLLED_UTC_SCORE_VERSION);
  const verified = recoverControlledEvent(box.ctx, ticket, retry.draft);
  assert.equal(verified.status, "ValidReplay");
  assert.equal(verified.score.home, 2);
  assert.equal(verified.score.away, 0);
  assert.equal(designation(box).intentSerial, serial);
});

test("an open home draft is not submitted or relabelled, and empty evidence is not recreated", () => {
  const box = world();
  const opened = kickoff(box);
  const started = begin(box, opened.ticket);
  const home = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  const away = beginControlledGoal(box.ctx, started.ticket, matchA.awayTeamId);
  assert.equal(away.reason, "draft-unresolved");
  assert.equal(away.teamId, matchA.homeTeamId);
  const silent = recoverControlledEvent(box.ctx, started.ticket, home.draft);
  assert.equal(silent.reason, "draft-open");
  assert.equal(readControlledScore(box.ctx).score.home, 0);
  const other = recoverControlledEvent(box.ctx, started.ticket, { captureIntentId: "other", command: { teamId: matchA.awayTeamId, type: "GOAL" } });
  assert.equal(other.reason, "stale-callback");
  const cancelled = cancelControlledGoal(box.ctx, started.ticket, home.draft);
  assert.equal(cancelled.ok, true, cancelled.reason);
  assert.equal(cancelled.score.home, 0);
  const name = "data://forref_watch_controlled_utc_score_declaration_v1." + box.ctx.matchId + ".txt";
  const kept = box.fs.readFileSync({ path: name });
  box.fs.writeFileSync({ path: name, data: "" });
  resetControlledMatchHost();
  const blocked = begin(box, started.ticket, "2026-10-02T13:00:00.000Z");
  assert.equal(blocked.reason, "lifecycle-uncertain");
  assert.equal(box.fs.readFileSync({ path: name }), "");
  box.fs.writeFileSync({ path: name, data: kept });
});

test("the allocator does not rewind across an interrupted allocation or contradict sporting history", () => {
  const box = world();
  const opened = kickoff(box);
  const started = begin(box, opened.ticket);
  const before = designation(box).intentSerial;
  const original = box.fs.writeFileSync.bind(box.fs);
  box.fs.writeFileSync = (request) => {
    if (String(request.path).indexOf("utc_score_designation") >= 0) throw new Error("allocator-interrupted");
    return original(request);
  };
  const blocked = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  assert.equal(blocked.ok, false);
  box.fs.writeFileSync = original;
  assert.equal(designation(box).intentSerial, before);
  const home = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  assert.equal(home.ok, true, home.reason);
  assert.equal(designation(box).intentSerial, before + 1);
  const row = designation(box);
  row.intentSerial = 0;
  box.fs.writeFileSync({ path: "data://forref_watch_controlled_utc_score_designation_v1.txt", data: JSON.stringify(row) });
  confirmControlledGoal(box.ctx, started.ticket, home.draft);
  const contradicted = beginControlledGoal(box.ctx, started.ticket, matchA.awayTeamId);
  assert.equal(contradicted.reason, "allocator-contradiction");
  assert.equal(readControlledScore(box.ctx).score.home, 1);
});

test("terminal closure refuses a fresh goal and leaves the clock ready", () => {
  const box = world();
  const opened = kickoff(box);
  const started = begin(box, opened.ticket);
  const closed = controlledLifecycleCommand({
    ...box.ctx,
    intent: "FULL_TIME",
    utc: Date.parse(STAMP),
    ticket: started.ticket,
    confirmed: true,
  });
  assert.equal(closed.ok, true, closed.reason);
  assert.equal(closed.view.phase, "READY");
  assert.equal(closed.officialMatchEnded, false);
  const refused = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  assert.equal(refused.reason, "score-closed");
  assert.equal(readControlledScore(box.ctx).score.home, 0);
});

test("a stale callback is refused and the monotonic fixture stays isolated", () => {
  const box = world();
  const opened = kickoff(box);
  const started = begin(box, opened.ticket);
  bindLifecyclePage(started.ticket);
  const stale = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  assert.equal(stale.ok, false);
  assert.equal(readControlledScore(box.ctx).score.kind, "KnownScore");
  const monotonic = unifiedMatchFixture(box.dir, matchA);
  const mono = openControlledWatchMatch({ ...monotonic.deps, fs: box.fs });
  assert.equal(mono.commitKickOff(monotonic.declaration).status, "VerifiedStart");
  resetControlledMatchHost();
  const live = bindLifecyclePage(openActivatedLifecycle({ ...box.ctx, fs: box.fs }).ticket);
  const crossed = begin(box, live);
  assert.equal(crossed.reason, "cross-mode");
  assert.equal(readdirSync(box.dir).some((name) => name.startsWith(CONTROLLED_MATCH_NAMESPACE)), true);
  assert.equal(readdirSync(box.dir).some((name) => name.startsWith(CONTROLLED_UTC_SCORE_NAMESPACE)), true);
});

test("a running clock preview is not the score test and the pages use the UTC port", () => {
  const box = world();
  const opened = openActivatedLifecycle({ ...box.ctx, fs: box.fs });
  const chosen = chooseKickoffTeam(box.fs, box.ctx.matchId, matchA.homeTeamId, opened.ticket, box.admission);
  const preview = startControlledPreview(box.fs, box.ctx.matchId, 1_700_000_000_000, chosen.ticket, box.admission);
  assert.equal(preview.ok, true, preview.reason);
  assert.equal(preview.view.phase, "FIRST_HALF_RUNNING");
  const marked = designateControlledMatch(box.ctx);
  assert.equal(marked.reason, "preview-not-promoted");
  const host = nodeRead(new URL("../utils/controlled_match_host.js", import.meta.url), "utf8");
  const toss = nodeRead(new URL("../page/gt/toss/index.page.js", import.meta.url), "utf8");
  const live = nodeRead(new URL("../page/gt/match-live/index.page.js", import.meta.url), "utf8");
  const goal = nodeRead(new URL("../page/gt/goal/index.page.js", import.meta.url), "utf8");
  assert.equal(host.includes("openControlledUtcScoreMatch"), true);
  assert.equal(host.includes("openControlledWatchMatch"), false);
  assert.equal(host.includes("startControlledPreview"), false);
  assert.equal(toss.includes("beginDeviceControlledStart"), true);
  assert.equal(toss.includes("startDevicePreview"), true);
  assert.equal(live.includes("elapsedUnavailable"), true);
  assert.equal(live.includes("scoreNotOfficial"), true);
  assert.equal(goal.includes("recoverDeviceEvent"), true);
  const probe = startSampleFromProbe(probeTimeSources(null));
  assert.equal(probe.available, false);
  assert.equal(probe.blocker, "zepp-monotonic-absent");
  assert.equal(Object.hasOwn(probe, "monotonicElapsedMs"), false);
});
