import assert from "node:assert/strict";
import { mkdirSync, mkdtempSync, readdirSync, readFileSync as nodeRead, statSync as nodeStat, writeFileSync as nodeWrite } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

import { sha256Hex } from "../utils/sha256_hex.js";
import { stageMarker } from "../utils/watch_provision.js";
import { matchA, matchB, matchC, options } from "./fixtures/controlled_memory_fixture.js";
import { startFixture } from "./fixtures/controlled_start_fixture.js";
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
  sampleControlledClock,
  startControlledPreview,
} from "../utils/match_lifecycle.js";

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
  const sample = startFixture(dir).declaration;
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
  return { dir, fs, ctx, sample, admission };
}

function kickoff(box) {
  const designated = designateControlledMatch(box.ctx);
  assert.equal(designated.ok, true, designated.reason);
  const chosen = chooseKickoffTeam(box.fs, box.ctx.matchId, matchA.homeTeamId, designated.ticket, box.admission);
  assert.equal(chosen.ok, true, chosen.reason);
  return chosen;
}

function reopen(box) {
  return openActivatedLifecycle({ ...box.ctx, fs: box.fs });
}

function namesOf(dir) {
  const life = readdirSync(join(dir, "lifecycle"));
  const sport = readdirSync(dir).filter((name) => name !== "lifecycle");
  return life.concat(sport);
}

test("an activated match shows no score until the persistent start verifies", () => {
  const box = world();
  const opened = kickoff(box);
  const score = readControlledScore(box.ctx);
  assert.equal(score.score.kind, "ScoreUnavailable");
  assert.equal(score.score.text, "");
  assert.equal(opened.view.phase, "READY");
  const blocked = startControlledMatch(box.ctx, opened.ticket, { available: false, blocker: "zepp-monotonic-absent" });
  assert.equal(blocked.ok, false);
  assert.equal(blocked.blocker, "zepp-monotonic-absent");
  assert.equal(blocked.temporalProven, false);
  assert.equal(reopen(box).view.phase, "READY");
  assert.equal(namesOf(box.dir).some((name) => name.includes("controlled_match_memory")), false);
});

test("a verified start shows 0-0, goals update it, and a repeated confirmation does not", () => {
  const box = world();
  const opened = kickoff(box);
  const started = startControlledMatch(box.ctx, opened.ticket, {
    available: true,
    intentId: box.sample.intentId,
    capturedAt: box.sample.anchor.capturedAt,
    continuityDomainId: box.sample.anchor.continuityDomainId,
    monotonicElapsedMs: box.sample.anchor.monotonicElapsedMs,
  });
  assert.equal(started.ok, true, started.reason);
  assert.equal(started.status, "VerifiedStart");
  assert.equal(started.temporalProven, false);
  assert.equal(started.officialMatchStarted, false);
  assert.equal(started.score.kind, "KnownScore");
  assert.equal(started.score.home, 0);
  assert.equal(started.score.away, 0);
  assert.equal(started.view.phase, "FIRST_HALF_RUNNING");
  assert.equal(started.view.openStartUtc, Date.parse(box.sample.anchor.capturedAt));
  const homeId = started.attachment.matchStartedRecordId;
  const periodId = started.attachment.periodStartedRecordId;
  assert.notEqual(homeId, periodId);

  const utc = started.view.openStartUtc;
  const early = sampleControlledClock(box.fs, box.ctx.matchId, utc + 5000, started.ticket);
  assert.equal(early.ok, true, early.reason);
  assert.equal(early.view.phase, "FIRST_HALF_RUNNING");
  const home = beginControlledGoal(box.ctx, early.ticket, matchA.homeTeamId);
  assert.equal(home.ok, true, home.reason);
  const first = confirmControlledGoal(box.ctx, early.ticket, home.draft);
  assert.equal(first.status, "Confirmed");
  assert.equal(first.score.home, 1);
  assert.equal(first.score.away, 0);
  const repeat = confirmControlledGoal(box.ctx, early.ticket, home.draft);
  assert.equal(repeat.status, "ValidReplay");
  assert.equal(repeat.score.home, 1);
  assert.equal(repeat.score.away, 0);
  const away = beginControlledGoal(box.ctx, early.ticket, matchA.awayTeamId);
  const second = confirmControlledGoal(box.ctx, early.ticket, away.draft);
  assert.equal(second.status, "Confirmed");
  assert.equal(second.score.home, 1);
  assert.equal(second.score.away, 1);
  const later = sampleControlledClock(box.fs, box.ctx.matchId, utc + 10000, early.ticket);
  assert.equal(later.ok, true, later.reason);
  assert.equal(later.view.phase, "FIRST_HALF_RUNNING");
  assert.equal(later.view.running, true);
  assert.notEqual(later.view.face, early.view.face);

  resetControlledMatchHost();
  resetMatchLifecycleForTests();
  const reopened = reopen(box);
  const kept = readControlledScore(box.ctx);
  assert.equal(kept.score.home, 1);
  assert.equal(kept.score.away, 1);
  assert.equal(kept.start.intentId, box.sample.intentId);
  assert.equal(kept.start.attachment.matchStartedRecordId, homeId);
  assert.equal(kept.start.attachment.periodStartedRecordId, periodId);
  const replay = startControlledMatch(box.ctx, reopened.ticket, {
    available: true,
    intentId: box.sample.intentId,
    capturedAt: box.sample.anchor.capturedAt,
    continuityDomainId: box.sample.anchor.continuityDomainId,
    monotonicElapsedMs: box.sample.anchor.monotonicElapsedMs,
  });
  assert.equal(replay.status, "ValidReplay");
  assert.equal(replay.score.home, 1);
  assert.equal(replay.score.away, 1);
  assert.equal(replay.attachment.matchStartedRecordId, homeId);
  assert.equal(namesOf(box.dir).some((name) => name.includes(matchB.matchId) || name.includes(matchC.matchId)), false);
  assert.equal(namesOf(box.dir).some((name) => name.includes("controlled_capture_v1") || name.includes("controlled_start_v1") || name.includes("goal_journal")), false);
});

