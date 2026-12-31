import { matchTelemetry } from "./telemetry.js";
import { activityName, readActivity } from "./match_activity.js";
import { warmupName } from "./training_wire.js";
import { matchIndexName } from "./match_index.js";
import { segmentName, SEGMENT_SIZE } from "./rehearsal_segments.js";
import { presentationName, readMatchPresentation } from "./match_presentation.js";
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { durablePath, RECEIVED_DOCUMENT_PREFIX } from "./installation_continuity.js";
import { MAX_RETURN_BATCH, MAX_RETURN_STEPS, REHEARSAL_RETURN, rehearsalDigest, rehearsalReturnPacket, rehearsalReturnReply } from "./rehearsal_return_wire.js";
import { sha256Hex } from "./sha256_hex.js";
import { validVisualId } from "./visual_pair_wire.js";

export const receiptName = id => "forref_rehearsal_receipt_v1." + id + ".json";
const marker = id => durablePath(receiptName(id));
const limit = 640;
export const REHEARSAL_PREFIX = "forref_rehearsal_v1.";
export const rehearsalPrefix = (id) => REHEARSAL_PREFIX + id + ".";
export const rehearsalStepName = (id, seq) => rehearsalPrefix(id) + String(seq).padStart(3, "0") + ".json";

function stableReceipt(value) {
  const { matchId, watchInstallationId, phoneInstallationId, documentHash, head, count } = value;
  if (![matchId, watchInstallationId, phoneInstallationId].every(validVisualId) ||
      watchInstallationId === phoneInstallationId || !rehearsalDigest(documentHash) || !rehearsalDigest(head) ||
      !Number.isInteger(count) || count < 2 || count > MAX_RETURN_STEPS) return null;
  return { schema: "forref.rehearsal-receipt.v1", matchId, watchInstallationId, phoneInstallationId, documentHash, head, count };
}

function receiptText(receipt) {
  return JSON.stringify({ ...receipt, digest: sha256Hex(JSON.stringify(receipt)) });
}

export function readRehearsalReceipt(fs, id) {
  if (!validVisualId(id)) return { status: "uncertain" };
  const raw = readExchangeFile(fs, marker(id), limit);
  if (raw.status !== "read") return raw;
  try {
    const receipt = stableReceipt(JSON.parse(raw.text));
    if (receipt?.matchId === id && receiptText(receipt) === raw.text) return { status: "verified", receipt };
  } catch { /* Leave uncertain evidence untouched. */ }
  return { status: "uncertain" };
}

// An empty batch revalidates the completed copy on the original phone before
// removal. Ordinary batches send exact original rehearsal steps.
function returnSession({ association, allocate, request, isCurrent }, expected) {
  const peer = association();
  if (peer?.phoneInstallationId !== expected.phoneInstallationId ||
      peer?.watchInstallationId !== expected.watchInstallationId) return null;
  const base = { ...expected, associationId: peer.associationId };
  delete base.schema;
  const currentAssociation = () => {
    const current = association();
    return isCurrent() && current?.associationId === peer.associationId &&
      current.phoneInstallationId === peer.phoneInstallationId && current.watchInstallationId === peer.watchInstallationId;
  };
  return async (offset, steps, extra) => {
    const params = { ...base, requestId: allocate(), offset, steps, ...extra };
    if (!rehearsalReturnPacket(params) || !currentAssociation()) return null;
    try {
      const answer = await request({ method: REHEARSAL_RETURN, protocolVersion: 1, route: "rehearsal", params });
      return currentAssociation() ? rehearsalReturnReply(params, answer) : null;
    } catch { return null; }
  };
}

function* batches(steps, start = 0) {
  let batch = [];
  let offset = start;
  for (const step of steps) {
    if (JSON.stringify([...batch, step]).length > MAX_RETURN_BATCH) {
      yield [offset, batch];
      offset += batch.length;
      batch = [];
    }
    batch.push(step);
  }
  if (batch.length) yield [offset, batch];
}

async function confirmActivity(fs, expected, send, transfer) {
  if (matchTelemetry()?.flushActivity?.(expected) === false) return false;
  const saved = readActivity(fs, expected);
  if (!saved) return false;
  if (saved.absent) {
    if (transfer) transfer.activity = "absent";
    return true;
  }
  const { activity, activityHash } = saved;
  let answer;
  if (activity.length <= 13000) answer = await send(0, [], { activity, activityHash });
  else {
    // All parts remain bound to the committed journal and verified association.
    // Only the final durable readback is a receipt.
    const count = Math.ceil(activity.length / 10000);
    for (let i = 0; i < count; i++) {
      const part = "P2|" + activityHash + "|" + i + "|" + count + "|" + activity.slice(i * 10000, (i + 1) * 10000);
      answer = await send(0, [], { activity: part, activityHash: sha256Hex(part) });
      if (!answer || (i + 1 < count && answer.disposition !== "staged")) return false;
    }
  }
  const verified = answer?.disposition === "received" && readActivity(fs, expected)?.activityHash === activityHash;
  if (transfer && verified) transfer.activity = "received";
  return verified;
}

