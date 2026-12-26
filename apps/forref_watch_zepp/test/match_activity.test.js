import test from "node:test";
import assert from "node:assert/strict";
import * as fs from "./platform/fs_backend.js";
import { createMatchTelemetry } from "../utils/telemetry.js";
import { createMatchActivity, readActivity } from "../utils/match_activity.js";

const start = 1700000000000;
const binding = { matchId: "22222222-2222-4222-8222-222222222222", documentHash: "a".repeat(64) };

test("match measurements resume after pause and restart without adding break data or GPS coordinates", () => {
  fs.resetPlatformFiles();
  let time = start;
  const engine = createMatchTelemetry({ activity: createMatchActivity(fs, () => time) });
  const follow = (phase, period, anchor) => engine.afterClock({
    phase, trust: "OBSERVED_UNVERIFIED", matchKey: "KICK_OFF-" + binding.matchId,
    openedAtMs: time - start,
    activity: { ...binding, period, anchor, limit: 4500000 },
  });
  const pulse = bpm => engine.onHr({ type: "sample", bpm, elapsedMs: time - start });
  const point = meters => engine.onGnss({ status: "A", lat: 0, lon: meters / 6371000 * 180 / Math.PI,
    elapsedMs: time - start, metaPresent: false });
  follow("FIRST_HALF_RUNNING", 1, start);
  pulse(120);
  point(0);
  time += 2000;
  pulse(140);
  point(6);
  pulse(0);
  engine.onHr({ type: "last", bpm: 105, elapsedMs: 2000 });
  engine.onHr({ type: "sample", bpm: 105, elapsedMs: 2000, provenance: "UNCERTAIN" });
  follow("FIRST_HALF_PAUSED", 1, null);
  time += 60000;
  pulse(181);
  assert.deepEqual(readActivity(fs, binding).rows, [[1, 0, 2, 260, 120, 140, 600, 2000, 300]]);
  follow("FIRST_HALF_RUNNING", 1, start + 60000);
  pulse(130);
  time += 60000;
  pulse(155);
  follow("HALF_TIME", 1, null);
  pulse(177);
  time += 900000;
  follow("SECOND_HALF_RUNNING", 2, time);
  pulse(142);
  follow("FULL_TIME", 2, null);
  pulse(199);
  time += 300000;
  follow("FIRST_HALF_RUNNING", 3, time);
  pulse(170);
  engine.release();
  const next = createMatchActivity(fs, () => time);
  next.follow({ ...binding, period: 4, anchor: time, limit: 2700000 });
  next.heart(161);
  next.flush(true);
  assert.deepEqual(readActivity(fs, binding).rows, [
    [1, 0, 3, 390, 120, 140, 600, 2000, 300],
    [1, 1, 1, 155, 155, 155, 0, 0, 0],
    [2, 0, 1, 142, 142, 142, 0, 0, 0],
    [3, 0, 1, 170, 170, 170, 0, 0, 0],
    [4, 0, 1, 161, 161, 161, 0, 0, 0],
  ]);
  assert.equal(readActivity(fs, { ...binding, documentHash: "b".repeat(64) }), null);
});

test("observed minutes fit in one attachment including 30 added minutes in every period", () => {
  fs.resetPlatformFiles();
  let time = start;
  const log = createMatchActivity(fs, () => time);
  for (let period = 1; period <= 4; period++) {
    const limit = (period < 3 ? 75 : 45) * 60000;
    const anchor = time;
    log.follow({ ...binding, period, limit, anchor });
    for (; time < anchor + limit; time += 1000) {
      log.heart(145);
      log.movement(6, 1000);
    }
    log.heart(200);
  }
  assert.ok(log.flush(true));
  const result = readActivity(fs, binding);
  assert.equal(result.rows.length, 240);
  assert.ok(result.activity.length < 13000);
  assert.equal(result.rows.at(-1)[5], 145);
});

test("very long custom halves remain bounded and a failed checkpoint can be retried before sync", () => {
  fs.resetPlatformFiles();
  let time = start, reject = true;
  const log = createMatchActivity({ ...fs, writeFileSync(args) {
    if (reject) throw new Error("storage");
    fs.writeFileSync(args);
  } }, () => time);
  for (const period of [1, 2]) {
    const limit = 1470 * 60000;
    const anchor = time;
    log.follow({ ...binding, period, limit, anchor });
    for (; time < anchor + limit; time += 60000) log.heart(125);
  }
  assert.equal(log.beforeReturn(binding), false);
  assert.equal(log.pending(), true);
  reject = false;
  assert.equal(log.beforeReturn(binding), true);
  assert.equal(log.pending(), false);
  const saved = readActivity(fs, binding);
  assert.equal(saved.rows.length, 228);
  assert.equal(saved.rows.reduce((sum, row) => sum + row[2], 0), 2940);
});