test("an interrupted start does not attach the clock and an interrupted goal does not prove a new total", () => {
  const box = world();
  const opened = kickoff(box);
  const original = box.fs.openSync;
  box.fs.openSync = () => {
    throw new Error("interrupted");
  };
  const blocked = startControlledMatch(box.ctx, opened.ticket, {
    available: true,
    intentId: box.sample.intentId,
    capturedAt: box.sample.anchor.capturedAt,
    continuityDomainId: box.sample.anchor.continuityDomainId,
    monotonicElapsedMs: box.sample.anchor.monotonicElapsedMs,
  });
  assert.equal(blocked.ok, false);
  assert.notEqual(blocked.status, "VerifiedStart");
  assert.equal(reopen(box).view.phase, "READY");
  box.fs.openSync = original;
  resetControlledMatchHost();
  const started = startControlledMatch(box.ctx, opened.ticket, {
    available: true,
    intentId: box.sample.intentId,
    capturedAt: box.sample.anchor.capturedAt,
    continuityDomainId: box.sample.anchor.continuityDomainId,
    monotonicElapsedMs: box.sample.anchor.monotonicElapsedMs,
  });
  assert.equal(started.ok, true, started.reason);
  assert.equal(started.score.home, 0);
  let failJournal = false;
  box.fs.openSync = (request) => {
    if (failJournal && String(request.path).endsWith(".journal")) throw new Error("interrupted");
    return original(request);
  };
  const draft = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  assert.equal(draft.ok, true, draft.reason);
  failJournal = true;
  const pending = confirmControlledGoal(box.ctx, started.ticket, draft.draft);
  assert.notEqual(pending.status, "Confirmed");
  assert.notEqual(pending.score.kind === "KnownScore" && pending.score.home === 1, true);
  const closed = controlledLifecycleCommand({
    ...box.ctx,
    intent: "FULL_TIME",
    utc: started.view.openStartUtc + 1000,
    ticket: started.ticket,
    confirmed: true,
  });
  assert.equal(closed.reason, "event-unresolved");
  assert.equal(reopen(box).view.phase, "FIRST_HALF_RUNNING");
  const replay = startControlledMatch(box.ctx, started.ticket, null);
  assert.equal(replay.status, "ValidReplay");
  const held = readControlledScore(box.ctx);
  const retained = JSON.parse(box.fs.readFileSync({ path: "data://forref_watch_controlled_goal_draft_v1." + box.ctx.matchId + ".txt" }));
  assert.equal(retained.captureIntentId, draft.draft.captureIntentId);
  assert.equal(retained.admission, "submitted");
  if (held.pendingEvent) assert.equal(held.pendingEvent.captureIntentId, draft.draft.captureIntentId);
  assert.notEqual(held.score.kind === "KnownScore" && held.score.home === 1, true);
  failJournal = false;
  const recovered = recoverControlledEvent(box.ctx, started.ticket);
  assert.equal(recovered.status, "Confirmed");
  assert.equal(recovered.score.home, 1);
  assert.equal(recovered.score.away, 0);
  const again = confirmControlledGoal(box.ctx, started.ticket, draft.draft);
  assert.equal(again.status, "ValidReplay");
  assert.equal(again.score.home, 1);
});

