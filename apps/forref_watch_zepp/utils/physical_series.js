// Fixed-width base36. Wall time relative to origin, independent of the scoreboard.
// Only accepted GNSS edges, never inferred zeros for missing or subthreshold fixes.
export const MOTION_CAP = 132000;
export const PULSE_CAP = 92000;
function word(n, width) { return n.toString(36).padStart(width, "0"); }
export function deviceLabel(info) {
  return String(info.deviceName || info.deviceSource || "").replace(/[^a-zA-Z0-9 _.-]/g, "").slice(0, 48);
}
export function motionWord(end, duration, meters) {
  const cm = Math.round(meters * 100);
  if (!Number.isSafeInteger(end) || end < duration || end >= 36 ** 6 ||
      !Number.isSafeInteger(duration) || duration < 1000 || duration > 15000 ||
      !Number.isSafeInteger(cm) || cm < 0 || cm > Math.round(duration * 1.2)) return "";
  return word(end, 6) + word(duration, 3) + word(cm, 3);
}
export function appendMotion(series, end, duration, meters) {
  if (!series || series.motionPartial) return;
  const edge = motionWord(end, duration, meters);
  if (series.motion.length + 12 > MOTION_CAP) series.motionPartial = true;
  else if (edge) series.motion += edge;
  if (typeof series.data === "string") series.dirty = true;
}
export function appendHeart(series, at, bpm) {
  if (series.hrPartial || !Number.isSafeInteger(at) || at < 0 || at >= 36 ** 6) return;
  if (series.hr.length + 8 > PULSE_CAP) series.hrPartial = true;
  else series.hr += word(at, 6) + word(bpm, 2);
}
