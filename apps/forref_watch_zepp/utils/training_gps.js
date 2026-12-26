// Service -> page mailbox. Only the page commits track, metrics and execution.
// A block holds at most one minute, including when a page sleeps for hours.
import { readFileSync, statSync, writeFileSync, rmSync, readdirSync } from "@zos/fs";
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { cueGeneration } from "./training_cues.js";
import { trainingHash, projectTraining } from "./training_session.js";
import { readCheckpoint } from "./training_checkpoint.js";
import { liveUtc, utcSegmentFault } from "./utc_segment.js";

const fs = { readFileSync, statSync, writeFileSync };
const limit = 2304;
const prefix = id => "forref_gps_" + id + "_";
const path = (item, minute) => "data://" + prefix(item.executionId) + minute + ".json";
const binding = item => trainingHash([cueGeneration(item), item.planHash]);

function block(item, minute) {
  const raw = readExchangeFile(fs, path(item, minute), limit);
  if (raw.status !== "read") return [];
  try {
    const [key, rows, digest] = JSON.parse(raw.text);
    if (key === binding(item) && Array.isArray(rows) && rows.length <= 31 &&
        trainingHash([key, rows]) === digest) return rows;
  } catch { /* Never interpolate damaged samples. */ }
  return [];
}

export function clearGps(id, beforeMinute = Infinity) {
  const start = prefix(id);
  try {
    for (const name of readdirSync({ path: "data://" })) {
      if (name.startsWith(start) && /^\d+\.json$/.test(name.slice(start.length)) &&
          Number(name.slice(start.length, -5)) < beforeMinute) {
        try { rmSync({ path: "data://" + name }); } catch { /* Retry at finish. */ }
      }
    }
  } catch { /* A missing mailbox is not a recording. */ }
}

export function replayGps(item, after, through, visit) {
  const start = item.startedAtUtc;
  let last = Math.max(start - 1, after ?? start - 1);
  if (!Number.isSafeInteger(through) || through - start > 86400000) return;
  for (let m = Math.max(0, Math.floor((last - start) / 60000)); m <= Math.floor((through - start) / 60000); m++) {
    for (const row of block(item, m)) {
      if (!Array.isArray(row)) continue;
      const [elapsedMs, lat, lon] = row;
      const at = start + elapsedMs;
      if (!Number.isSafeInteger(elapsedMs) || Math.floor(elapsedMs / 60000) !== m ||
          at <= last || at > through || !Number.isFinite(lat) || !Number.isFinite(lon) ||
          Math.abs(lat) > 90 || Math.abs(lon) > 180) continue;
      visit({ elapsedMs, lat, lon });
      last = at;
    }
  }
}

export function backgroundGps({ Geolocation, readSchedule, trainingExecution, getSettings }) {
  let sensor, item, generation, last, closed;
  function observe() {
    try {
      const now = liveUtc();
      if (closed || !now || (last && now - last < 2000) || sensor.getStatus() !== "A") return;
      const plan = readSchedule();
      if (!plan) return;
      if (!item || generation !== plan.generation) {
        item = trainingExecution(plan.id);
        generation = plan.generation;
      }
      if (!item || item.end || cueGeneration(item) !== generation) return;
      const checkpoint = readCheckpoint(item);
      if (!checkpoint || checkpoint.fault || utcSegmentFault(checkpoint.at, Math.max(last || 0, checkpoint.at), now)) return;
      const view = projectTraining(item, now);
      if (!view.ok || view.paused || view.finished) return;
      last = now;
      // A stalled page can also have the screen on. Resume after a missed checkpoint.
      let visible = false;
      try { visible = getSettings()?.screen?.status === 1; } catch { /* Keep recording. */ }
      if (visible && now - checkpoint.at < 6500) return;
      const lat = sensor.getLatitude(), lon = sensor.getLongitude();
      if (!Number.isFinite(lat) || !Number.isFinite(lon) || Math.abs(lat) > 90 || Math.abs(lon) > 180) return;
      const elapsed = now - item.startedAtUtc;
      const minute = Math.floor(elapsed / 60000);
      const rows = block(item, minute);
      if (rows.length >= 30 || (rows.length && elapsed - rows[rows.length - 1][0] < 2000)) return;
      rows.push([elapsed, lat, lon]);
      const key = binding(item);
      writeExchangeFile(fs, path(item, minute), JSON.stringify([key, rows, trainingHash([key, rows])]), limit);
    } catch { /* GNSS is optional. Do not disturb the phase alarms. */ }
  }
  function stop() {
    closed = true;
    try { sensor?.offChange(observe); } catch { /* No listener. */ }
    try { sensor?.stop(); } catch { /* Already stopped. */ }
  }
  try {
    sensor = new Geolocation();
    if (sensor.getEnabled?.() !== false) {
      sensor.start();
      sensor.onChange(observe);
    }
  } catch { stop(); }
  return stop;
}
