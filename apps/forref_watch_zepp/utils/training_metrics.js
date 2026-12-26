// Training measurements. Not Match Memory, not match telemetry, and not a medical reading.
// Distance uses the sensor-lab admission rules. Gaps are not filled in.

import { advanceDistance, GAP_MS } from "../../forref_sensor_lab/lib/analytics.js";

export const TRACK_POINT_CAP = 1200;

export function emptyTrainingBody() {
  return {
    hrSamples: 0,
    hrSum: 0,
    hrMax: null,
    distanceMeters: 0,
    maxSpeedMps: null,
    trackPoints: 0,
    trackTruncated: false,
    anchor: null,
    speeds: [],
    held: false,
    breakNext: false,
  };
}

export function bodyFromRecord(record) {
  const body = emptyTrainingBody();
  if (!record) return body;
  body.hrSamples = record.hrSamples;
  body.hrSum = record.hrSum;
  body.hrMax = record.hrMax;
  body.distanceMeters = record.distanceMeters;
  body.maxSpeedMps = record.maxSpeedMps;
  body.trackPoints = record.trackPoints;
  body.trackTruncated = record.trackTruncated === true;
  return body;
}

export function restoreAnchor(body, points) {
  const list = points || [];
  for (let i = list.length - 1; i >= 0; i -= 1) {
    const point = list[i];
    if (!point) continue;
    body.anchor = { elapsedMs: point[0], lat: point[1], lon: point[2] };
    return body;
  }
  return body;
}

export function metricsRecord(body) {
  if (!body) return null;
  const distanceMeters = Math.round(body.distanceMeters);
  const maxSpeedMps = body.maxSpeedMps == null ? null : Math.round(body.maxSpeedMps * 100) / 100;
  if (body.hrSamples === 0 && distanceMeters === 0 && maxSpeedMps == null && body.trackPoints === 0) return null;
  return {
    hrSamples: body.hrSamples,
    hrSum: body.hrSum,
    hrMax: body.hrMax,
    distanceMeters: distanceMeters,
    maxSpeedMps: maxSpeedMps,
    trackPoints: body.trackPoints,
    trackTruncated: body.trackTruncated === true,
  };
}

function validPoint(point) {
  return !!(point
    && typeof point.lat === "number" && isFinite(point.lat) && point.lat >= -90 && point.lat <= 90
    && typeof point.lon === "number" && isFinite(point.lon) && point.lon >= -180 && point.lon <= 180
    && typeof point.elapsedMs === "number" && isFinite(point.elapsedMs) && point.elapsedMs >= 0);
}

function compact(point) {
  return [
    Math.round(point.elapsedMs),
    Math.round(point.lat * 1e5) / 1e5,
    Math.round(point.lon * 1e5) / 1e5,
  ];
}

function storePoint(body, point, broke) {
  if (body.trackPoints >= TRACK_POINT_CAP) {
    body.trackTruncated = true;
    return { body: body, point: null, broke: broke };
  }
  body.trackPoints += 1;
  return { body: body, point: compact(point), broke: broke };
}

export function observeHeart(body, bpm) {
  if (typeof bpm !== "number" || !isFinite(bpm) || bpm < 30 || bpm > 230) return body;
  const next = Object.assign({}, body);
  const rounded = Math.round(bpm);
  next.hrSamples += 1;
  next.hrSum += rounded;
  next.hrMax = next.hrMax == null ? rounded : Math.max(next.hrMax, rounded);
  return next;
}

// `moving` is false while the session is paused or finished. A pause, a GPS gap,
// or a rejected spike starts a new path segment and does not add distance.
export function observePosition(body, point, moving) {
  const next = Object.assign({}, body, { speeds: (body.speeds || []).slice() });
  if (!moving) {
    next.held = true;
    return { body: next, point: null, broke: false };
  }
  if (!validPoint(point)) return { body: next, point: null, broke: false };
  if ((next.held && next.anchor) || (next.anchor && point.elapsedMs - next.anchor.elapsedMs > GAP_MS)) {
    next.held = false;
    next.anchor = point;
    next.speeds = [];
    return storePoint(next, point, true);
  }
  next.held = false;
  const step = advanceDistance(next.anchor, next.speeds, point);
  next.anchor = step.anchor;
  next.speeds = step.recentSpeeds;
  if (step.reason === "SEED" || step.reason === "ACCEPT") {
    if (step.added > 0) {
      next.distanceMeters += step.added;
      const speed = step.recentSpeeds.length ? step.recentSpeeds[step.recentSpeeds.length - 1] : null;
      if (typeof speed === "number" && (next.maxSpeedMps == null || speed > next.maxSpeedMps)) {
        next.maxSpeedMps = speed;
      }
    }
    const broke = next.breakNext === true;
    next.breakNext = false;
    return storePoint(next, point, broke);
  }
  if (step.reason === "SPIKE") next.breakNext = true;
  return { body: next, point: null, broke: false };
}

export function formatTrainingMeasure(record, units, currentBpm) {
  const hrWord = units && units.hr ? units.hr : "HR";
  const kmWord = units && units.km ? units.km : "km";
  const kmhWord = units && units.kmh ? units.kmh : "km/h";
  const live = Number.isInteger(currentBpm) && currentBpm >= 30 && currentBpm <= 230;
  const hr = live ? currentBpm : record && Number.isInteger(record.hrMax) ? record.hrMax : null;
  const meters = record && Number.isInteger(record.distanceMeters) ? record.distanceMeters : 0;
  const speed = record && typeof record.maxSpeedMps === "number" && record.maxSpeedMps > 0 ? record.maxSpeedMps : null;
  const hrText = hr == null ? hrWord + " —" : hrWord + " " + hr;
  const kmText = meters > 0 ? (meters / 1000).toFixed(2) + " " + kmWord : "— " + kmWord;
  const speedText = speed == null ? "— " + kmhWord : (speed * 3.6).toFixed(1) + " " + kmhWord;
  return hrText + " · " + kmText + " · " + speedText;
}

// Retain the endpoints of every segment. Thin only when storage is nearly
// full, never across a break or beyond the phone's 15 s admission window.
// Distance and maximum speed still use every original accepted sample.
export function makeTrackRoom(body, points) {
  if (body.trackPoints < 1150 || body.nextCompact > body.trackPoints) return;
  let write = 0, removed = 0, skipped = false;
  for (let i = 0; i < points.length; i++) {
    const point = points[i], prior = points[write - 1], next = points[i + 1];
    if (!skipped && prior && point && next && next[0] - prior[0] <= GAP_MS) {
      removed++;
      skipped = true;
    } else {
      points[write++] = point;
      skipped = false;
    }
  }
  points.length = write;
  body.trackPoints -= removed;
  body.nextCompact = body.trackPoints + 40;
}
