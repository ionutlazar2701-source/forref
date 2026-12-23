import { assignmentDigestName, assignmentFileName } from "./assignment_store.js";
import {
  CONFIGURATION_FETCH, CONFIGURATION_LIST, CONFIGURATION_STORED,
  configurationGatewayPacket, configurationRefusal, readConfigurationReply,
} from "./controlled_document_wire.js";
import { traceDocumentExchange } from "./document_qualification_trace.js";
import { PROVISION_ROOT_FILE } from "./goal_admission.js";
import { parseMatchDocumentV1 } from "./match_document_v1.js";
import { MATCH_REGISTRY_FILE, readMatchRegistry, transferAdmissionName, transferRootName } from "./match_registry.js";
import { newProvisionRequestId, TRANSFER_ROOT_FILE } from "./provision_request.js";
import { utf8Bytes } from "./sha256_hex.js";
import { evidenceFileSystem, readCompatibleEvidence } from "./verified_file_evidence.js";
import { validVisualId } from "./visual_pair_wire.js";
import { parseWatchProvisionV1 } from "./watch_provision.js";

function sameAssociation(a, b) {
  return a && b && a.phoneInstallationId === b.phoneInstallationId &&
    a.watchInstallationId === b.watchInstallationId && a.associationId === b.associationId;
}

function phoneAssociationReason(reason) {
  if (reason === "association" || reason === "association-mismatch") return "association-mismatch";
  if (reason === "association-storage") return "association-phone-evidence";
  if (reason === "association-revoked" || reason === "association-absent" || reason === "association-pending") return reason;
  return "";
}

// This trial does not reconcile a retained Header with an issued document.
// Refuse the selected legacy scope, even when its bytes happen to match, and
// leave the historical files untouched. An unrelated valid scope is allowed.
function legacyScope(fs, matchId) {
  const exact = evidenceFileSystem(fs);
  const read = (name) => readCompatibleEvidence(exact, name);
  for (const name of [assignmentFileName(matchId), assignmentDigestName(matchId),
    transferRootName(matchId), transferAdmissionName(matchId)]) {
    const file = read(name);
    if (file.status !== "absent") return file.status === "unreadable" ? "legacy-evidence" : "legacy-scope";
  }
  const catalog = read(MATCH_REGISTRY_FILE);
  if (catalog.status !== "absent" && catalog.status !== "ok") return "legacy-evidence";
  const registry = readMatchRegistry({ read: () => catalog });
  if (!registry.ok || (catalog.status === "ok" && !catalog.text.trim())) return "legacy-evidence";
  if (registry.matches.some((row) => row.matchId === matchId)) return "legacy-scope";
  for (const name of [PROVISION_ROOT_FILE, TRANSFER_ROOT_FILE]) {
    const root = read(name);
    if (root.status === "absent") continue;
    const prior = root.status === "ok" && parseWatchProvisionV1(root.text).document;
    if (!prior) return "legacy-evidence";
    if (prior.matchId === matchId) return "legacy-scope";
  }
  return "";
}