export async function exchangeRehearsal({ fs, info, confirmWarmup, transfer, ...exchange }) {
  const expected = stableReceipt(info);
  if (!expected || !Array.isArray(info.steps) || info.steps.length !== expected.count) return false;
  const send = returnSession(exchange, expected);
  if (!send) return false;
  for (const [offset, steps] of batches(info.steps)) {
    const reply = await send(offset, steps);
    if (!reply) return false;
    if (reply.disposition === "received") {
      // Keep the journal retryable until the optional attachments are acknowledged.
      if (transfer) transfer.journal = "received";
      if (!await confirmActivity(fs, expected, send, transfer)) return false;
      if (confirmWarmup && (!await confirmWarmup(expected, exchange, transfer) || !exchange.isCurrent())) return false;
      const before = readRehearsalReceipt(fs, expected.matchId);
      if (before.status === "verified") return JSON.stringify(before.receipt) === JSON.stringify(expected);
      return before.status === "absent" &&
        writeExchangeFile(fs, marker(expected.matchId), receiptText(expected), limit);
    }
  }
  return false;
}

export async function removeRehearsalFromWatch({ fs, documents, receipt, ...exchange }) {
  const { matchId, documentHash, watchInstallationId, phoneInstallationId, count } = receipt;
  const saved = readRehearsalReceipt(fs, matchId);
  if (saved.status !== "verified" || JSON.stringify(saved.receipt) !== JSON.stringify(receipt)) return false;
  const stored = documents.read(watchInstallationId, matchId);
  if (stored.status !== "read" || stored.document.documentHash !== documentHash ||
      stored.phoneInstallationId !== phoneInstallationId) return false;
  const files = fs.readdirSync({ path: "data://" });
  if (!Array.isArray(files) || files.some((file) => typeof file !== "string")) return false;
  const expected = Array.from({ length: count }, (_, i) => rehearsalStepName(matchId, i + 1));
  const found = files.map((file) => file.split("/").pop()).filter((file) => file.startsWith(rehearsalPrefix(matchId)));
  if (found.some((file) => !expected.includes(file))) return false;
  const send = returnSession(exchange, receipt);
  if (!send || (await send(0, []))?.disposition !== "received") return false;
  if (!await confirmActivity(fs, receipt, send)) return false;
  const reads = expected.map((file) => readExchangeFile(fs, durablePath(file), 2304));
  // Verify surviving files against the durable phone copy, including on retry
  // after some files have already been removed.
  for (let i = 0; i < reads.length;) {
    if (reads[i].status === "absent") { i++; continue; }
    const start = i;
    const steps = [];
    while (reads[i]?.status === "read") steps.push(reads[i++].text);
    if (!steps.length) return false;
    for (const [offset, batch] of batches(steps, start)) {
      if ((await send(offset, batch))?.disposition !== "received") return false;
    }
  }
  if (!exchange.isCurrent()) return false;
  const documentPath = durablePath(RECEIVED_DOCUMENT_PREFIX + matchId + ".json");
  // Receipt remains in place throughout. Delete the document last so a
  // partially completed cleanup remains reachable and retryable.
  for (let i = 0; i < expected.length; i++) {
    const path = durablePath(expected[i]);
    const before = readExchangeFile(fs, path, 2304);
    if (before.status === "absent") continue;
    if (before.status !== "read" || before.text !== reads[i].text) return false;
    fs.rmSync({ path });
    if (readExchangeFile(fs, path, 2304).status !== "absent") return false;
  }
  // Remove derived copies only inside confirmed cleanup. A failed
  // removal keeps the document reachable for a retry.
  const caches = [matchIndexName(matchId), warmupName(matchId), activityName(matchId)];
  for (let end = SEGMENT_SIZE; end <= count; end += SEGMENT_SIZE) caches.push(segmentName(matchId, end));
  const listed = new Set(files.map(file => file.split("/").pop()));
  for (const file of caches) {
    if (!listed.has(file)) continue;
    const path = durablePath(file);
    fs.rmSync({ path });
    if (readExchangeFile(fs, path, 1).status !== "absent") return false;
  }
  const beforeRemoval = documents.read(watchInstallationId, matchId);
  if (beforeRemoval.status !== "read" || beforeRemoval.document.canonical !== stored.document.canonical ||
      beforeRemoval.phoneInstallationId !== phoneInstallationId) return false;
  fs.rmSync({ path: documentPath });
  if (documents.read(watchInstallationId, matchId).status !== "absent") return false;
  if (readMatchPresentation(fs, matchId, stored.document.genesis.assignmentHash)) {
    try { fs.rmSync({ path: durablePath(presentationName(matchId)) }); } catch { /* Optional display cache. */ }
  }
  return true;
}
