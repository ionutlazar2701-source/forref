// Change points relative to startedAtUtc, including the wall time of pauses.
// Keep ASCII compact for Zepp's bridge. A normal change takes four bytes.
// A longer gap uses "!" and ten digits. The phone decodes the same v1 format.
export const PULSE_LIMIT = 46000;
export const PULSE_FILE_LIMIT = PULSE_LIMIT + 256;
const width = 36 ** 4;

export function decodePulse(raw, execution) {
  if (raw.status === "absent") return { data: "", partial: false, last: 0, bpm: null };
  if (raw.status !== "read") return null;
  try {
    const { executionId, startedAtUtc, data, partial } = JSON.parse(raw.text);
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
    return { data, partial, last, bpm };
  } catch { return null; }
}

export function recordPulse(series, elapsed, bpm) {
  if (!series || series.partial || !Number.isSafeInteger(elapsed) || elapsed < series.last ||
      !Number.isInteger(bpm) || bpm < 30 || bpm > 230 || bpm === series.bpm) return;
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