test("a stale callback and a goal after closure are refused", () => {
  const box = world();
  const opened = kickoff(box);
  const started = startControlledMatch(box.ctx, opened.ticket, {
    available: true,
    intentId: box.sample.intentId,
    capturedAt: box.sample.anchor.capturedAt,
    continuityDomainId: box.sample.anchor.continuityDomainId,
    monotonicElapsedMs: box.sample.anchor.monotonicElapsedMs,
  });
  assert.equal(started.ok, true, started.reason);
  bindLifecyclePage(started.ticket);
  const stale = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  assert.equal(stale.ok, false);
  assert.equal(stale.reason, "stale-page");
  const fresh = bindLifecyclePage(reopen(box).ticket);
  let ticket = fresh;
  const utc = started.view.openStartUtc;
  const command = (intent, at, confirmed) => {
    const result = controlledLifecycleCommand({ ...box.ctx, intent: intent, utc: at, ticket: ticket, confirmed: confirmed });
    assert.equal(result.ok, true, result.reason + " " + intent);
    ticket = result.ticket;
    return result;
  };
  command("PAUSE", utc + 1000, false);
  const paused = beginControlledGoal(box.ctx, ticket, matchA.homeTeamId);
  assert.equal(paused.ok, true, paused.reason);
  const again = beginControlledGoal(box.ctx, ticket, matchA.awayTeamId);
  assert.equal(again.reason, "draft-unresolved");
  assert.equal(again.draft.captureIntentId, paused.draft.captureIntentId);
  command("RESUME", utc + 2000, false);
  command("SUSPEND_GAME", utc + 3000, true);
  const suspended = beginControlledGoal(box.ctx, ticket, matchA.homeTeamId);
  assert.equal(suspended.reason, "draft-unresolved");
  assert.equal(suspended.draft.captureIntentId, paused.draft.captureIntentId);
  command("RESUME_GAME", utc + 4000, false);
  command("END_FIRST_HALF", utc + 5000, true);
  command("START_SECOND_HALF", utc + 6000, false);
  command("FULL_TIME", utc + 7000, true);
  const closed = beginControlledGoal(box.ctx, ticket, matchA.awayTeamId);
  assert.equal(closed.reason, "draft-unresolved");
  assert.equal(closed.draft.captureIntentId, paused.draft.captureIntentId);
  const score = readControlledScore(box.ctx);
  assert.equal(score.score.home, 0);
  assert.equal(score.score.away, 0);
});

test("terminal closure refuses a new goal when no draft is waiting", () => {
  const box = world();
  const opened = kickoff(box);
  const started = startControlledMatch(box.ctx, opened.ticket, {
    available: true,
    intentId: box.sample.intentId,
    capturedAt: box.sample.anchor.capturedAt,
    continuityDomainId: box.sample.anchor.continuityDomainId,
    monotonicElapsedMs: box.sample.anchor.monotonicElapsedMs,
  });
  let ticket = started.ticket;
  const utc = started.view.openStartUtc;
  const command = (intent, at, confirmed) => {
    const result = controlledLifecycleCommand({ ...box.ctx, intent: intent, utc: at, ticket: ticket, confirmed: confirmed });
    assert.equal(result.ok, true, result.reason + " " + intent);
    ticket = result.ticket;
  };
  command("END_FIRST_HALF", utc + 1000, true);
  assert.equal(beginControlledGoal(box.ctx, ticket, matchA.homeTeamId).reason, "goal-phase");
  command("START_SECOND_HALF", utc + 2000, false);
  command("FULL_TIME", utc + 3000, true);
  assert.equal(beginControlledGoal(box.ctx, ticket, matchA.homeTeamId).reason, "goal-phase");
});

