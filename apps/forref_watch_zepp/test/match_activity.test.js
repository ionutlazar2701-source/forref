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

test("152 device timeline persists HR, accepted movement, and break HR without adding playing minutes", () => {
  fs.resetPlatformFiles();
  let time = start;
  const recorder = createMatchActivity(fs, () => time, "Amazfit Bip 6");
  recorder.follow({ ...binding, period: 1, anchor: start, limit: 4500000 });
  for (let i = 0; i <= 2700; i++) {
    time = start + i * 1000;
    recorder.heart(140 + i % 10);
    if (i) recorder.movement(5, 1000);
  }
  recorder.follow({ ...binding, period: 1, anchor: null, limit: 4500000 });
  time += 30000;
  recorder.intervalHeart(120);
  assert.ok(recorder.beforeReturn(binding));
  const saved = readActivity(fs, binding);
  assert.ok(saved.activity.length > 13000);
  assert.equal(saved.detail.hr.length, 2702 * 8);
  assert.equal(saved.detail.motion.length, 2700 * 12);
  assert.equal(saved.detail.model, "Amazfit Bip 6");
  assert.equal(saved.rows.reduce((sum, row) => sum + row[2], 0), 2701);
  assert.equal(parseInt(saved.detail.hr.slice(-2), 36), 120);
  const reopened = createMatchActivity(fs, () => time, "Amazfit Bip 6");
  reopened.follow({ ...binding, period: 2, anchor: time, limit: 4500000 });
  reopened.heart(131);
  assert.ok(reopened.flush(true));
  assert.equal(readActivity(fs, binding).detail.hr.length, 2703 * 8);
});

test("152 explicit gaps and saturation are not stationary observations", async () => {
  const { motionWord, appendMotion, MOTION_CAP } = await import("../utils/physical_series.js");
  assert.equal(motionWord(1000, 1000, 5), "0000rs0rs0dw");
  assert.equal(motionWord(20000, 16000, 6), "");
  assert.equal(motionWord(1000, 1000, 15), "");
  const series = { motion: "0".repeat(MOTION_CAP) };
  appendMotion(series, 1000, 1000, 5);
  assert.equal(series.motionPartial, true);
  assert.equal(series.motion.length, MOTION_CAP);
});

test("long sensor attachments retain the existing interoperable digest", async () => {
  const { createHash } = await import("node:crypto");
  const { sha256Hex } = await import("../utils/sha256_hex.js");
  for (const n of [16383, 16384, 16439, 16440, 16448, 239999]) {
    const data = "T".repeat(n);
    assert.equal(sha256Hex(data), createHash("sha256").update(data).digest("hex"));
  }
});
