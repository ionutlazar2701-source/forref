import { readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "@zos/fs";
import { readExchangeFile } from "./exchange_file.js";
import { parseTrainingExecution, parseTrainingPlan } from "./training_session.js";

const fs = { readFileSync: readFileSync, statSync: statSync, writeFileSync: writeFileSync };
const PLAN_PREFIX = "forref_training_plan.";
const EXEC_PREFIX = "forref_training_exec.";
const TRACK_PREFIX = "forref_training_track.";
const TRACK_SCHEMA = "forref.training.track.v1";
const TRACK_LIMIT = 48000;
const INSTALLATION = "data://forref_watch_installation_v1.txt";
const ASSOCIATION = "data://forref_device_association_v2.json";
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;

function readText(path) {
  try {
    const text = readFileSync({ path: path, options: { encoding: "utf8" } });
    return typeof text === "string" ? text : null;
  } catch (err) {
    return null;
  }
}

function writeText(path, text, limit) {
  if (!text || text.length > (limit || 16000)) return false;
  try {
    writeFileSync({ path: path, data: text, options: { encoding: "utf8" } });
  } catch (err) {
    return false;
  }
  return readText(path) === text;
}

function names() {
  try {
    const listed = readdirSync({ path: "data://" });
    return Array.isArray(listed) ? listed : null;
  } catch (err) {
    return null;
  }
}

function load(prefix, parse) {
  const listed = names();
  if (!listed) return { ok: false, items: [], unreadable: 0 };
  const items = [];
  let unreadable = 0;
  for (let i = 0; i < listed.length; i += 1) {
    const name = String(listed[i]).split("/").pop();
    if (!name.startsWith(prefix) || !name.endsWith(".json")) continue;
    const text = readText("data://" + name);
    let parsed = null;
    try {
      parsed = text ? parse(JSON.parse(text)) : null;
    } catch (err) {
      parsed = null;
    }
    if (!parsed) unreadable += 1;
    else items.push(parsed);
  }
  return { ok: true, items: items, unreadable: unreadable };
}

export function trainingPlans() {
  return load(PLAN_PREFIX, parseTrainingPlan);
}

export function trainingExecutions() {
  return load(EXEC_PREFIX, parseTrainingExecution);
}

export function saveTrainingPlan(plan) {
  const parsed = parseTrainingPlan(plan);
  if (!parsed) return null;
  const path = "data://" + PLAN_PREFIX + parsed.planId + ".json";
  return writeText(path, JSON.stringify(parsed)) ? parsed : null;
}

export function saveTrainingExecution(execution) {
  const parsed = parseTrainingExecution(execution);
  if (!parsed) return null;
  const path = "data://" + EXEC_PREFIX + parsed.executionId + ".json";
  return writeText(path, JSON.stringify(parsed)) ? parsed : null;
}

function parseTrack(executionId, value) {
  if (!value || value.schema !== TRACK_SCHEMA || value.executionId !== executionId || !Array.isArray(value.points)) return null;
  if (value.points.length > 2400) return null;
  let real = 0;
  const points = [];
  for (let i = 0; i < value.points.length; i += 1) {
    const point = value.points[i];
    if (point == null) {
      if (points.length && points[points.length - 1] != null) points.push(null);
      continue;
    }
    if (!Array.isArray(point) || point.length !== 3) return null;
    const t = point[0];
    const lat = point[1];
    const lon = point[2];
    if (!Number.isInteger(t) || t < 0 || t > 24 * 60 * 60 * 1000) return null;
    if (typeof lat !== "number" || typeof lon !== "number" || !isFinite(lat) || !isFinite(lon)) return null;
    if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
    points.push([t, lat, lon]);
    real += 1;
    if (real > 1200) return null;
  }
  return { schema: TRACK_SCHEMA, executionId: executionId, points: points };
}

export function saveTrainingTrack(executionId, points) {
  const parsed = parseTrack(executionId, { schema: TRACK_SCHEMA, executionId: executionId, points: points });
  if (!parsed) return null;
  const path = "data://" + TRACK_PREFIX + executionId + ".json";
  return writeText(path, JSON.stringify(parsed), TRACK_LIMIT) ? parsed : null;
}

export function trainingTrack(executionId) {
  if (typeof executionId !== "string" || !UUID.test(executionId)) return null;
  const text = readText("data://" + TRACK_PREFIX + executionId + ".json");
  if (!text) return null;
  try {
    return parseTrack(executionId, JSON.parse(text));
  } catch (err) {
    return null;
  }
}

function removeTrainingTrack(executionId) {
  const path = "data://" + TRACK_PREFIX + executionId + ".json";
  if (!readText(path)) return true;
  try {
    rmSync({ path: path });
  } catch (err) {
    return false;
  }
  return readText(path) == null;
}

export function removeTrainingExecution(executionId) {
  if (typeof executionId !== "string" || !UUID.test(executionId)) return false;
  const path = "data://" + EXEC_PREFIX + executionId + ".json";
  const trackGone = removeTrainingTrack(executionId);
  if (!readText(path)) return trackGone;
  try {
    rmSync({ path: path });
  } catch (err) {
    return false;
  }
  return readText(path) == null && trackGone;
}

export function trainingExecution(executionId) {
  const text = readText("data://" + EXEC_PREFIX + executionId + ".json");
  if (!text) return null;
  try {
    return parseTrainingExecution(JSON.parse(text));
  } catch (err) {
    return null;
  }
}

export function trainingPlan(planId) {
  const text = readText("data://" + PLAN_PREFIX + planId + ".json");
  if (!text) return null;
  try {
    return parseTrainingPlan(JSON.parse(text));
  } catch (err) {
    return null;
  }
}

export function trainingLink() {
  const installation = readExchangeFile(fs, INSTALLATION, 80);
  const association = readExchangeFile(fs, ASSOCIATION, 512);
  if (installation.status !== "read" || association.status !== "read") return null;
  const watchId = installation.text.trim();
  let row;
  try {
    row = JSON.parse(association.text);
  } catch (err) {
    return null;
  }
  if (!row || row.state !== "paired" || row.watchInstallationId !== watchId) return null;
  if (!UUID.test(watchId) || !UUID.test(row.associationId) || !UUID.test(row.phoneInstallationId)) return null;
  if (row.phoneInstallationId === watchId) return null;
  return {
    associationId: row.associationId,
    phoneInstallationId: row.phoneInstallationId,
    watchInstallationId: watchId,
  };
}

export function trainingRequestId() {
  const bytes = new Array(16);
  for (let i = 0; i < 16; i += 1) bytes[i] = Math.floor(Math.random() * 256);
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  const hex = bytes.map((value) => value.toString(16).padStart(2, "0")).join("");
  return hex.slice(0, 8) + "-" + hex.slice(8, 12) + "-" + hex.slice(12, 16) + "-" + hex.slice(16, 20) + "-" + hex.slice(20);
}