test("a running preview is not promoted and the page callbacks use the unified host", () => {
  const box = world();
  const opened = openActivatedLifecycle({ ...box.ctx, fs: box.fs });
  const chosen = chooseKickoffTeam(box.fs, box.ctx.matchId, matchA.homeTeamId, opened.ticket, box.admission);
  const preview = startControlledPreview(box.fs, box.ctx.matchId, 1_700_000_000_000, chosen.ticket, box.admission);
  assert.equal(preview.ok, true, preview.reason);
  const marked = designateControlledMatch(box.ctx);
  assert.equal(marked.reason, "preview-not-promoted");
  assert.equal(namesOf(box.dir).some((name) => name.includes("controlled_match_memory")), false);
  const host = nodeRead(new URL("../utils/controlled_match_host.js", import.meta.url), "utf8");
  const toss = nodeRead(new URL("../page/gt/toss/index.page.js", import.meta.url), "utf8");
  const live = nodeRead(new URL("../page/gt/match-live/index.page.js", import.meta.url), "utf8");
  const goal = nodeRead(new URL("../page/gt/goal/index.page.js", import.meta.url), "utf8");
  const controls = nodeRead(new URL("../page/gt/match-controls/index.page.js", import.meta.url), "utf8");
  const device = nodeRead(new URL("../utils/match_lifecycle_device.js", import.meta.url), "utf8");
  assert.equal(host.includes("openControlledWatchMatch"), true);
  assert.equal(host.includes("openControlledWatchCapture"), false);
  assert.equal(host.includes("openControlledWatchStart"), false);
  assert.equal(toss.includes("beginDeviceControlledStart"), true);
  assert.equal(toss.includes("deviceStartSample"), true);
  assert.equal(live.includes("readDeviceControlledScore"), true);
  assert.equal(live.includes("0-0"), false);
  assert.equal(live.includes("0–0"), false);
  assert.equal(goal.includes("beginDeviceGoal"), true);
  assert.equal(goal.includes("confirmDeviceGoal"), true);
  assert.equal(goal.includes("recoverDeviceEvent"), true);
  assert.equal(goal.includes("cancelDeviceGoal"), true);
  assert.equal(goal.includes("openLocalGoal"), false);
  assert.equal(controls.includes("event-unresolved"), true);
  assert.equal(device.includes("controlledLifecycleCommand"), true);
  assert.equal(device.includes("startSampleFromProbe"), true);
  const probe = nodeRead(new URL("../utils/device_time_probe.js", import.meta.url), "utf8");
  assert.equal(probe.includes("zepp-monotonic-absent"), true);
  assert.equal(probe.includes("available: false"), true);
});

test("unreadable evidence is not replaced and the intent serial survives restart", () => {
  const absent = startSampleFromProbe(probeTimeSources(null));
  assert.equal(absent.available, false);
  assert.equal(absent.blocker, "zepp-monotonic-absent");
  assert.equal(Object.hasOwn(absent, "monotonicElapsedMs"), false);
  const present = startSampleFromProbe(probeTimeSources({ getTime() {}, getUptime() {} }));
  assert.equal(present.available, false);
  assert.equal(present.blocker, "monotonic-present-unadopted");
  assert.equal(present.adopted, false);

  const box = world();
  const opened = kickoff(box);
  const started = startControlledMatch(box.ctx, opened.ticket, {
    available: true,
    intentId: box.sample.intentId,
    capturedAt: box.sample.anchor.capturedAt,
    continuityDomainId: box.sample.anchor.continuityDomainId,
    monotonicElapsedMs: box.sample.anchor.monotonicElapsedMs,
  });
  const declarationName = "data://forref_watch_controlled_declaration_v1." + box.ctx.matchId + ".txt";
  const kept = box.fs.readFileSync({ path: declarationName });
  box.fs.writeFileSync({ path: declarationName, data: "{broken" });
  const blocked = recoverControlledStart(box.ctx, started.ticket);
  assert.equal(blocked.reason, "lifecycle-uncertain");
  assert.equal(box.fs.readFileSync({ path: declarationName }), "{broken");
  box.fs.writeFileSync({ path: declarationName, data: kept });
  const home = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  const away = beginControlledGoal(box.ctx, started.ticket, matchA.awayTeamId);
  assert.equal(away.draft.captureIntentId, home.draft.captureIntentId);
  box.fs.writeFileSync({ path: "data://forref_watch_controlled_goal_draft_v1." + box.ctx.matchId + ".txt", data: "{broken" });
  const unreadable = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  assert.equal(unreadable.reason, "lifecycle-uncertain");
  assert.equal(box.fs.readFileSync({ path: "data://forref_watch_controlled_goal_draft_v1." + box.ctx.matchId + ".txt" }), "{broken");
});

