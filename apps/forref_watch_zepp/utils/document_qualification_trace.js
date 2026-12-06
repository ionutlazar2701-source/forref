import { validVisualId } from "./visual_pair_wire.js";

// HW-004 diagnostics only. Correlate exact content across retries without
// logging the document, catalogue labels, peer IDs or exception messages.
export function traceDocumentExchange(hop, operation, stage, scope, started, reason = "", metadata = {}) {
  const token = (value) => typeof value === "string" && /^[a-z0-9-]{1,48}$/.test(value) ? value : "-";
  const id = (value) => validVisualId(value) ? value : "-";
  const digest = metadata.hash;
  const hash = typeof digest === "string" && /^[0-9a-f]{64}$/.test(digest) && digest.length === 64 ? digest : "-";
  const elapsed = Math.max(0, Date.now() - started);
  const bytes = Number.isSafeInteger(metadata.bytes) && metadata.bytes >= 0 ? metadata.bytes : "-";
  try {
    console.log("FORREF_HW004 hop=" + token(hop) + " op=" + token(operation) +
      " stage=" + token(stage) + " reason=" + token(reason) +
      " match=" + id(scope?.matchId) + " request=" + id(scope?.requestId) +
      " elapsed_ms=" + elapsed + " bytes=" + bytes + " hash=" + hash);
  } catch {
    // Diagnostics are not part of the transfer contract.
  }
}
