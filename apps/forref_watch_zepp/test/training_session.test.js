import test from "node:test";
import assert from "node:assert/strict";
import {
  TRAINING_PLAN,
  confirmTrainingStep,
  endTraining,
  expandTrainingPlan,
  formatTrainingClock,
  parseTrainingExecution,
  parseTrainingPlan,
  pauseTraining,
  plannedDurationMs,
  projectTraining,
  resumeTraining,
  startTraining,
  trainingHash,
} from "../utils/training_session.js";

const plan = {
  schema: TRAINING_PLAN,
  planId: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",
  revision: 1,
  name: "Interval",
  blocks: [
    { id: "11111111-1111-4111-8111-111111111111", role: "warmup", name: "Warm-up", durationMs: 600000 },
    {
      id: "22222222-2222-4222-8222-222222222222",
      role: "repeat",
      name: "Intervals",
      repetitions: 6,
      blocks: [
        { id: "33333333-3333-4333-8333-333333333333", role: "work", name: "Work", durationMs: 60000 },
        { id: "44444444-4444-4444-8444-444444444444", role: "recovery", name: "Recovery", durationMs: 90000 },
      ],
    },
    { id: "55555555-5555-4555-8555-555555555555", role: "cooldown", name: "Cooldown", durationMs: 300000 },
  ],
};

const T0 = 1_700_000_000_000;

test("the acceptance plan is 30 minutes and expands the repeat group", () => {
  const parsed = parseTrainingPlan(plan);
  assert.ok(parsed);
  assert.equal(trainingHash(parsed), "a5f6d7869dee2cfc42de40b41e402e3ae6d7154a800801a662d9d2d242c378b8");
  assert.equal(plannedDurationMs(parsed), 30 * 60 * 1000);
  assert.equal(formatTrainingClock(plannedDurationMs(parsed)), "30:00");
  const steps = expandTrainingPlan(parsed);
  assert.equal(steps.length, 14);
  assert.equal(steps[0].name, "Warm-up");
  assert.equal(steps[1].name, "Work");
  assert.equal(steps[1].repeatIndex, 1);
  assert.equal(steps[1].repeatTotal, 6);
  assert.equal(steps[12].repeatIndex, 6);
  assert.equal(steps[13].name, "Cooldown");
  assert.equal(parseTrainingPlan({ ...plan, blocks: [] }), null);
});

test("a timed session advances from the saved clock while the screen is asleep", () => {
  const session = startTraining(plan, "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb", T0);
  const asleep = projectTraining(session, T0 + 601000);
  assert.equal(asleep.uncertain, false);
  assert.equal(asleep.step.name, "Work");
  assert.equal(asleep.step.repeatIndex, 1);
  assert.equal(asleep.remainingMs, 59000);
  assert.equal(asleep.next.name, "Recovery");
  assert.equal(asleep.next.durationMs, 90000);
  const done = endTraining(session, T0 + 30 * 60 * 1000, "completed");
  assert.equal(done.end.reason, "completed");
  assert.equal(done.end.atUtc, T0 + 30 * 60 * 1000);
  assert.equal(projectTraining(done, T0 + 40 * 60 * 1000).status, "completed");
  assert.equal(projectTraining(done, T0 + 40 * 60 * 1000).activeMs, 30 * 60 * 1000);
});

test("pause, resume, and an early end keep the recorded progress", () => {
  let session = startTraining(plan, "cccccccc-cccc-4ccc-8ccc-cccccccccccc", T0);
  session = pauseTraining(session, T0 + 60000);
  assert.equal(projectTraining(session, T0 + 180000).status, "paused");
  assert.equal(projectTraining(session, T0 + 180000).activeMs, 60000);
  session = resumeTraining(session, T0 + 180000);
  const later = projectTraining(session, T0 + 720000);
  assert.equal(later.step.name, "Work");
  assert.equal(later.remainingMs, 60000);
  const early = endTraining(session, T0 + 14 * 60 * 1000, "ended-early");
  const summary = projectTraining(early, T0 + 20 * 60 * 1000);
  assert.equal(summary.status, "ended-early");
  assert.equal(summary.finished, false);
  assert.equal(summary.completedSteps, 2);
  assert.equal(summary.step.name, "Recovery");
  assert.equal(summary.activeMs, 12 * 60 * 1000);
  assert.equal(endTraining(early, T0 + 12 * 60 * 1000, "completed"), null);
});

test("two executions of one plan stay independent when the plan changes", () => {
  const first = startTraining(plan, "dddddddd-dddd-4ddd-8ddd-dddddddddddd", T0);
  const second = startTraining(plan, "eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee", T0 + 10);
  assert.notEqual(first.executionId, second.executionId);
  assert.equal(first.planHash, second.planHash);
  const edited = parseTrainingPlan({ ...plan, revision: 2, name: "Interval edited" });
  assert.notEqual(trainingHash(edited), first.planHash);
  assert.equal(first.planName, "Interval");
  assert.equal(parseTrainingExecution(JSON.parse(JSON.stringify(first))).executionId, first.executionId);
  assert.equal(parseTrainingExecution({ ...first, planName: "" }), null);
});

test("an open manual first step reloads at its confirmation and rejects future or backdated marks", () => {
  const { durationMs, ...manual } = plan.blocks[0];
  const session = startTraining({ ...plan, blocks: [manual, plan.blocks[2]] },
    "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb", T0);
  const confirmed = confirmTrainingStep(session, T0 + 4000);
  const reopened = parseTrainingExecution(JSON.parse(JSON.stringify(confirmed)));
  assert.ok(reopened);
  assert.equal(projectTraining(reopened, T0 + 7000).remainingMs, 297000);
  assert.equal(projectTraining(reopened, T0 + 3999).ok, false);
  assert.equal(parseTrainingExecution({ ...confirmed, end: { reason: "ended-early", atUtc: T0 + 3000 } }), null);
  assert.equal(parseTrainingExecution({ ...confirmed, confirms: [{ key: manual.id, atUtc: T0 - 1 }] }), null);
});
