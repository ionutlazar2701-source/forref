import { assignmentDigestName, assignmentFileName } from "./assignment_store.js";
import {
  CONFIGURATION_FETCH, CONFIGURATION_LIST, configurationGatewayPacket, configurationRefusal, readConfigurationReply,
} from "./controlled_document_wire.js";
import { PROVISION_ROOT_FILE } from "./goal_admission.js";
import { readDurableInstallation } from "./installation_continuity.js";
import { parseMatchDocumentV1 } from "./match_document_v1.js";
import { MATCH_REGISTRY_FILE, readMatchRegistry, transferAdmissionName, transferRootName } from "./match_registry.js";
import { newProvisionRequestId, TRANSFER_ROOT_FILE } from "./provision_bridge.js";
import { evidenceFileSystem, readCompatibleEvidence } from "./verified_file_evidence.js";
import { readVisualPairState } from "./visual_pairing.js";
import { validVisualId } from "./visual_pair_wire.js";
import { parseWatchProvisionV1 } from "./watch_provision.js";

function association(fs, pairStore, watchId) {
  const installation = readDurableInstallation(fs);
  if (!installation.ok || installation.id !== watchId) return null;
  const pairing = readVisualPairState(pairStore, installation.id);
  if (!pairing.ok || pairing.pending || !pairing.paired) return null;
  return {
    phoneInstallationId: pairing.paired.phoneInstallationId,
    watchInstallationId: installation.id,
    associationId: pairing.paired.sessionId,
  };
}

function sameAssociation(a, b) {
  return a && b && a.phoneInstallationId === b.phoneInstallationId &&
    a.watchInstallationId === b.watchInstallationId && a.associationId === b.associationId;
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

// The only mutable state here is page-visit correlation. Leaving the
// subsection invalidates open requests and their catalogue; it writes nothing.
export function createControlledDocumentFetch({ fs, pairStore, allocate = newProvisionRequestId }) {
  const used = new Set();
  let catalogue = null;
  let exchange = null;

  function invalidate() {
    catalogue = null;
    exchange = null;
  }

  async function run(method, { watchId, request, isCurrent, matchId, offers }) {
    if (!isCurrent()) return configurationRefusal("stale");
    if (exchange) return configurationRefusal("busy");
    const fetch = method === CONFIGURATION_FETCH;
    if (!fetch) catalogue = null;
    const peer = association(fs, pairStore, watchId);
    if (!peer) {
      catalogue = null;
      return configurationRefusal("association");
    }
    if (fetch) {
      if (!catalogue || offers !== catalogue || !sameAssociation(catalogue, peer) ||
          !validVisualId(matchId) || !catalogue.matches.some((row) => row.matchId === matchId)) {
        return configurationRefusal("selection");
      }
      const refused = legacyScope(fs, matchId);
      if (refused) return configurationRefusal(refused);
    }
    const params = { requestId: allocate(), ...peer, ...(fetch ? { matchId } : {}) };
    if (!configurationGatewayPacket(method, params) || used.has(params.requestId) || used.size >= 128) {
      return configurationRefusal("correlation");
    }
    used.add(params.requestId);
    exchange = params;
    try {
      let raw;
      try {
        raw = await request({ method, protocolVersion: 1, route: "configuration", params: { ...params } });
      } catch {
        raw = configurationRefusal("transport");
      }
      if (exchange !== params || !isCurrent()) return configurationRefusal("stale");
      if (!sameAssociation(peer, association(fs, pairStore, watchId))) {
        catalogue = null;
        return configurationRefusal("association");
      }
      const reply = readConfigurationReply(method, params, raw);
      if (!reply || !reply.ok) return reply || configurationRefusal("configuration-response");
      if (!fetch) {
        const matches = reply.matches.map((row) => Object.freeze({ ...row }));
        catalogue = Object.freeze({ ...peer, matches: Object.freeze(matches) });
        return { ok: true, catalogue };
      }
      const refused = legacyScope(fs, matchId);
      if (refused) return configurationRefusal(refused);
      const document = parseMatchDocumentV1(reply.canonical, {
        expectedRecipientInstallationId: peer.watchInstallationId,
        expectedMatchId: matchId,
      });
      if (!document || document.documentHash !== reply.documentHash) return configurationRefusal("document");
      // Future import may consume this verified value. This operation never
      // stores it, builds a receipt, ACKs, or grants sporting authority.
      return { ok: true, verified: Object.freeze({ ...peer, matchId, document }) };
    } finally {
      if (exchange === params) exchange = null;
    }
  }

  return {
    invalidate,
    list: (options) => run(CONFIGURATION_LIST, options),
    fetch: (options) => run(CONFIGURATION_FETCH, options),
  };
}