test("the intent serial continues after the runtime is reopened", () => {
  const box = world();
  const opened = kickoff(box);
  const started = startControlledMatch(box.ctx, opened.ticket, {
    available: true,
    intentId: box.sample.intentId,
    capturedAt: box.sample.anchor.capturedAt,
    continuityDomainId: box.sample.anchor.continuityDomainId,
    monotonicElapsedMs: box.sample.anchor.monotonicElapsedMs,
  });
  const first = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  const saved = confirmControlledGoal(box.ctx, started.ticket, first.draft);
  assert.equal(saved.status, "Confirmed");
  const before = JSON.parse(box.fs.readFileSync({ path: "data://forref_watch_controlled_designation_v1.txt" })).intentSerial;
  resetControlledMatchHost();
  resetMatchLifecycleForTests();
  const resumed = bindLifecyclePage(openActivatedLifecycle({ ...box.ctx, fs: box.fs }).ticket);
  const second = beginControlledGoal(box.ctx, resumed, matchA.awayTeamId);
  assert.equal(second.ok, true, second.reason);
  assert.notEqual(second.draft.captureIntentId, first.draft.captureIntentId);
  const after = JSON.parse(box.fs.readFileSync({ path: "data://forref_watch_controlled_designation_v1.txt" })).intentSerial;
  assert.equal(after, before + 1);
  assert.equal(second.draft.command.type, "GOAL");
  assert.equal(second.draft.command.teamId, matchA.awayTeamId);
  assert.equal(second.admission, "open");
});

test("a verified start replay leaves the clock unchanged after every temporal transition", () => {
  const box = world();
  const opened = kickoff(box);
  let ticket = startControlledMatch(box.ctx, opened.ticket, {
    available: true,
    intentId: box.sample.intentId,
    capturedAt: box.sample.anchor.capturedAt,
    continuityDomainId: box.sample.anchor.continuityDomainId,
    monotonicElapsedMs: box.sample.anchor.monotonicElapsedMs,
  }).ticket;
  const clockName = "data://forref_watch_lifecycle_v1." + box.ctx.matchId + ".txt";
  const steps = [
    ["PAUSE", 1000, false],
    ["RESUME", 2000, false],
    ["SUSPEND_GAME", 3000, true],
    ["RESUME_GAME", 4000, false],
    ["END_FIRST_HALF", 5000, true],
    ["START_SECOND_HALF", 6000, false],
    ["PAUSE", 7000, false],
    ["RESUME", 8000, false],
    ["FULL_TIME", 9000, true],
  ];
  const anchor = Date.parse(box.sample.anchor.capturedAt);
  steps.forEach((step, index) => {
    const moved = controlledLifecycleCommand({
      ...box.ctx,
      intent: step[0],
      utc: anchor + step[1],
      ticket: ticket,
      confirmed: step[2],
    });
    assert.equal(moved.ok, true, moved.reason + " " + step[0]);
    ticket = moved.ticket;
    const before = box.fs.readFileSync({ path: clockName });
    const replay = startControlledMatch(box.ctx, ticket, null);
    assert.equal(replay.ok, true, replay.reason + " replay " + step[0]);
    assert.equal(replay.status, "ValidReplay");
    assert.equal(replay.view.phase, moved.view.phase);
    assert.equal(replay.view.openStartUtc, moved.view.openStartUtc);
    assert.equal(replay.view.seq, moved.view.seq);
    assert.equal(box.fs.readFileSync({ path: clockName }), before);
    assert.equal(replay.attachment.matchStartedRecordId, moved.view ? replay.attachment.matchStartedRecordId : "");
    if (index === 0) assert.notEqual(replay.view.openStartUtc, anchor);
  });

  const abandoned = world();
  const away = kickoff(abandoned);
  let abandonTicket = startControlledMatch(abandoned.ctx, away.ticket, {
    available: true,
    intentId: abandoned.sample.intentId,
    capturedAt: abandoned.sample.anchor.capturedAt,
    continuityDomainId: abandoned.sample.anchor.continuityDomainId,
    monotonicElapsedMs: abandoned.sample.anchor.monotonicElapsedMs,
  }).ticket;
  const abandonAnchor = Date.parse(abandoned.sample.anchor.capturedAt);
  ["SUSPEND_GAME", "ABANDON_GAME"].forEach((intent, index) => {
    const moved = controlledLifecycleCommand({
      ...abandoned.ctx,
      intent: intent,
      utc: abandonAnchor + 1000 * (index + 1),
      ticket: abandonTicket,
      confirmed: true,
    });
    assert.equal(moved.ok, true, moved.reason + " " + intent);
    abandonTicket = moved.ticket;
    const name = "data://forref_watch_lifecycle_v1." + abandoned.ctx.matchId + ".txt";
    const before = abandoned.fs.readFileSync({ path: name });
    const replay = startControlledMatch(abandoned.ctx, abandonTicket, null);
    assert.equal(replay.ok, true, replay.reason);
    assert.equal(replay.view.phase, moved.view.phase);
    assert.equal(replay.view.openStartUtc, moved.view.openStartUtc);
    assert.equal(abandoned.fs.readFileSync({ path: name }), before);
  });
});

