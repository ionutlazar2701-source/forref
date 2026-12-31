import { validVisualId } from "./visual_pair_wire.js";
import { liveElapsedMs } from "./utc_segment.js";
import { sha256Hex } from "./sha256_hex.js";

export const TRAINING_PLAN = "forref.training.plan.v1";
export const TRAINING_EXECUTION = "forref.training.execution.v1";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const ROLES = { warmup: true, work: true, recovery: true, cooldown: true, repeat: true };
const MIN_MS = 1000;
const MAX_MS = 3 * 60 * 60 * 1000;

export function canonicalJson(value) {
  if (value === null || typeof value !== "object") return JSON.stringify(value);
  if (Array.isArray(value)) return "[" + value.map(canonicalJson).join(",") + "]";
  const keys = Object.keys(value).sort();
  return "{" + keys.map((key) => JSON.stringify(key) + ":" + canonicalJson(value[key])).join(",") + "}";
}

export function trainingHash(value) {
  return sha256Hex(canonicalJson(value));
}

export function formatTrainingClock(ms) {
  const total = Math.max(0, Math.round((ms || 0) / 1000));
  const hours = Math.floor(total / 3600);
  const minutes = Math.floor((total % 3600) / 60);
  const seconds = total % 60;
  const body = String(minutes).padStart(2, "0") + ":" + String(seconds).padStart(2, "0");
  return hours ? hours + ":" + body : body;
}

function text(value, max) {
  if (typeof value !== "string") return "";
  const trimmed = value.trim();
  if (!trimmed || trimmed.length > max || /[\u0000-\u001f\u007f]/.test(trimmed)) return "";
  return trimmed;
}

function exact(value, keys) {
  return !!value && typeof value === "object" && !Array.isArray(value) &&
    Object.keys(value).length === keys.length &&
    keys.every((key) => Object.prototype.hasOwnProperty.call(value, key));
}

function parseBlock(block, ids, nested) {
  if (!block || typeof block !== "object" || Array.isArray(block)) return null;
  const role = block.role;
  if (!ROLES[role] || !UUID.test(block.id) || ids[block.id]) return null;
  ids[block.id] = true;
  const name = text(block.name, 40);
  if (!name) return null;
  const instruction = block.instruction == null ? "" : text(block.instruction, 80);
  if (block.instruction != null && !instruction) return null;
  if (role === "repeat") {
    if (nested || !Number.isInteger(block.repetitions) || block.repetitions < 2 || block.repetitions > 30) return null;
    if (!Array.isArray(block.blocks) || block.blocks.length < 1 || block.blocks.length > 6) return null;
    const keys = ["blocks", "id", "name", "repetitions", "role"];
    if (instruction) keys.push("instruction");
    if (!exact(block, keys)) return null;
    const children = [];
    for (let i = 0; i < block.blocks.length; i += 1) {
      const child = parseBlock(block.blocks[i], ids, true);
      if (!child || child.role === "repeat") return null;
      children.push(child);
    }
    return { id: block.id, role: role, name: name, repetitions: block.repetitions, blocks: children, instruction: instruction };
  }
  const manual = !Object.prototype.hasOwnProperty.call(block, "durationMs");
  if (!manual && (!Number.isInteger(block.durationMs) || block.durationMs < MIN_MS || block.durationMs > MAX_MS)) return null;
  const keys = ["id", "name", "role"];
  if (!manual) keys.push("durationMs");
  if (instruction) keys.push("instruction");
  if (!exact(block, keys)) return null;
  const parsed = { id: block.id, role: role, name: name, instruction: instruction };
  if (!manual) parsed.durationMs = block.durationMs;
  return parsed;
}

function omitEmptyInstruction(value) {
  if (Array.isArray(value)) return value.map(omitEmptyInstruction);
  if (!value || typeof value !== "object") return value;
  const copy = {};
  for (const key of Object.keys(value)) {
    if (key === "instruction" && value[key] === "") continue;
    copy[key] = key === "blocks" ? omitEmptyInstruction(value[key]) : value[key];
  }
  return copy;
}

