import { createFileGoalStore } from "./goal_journal.js";
import {
  durablePath, PAIR_VISUAL_RECEIPTS_FILE, PAIR_VISUAL_RECOVERY_PREFIX, PAIR_VISUAL_STAGE_FILE,
} from "./installation_continuity.js";
import { classifyStoredFile } from "./match_lifecycle.js";
import { evidenceFileSystem } from "./verified_file_evidence.js";
import { diagnosticPairState, diagnosticReplyReason, diagnosticValueType, observeVpcAppend, observeVpcRead } from "./vpc_diagnostic.js";
import {
  VISUAL_PAIR_ACK, VISUAL_PAIR_POLL, VISUAL_PAIR_RECONCILE, readVisualReply, sameVisualIdentity, sameVisualTuple, validVisualMode,
  validVisualId, visualIdentity, visualTuple,
} from "./visual_pair_wire.js";

const inFlight = new Set();
const comparisons = new WeakMap();
const terminal = new Set(["expired", "cancelled", "canceled", "superseded", "session-expired", "session-cancelled"]);
const MAX_RECOVERY_GENERATIONS = 32;

function failed(reason, result = "pair-failed") {
  return { ok: false, reason, result };
}

function record(value, withCode) {
  const identity = withCode ? visualTuple(value) : visualIdentity(value);
  return identity && validVisualMode(value.mode) ? { ...identity, mode: value.mode } : null;
}

function allowed(next, previous) {
  return !previous || next.mode === "replace" || next.phoneInstallationId === previous.phoneInstallationId;
}

function exactRecord(raw, withCode, watchId) {
  let value;
  try {
    value = record(JSON.parse(raw), withCode);
  } catch (err) {
    return null;
  }
  return value && value.watchInstallationId === watchId && JSON.stringify(value) === raw ? value : null;
}

function stageName(generation) {
  return generation ? PAIR_VISUAL_RECOVERY_PREFIX + "stage-" + generation : PAIR_VISUAL_STAGE_FILE;
}

function receiptsName(generation) {
  return generation ? PAIR_VISUAL_RECOVERY_PREFIX + "receipts-" + generation : PAIR_VISUAL_RECEIPTS_FILE;
}

function recoveryHeader(watchId, generation) {
  return JSON.stringify({ version: 2, kind: "recovery", watchInstallationId: watchId, generation }) + "\n";
}

function revokeFrame(association) {
  return JSON.stringify({ ...visualIdentity(association), revoked: true });
}

export function createVisualPairStore(fs) {
  const exact = evidenceFileSystem(fs, true);
  const stage = (generation) => classifyStoredFile(exact, durablePath(stageName(generation)));
  const receipts = (generation, trace) => classifyStoredFile(trace ? evidenceFileSystem({
    readFileSync: (args) => observeVpcRead(fs, args, trace, "state-read"),
    statSync: (args) => fs.statSync(args),
  }, true) : exact, durablePath(receiptsName(generation)));
  function writeText(path, text) {
    try {
      const code = fs.writeFileSync({ path, data: text, options: { encoding: "utf8" } });
      return !(typeof code === "number" && code < 0);
    } catch (err) {
      return false;
    }
  }
  return {
    stage,
    receipts,
    writeStage: (text, generation) => writeText(durablePath(stageName(generation)), text),
    beginRecovery(watchId, generation) {
      if (receipts(generation).status !== "absent" || stage(generation).status !== "absent") return false;
      return writeText(durablePath(receiptsName(generation)), recoveryHeader(watchId, generation));
    },
    removeStage(generation, trace) {
      trace?.step("D14", "begin", "remove-stage");
      try {
        const code = fs.rmSync({ path: durablePath(stageName(generation)) });
        if (trace) {
          const negative = typeof code === "number" && code < 0;
          trace.step("D14", negative ? "fail" : "info", negative ? "remove-result" : "remove-returned",
            { type: diagnosticValueType(code), result: Number.isSafeInteger(code) ? code : "-" });
        }
      } catch (err) {
        // The caller can inspect the resulting file; deletion is not evidence.
        trace?.step("D14", "fail", "remove-exception");
      }
    },
    appendReceipt(text, generation, trace, prefix = "") {
      const observed = trace ? observeVpcAppend(fs, trace, prefix, text) : fs;
      const result = createFileGoalStore(observed, durablePath(receiptsName(generation))).appendFrame(text);
      if (trace) {
        const type = observed.readType();
        const partial = result.status === "partial";
        const representation = type !== "string";
        trace.step("D11", partial && representation ? "fail" : result.status === "ok" ? "ok" : "info",
          partial && representation ? "append-read-shape" : "append-read-result", { type });
        trace.step("D12", partial ? "fail" : "info", "append-read-suffix", observed.exactness());
      }
      return result.status === "ok";
    },
  };
}

