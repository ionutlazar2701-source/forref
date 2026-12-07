import { configurationReceiptBindingsV1 } from "./match_document_v1.js";

const REQUEST_ID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const MAX_EXCHANGES = 1024;
const refused = (reason) => ({ ok: false, reason });
const opened = (request) => ({ ok: true, request });

// Controlled only. No I/O, timer, ID generation, receipt creation, import or
// Match Memory writes. Inject the durable read port and independent proof
// verifier. Production freshness (including across restarts) is not inferred
// from correlation IDs; select fresh IDs and supply qualified peer evidence.
export function createControlledReceiptExchanges({ readDurableReceipt, verifyConfirmation }) {
  const pending = new Map();
  const used = new Set();
  let closed = false;

  function hasReceipt(request) {
    try {
      const evidence = readDurableReceipt(request.matchId);
      return evidence && evidence.state === "committed" &&
        evidence.bindings === request.bindings;
    } catch {
      return false;
    }
  }

  function retry(requestId) {
    const request = pending.get(requestId);
    if (!request) return refused("exchange-closed");
    return hasReceipt(request) ? opened(request) : refused("receipt-evidence");
  }

  return {
    begin(requestId, headerCanonical, issuerInstallationId) {
      if (closed) return refused("exchange-closed");
      if (typeof requestId !== "string" || requestId.length !== 36 ||
          !REQUEST_ID.test(requestId)) return refused("message");
      const bindings = configurationReceiptBindingsV1(headerCanonical, issuerInstallationId);
      if (bindings === null) return refused("binding");
      if (used.has(requestId)) {
        const request = pending.get(requestId);
        if (!request) return refused("exchange-closed");
        if (request.bindings !== bindings) return refused("request-conflict");
        return retry(requestId);
      }
      if (used.size >= MAX_EXCHANGES) return refused("session-exhausted");
      const matchId = JSON.parse(bindings).matchId;
      const request = Object.freeze({ requestId, matchId, bindings });
      if (!hasReceipt(request)) return refused("receipt-evidence");
      used.add(requestId);
      pending.set(requestId, request);
      return opened(request);
    },
    retry,
    close(requestId) {
      pending.delete(requestId);
    },
    closeSession() {
      closed = true;
      pending.clear();
      used.clear();
    },
    async confirm(response, proof) {
      if (!response) return refused("message");
      // Snapshot exactly what is being verified before yielding to the verifier.
      const { requestId, matchId, bindings } = response;
      const request = pending.get(requestId);
      if (!request) return refused("exchange-closed");
      if (matchId !== request.matchId || bindings !== request.bindings) {
        return refused("binding");
      }
      const confirmation = Object.freeze({ requestId, matchId, bindings });
      try {
        if (await verifyConfirmation(confirmation, proof) !== true) return refused("trust");
      } catch {
        return refused("trust");
      }
      if (pending.get(requestId) !== request) return refused("exchange-closed");
      if (!hasReceipt(request)) return refused("receipt-evidence");
      pending.delete(requestId);
      return { ok: true, bindings };
    },
  };
}