export function parseTrainingPlan(value) {
  value = omitEmptyInstruction(value);
  if (!value || !exact(value, ["blocks", "name", "planId", "revision", "schema"])) return null;
  if (value.schema !== TRAINING_PLAN || !UUID.test(value.planId)) return null;
  if (!Number.isInteger(value.revision) || value.revision < 1 || value.revision > 1000) return null;
  const name = text(value.name, 40);
  if (!name || !Array.isArray(value.blocks) || value.blocks.length < 1 || value.blocks.length > 12) return null;
  const ids = Object.create(null);
  const blocks = [];
  for (let i = 0; i < value.blocks.length; i += 1) {
    const block = parseBlock(value.blocks[i], ids, false);
    if (!block) return null;
    blocks.push(block);
  }
  return { schema: TRAINING_PLAN, planId: value.planId, revision: value.revision, name: name, blocks: blocks };
}

export function expandTrainingPlan(plan) {
  const steps = [];
  function walk(blocks, repeatIndex, repeatTotal) {
    for (let i = 0; i < blocks.length; i += 1) {
      const block = blocks[i];
      if (block.role === "repeat") {
        for (let rep = 1; rep <= block.repetitions; rep += 1) walk(block.blocks, rep, block.repetitions);
      } else {
        steps.push({
          key: repeatTotal ? block.id + ":" + repeatIndex : block.id,
          role: block.role,
          name: block.name,
          durationMs: Object.prototype.hasOwnProperty.call(block, "durationMs") ? block.durationMs : null,
          instruction: block.instruction || "",
          repeatIndex: repeatTotal ? repeatIndex : null,
          repeatTotal: repeatTotal || null,
        });
      }
    }
  }
  walk(plan.blocks, null, null);
  return steps;
}

export function plannedDurationMs(plan) {
  return expandTrainingPlan(plan).reduce((sum, step) => sum + (step.durationMs || 0), 0);
}

function activeBetween(pauses, from, to) {
  if (!Number.isInteger(from) || !Number.isInteger(to) || to < from) return null;
  let time = liveElapsedMs(0, from, to);
  for (let i = 0; i < pauses.length; i += 1) {
    const pause = pauses[i];
    const resume = pause.resumedAtUtc == null ? to : pause.resumedAtUtc;
    const start = Math.max(pause.atUtc, from);
    const stop = Math.min(resume, to);
    if (stop > start) time -= stop - start;
  }
  return time;
}

function utcAfterActive(pauses, from, need) {
  let cursor = from;
  let left = need;
  for (let i = 0; i < pauses.length; i += 1) {
    const pause = pauses[i];
    if (pause.atUtc < cursor) {
      if (pause.resumedAtUtc != null && pause.resumedAtUtc > cursor) cursor = pause.resumedAtUtc;
      continue;
    }
    const run = pause.atUtc - cursor;
    if (left <= run) return cursor + left;
    left -= run;
    if (pause.resumedAtUtc == null) return null;
    cursor = pause.resumedAtUtc;
  }
  return cursor + left;
}

function progressAt(execution, now) {
  const pauses = execution.pauses;
  const last = pauses.length ? pauses[pauses.length - 1] : null;
  if (last && last.resumedAtUtc == null) {
    if (now < last.atUtc) return null;
    return { at: last.atUtc, paused: true };
  }
  const limit = execution.end ? execution.end.atUtc : now;
  if (!Number.isInteger(limit) || limit < execution.startedAtUtc) return null;
  return { at: Math.min(now, limit), paused: false };
}

function confirmAt(execution, key) {
  for (let i = 0; i < execution.confirms.length; i += 1) {
    if (execution.confirms[i].key === key) return execution.confirms[i].atUtc;
  }
  return null;
}