// Recovery switches only the pairing namespace. Numbered VPC evidence starts
// with an installation-bound cutover; old or torn files are never promoted
// or modified. A torn newest cutover blocks authorization until retried.
function latestGeneration(store) {
  for (let next = 1; next <= MAX_RECOVERY_GENERATIONS + 1; next += 1) {
    if (store.receipts(next).status === "absent" && store.stage(next).status === "absent") return next - 1;
  }
  return null;
}

export function readVisualPairState(store, watchId, trace) {
  if (!validVisualId(watchId)) return failed("installation", "pair-kept");
  const generation = latestGeneration(store);
  if (generation == null) return { ...failed("pair-storage", "pair-kept"), evidence: "unreadable" };
  const stageFile = store.stage(generation);
  const receiptFile = store.receipts(generation, trace);
  const stageText = stageFile.text || "";
  const receiptsText = receiptFile.text || "";
  const seal = { generation, stageText, receiptsText, stageStatus: stageFile.status, receiptsStatus: receiptFile.status };
  const invalid = () => ({ ...failed("pair-storage", "pair-kept"), ...seal,
    evidence: stageFile.status === "unreadable" || receiptFile.status === "unreadable" ? "unreadable" : "conflict" });
  const issued = new Set();
  let paired = null;
  let revoked = null;
  let pending = null;
  let tail = "";
  const header = generation ? recoveryHeader(watchId, generation) : "";
  if (receiptFile.status !== "absent" || generation) {
    if (receiptFile.status !== "ok" || !receiptsText.startsWith(header)) return invalid();
    const records = receiptsText.slice(header.length).split("\n");
    tail = records.pop();
    for (const raw of records) {
      if (paired && raw === revokeFrame(paired)) {
        revoked = visualIdentity(paired);
        paired = null;
        continue;
      }
      const next = exactRecord(raw, false, watchId);
      if (!next || issued.has(next.sessionId) || !allowed(next, paired)) return invalid();
      issued.add(next.sessionId);
      paired = next;
    }
  }
  if (stageFile.status !== "absent") {
    const staged = stageFile.status === "ok" ? exactRecord(stageText, true, watchId) : null;
    if (!staged) return invalid();
    if (issued.has(staged.sessionId)) {
      // The ACK may have been recorded just before the page or process closed.
      if (JSON.stringify(record(staged, false)) !== JSON.stringify(paired) &&
          (paired || !sameVisualIdentity(staged, revoked))) return invalid();
    } else {
      if (!allowed(staged, paired)) return invalid();
      pending = staged;
    }
  }
  if (tail) {
    // Repair only a tail bound to the exact approved stage. An arbitrary
    // prefix or a missing stage cannot establish what was being written.
    const identity = pending && `{"sessionId":"${pending.sessionId}"`;
    const expected = pending && JSON.stringify(record(pending, false));
    if (!identity || !tail.startsWith(identity) || !expected.startsWith(tail)) return invalid();
  }
  return { ok: true, ...seal, tail, issued, paired, pending, revoked };
}

function sameEvidence(left, right) {
  return left.ok === right.ok && left.generation === right.generation && left.stageText === right.stageText &&
    left.receiptsText === right.receiptsText && left.stageStatus === right.stageStatus && left.receiptsStatus === right.receiptsStatus;
}

