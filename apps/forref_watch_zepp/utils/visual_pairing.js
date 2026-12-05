import { createFileGoalStore } from "./goal_journal.js";
import { durablePath, PAIR_VISUAL_RECEIPTS_FILE, PAIR_VISUAL_STAGE_FILE } from "./installation_continuity.js";
import { classifyStoredFile } from "./match_lifecycle.js";
import { evidenceFileSystem } from "./verified_file_evidence.js";
import {
  VISUAL_PAIR_ACK, VISUAL_PAIR_POLL, readVisualReply, sameVisualTuple, validVisualMode,
  validVisualId, visualIdentity, visualTuple,
} from "./visual_pair_wire.js";

const inFlight = new Set();
const terminal = new Set(["expired", "cancelled", "canceled", "superseded", "session-expired", "session-cancelled"]);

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

export function createVisualPairStore(fs) {
  const exact = evidenceFileSystem(fs, true);
  const stagePath = durablePath(PAIR_VISUAL_STAGE_FILE);
  const receiptsPath = durablePath(PAIR_VISUAL_RECEIPTS_FILE);
  const receipts = createFileGoalStore(fs, receiptsPath);
  return {
    stage: () => classifyStoredFile(exact, stagePath),
    receipts: () => classifyStoredFile(exact, receiptsPath),
    writeStage(text) {
      try {
        const code = fs.writeFileSync({ path: stagePath, data: text, options: { encoding: "utf8" } });
        return !(typeof code === "number" && code < 0);
      } catch (err) {
        return false;
      }
    },
    removeStage() {
      try {
        fs.rmSync({ path: stagePath });
      } catch (err) {
        // The caller can inspect the resulting file; deletion is not evidence.
      }
    },
    appendReceipt: (text) => receipts.appendFrame(text).status === "ok",
  };
}

export function readVisualPairState(store, watchId) {
  if (!validVisualId(watchId)) return failed("installation", "pair-kept");
  const stageFile = store.stage();
  const receiptFile = store.receipts();
  const stageText = stageFile.text || "";
  const receiptsText = receiptFile.text || "";
  const issued = new Set();
  let paired = null;
  let pending = null;
  let tail = "";
  if (receiptFile.status !== "absent") {
    if (receiptFile.status !== "ok") return failed("pair-storage", "pair-kept");
    const records = receiptsText.split("\n");
    tail = records.pop();
    for (const raw of records) {
      const next = exactRecord(raw, false, watchId);
      if (!next || issued.has(next.sessionId) || !allowed(next, paired)) return failed("pair-storage", "pair-kept");
      issued.add(next.sessionId);
      paired = next;
    }
  }
  if (stageFile.status !== "absent") {
    const staged = stageFile.status === "ok" ? exactRecord(stageText, true, watchId) : null;
    if (!staged) return failed("pair-storage", "pair-kept");
    if (issued.has(staged.sessionId)) {
      // The ACK may have been recorded just before the page or process closed.
      if (JSON.stringify(record(staged, false)) !== JSON.stringify(paired)) return failed("pair-storage", "pair-kept");
    } else {
      if (!allowed(staged, paired)) return failed("pair-storage", "pair-kept");
      pending = staged;
    }
  }
  if (tail) {
    // Repair only a tail bound to the exact approved stage. An arbitrary
    // prefix or a missing stage cannot establish what was being written.
    const identity = pending && `{"sessionId":"${pending.sessionId}"`;
    const expected = pending && JSON.stringify(record(pending, false));
    if (!identity || !tail.startsWith(identity) || !expected.startsWith(tail)) {
      return failed("pair-storage", "pair-kept");
    }
  }
  return { ok: true, stageText, receiptsText, tail, issued, paired, pending };
}

function unchanged(left, right) {
  return right.ok && left.stageText === right.stageText && left.receiptsText === right.receiptsText;
}