export function projectTraining(execution, now) {
  const uncertain = { ok: false, uncertain: true };
  if (!execution || execution.schema !== TRAINING_EXECUTION || !Array.isArray(execution.steps) || !execution.steps.length) return uncertain;
  if (!Number.isInteger(execution.startedAtUtc) || !Number.isInteger(now) || now < execution.startedAtUtc) return uncertain;
  if (!Array.isArray(execution.pauses) || !Array.isArray(execution.confirms)) return uncertain;
  if (execution.end && (execution.end.reason !== "completed" && execution.end.reason !== "ended-early")) return uncertain;
  const progress = progressAt(execution, now);
  if (!progress) return uncertain;
  let cursor = execution.startedAtUtc;
  let completed = 0;
  let repeatDone = 0;
  let repeatSeen = 0;
  for (let i = 0; i < execution.steps.length; i += 1) {
    const step = execution.steps[i];
    if (step.repeatTotal) repeatSeen = Math.max(repeatSeen, step.repeatTotal);
    if (step.durationMs == null) {
      const confirmed = confirmAt(execution, step.key);
      if (confirmed == null) {
        const elapsed = activeBetween(execution.pauses, cursor, progress.at);
        if (elapsed == null) return uncertain;
        return present(execution, progress, step, i, null, elapsed, completed, repeatDone, repeatSeen, false, null);
      }
      if (confirmed < cursor || confirmed > progress.at) return uncertain;
      const waited = activeBetween(execution.pauses, cursor, confirmed);
      if (waited == null) return uncertain;
      cursor = confirmed;
      completed += 1;
      if (step.repeatIndex) repeatDone = step.repeatIndex;
      continue;
    }
    const finish = utcAfterActive(execution.pauses, cursor, step.durationMs);
    if (finish == null || finish > progress.at) {
      const elapsed = activeBetween(execution.pauses, cursor, progress.at);
      if (elapsed == null || elapsed > step.durationMs) return uncertain;
      return present(execution, progress, step, i, step.durationMs - elapsed, elapsed, completed, repeatDone, repeatSeen, false, null);
    }
    cursor = finish;
    completed += 1;
    if (step.repeatIndex) repeatDone = step.repeatIndex;
  }
  return present(execution, progress, null, execution.steps.length, 0, 0, completed, repeatDone, repeatSeen, true, cursor);
}

function present(execution, progress, step, index, remainingMs, elapsedMs, completed, repeatDone, repeatSeen, finished, finishedAtUtc) {
  const next = step ? execution.steps[index + 1] || null : null;
  let status = "running";
  if (execution.end) status = execution.end.reason;
  else if (progress.paused) status = "paused";
  else if (finished) status = "completed";
  const active = activeBetween(execution.pauses, execution.startedAtUtc, execution.end ? execution.end.atUtc : progress.at);
  return {
    ok: true,
    uncertain: false,
    status: status,
    finished: finished || status === "completed",
    finishedAtUtc: finished ? finishedAtUtc : null,
    paused: status === "paused",
    step: step,
    stepIndex: index,
    remainingMs: remainingMs,
    elapsedMs: elapsedMs,
    activeMs: active == null ? 0 : active,
    completedSteps: completed,
    totalSteps: execution.steps.length,
    repeatDone: repeatDone,
    repeatSeen: repeatSeen,
    next: next ? { name: next.name, durationMs: next.durationMs, role: next.role } : null,
  };
}

export function startTraining(plan, executionId, now) {
  const parsed = parseTrainingPlan(plan);
  if (!parsed || !UUID.test(executionId) || !Number.isInteger(now)) return null;
  const steps = expandTrainingPlan(parsed);
  if (!steps.length) return null;
  return {
    schema: TRAINING_EXECUTION,
    executionId: executionId,
    planId: parsed.planId,
    planRevision: parsed.revision,
    planHash: trainingHash(parsed),
    planName: parsed.name,
    startedAtUtc: now,
    pauses: [],
    confirms: [],
    end: null,
    steps: steps,
  };
}

function copy(execution, patch) {
  const next = {
    schema: execution.schema,
    executionId: execution.executionId,
    planId: execution.planId,
    planRevision: execution.planRevision,
    planHash: execution.planHash,
    planName: execution.planName,
    startedAtUtc: execution.startedAtUtc,
    pauses: patch.pauses || execution.pauses,
    confirms: patch.confirms || execution.confirms,
    end: Object.prototype.hasOwnProperty.call(patch, "end") ? patch.end : execution.end,
    steps: execution.steps,
  };
  if (execution.warmup) next.warmup = execution.warmup;
  if (execution.metrics) next.metrics = execution.metrics;
  return next;
}