// Leaving the subsection invalidates open requests and their catalogue.
export function createControlledDocumentFetch({ fs, association, allocate = newProvisionRequestId }) {
  const used = new Set();
  let catalogue = null;
  let exchange = null;

  function invalidate() {
    catalogue = null;
    exchange = null;
  }

  async function run(method, { watchId, request, isCurrent, matchId, offers }) {
    const started = Date.now();
    const fetch = method === CONFIGURATION_FETCH;
    let traceScope = { matchId };
    const trace = (stage, reason, metadata, since = started) =>
      traceDocumentExchange("watch", fetch ? "fetch" : "list", stage, traceScope, since, reason, metadata);
    const refuse = (stage, reason) => {
      trace(stage, reason);
      return configurationRefusal(reason);
    };
    if (!isCurrent()) return refuse("visit", "stale");
    if (exchange) return refuse("correlation", "busy");
    if (!fetch) catalogue = null;
    const { peer, reason } = association(watchId);
    if (!peer) {
      catalogue = null;
      return refuse("preflight-association", reason);
    }
    if (fetch) {
      if (catalogue && !sameAssociation(catalogue, peer)) {
        catalogue = null;
        return refuse("selection-association", "association-mismatch");
      }
      if (!catalogue || offers !== catalogue ||
          !validVisualId(matchId) || !catalogue.matches.some((row) => row.matchId === matchId)) {
        return refuse("selection", "selection");
      }
      const refused = legacyScope(fs, matchId);
      if (refused) return refuse("preflight-legacy", refused);
    }
    const params = { requestId: allocate(), ...peer, ...(fetch ? { matchId } : {}) };
    traceScope = params;
    if (!configurationGatewayPacket(method, params) || used.has(params.requestId) || used.size >= 128) {
      return refuse("correlation", "correlation");
    }
    used.add(params.requestId);
    exchange = params;
    try {
      let raw;
      const rpcStarted = Date.now();
      try {
        raw = await request({ method, protocolVersion: 1, route: "configuration", params: { ...params } });
      } catch {
        raw = configurationRefusal("transport");
      }
      trace("rpc", raw?.ok === true ? "reply" : "no-prepared-reply", undefined, rpcStarted);
      if (exchange !== params || !isCurrent()) return refuse("reply-correlation", "stale");
      const current = association(watchId);
      if (!sameAssociation(peer, current.peer)) {
        catalogue = null;
        return refuse("reply-association", current.reason || "association-mismatch");
      }
      const reply = readConfigurationReply(method, params, raw);
      if (!reply) return refuse("reply-envelope", "configuration-response");
      if (!reply.ok) {
        const associationReason = phoneAssociationReason(reply.reason);
        if (associationReason) {
          catalogue = null;
          return refuse("reply-refused", associationReason);
        }
        trace("reply-refused", reply.reason);
        return reply;
      }
      if (!fetch) {
        const matches = reply.matches.map((row) => Object.freeze({ ...row }));
        catalogue = Object.freeze({ ...peer, matches: Object.freeze(matches) });
        trace("listed", "ok");
        return { ok: true, catalogue };
      }
      const refused = legacyScope(fs, matchId);
      if (refused) return refuse("reply-legacy", refused);
      const document = parseMatchDocumentV1(reply.canonical, {
        expectedRecipientInstallationId: peer.watchInstallationId,
        expectedMatchId: matchId,
      });
      if (!document) return refuse("codec", "document");
      if (document.documentHash !== reply.documentHash) return refuse("digest", "document");
      trace("verified", "ok", { hash: document.documentHash, bytes: utf8Bytes(document.canonical).length });
      return { ok: true, requestId: params.requestId, verified: Object.freeze({ ...peer, matchId, document,
        ...(reply.matchPresentation ? { matchPresentation: reply.matchPresentation } : {}),
      }) };
    } finally {
      if (exchange === params) exchange = null;
    }
  }

  // Echo the fetch correlation only after exact local read-back. A missing
  // reply never rolls back the copy or grants any sporting permissions.
  async function retainAndReport({ verified, requestId }, { documents, request, isCurrent }) {
    const { watchInstallationId, phoneInstallationId, associationId, matchId, document } = verified;
    const current = () => isCurrent() && sameAssociation(verified, catalogue) &&
      sameAssociation(verified, association(watchInstallationId).peer);
    if (!current() || !documents.retain(verified)) return { stored: false, reported: false };
    const params = { requestId, watchInstallationId, phoneInstallationId, associationId, matchId,
      documentHash: document.documentHash };
    try {
      if (current() && configurationGatewayPacket(CONFIGURATION_STORED, params)) {
        const reply = await request({ method: CONFIGURATION_STORED, protocolVersion: 1, route: "configuration", params });
        if (current() && readConfigurationReply(CONFIGURATION_STORED, params, reply)?.ok) {
          return { stored: true, reported: true };
        }
      }
    } catch { /* The same offer can be retried without rewriting the copy. */ }
    return { stored: true, reported: false };
  }

  return {
    invalidate,
    retainAndReport,
    list: (options) => run(CONFIGURATION_LIST, options),
    fetch: (options) => run(CONFIGURATION_FETCH, options),
  };
}
