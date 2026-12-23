import test from "node:test";
import assert from "node:assert/strict";
import { register } from "node:module";
import { resetPlatformFiles } from "./platform/fs_backend.js";

register("./platform/zos_hooks.js", import.meta.url);

const metrics = await import("../utils/training_metrics.js");
const session = await import("../utils/training_session.js");
const store = await import("../utils/training_store.js");
const sync = await import("../utils/training_sync.js");

const plan = {
  schema: "forref.training.plan.v1",
  planId: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",
  revision: 1,
  name: "Interval",
  blocks: [
    { id: "11111111-1111-4111-8111-111111111111", role: "warmup", name: "Warm-up", durationMs: 60000 },
  ],
};
const executionId = "dddddddd-dddd-4ddd-8ddd-dddddddddddd";

function move(body, lat, lon, elapsedMs, moving) {
  const observed = metrics.observePosition(body, { lat: lat, lon: lon, elapsedMs: elapsedMs }, moving !== false);
  const points = [];
  if (observed.point) {
    if (observed.broke) points.push(null);
    points.push(observed.point);
  }
  return { body: observed.body, points: points, broke: observed.broke };
}

test("heart rate, distance, and top speed come only from accepted samples", () => {
  let body = metrics.emptyTrainingBody();
  body = metrics.observeHeart(body, 20);
  body = metrics.observeHeart(body, 240);
  body = metrics.observeHeart(body, 142);
  body = metrics.observeHeart(body, 168.4);
  assert.equal(body.hrSamples, 2);
  assert.equal(body.hrSum, 142 + 168);
  assert.equal(body.hrMax, 168);

  let step = move(body, 44.4268, 26.1025, 0);
  body = step.body;
  assert.equal(step.points.length, 1);
  assert.equal(body.distanceMeters, 0);
  step = move(body, 44.42689, 26.1025, 5000);
  body = step.body;
  assert.ok(body.distanceMeters > 8 && body.distanceMeters < 15);
  assert.ok(body.maxSpeedMps > 1 && body.maxSpeedMps < 4);
  const accepted = body.distanceMeters;

  step = move(body, 44.426891, 26.1025, 8000);
  body = step.body;
  assert.equal(body.distanceMeters, accepted);
  assert.equal(step.points.length, 0);

  step = move(body, 44.4272, 26.1025, 9000, false);
  body = step.body;
  assert.equal(body.distanceMeters, accepted);
  assert.equal(step.points.length, 0);

  const record = metrics.metricsRecord(body);
  assert.equal(record.hrMax, 168);
  assert.equal(record.hrSamples, 2);
  assert.equal(record.distanceMeters, Math.round(accepted));
  assert.equal(record.trackPoints, 2);
  assert.equal(metrics.formatTrainingMeasure(null, { hr: "HR", km: "km", kmh: "km/h" }, null), "HR — · — km · — km/h");
  assert.match(metrics.formatTrainingMeasure(record, { hr: "HR", km: "km", kmh: "km/h" }, 150), /^HR 150 · 0\.0\d km · \d+\.\d km\/h$/);
});

test("a pause, a gap, and a spike break the path instead of filling it", () => {
  let body = metrics.emptyTrainingBody();
  body = move(body, 44.4268, 26.1025, 0).body;
  body = move(body, 44.42689, 26.1025, 5000).body;
  const distance = body.distanceMeters;
  let paused = move(body, 44.42689, 26.1025, 6000, false);
  body = paused.body;
  const resumed = move(body, 44.4271, 26.1025, 12000);
  assert.equal(resumed.broke, true);
  assert.equal(resumed.body.distanceMeters, distance);

  const gap = move(resumed.body, 44.428, 26.1025, 12000 + 20000);
  assert.equal(gap.broke, true);
  assert.equal(gap.body.distanceMeters, distance);

  let spiked = metrics.emptyTrainingBody();
  spiked = move(spiked, 44.4268, 26.1025, 0).body;
  spiked = move(spiked, 44.42689, 26.1025, 5000).body;
  const before = spiked.distanceMeters;
  const spike = move(spiked, 44.42704, 26.1025, 7000);
  assert.equal(spike.points.length, 0);
  assert.equal(spike.body.distanceMeters, before);
  assert.equal(spike.body.breakNext, true);
});