function parseMetrics(value) {
  if (value == null) return null;
  if (!value || typeof value !== "object" || Array.isArray(value)) return null;
  const hrSamples = value.hrSamples;
  const hrSum = value.hrSum;
  if (!Number.isInteger(hrSamples) || hrSamples < 0 || hrSamples > 100000) return null;
  if (!Number.isInteger(hrSum) || hrSum < 0 || hrSum > hrSamples * 230) return null;
  let hrMax = value.hrMax == null ? null : value.hrMax;
  if (hrSamples === 0) {
    if (hrMax != null || hrSum !== 0) return null;
  } else if (!Number.isInteger(hrMax) || hrMax < 30 || hrMax > 230) return null;
  if (!Number.isInteger(value.distanceMeters) || value.distanceMeters < 0 || value.distanceMeters > 200000) return null;
  let maxSpeedMps = value.maxSpeedMps == null ? null : value.maxSpeedMps;
  if (maxSpeedMps != null && (typeof maxSpeedMps !== "number" || !isFinite(maxSpeedMps) || maxSpeedMps <= 0 || maxSpeedMps > 12)) return null;
  if (!Number.isInteger(value.trackPoints) || value.trackPoints < 0 || value.trackPoints > 1200) return null;
  if (typeof value.trackTruncated !== "boolean") return null;
  return {
    hrSamples: hrSamples,
    hrSum: hrSum,
    hrMax: hrMax,
    distanceMeters: value.distanceMeters,
    maxSpeedMps: maxSpeedMps,
    trackPoints: value.trackPoints,
    trackTruncated: value.trackTruncated,
  };
}

export function pauseTraining(execution, now) {
  const view = projectTraining(execution, now);
  if (!view.ok || view.status !== "running" || view.finished) return null;
  return copy(execution, { pauses: execution.pauses.concat([{ atUtc: now, resumedAtUtc: null }]) });
}

export function resumeTraining(execution, now) {
  const view = projectTraining(execution, now);
  if (!view.ok || view.status !== "paused" || now < execution.pauses[execution.pauses.length - 1].atUtc) return null;
  const pauses = execution.pauses.map((pause, index) => index === execution.pauses.length - 1
    ? { atUtc: pause.atUtc, resumedAtUtc: now }
    : pause);
  return copy(execution, { pauses: pauses });
}

export function confirmTrainingStep(execution, now) {
  const view = projectTraining(execution, now);
  if (!view.ok || view.status !== "running" || !view.step || view.step.durationMs != null) return null;
  return copy(execution, { confirms: execution.confirms.concat([{ key: view.step.key, atUtc: now }]) });
}

export function endTraining(execution, now, reason) {
  const view = projectTraining(execution, now);
  if (!view.ok || execution.end) return null;
  if (reason === "completed") {
    if (!view.finished || !Number.isInteger(view.finishedAtUtc)) return null;
    return copy(execution, { end: { atUtc: view.finishedAtUtc, reason: "completed" } });
  }
  if (reason !== "ended-early" || view.finished) return null;
  return copy(execution, { end: { atUtc: now, reason: "ended-early" } });
}

function parseStep(step, keys) {
  if (!step || typeof step !== "object" || Array.isArray(step) || typeof step.key !== "string" || keys[step.key]) return null;
  if (!ROLES[step.role] || step.role === "repeat") return null;
  const name = text(step.name, 40);
  if (!name) return null;
  const manual = step.durationMs == null;
  if (!manual && (!Number.isInteger(step.durationMs) || step.durationMs < MIN_MS || step.durationMs > MAX_MS)) return null;
  const repeatIndex = step.repeatIndex == null ? null : step.repeatIndex;
  const repeatTotal = step.repeatTotal == null ? null : step.repeatTotal;
  if ((repeatIndex == null) !== (repeatTotal == null)) return null;
  if (repeatIndex != null && (!Number.isInteger(repeatIndex) || !Number.isInteger(repeatTotal) || repeatIndex < 1 || repeatIndex > repeatTotal || repeatTotal > 30)) {
    return null;
  }
  const instruction = step.instruction == null ? "" : text(step.instruction, 80);
  if (step.instruction != null && step.instruction !== "" && !instruction) return null;
  keys[step.key] = true;
  return {
    key: step.key,
    role: step.role,
    name: name,
    durationMs: manual ? null : step.durationMs,
    instruction: instruction,
    repeatIndex: repeatIndex,
    repeatTotal: repeatTotal,
  };
}

