import { appendMotion, appendHeart } from "./physical_series.js";
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { sha256Hex } from "./sha256_hex.js";
import { validVisualId } from "./visual_pair_wire.js";

// Separate from both the clock and the event chain. No coordinates leave
// the sensor engine. Each row represents an observed interval of playing time:
// period, interval (zero based), pulse count/sum/min/max, cm, moving ms, peak cm/s.
export const activityName = id => "forref_match_activity_v1." + id + ".json";
const limit = 240000;
function serialize(rows, detail) {
  return JSON.stringify(detail ? { rows, detail } : rows);
}
const path = id => "data://" + activityName(id);

export function readActivity(fs, match) {
  const raw = readExchangeFile(fs, path(match.matchId), limit);
  if (raw.status === "absent") return { absent: true };
  try {
    const { matchId, documentHash, rows, detail, check } = JSON.parse(raw.text);
    if (matchId !== match.matchId || documentHash !== match.documentHash ||
        !Array.isArray(rows) || !rows.length || rows.length > 240) return null;
    const activity = serialize(rows, detail);
    if (activity.length > (detail ? limit - 500 : 13000) || check !== sha256Hex(matchId + documentHash + activity)) return null;
    return { rows, detail, activity, activityHash: sha256Hex(activity) };
  } catch { return null; }
}

export function createMatchActivity(fs, now = Date.now, model, timestamp = now) {
  let detail;
  let scope, rows, dirty = false, previousWrite = 0;
  function flush(force = false) {
    if (!dirty || !scope || !rows) return true;
    const at = now();
    if (!force && at - previousWrite < 30000) return true;
    const { matchId, documentHash } = scope;
    const check = sha256Hex(matchId + documentHash + serialize(rows, detail));
    if (!writeExchangeFile(fs, path(matchId), JSON.stringify({ matchId, documentHash, rows, detail, check }), limit)) return false;
    previousWrite = at;
    dirty = false;
    return true;
  }
  function follow(next) {
    if (next && (!validVisualId(next.matchId) || !/^[0-9a-f]{64}$/.test(next.documentHash))) return;
    if (scope?.matchId !== next?.matchId || scope?.documentHash !== next?.documentHash) {
      if (!flush(true)) { scope.anchor = null; return; }
      rows = undefined;
      detail = undefined;
      previousWrite = 0;
    } else if (scope?.anchor !== next?.anchor) flush(true);
    scope = next;
  }
  function minute() {
    if (!scope || scope.anchor == null) return null;
    const ms = now() - scope.anchor;
    if (!Number.isSafeInteger(ms) || ms < 0 || ms >= scope.limit) return null;
    if (rows === undefined) {
      const prior = readActivity(fs, scope);
      rows = prior ? prior.rows || [] : null;
      detail = prior && prior.detail;
      if (!detail && model !== undefined && rows) {
        detail = { origin: scope.anchor, model, hr: "", motion: "", hrPartial: false, motionPartial: false };
      }
    }
    if (!rows) return null;
    // One minute in a normal match. Bound even custom 24-hour halves
    // to 120 intervals each, including the 30-minute clock allowance.
    const interval = Math.ceil(scope.limit / (120 * 60000)) * 60000;
    const index = Math.floor(ms / interval);
    const previous = rows[rows.length - 1];
    if (previous && (previous[0] > scope.period || (previous[0] === scope.period && previous[1] > index))) return null;
    if (!previous || previous[0] !== scope.period || previous[1] !== index) {
      rows.push([scope.period, index, 0, 0, 0, 0, 0, 0, 0]);
    }
    dirty = true;
    return rows[rows.length - 1];
  }
  return {
    follow, flush,
    pending: () => dirty,
    beforeReturn: match => scope?.matchId !== match.matchId ||
      (scope.documentHash === match.documentHash && flush(true)),
    intervalHeart(value, elapsed) {
      if (!detail || !scope || !Number.isFinite(value) || value < 30 || value > 230) return;
      appendHeart(detail, timestamp(elapsed) - detail.origin, Math.round(value));
      dirty = true;
    },
    heart(value, elapsed) {
      if (!Number.isFinite(value) || value < 30 || value > 230) return;
      const row = minute();
      if (!row || row[2] >= 60000) return;
      const bpm = Math.round(value);
      if (detail) appendHeart(detail, timestamp(elapsed) - detail.origin, bpm);
      row[2]++;
      row[3] += bpm;
      row[4] = Math.min(row[4] || bpm, bpm);
      row[5] = Math.max(row[5], bpm);
    },
    movement(meters, ms, elapsed, meta) {
      if (!Number.isFinite(meters) || !(meters > 0) || !Number.isSafeInteger(ms) || ms <= 0) return;
      const row = minute();
      if (!row) return;
      if (detail) {
        appendMotion(detail, timestamp(elapsed) - detail.origin, ms, meters);
        if (meta && meta.metaPresent) {
          const n = meta.satellitesUsed;
          if (Number.isInteger(n) && n >= 0 && n <= 255) {
            detail.minUsed = Math.min(detail.minUsed == null ? n : detail.minUsed, n);
            detail.maxUsed = Math.max(detail.maxUsed == null ? n : detail.maxUsed, n);
          }
        }
      }
      row[6] += Math.round(meters * 100);
      row[7] += ms;
      row[8] = Math.max(row[8], Math.round(meters * 100000 / ms));
    },
  };
}