test("a stored session keeps measurements and an old session without them still opens", () => {
  resetPlatformFiles();
  const started = session.startTraining(plan, executionId, 1700000000000);
  assert.equal(started.metrics, undefined);
  const paused = session.pauseTraining(Object.assign({}, started, {
    metrics: {
      hrSamples: 2,
      hrSum: 300,
      hrMax: 160,
      distanceMeters: 1200,
      maxSpeedMps: 3.2,
      trackPoints: 4,
      trackTruncated: false,
    },
  }), 1700000005000);
  assert.equal(paused.metrics.hrMax, 160);
  assert.equal(session.parseTrainingExecution(paused).metrics.distanceMeters, 1200);
  assert.equal(session.parseTrainingExecution(started).metrics, undefined);
  const corrupt = Object.assign({}, started, { metrics: { hrSamples: -1 } });
  const kept = session.parseTrainingExecution(corrupt);
  assert.equal(kept.metrics, undefined);
  assert.equal(kept.executionId, executionId);

  const saved = store.saveTrainingExecution(paused);
  const track = store.saveTrainingTrack(executionId, [[0, 44.4268, 26.1025], null, [5000, 44.4271, 26.1025]]);
  assert.equal(track.points.length, 3);
  assert.equal(store.trainingTrack(executionId).points[1], null);
  assert.equal(store.trainingExecution(executionId).end, null);
  assert.equal(store.trainingTrack(executionId).points.length, 3);
  assert.ok(saved);
});

test("synchronization sends the path and still deletes it with the session", async () => {
  resetPlatformFiles();
  const started = session.startTraining(plan, executionId, 1700000000000);
  const ended = session.endTraining(Object.assign({}, started, {
    metrics: {
      hrSamples: 1,
      hrSum: 140,
      hrMax: 140,
      distanceMeters: 20,
      maxSpeedMps: 2,
      trackPoints: 2,
      trackTruncated: false,
    },
  }), 1700000030000, "ended-early");
  assert.ok(store.saveTrainingExecution(ended));
  assert.ok(store.saveTrainingTrack(executionId, [[0, 44.4268, 26.1025], [4000, 44.4269, 26.1025]]));
  const { writeFileSync } = await import("./platform/fs_backend.js");
  const watchId = "11111111-1111-4111-8111-111111111111";
  writeFileSync({ path: "data://forref_watch_installation_v1.txt", data: watchId });
  writeFileSync({
    path: "data://forref_device_association_v2.json",
    data: JSON.stringify({
      state: "paired",
      watchInstallationId: watchId,
      associationId: "33333333-3333-4333-8333-333333333333",
      phoneInstallationId: "22222222-2222-4222-8222-222222222222",
    }),
  });
  let sent = null;
  const result = await sync.syncTraining((method, params) => {
    if (params && params.execution) sent = params.execution;
    if (params && params.execution) {
      return Promise.resolve({
        ok: true,
        synced: true,
        requestId: params.requestId,
        disposition: "received",
        executionId: params.execution.executionId,
        planHash: params.execution.planHash,
      });
    }
    return Promise.resolve({ ok: true, plans: [], hashes: [] });
  });
  assert.equal(result.ok, true);
  assert.equal(sent.metrics.hrMax, 140);
  assert.equal(sent.track.length, 2);
  assert.equal(store.trainingExecution(executionId), null);
  assert.equal(store.trainingTrack(executionId), null);
});

