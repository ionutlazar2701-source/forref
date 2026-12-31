import { MOTION_CAP } from "./physical_series.js";
// Change points relative to startedAtUtc, including the wall time of pauses.
// Keep ASCII compact for Zepp's bridge. A normal change takes four bytes.
// A longer gap uses "!" and ten digits. The phone decodes the same v1 format.
export const PULSE_LIMIT = 46000;
export const PULSE_FILE_LIMIT = PULSE_LIMIT + MOTION_CAP + 512;
const width = 36 ** 4;

export function decodePulse(raw, execution) {
  if (raw.status === "absent") return { motion: "", motionPartial: false, data: "", partial: false, last: 0, bpm: null };
  if (raw.status !== "read") return null;
  try {
    const { executionId, startedAtUtc, data, partial, motion = "", motionPartial = false, device = "" } = JSON.parse(raw.text);
    if (typeof motion !== "string" || motion.length > MOTION_CAP || motion.length % 12 ||
        typeof motionPartial !== "boolean" || typeof device !== "string" || device.length > 48) return null;
    if (executionId !== execution.executionId || startedAtUtc !== execution.startedAtUtc ||
        typeof data !== "string" || data.length > PULSE_LIMIT || typeof partial !== "boolean") return null;
    let last = 0, bpm = null;
    for (let i = 0; i < data.length;) {
      const wide = data[i] === "!";
      if (wide) i++;
      const size = wide ? 10 : 4;
      const word = data.slice(i, i + size);
      if (word.length !== size || !/^[0-9a-z]+$/.test(word)) return null;
      const n = parseInt(word, 36);
      if (wide && n < width) return null;
      last += Math.floor(n / 201);
      bpm = n % 201 + 30;
      i += size;
    }
    if (execution.end && last > execution.end.atUtc - startedAtUtc) return null;
    return { data, partial, last, bpm, motion, motionPartial, device };
  } catch { return null; }
}

export function recordPulse(series, elapsed, bpm) {
  if (!series || series.partial || !Number.isSafeInteger(elapsed) || elapsed < series.last ||
      !Number.isInteger(bpm) || bpm < 30 || bpm > 230 || (bpm === series.bpm && elapsed - series.last < 900)) return;
  const n = (elapsed - series.last) * 201 + bpm - 30;
  const word = (n < width ? "" : "!") + n.toString(36).padStart(n < width ? 4 : 10, "0");
  if (series.data.length + word.length > PULSE_LIMIT || n >= 36 ** 10) {
    if (!series.partial) series.dirty = series.partial = true;
    return;
  }
  series.data += word;
  series.last = elapsed;
  series.bpm = bpm;
  series.dirty = true;
}
