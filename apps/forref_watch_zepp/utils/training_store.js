import { readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "@zos/fs";
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { parseTrainingExecution, parseTrainingPlan, trainingHash } from "./training_session.js";

import { decodePulse, PULSE_FILE_LIMIT } from "./training_pulse.js";
import { sha256Hex, utf8Length } from "./sha256_hex.js";

const fs = { readFileSync: readFileSync, statSync: statSync, writeFileSync: writeFileSync };
const PLAN_PREFIX = "forref_training_plan.";
const EXEC_PREFIX = "forref_training_exec.";
const TRACK_PREFIX = "forref_training_track.";
const TRACK_SCHEMA = "forref.training.track.v1";
const TRACK_LIMIT = 48000;
// The admitted plan can already occupy 16k before pauses, a terminal
// timestamp and live metrics are added. Use the existing result read limit.
const EXEC_LIMIT = 64000;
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

function* readItems(prefix, parse, listed = names(), progressive = false, project) {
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
    if (!parsed || name !== prefix + (parsed.executionId || parsed.planId) + ".json") unreadable += 1;
    else items.push(project ? project(parsed) : parsed);
    if (progressive) yield;
  }
  return { ok: true, items: items, unreadable: unreadable };
}

function load(prefix, parse, listed) {
  return readItems(prefix, parse, listed).next().value;
}

function executionSummary({ executionId, planId, planName, startedAtUtc, end, warmup, planHash }) {
  return { executionId, planId, planName, startedAtUtc, end, ...(warmup ? { warmup, planHash } : {}) };
}

// Keep full executions out of list memory. Each item must still parse, even
// when only its active/finished state is needed by the preview.
export function* trainingListRows(duration) {
  const snapshot = names();
  const executions = yield* readItems(EXEC_PREFIX, parseTrainingExecution, snapshot, true, executionSummary);
  executions.items = executions.items.filter(item => !item.warmup);
  const plans = yield* readItems(PLAN_PREFIX, parseTrainingPlan, snapshot, true,
    (plan) => ({ planId: plan.planId, name: plan.name, duration: duration(plan) }));
  return { executions, plans };
}

export function previewExecutions() {
  return readItems(EXEC_PREFIX, parseTrainingExecution, names(), true, executionSummary);
}

export function trainingPlans() {
  return load(PLAN_PREFIX, parseTrainingPlan);
}

export function trainingInventory() {
  const snapshot = names();
  return {
    plans: load(PLAN_PREFIX, parseTrainingPlan, snapshot),
    executions: load(EXEC_PREFIX, parseTrainingExecution, snapshot),
  };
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

export function retainOfferedTrainingPlan(plan, hash) {
  const path = "data://" + PLAN_PREFIX + plan.planId + ".json";
  const stored = readExchangeFile(fs, path, 64000, true);
  if (stored.status === "absent") return !!saveTrainingPlan(plan);
  if (stored.status !== "read") return false;
  try {
    const current = parseTrainingPlan(JSON.parse(stored.text));
    if (!current || current.planId !== plan.planId || current.revision > plan.revision) return false;
    return current.revision === plan.revision ? trainingHash(current) === hash : !!saveTrainingPlan(plan);
  } catch { return false; }
}

// v147 prepared the same revision as an ordinary workout. Retire only that
// exact cached plan, never historical recordings or a newer standalone edit.
export function retireWarmupCopy(plan, planHash) {
  const file = resultPath(PLAN_PREFIX, plan.planId);
  const raw = readExchangeFile(fs, file, 64000, true);
  if (raw.status === "absent") return true;
  try {
    const current = parseTrainingPlan(JSON.parse(raw.text));
    if (!current || current.planId !== plan.planId) return false;
    return trainingHash(current) !== planHash || removeChecked(file, 64000, true);
  } catch { return false; }
}

export function saveTrainingExecution(execution) {
  const parsed = parseTrainingExecution(execution);
  if (!parsed) return null;
  const path = "data://" + EXEC_PREFIX + parsed.executionId + ".json";
  const data = JSON.stringify(parsed);
  return utf8Length(data) <= EXEC_LIMIT && writeText(path, data, EXEC_LIMIT) ? parsed : null;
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
    points.push(point);
    real += 1;
    if (real > 1200) return null;
  }
  return { schema: TRACK_SCHEMA, executionId: executionId, points: points };
}