async function ask(request, method, params) {
  try {
    return readVisualReply(method, await request({ method, protocolVersion: 1, route: "pair", params })) ||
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
  return failed(reason);
}

// One poll per call. Comparisons are volatile; only an approved tuple can
// enter staging. A retry or restart asks the phone about that exact tuple.
export async function pollVisualPair({ store, watchId, request, comparison, isCurrent, now = Date.now }) {
  if (!validVisualId(watchId)) return failed("installation", "pair-kept");
  if (inFlight.has(watchId)) return failed("busy");
  inFlight.add(watchId);
  try {
    const current = isCurrent || (() => true);
    if (!current()) return failed("closed");
    const state = readVisualPairState(store, watchId);
    if (!state.ok) return state;
    const started = now();
    if (comparison && started >= comparison.deadline) return failed("expired", "pair-expired");
    const existing = state.pending && visualTuple(state.pending);
    const reply = await ask(request, VISUAL_PAIR_POLL, existing || { watchInstallationId: watchId });
    if (!current()) return failed("closed");
    if (!reply.ok) {
      if (existing && terminal.has(reply.reason)) {
        if (state.tail) return failed("pair-storage", "pair-kept");
        // A terminal refusal for the exact staged tuple leaves any earlier
        // association in place and permits a fresh session on the next tap.
        if (!unchanged(state, readVisualPairState(store, watchId))) return failed("pair-storage", "pair-kept");
        store.removeStage();
        if (store.stage().status !== "absent") return failed("pair-storage", "pair-kept");
      }
      return failedReply(reply);
    }
    const visual = reply.visual;
    if (visual.watchInstallationId !== watchId || (existing && (
      !sameVisualTuple(visual, existing) || visual.mode !== state.pending.mode || visual.phase !== "approved"
    )) || (comparison && (!sameVisualTuple(visual, comparison) || visual.mode !== comparison.mode))) {
      return failed("visual-binding");
    }
    if (!allowed(visual, state.paired)) return failed("replace-required", "pair-kept");
    if (state.issued.has(visual.sessionId)) return failed("visual-replay", "pair-kept");
    const deadline = Math.min(started + visual.remainingMs, comparison ? comparison.deadline : Infinity);
    // Zero from an exact, staged poll marks an already committed phone ACK.
    // It may be replayed, but never opens a new comparison or approval window.
    const replay = !!existing && visual.remainingMs === 0;
    if (!replay && now() >= deadline) return failed("expired", "pair-expired");
    if (visual.phase === "compare") return { ok: true, result: "pair-compare", comparison: { ...visual, deadline } };

    if (!unchanged(state, readVisualPairState(store, watchId))) return failed("pair-storage", "pair-kept");
    const stage = JSON.stringify(record(visual, true));
    if (!existing && !store.writeStage(stage)) return failed("pair-storage", "pair-kept");
    const readback = readVisualPairState(store, watchId);
    if (!readback.ok || !readback.pending || readback.stageText !== stage || readback.receiptsText !== state.receiptsText) {
      return failed("pair-storage", "pair-kept");
    }
    if (!current()) return failed("closed");
    if (!replay && now() >= deadline) return failed("expired", "pair-expired");
    const tuple = visualTuple(readback.pending);
    const ack = await ask(request, VISUAL_PAIR_ACK, tuple);
    if (!current()) return failed("closed");
    if (!ack.ok) return failedReply(ack);
    if (!sameVisualTuple(ack, tuple)) return failed("ack-binding");

    if (!unchanged(readback, readVisualPairState(store, watchId))) return failed("pair-storage", "pair-kept");
    const receipt = (JSON.stringify(record(readback.pending, false)) + "\n").slice(state.tail.length);
    if (!store.appendReceipt(receipt)) return failed("pair-storage", "pair-kept");
    const committed = readVisualPairState(store, watchId);
    if (!committed.ok || committed.receiptsText !== state.receiptsText + receipt ||
        committed.pending || !committed.paired || committed.paired.sessionId !== tuple.sessionId) {
      return failed("pair-storage", "pair-kept");
    }
    // The durable association does not need the comparison code. A restart
    // between receipt and cleanup still recognizes the exact committed session.
    store.removeStage();
    return { ok: true, result: "paired" };
  } finally {
    inFlight.delete(watchId);
  }
}