function reportEvidence(trace, state) {
  const kind = diagnosticPairState(state);
  trace?.step("D02", state.ok ? "ok" : "fail", kind, {
    generation: state.generation ?? "-",
    stage: state.stageStatus ?? "-", stageLength: state.stageText?.length ?? "-",
    receipt: state.receiptsStatus ?? "-", receiptLength: state.receiptsText?.length ?? "-",
    tailLength: state.tail?.length ?? "-", pending: !!state.pending,
  });
}

async function ask(request, method, params) {
  try {
    return readVisualReply(method, await request({ method, protocolVersion: 1, route: "pair", params: { ...params } }), params) ||
      failed("visual-response");
  } catch (err) {
    return failed("transport", "phone-unreachable");
  }
}

function failedReply(reply) {
  const reason = reply.reason;
  if (terminal.has(reason)) return failed(reason, "pair-expired");
  if (reason === "timeout" || reason === "transport" || reason === "connection-refused") {
    return failed(reason, "phone-unreachable");
  }
  if (reason === "association-revoked") return failed(reason, "pair-peer-revoked");
  if (reason === "association-storage") return failed(reason, "pair-peer-evidence");
  if (reason === "association" || reason === "association-mismatch") return failed(reason, "pair-mismatch");
  return failed(reason);
}

function writeRevocation(store, watchId, state) {
  const frame = revokeFrame(state.paired) + "\n";
  store.appendReceipt(frame, state.generation);
  const after = readVisualPairState(store, watchId);
  return after.ok && after.generation === state.generation && !after.paired &&
    sameVisualIdentity(after.revoked, state.paired) && after.receiptsText === state.receiptsText + frame;
}

// These user-confirmed actions are synchronous and local. The UI need not
// reach the phone to stop authorizing document exchange for a revoked tuple.
export function revokeVisualPair({ store, watchId, expected }) {
  const state = readVisualPairState(store, watchId);
  if (expected && !sameEvidence(expected, state)) return failed("pair-storage", "pair-kept");
  if (!state.ok) return state;
  if (state.pending) return failed("pair-pending", "pair-retry");
  if (!state.paired) return failed("pair-absent", "pair-kept");
  return writeRevocation(store, watchId, state) ? { ok: true, result: "pair-unpaired" } : failed("pair-storage", "pair-kept");
}

export function recoverVisualPair({ store, watchId, expected }) {
  const state = readVisualPairState(store, watchId);
  if ((expected && !sameEvidence(expected, state)) || !Number.isInteger(state.generation) ||
      state.generation >= MAX_RECOVERY_GENERATIONS || (state.ok && !state.pending)) {
    return failed("pair-recovery-unavailable", "pair-kept");
  }
  const generation = state.generation + 1;
  store.beginRecovery(watchId, generation);
  const after = readVisualPairState(store, watchId);
  return after.ok && after.generation === generation && !after.paired && !after.pending &&
    after.receiptsText === recoveryHeader(watchId, generation) ?
    { ok: true, result: "pair-recovered" } : failed("pair-storage", "pair-kept");
}