export function parseTrainingExecution(value) {
  if (!value || value.schema !== TRAINING_EXECUTION || !UUID.test(value.executionId) || !UUID.test(value.planId)) return null;
  if (!Number.isInteger(value.planRevision) || !/^[0-9a-f]{64}$/.test(value.planHash || "")) return null;
  const planName = text(value.planName, 40);
  if (!planName || !Number.isInteger(value.startedAtUtc)) return null;
  if (!Array.isArray(value.steps) || !value.steps.length || value.steps.length > 400) return null;
  if (!Array.isArray(value.pauses) || !Array.isArray(value.confirms)) return null;
  const keys = Object.create(null);
  const steps = [];
  for (let i = 0; i < value.steps.length; i += 1) {
    const step = parseStep(value.steps[i], keys);
    if (!step) return null;
    steps.push(step);
  }
  const pauses = [];
  for (let i = 0; i < value.pauses.length; i += 1) {
    const pause = value.pauses[i];
    if (!pause || !Number.isInteger(pause.atUtc)) return null;
    if (pause.resumedAtUtc != null && (!Number.isInteger(pause.resumedAtUtc) || pause.resumedAtUtc < pause.atUtc)) return null;
    if (i && pauses[i - 1].resumedAtUtc == null) return null;
    if (i && pause.atUtc < pauses[i - 1].resumedAtUtc) return null;
    pauses.push({ atUtc: pause.atUtc, resumedAtUtc: pause.resumedAtUtc == null ? null : pause.resumedAtUtc });
  }
  const confirms = [];
  const seen = Object.create(null);
  for (let i = 0; i < value.confirms.length; i += 1) {
    const mark = value.confirms[i];
    if (!mark || !keys[mark.key] || seen[mark.key] || !Number.isInteger(mark.atUtc)) return null;
    seen[mark.key] = true;
    confirms.push({ key: mark.key, atUtc: mark.atUtc });
  }
  let end = null;
  if (value.end != null) {
    if (!value.end || (value.end.reason !== "completed" && value.end.reason !== "ended-early") || !Number.isInteger(value.end.atUtc)) return null;
    end = { atUtc: value.end.atUtc, reason: value.end.reason };
  }
  const execution = {
    schema: TRAINING_EXECUTION,
    executionId: value.executionId,
    planId: value.planId,
    planRevision: value.planRevision,
    planHash: value.planHash,
    planName: planName,
    startedAtUtc: value.startedAtUtc,
    pauses: pauses,
    confirms: confirms,
    end: end,
    steps: steps,
  };
  if (value.warmup !== undefined) {
    const { matchId, phoneInstallationId, watchInstallationId } = value.warmup || {};
    if (!validVisualId(matchId) || !validVisualId(phoneInstallationId) ||
        !validVisualId(watchInstallationId) || phoneInstallationId === watchInstallationId) return null;
    execution.warmup = { matchId, phoneInstallationId, watchInstallationId };
  }
  const metrics = parseMetrics(value.metrics);
  if (metrics) execution.metrics = metrics;
  const openPause = !end && pauses.length && pauses[pauses.length - 1].resumedAtUtc == null
    ? pauses[pauses.length - 1].atUtc
    : null;
  // A manual first step may have advanced the cursor beyond session start.
  // Validate an open record at its last confirmation, never at wall time.
  const projected = projectTraining(execution,
    end?.atUtc ?? openPause ?? confirms[confirms.length - 1]?.atUtc ?? value.startedAtUtc);
  if (!projected.ok) return null;
  if (end && end.reason === "completed" && !projected.finished) return null;
  if (end && end.reason === "ended-early" && projected.finished) return null;
  return execution;
}