export function saveTrainingTrack(executionId, points, mayBeUnchanged = false) {
  const parsed = parseTrack(executionId, { schema: TRACK_SCHEMA, executionId: executionId, points: points });
  if (!parsed) return null;
  const path = "data://" + TRACK_PREFIX + executionId + ".json";
  const text = JSON.stringify(parsed);
  // A point count or a previous write alone is insufficient. Verify exact
  // bytes, including segment breaks, before skipping a redundant write.
  if (mayBeUnchanged && text.length <= TRACK_LIMIT && readText(path) === text) return parsed;
  return writeText(path, text, TRACK_LIMIT) ? parsed : null;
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

// Scoped to one live page. Skip parsing only on an exact read of the same
// persisted bytes. Clock observation, commands and saves remain independent.
export function liveTrainingReader(executionId) {
  let last;
  return () => {
    if (typeof executionId !== "string" || !UUID.test(executionId)) return null;
    const text = readText("data://" + EXEC_PREFIX + executionId + ".json");
    if (last && last.text === text) return last.execution;
    const execution = decodeExecution(executionId, text);
    last = null;
    if (execution && text.length <= 16000) {
      for (const list of [execution.steps, execution.pauses, execution.confirms]) {
        list.forEach((value) => Object.freeze(value));
        Object.freeze(list);
      }
      if (execution.end) Object.freeze(execution.end);
      if (execution.warmup) Object.freeze(execution.warmup);
      if (execution.metrics) Object.freeze(execution.metrics);
      last = { execution: Object.freeze(execution), text };
    }
    return execution;
  };
}

export function trainingExecution(executionId) {
  if (typeof executionId !== "string" || !UUID.test(executionId)) return null;
  return decodeExecution(executionId, readText("data://" + EXEC_PREFIX + executionId + ".json"));
}

function decodeExecution(executionId, text) {
  if (!text) return null;
  try {
    const execution = parseTrainingExecution(JSON.parse(text));
    return execution?.executionId === executionId ? execution : null;
  } catch (err) {
    return null;
  }
}

export function trainingPlan(planId) {
  if (typeof planId !== "string" || !UUID.test(planId)) return null;
  const text = readText("data://" + PLAN_PREFIX + planId + ".json");
  if (!text) return null;
  try {
    const plan = parseTrainingPlan(JSON.parse(text));
    return plan?.planId === planId ? plan : null;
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

const SYNC_RECEIPT_PREFIX = "forref_training_synced.";
const RETAINED_RECEIPT_PREFIX = "forref_training_delivered.";
const resultPath = (prefix, id) => "data://" + prefix + id + ".json";
const digest = (raw) => raw.status === "read" ? sha256Hex(raw.text) : null;

const pulsePath = id => resultPath("forref_training_pulse.", id);

export function trainingPulseSeries(execution) {
  return decodePulse(readExchangeFile(fs, pulsePath(execution.executionId), PULSE_FILE_LIMIT), execution);
}

export function flushTrainingPulse(execution, series) {
  if (!series) return false;
  if (!series.dirty) return true;
  const { executionId, startedAtUtc } = execution;
  const raw = JSON.stringify({ executionId, startedAtUtc, data: series.data, partial: series.partial,
    motion: series.motion, motionPartial: series.motionPartial, device: series.device });
  if (!writeExchangeFile(fs, pulsePath(executionId), raw, PULSE_FILE_LIMIT)) return false;
  series.dirty = false;
  return true;
}

function resultFiles(id) {
  return [
    { path: resultPath(EXEC_PREFIX, id), limit: EXEC_LIMIT, utf8: true },
    { path: resultPath(TRACK_PREFIX, id), limit: TRACK_LIMIT },
    { path: pulsePath(id), limit: PULSE_FILE_LIMIT },
  ];
}

// Compare the parsed records without reserializing and hashing a second
// full JSON tree (including the route and both high-volume sensor series).
// The persisted byte digests remain the authoritative receipt binding.
function sameRecord(a, b) {
  if (a === b) return true;
  if (!a || !b || typeof a !== "object" || typeof b !== "object") return false;
  if (Array.isArray(a)) {
    if (!Array.isArray(b) || a.length !== b.length) return false;
    for (let i = 0; i < a.length; i++) if (!sameRecord(a[i], b[i])) return false;
    return true;
  }
  if (Array.isArray(b)) return false;
  const keys = Object.keys(a);
  return keys.length === Object.keys(b).length && keys.every(key =>
    Object.prototype.hasOwnProperty.call(b, key) && sameRecord(a[key], b[key]));
}

function readPart({ path, limit, utf8 }) {
  return readExchangeFile(fs, path, limit, utf8);
}

export function prepareTrainingResult(execution) {
  const id = execution.executionId;
  if (!execution.end || !UUID.test(id)) return null;
  try {
    const files = resultFiles(id);
    // Drop each raw file before loading the next one.
    let raw = readPart(files[0]);
    if (raw.status !== "read" || !sameRecord(JSON.parse(raw.text), execution)) return null;
    const hashes = [digest(raw)];
    raw = readPart(files[1]);
    let points;
    let count = 0;
    if (raw.status === "read") {
      const track = parseTrack(id, JSON.parse(raw.text));
      if (!track) return null;
      points = track.points;
      for (let i = 0; i < points.length; i++) if (points[i] !== null) count++;
    } else if (raw.status !== "absent") return null;
    if (count < (execution.metrics?.trackPoints || 0)) return null;
    hashes.push(digest(raw));
    const payload = points?.length ? { ...execution, track: points } : execution;
    raw = readPart(files[2]);
    if (raw.status === "absent") return { payload, hashes };
    const series = decodePulse(raw, execution);
    if (!series) return null;
    hashes.push(digest(raw));
    const detail = series.motion || series.device || series.motionPartial ?
      { motionV1: series.motion, motionPartial: series.motionPartial, deviceV1: series.device || "" } : {};
    return { payload: { ...payload, pulseV1: series.data, pulsePartial: series.partial, ...detail }, hashes };
  } catch { return null; }
}

const receiptLimit = 384;
const receiptText = (body) => JSON.stringify({ ...body, digest: trainingHash(body) });

function readTrainingReceipt(id, prefix = SYNC_RECEIPT_PREFIX) {
  const raw = readExchangeFile(fs, resultPath(prefix, id), receiptLimit);
  if (raw.status !== "read") return raw;
  try {
    const { executionId, hashes } = JSON.parse(raw.text);
    const validHash = (value) => typeof value === "string" && /^[0-9a-f]{64}$/.test(value);
    const body = { executionId, hashes };
    if (executionId === id && Array.isArray(hashes) && (hashes.length === 2 || (hashes.length === 3 && validHash(hashes[2]))) &&
        validHash(hashes[0]) && (hashes[1] === null || validHash(hashes[1])) &&
        receiptText(body) === raw.text) return { status: "verified", hashes };
  } catch { /* Preserve uncertain evidence. */ }
  return { status: "uncertain" };
}

// Never transfer a parsed route through globalData or keep sensor arrays in
// button closures. A pending result needs only the validated end record.
// "Saved on phone" additionally requires the exact acknowledged bytes.
export function trainingResultSummary(id) {
  const item = trainingExecution(id);
  if (!item?.end || item.warmup) return null;
  const receipt = readTrainingReceipt(id, RETAINED_RECEIPT_PREFIX);
  let delivered = receipt.status;
  if (delivered === "verified") {
    const matches = resultFiles(id).every((file, index) => {
      const raw = readPart(file);
      const expected = receipt.hashes[index];
      return expected == null ? raw.status === "absent" : digest(raw) === expected;
    });
    if (!matches) delivered = "uncertain";
  }
  return { reason: item.end.reason, delivered };
}

function removeChecked(path, limit, utf8 = false) {
  rmSync({ path });
  return readExchangeFile(fs, path, limit, utf8).status === "absent";
}

// Consume only the exact revision that produced this acknowledged result.
// Do this while the execution still exists, so recovery after a failed
// removal can recompute the binding without extending the receipt format.
function removeCompletedPlan(id, raw) {
  if (raw.status === "absent") return true; // Older cleanup, no safe plan identity.
  const execution = decodeExecution(id, raw.text);
  if (!execution?.end) return false;
  if (execution.warmup) return true;
  const path = resultPath(PLAN_PREFIX, execution.planId);
  const saved = readExchangeFile(fs, path, 64000, true);
  if (saved.status === "absent") return true;
  if (saved.status !== "read") return false;
  const plan = parseTrainingPlan(JSON.parse(saved.text));
  if (!plan || plan.planId !== execution.planId) return false;
  if (plan.revision !== execution.planRevision || trainingHash(plan) !== execution.planHash) return true;
  const others = readItems(EXEC_PREFIX, parseTrainingExecution, names(), false,
    item => item.executionId !== id && item.planId === plan.planId && item.planHash === execution.planHash).next().value;
  if (!others.ok || others.unreadable) return false;
  if (others.items.some(Boolean)) return true;
  return readExchangeFile(fs, path, 64000, true).text === saved.text && removeChecked(path, 64000, true);
}

function finishTrainingCleanup(id, hashes) {
  const files = resultFiles(id);
  const snapshot = files.map(({ path, limit, utf8 }) => readExchangeFile(fs, path, limit, utf8));
  if (!snapshot.every((raw, index) => raw.status === "absent" ||
      (raw.status === "read" && digest(raw) === hashes[index]))) return false;
  try {
    const delivery = readTrainingReceipt(id, RETAINED_RECEIPT_PREFIX);
    if (delivery.status !== "absent" && (delivery.status !== "verified" ||
        JSON.stringify(delivery.hashes) !== JSON.stringify(hashes))) return false;
    if (!removeCompletedPlan(id, snapshot[0])) return false;
    // Normally removed by endTrainingTiming. Recover a missed cleanup after restart.
    const clock = resultPath("forref_training_utc.", id);
    const timing = readExchangeFile(fs, clock, 384);
    if (timing.status !== "absent" && (timing.status !== "read" || !removeChecked(clock, 384))) return false;
    for (const [index, { path, limit, utf8 }] of files.entries()) {
      if (snapshot[index].status !== "absent" && !removeChecked(path, limit, utf8)) return false;
    }
    if (delivery.status === "verified" && !removeChecked(resultPath(RETAINED_RECEIPT_PREFIX, id), receiptLimit)) return false;
    // Keep the durable cleanup intent until every removal is verified.
    return removeChecked(resultPath(SYNC_RECEIPT_PREFIX, id), receiptLimit);
  } catch { return false; }
}

export function confirmTrainingCleanup(result) {
  const executionId = result.payload.executionId;
  const execution = trainingExecution(executionId);
  const stillHere = execution && prepareTrainingResult(execution);
  if (!stillHere || !sameRecord(stillHere.payload, result.payload) ||
      JSON.stringify(stillHere.hashes) !== JSON.stringify(result.hashes)) return false;
  const prior = readTrainingReceipt(executionId);
  if (prior.status === "verified") {
    return JSON.stringify(prior.hashes) === JSON.stringify(result.hashes) &&
      finishTrainingCleanup(executionId, prior.hashes);
  }
  const body = { executionId, hashes: result.hashes };
  return prior.status === "absent" &&
    writeExchangeFile(fs, resultPath(SYNC_RECEIPT_PREFIX, executionId), receiptText(body), receiptLimit) &&
    finishTrainingCleanup(executionId, result.hashes);
}

export function retainedTrainingDelivery(result) {
  const receipt = readTrainingReceipt(result.payload.executionId, RETAINED_RECEIPT_PREFIX);
  if (receipt.status !== "verified") return receipt.status;
  return JSON.stringify(receipt.hashes) === JSON.stringify(result.hashes) ? "verified" : "uncertain";
}

// Persist the exact phone acknowledgement before enabling deliberate deletion.
export function retainTrainingDelivery(result) {
  const executionId = result.payload.executionId;
  const session = trainingExecution(executionId);
  const current = session && prepareTrainingResult(session);
  if (!current || !sameRecord(current.payload, result.payload) ||
      JSON.stringify(current.hashes) !== JSON.stringify(result.hashes)) return false;
  const status = retainedTrainingDelivery(result);
  return status === "verified" || (status === "absent" &&
    writeExchangeFile(fs, resultPath(RETAINED_RECEIPT_PREFIX, executionId),
      receiptText({ executionId, hashes: result.hashes }), receiptLimit));
}

// This approval is local to the confirmation screen. It is never a Sync
// receipt. Only the exact unfinished execution and track may be discarded.
export function unfinishedSnapshot(expected) {
  const id = expected?.executionId;
  if (!UUID.test(id) || expected.end || expected.pauses[expected.pauses.length - 1]?.resumedAtUtc === null ||
      readTrainingReceipt(id).status !== "absent" ||
      readTrainingReceipt(id, RETAINED_RECEIPT_PREFIX).status !== "absent") return null;
  const [base, track, pulse] = resultFiles(id).map(({ path, limit, utf8 }) => readExchangeFile(fs, path, limit, utf8));
  if (base.status !== "read" || (track.status !== "read" && track.status !== "absent")) return null;
  const current = decodeExecution(id, base.text);
  if (!current || current.end || trainingHash(current) !== trainingHash(expected)) return null;
  if (track.status === "read") {
    try { if (!parseTrack(id, JSON.parse(track.text))) return null; }
    catch { return null; }
  }
  if (!decodePulse(pulse, current)) return null;
  return { execution: digest(base), track: digest(track), pulse: digest(pulse) };
}

export function discardUnfinishedTraining(expected, approval) {
  const fresh = approval && unfinishedSnapshot(expected);
  if (!fresh || fresh.execution !== approval.execution || fresh.track !== approval.track || fresh.pulse !== approval.pulse) return false;
  // Remove the execution last so an interrupted cleanup remains retryable.
  const [base, track, pulse] = resultFiles(expected.executionId);
  try {
    for (const [{ path, limit, utf8 }, hash] of [[track, fresh.track], [pulse, fresh.pulse], [base, fresh.execution]]) {
      if (hash === null) continue;
      if (digest(readExchangeFile(fs, path, limit, utf8)) !== hash) return false;
      rmSync({ path });
      if (readExchangeFile(fs, path, limit, utf8).status !== "absent") return false;
    }
    return true;
  } catch { return false; }
}

export function deleteDeliveredTraining(result) {
  return retainedTrainingDelivery(result) === "verified" && confirmTrainingCleanup(result);
}

export function retainedTrainingDeletion(id) {
  if (typeof id !== "string" || !UUID.test(id)) return null;
  const approval = readTrainingReceipt(id);
  if (approval.status !== "verified") return null;
  const delivery = readTrainingReceipt(id, RETAINED_RECEIPT_PREFIX);
  if (delivery.status === "absent" && resultFiles(id).every(({ path, limit, utf8 }) =>
    readExchangeFile(fs, path, limit, utf8).status === "absent")) return approval;
  if (delivery.status !== "verified" || JSON.stringify(delivery.hashes) !== JSON.stringify(approval.hashes)) return null;
  return approval;
}

export function retryDeliveredTrainingDeletion(id) {
  const approval = retainedTrainingDeletion(id);
  return !!approval && finishTrainingCleanup(id, approval.hashes);
}

export function recoverTrainingCleanup() {
  const listed = names();
  if (!listed) return false;
  let ok = true;
  for (const entry of listed) {
    if (typeof entry !== "string") { ok = false; continue; }
    const leaf = entry.split("/").pop();
    if (!leaf.startsWith(SYNC_RECEIPT_PREFIX)) continue;
    const id = leaf.slice(SYNC_RECEIPT_PREFIX.length, -5);
    if (!leaf.endsWith(".json") || !UUID.test(id)) { ok = false; continue; }
    if (retainedTrainingDeletion(id)) {
      if (!retryDeliveredTrainingDeletion(id)) ok = false;
    } else {
      const receipt = readTrainingReceipt(id);
      if (receipt.status !== "verified" || !finishTrainingCleanup(id, receipt.hashes)) ok = false;
    }
  }
  return ok;
}