export async function verifyVisualPair(options) {
  const { store, watchId, request, trace, isCurrent = () => true } = options;
  const stop = (stage, reason, result, failure = reason) => {
    trace?.step(stage, "fail", reason);
    return failed(failure, result);
  };
  if (!isCurrent()) return stop("D01", "closed");
  const state = readVisualPairState(store, watchId);
  reportEvidence(trace, state);
  if (!state.ok) return state;
  if (state.pending) return pollVisualPair({ ...options, comparison: null });
  trace?.step("D03", "info", "no-staged-association");
  const binding = state.paired || state.revoked;
  if (!binding) return stop("D02", "pair-absent", "pair-kept");
  if (inFlight.has(watchId)) return stop("D01", "busy");
  inFlight.add(watchId);
  try {
    const revoked = !state.paired;
    const reply = await ask(request, VISUAL_PAIR_RECONCILE, { ...visualIdentity(binding), revoked });
    if (!isCurrent()) return stop("D01", "closed");
    if (!sameEvidence(state, readVisualPairState(store, watchId))) {
      return stop("D05", "reconcile-evidence-changed", "pair-kept", "pair-storage");
    }
    if (!reply.ok) {
      trace?.step("D05", "fail", diagnosticReplyReason(reply.reason));
      return failedReply(reply);
    }
    trace?.step("D05", "ok", "reconciled", { revoked: reply.revoked });
    if (!reply.revoked) return { ok: true, result: "pair-verified" };
    if (!revoked && !writeRevocation(store, watchId, state)) return stop("D13", "revoke-evidence", "pair-kept", "pair-storage");
    return { ok: true, result: "pair-revocation-verified" };
  } finally {
    inFlight.delete(watchId);
  }
}