test("a stale plan reply cannot store a plan or confirm another revision", async () => {
  resetPlatformFiles();
  const { writeFileSync } = await import("./platform/fs_backend.js");
  const watchId = "11111111-1111-4111-8111-111111111111";
  writeFileSync({ path: "data://forref_watch_installation_v1.txt", data: watchId });
  writeFileSync({ path: "data://forref_device_association_v2.json", data: JSON.stringify({
    state: "paired", watchInstallationId: watchId, associationId: "33333333-3333-4333-8333-333333333333",
    phoneInstallationId: "22222222-2222-4222-8222-222222222222",
  }) });
  const planHash = session.trainingHash(session.parseTrainingPlan(plan));
  const exchange = (pull, receipt) => sync.syncTraining((method, params) =>
    params.planId
      ? { ok: true, stored: true, ...params, ...receipt }
      : { ok: true, requestId: params.requestId, plans: [plan], hashes: [planHash], ...pull });
  assert.equal((await exchange({ requestId: "stale" })).ok, false);
  assert.equal(store.trainingPlan(plan.planId), null);
  for (const change of [{ requestId: "stale" }, { planHash: "0".repeat(64) }, { revision: 2 }]) {
    const result = await exchange({}, change);
    assert.equal(result.stored, 0);
    assert.equal(result.ok, false);
    assert.equal(store.trainingPlan(plan.planId).name, plan.name);
  }
  assert.equal((await exchange()).stored, 1);
  let pulls = 0;
  const second = { ...plan, planId: "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb" };
  const batched = async (acknowledge) => sync.syncTraining((method, params) => {
    if (params.planId) return { ...params, ok: true, stored: acknowledge };
    const item = pulls++ === 0 ? plan : second;
    return { ok: true, requestId: params.requestId, plans: [item],
      hashes: [session.trainingHash(session.parseTrainingPlan(item))], remaining: item === plan ? 1 : 0 };
  });
  assert.equal((await batched(false)).ok, false);
  assert.equal(pulls, 1);
  assert.equal(store.trainingPlan(second.planId), null);
  pulls = 0;
  assert.equal((await batched(true)).stored, 2);
  assert.equal(pulls, 2);
  assert.ok(store.trainingPlan(second.planId));
});

test("the path stops at the point cap and says it is partial", () => {
  const body = metrics.emptyTrainingBody();
  body.trackPoints = metrics.TRACK_POINT_CAP;
  const observed = metrics.observePosition(body, { lat: 44.4268, lon: 26.1025, elapsedMs: 0 }, true);
  assert.equal(observed.point, null);
  assert.equal(observed.body.trackTruncated, true);
  assert.equal(metrics.metricsRecord(observed.body).trackTruncated, true);
});

test("training cleanup requires exact acknowledgement and resumes after interrupted local deletion", async () => {
  resetPlatformFiles();
  const fs = await import("./platform/fs_backend.js");
  const watchId = "11111111-1111-4111-8111-111111111111";
  fs.writeFileSync({ path: "data://forref_watch_installation_v1.txt", data: watchId });
  fs.writeFileSync({ path: "data://forref_device_association_v2.json", data: JSON.stringify({
    state: "paired", watchInstallationId: watchId, associationId: "33333333-3333-4333-8333-333333333333",
    phoneInstallationId: "22222222-2222-4222-8222-222222222222",
  }) });
  const start = 1700000000000;
  const scheduled = store.saveTrainingPlan({ ...plan, name: "Ședință" });
  const begun = session.startTraining(scheduled, executionId, start);
  assert.ok(store.saveTrainingExecution(session.endTraining(begun, start + 30000, "ended-early")));
  assert.ok(store.saveTrainingTrack(executionId, [[0, 44.4268, 26.1025]]));
  let pushes = 0;
  let exact = false;
  const reply = async (_, params) => {
    if (!params?.execution) return { ok: true, plans: [], hashes: [] };
    pushes++;
    return { ok: true, synced: true, requestId: exact ? params.requestId : "wrong",
      disposition: "duplicate", executionId, planHash: params.execution.planHash };
  };
  assert.equal((await sync.syncTraining(reply)).ok, false);
  assert.ok(store.trainingExecution(executionId));
  assert.ok(store.trainingTrack(executionId));

  assert.deepEqual(store.trainingPlan(plan.planId), scheduled);
  exact = true;
  fs.setRemoveFailure("data://forref_training_track." + executionId + ".json");
  assert.equal((await sync.syncTraining(reply)).ok, false);
  assert.equal(store.trainingExecution(executionId), null);
  assert.ok(store.trainingTrack(executionId));
  assert.ok(fs.platformPaths().some((path) => path.includes("forref_training_synced.")));
  fs.setRemoveFailure(null);
  assert.equal((await sync.syncTraining(reply)).ok, true);
  assert.equal(store.trainingTrack(executionId), null);
  assert.equal(store.trainingPlan(plan.planId), null);
  assert.equal(pushes, 2, "verified cleanup resumes without uploading an incomplete copy");
});