test("an open home draft is not an away goal and a lost acknowledgement cannot score twice", () => {
  const box = world();
  const opened = kickoff(box);
  const started = startControlledMatch(box.ctx, opened.ticket, {
    available: true,
    intentId: box.sample.intentId,
    capturedAt: box.sample.anchor.capturedAt,
    continuityDomainId: box.sample.anchor.continuityDomainId,
    monotonicElapsedMs: box.sample.anchor.monotonicElapsedMs,
  });
  const home = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  assert.equal(home.admission, "open");
  assert.equal(home.teamId, matchA.homeTeamId);
  const away = beginControlledGoal(box.ctx, started.ticket, matchA.awayTeamId);
  assert.equal(away.reason, "draft-unresolved");
  assert.equal(away.teamId, matchA.homeTeamId);
  assert.equal(away.draft.captureIntentId, home.draft.captureIntentId);
  const silent = recoverControlledEvent(box.ctx, started.ticket);
  assert.equal(silent.reason, "draft-open");
  assert.equal(readControlledScore(box.ctx).score.home, 0);
  const cancelled = cancelControlledGoal(box.ctx, started.ticket, home.draft);
  assert.equal(cancelled.ok, true, cancelled.reason);
  assert.equal(cancelled.score.home, 0);
  const again = beginControlledGoal(box.ctx, started.ticket, matchA.homeTeamId);
  assert.equal(again.ok, true, again.reason);
  assert.notEqual(again.draft.captureIntentId, home.draft.captureIntentId);
  const original = box.fs.writeFileSync.bind(box.fs);
  box.fs.writeFileSync = (request) => {
    if (String(request.data || "").indexOf("\"admission\":\"settled\"") >= 0) throw new Error("lost-ack");
    return original(request);
  };
  const lost = confirmControlledGoal(box.ctx, started.ticket, again.draft);
  assert.equal(lost.ok, false);
  assert.equal(lost.status, "Confirmed");
  assert.equal(lost.settlement, "unverified");
  assert.equal(lost.score.home, 1);
  assert.equal(lost.pendingEvent, null);
  const serial = JSON.parse(box.fs.readFileSync({ path: "data://forref_watch_controlled_designation_v1.txt" })).intentSerial;
  box.fs.writeFileSync = original;
  resetControlledMatchHost();
  resetMatchLifecycleForTests();
  const resumed = bindLifecyclePage(openActivatedLifecycle({ ...box.ctx, fs: box.fs }).ticket);
  const retry = beginControlledGoal(box.ctx, resumed, matchA.awayTeamId);
  assert.equal(retry.reason, "draft-unresolved");
  assert.equal(retry.teamId, matchA.homeTeamId);
  assert.equal(retry.draft.captureIntentId, again.draft.captureIntentId);
  assert.equal(retry.admission, "submitted");
  const verified = confirmControlledGoal(box.ctx, resumed, retry.draft);
  assert.equal(verified.status, "ValidReplay");
  assert.equal(verified.score.home, 1);
  assert.equal(verified.admission, "settled");
  assert.equal(JSON.parse(box.fs.readFileSync({ path: "data://forref_watch_controlled_designation_v1.txt" })).intentSerial, serial);
});