// One poll per call. Comparisons are volatile; only an approved tuple can
// enter staging. A retry or restart asks the phone about that exact tuple.
export async function pollVisualPair({ store, watchId, request, comparison, isCurrent, now = Date.now, trace }) {
  const stop = (stage, reason, result, detail) => {
    trace?.step(stage, "fail", reason, detail);
    return failed(reason, result);
  };
  const storage = (stage, reason) => {
    trace?.step(stage, "fail", reason);
    return failed("pair-storage", "pair-kept");
  };
  if (!validVisualId(watchId)) return stop("D01", "installation", "pair-kept");
  if (inFlight.has(watchId)) return stop("D01", "busy");
  inFlight.add(watchId);
  try {
    const current = isCurrent || (() => true);
    if (!current()) return stop("D01", "closed");
    const state = readVisualPairState(store, watchId);
    reportEvidence(trace, state);
    if (!state.ok) return state;
    if (!comparison && !state.pending && !state.paired && state.revoked) {
      // Best effort: a different phone may not know this old association. Its
      // reply cannot undo the local tombstone or bypass the new comparison.
      await ask(request, VISUAL_PAIR_RECONCILE, { ...state.revoked, revoked: true });
      if (!current()) return stop("D01", "closed");
      if (!sameEvidence(state, readVisualPairState(store, watchId))) return storage("D05", "evidence-changed");
    }
    const started = now();
    if (comparison && started >= comparison.deadline) return stop("D03", "expired", "pair-expired");
    if (comparison) {
      const basis = comparisons.get(comparison);
      if (comparison.watchInstallationId !== watchId || !basis || !sameEvidence(basis, state)) {
        return stop("D03", "visual-binding", "pair-kept");
      }
    }
    const existing = state.pending && visualTuple(state.pending);
    trace?.step("D03", "ok", existing ? "staged-poll" : "unstaged-poll");
    const reply = await ask(request, VISUAL_PAIR_POLL, existing || { watchInstallationId: watchId });
    if (!current()) return stop("D01", "closed");
    if (!sameEvidence(state, readVisualPairState(store, watchId))) return storage("D05", "evidence-changed");
    if (!reply.ok) {
      trace?.step("D05", "fail", diagnosticReplyReason(reply.reason), { terminal: terminal.has(reply.reason) });
      if (existing && terminal.has(reply.reason)) {
        if (state.tail) return storage("D14", "terminal-with-tail");
        // A terminal refusal for the exact staged tuple leaves any earlier
        // association in place and permits a fresh session on the next tap.
        store.removeStage(state.generation, trace);
        const absent = store.stage(state.generation).status === "absent";
        if (!absent) return storage("D14", "stage-retained");
        trace?.step("D14", "info", "stage-absent");
      }
      return failedReply(reply);
    }
    const visual = reply.visual;
    if (visual.watchInstallationId !== watchId || (existing && (
      !sameVisualTuple(visual, existing) || visual.mode !== state.pending.mode || visual.phase !== "approved"
    )) || (comparison && (!sameVisualTuple(visual, comparison) || visual.mode !== comparison.mode))) {
      return stop("D05", "visual-binding", undefined, {
        modeMatch: !existing || visual.mode === state.pending.mode,
        approved: visual.phase === "approved",
        tupleMatch: !existing || sameVisualTuple(visual, existing),
      });
    }
    if (state.issued.has(visual.sessionId)) return stop("D05", "visual-replay", "pair-kept");
    if (!existing && (!allowed(visual, state.paired) || (state.paired && visual.mode === "pair"))) {
      return stop("D05", "replace-required", "pair-mismatch");
    }
    if (!existing && !comparison && visual.phase === "approved" && (state.paired || state.revoked || state.generation)) {
      return stop("D05", "comparison-required", "pair-new-code");
    }
    const deadline = Math.min(started + visual.remainingMs, comparison ? comparison.deadline : Infinity);
    // Zero from an exact, staged poll marks an already committed phone ACK.
    // It may be replayed, but never opens a new comparison or approval window.
    const replay = !!existing && visual.remainingMs === 0;
    if (!replay && now() >= deadline) return stop("D05", "expired", "pair-expired");
    trace?.step("D05", "ok", "reply-bound", { modeMatch: true, approved: visual.phase === "approved", replay });
    if (visual.phase === "compare") {
      const next = Object.freeze({ ...visual, deadline });
      comparisons.set(next, state);
      return { ok: true, result: "pair-compare", comparison: next };
    }

    const stage = JSON.stringify(record(visual, true));
    if (!existing && !store.writeStage(stage, state.generation)) return storage("D07", "stage-write");
    const readback = readVisualPairState(store, watchId);
    if (!readback.ok || readback.generation !== state.generation || !readback.pending || readback.stageText !== stage ||
        readback.receiptsText !== state.receiptsText) {
      return storage("D07", "stage-read-back");
    }
    if (!current()) return stop("D01", "closed");
    if (!replay && now() >= deadline) return stop("D06", "expired", "pair-expired");
    const tuple = visualTuple(readback.pending);
    trace?.step("D06", "begin", "ack-dispatch");
    const ack = await ask(request, VISUAL_PAIR_ACK, tuple);
    if (!current()) return stop("D01", "closed");
    if (!ack.ok) {
      trace?.step("D06", "fail", diagnosticReplyReason(ack.reason));
      return failedReply(ack);
    }
    if (!sameVisualTuple(ack, tuple)) return stop("D06", "ack-binding");
    trace?.step("D06", "ok", "ack-bound");

    if (!sameEvidence(readback, readVisualPairState(store, watchId))) return storage("D07", "evidence-changed");
    trace?.step("D07", "ok", "evidence-unchanged");
    const receipt = (JSON.stringify(record(readback.pending, false)) + "\n").slice(state.tail.length);
    if (!store.appendReceipt(receipt, state.generation, trace, state.receiptsText)) return storage("D12", "receipt-append");
    const committed = readVisualPairState(store, watchId, trace);
    const expected = state.receiptsText + receipt;
    const exact = committed.receiptsText === expected;
    const parsed = committed.ok && committed.generation === state.generation && !committed.pending &&
      !!committed.paired && committed.paired.sessionId === tuple.sessionId;
    if (trace) {
      trace.step("D12", exact ? "ok" : "fail", exact ? "receipt-exact" : "receipt-exactness", {
        prefix: committed.receiptsText?.startsWith(state.receiptsText) ?? false,
        expectedLength: expected.length, length: committed.receiptsText?.length ?? "-", exact,
      });
      trace.step("D13", parsed ? "ok" : "fail", parsed ? "association-parsed" : "parsed-association",
        { state: diagnosticPairState(committed), generationMatch: committed.generation === state.generation });
    }
    if (!exact || !parsed) return failed("pair-storage", "pair-kept");
    // The durable association does not need the comparison code. A restart
    // between receipt and cleanup still recognizes the exact committed session.
    store.removeStage(state.generation, trace);
    return { ok: true, result: "paired" };
  } finally {
    inFlight.delete(watchId);
  }
}
