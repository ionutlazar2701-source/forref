import { readConfigurationHttpBody } from "./controlled_document_wire.js";
import { parseMatchDocumentV1 } from "./match_document_v1.js";
import { fetchWithDeadline, PROVISION_DEADLINE_MS } from "./provision_bridge.js";
import { sha256Hex, utf8Bytes } from "./sha256_hex.js";
import { validVisualId } from "./visual_pair_wire.js";

const envelopeSchema = "forref.fixture-memory-return.v1";
const manifestSchema = "forref.fixture-memory-manifest.v1";
const receiptSchema = "forref.fixture-memory-receipt.v1";
const maxExportBytes = 12000;
const maxPacketBytes = 16384;
const operation = "memory.return.fixture";

// Software fixture only. Accept original JSON strings from the fixture caller
// and seal those exact bytes. Never read or translate rehearsal or watch files.
export function sealFixtureMemory({ canonical, phoneInstallationId, watchInstallationId, records, evidence }) {
  if (!validVisualId(phoneInstallationId) || !validVisualId(watchInstallationId) ||
      phoneInstallationId === watchInstallationId || !Array.isArray(records) ||
      !Array.isArray(evidence) || records.length < 6 || records.length > 32 ||
      evidence.length !== records.length) return null;
  const document = parseMatchDocumentV1(canonical, { expectedRecipientInstallationId: watchInstallationId });
  if (!document) return null;
  const { genesis } = document;
  try {
    if (![...records, ...evidence].every((item) => typeof item === "string" && item.length <= maxExportBytes)) return null;
    for (const item of [...records, ...evidence]) encodeURIComponent(item);
    const parsed = records.map((item) => JSON.parse(item));
    const terminal = parsed[parsed.length - 1];
    if (terminal.payload?.semanticType !== "MATCH_ENDED") return null;
    const bindings = {
      matchId: genesis.matchId,
      assignmentHash: genesis.assignmentHash,
      genesisHash: genesis.genesisHash,
      documentHash: document.documentHash,
      principalId: genesis.principalId,
      writerInstallationId: watchInstallationId,
      receiverInstallationId: phoneInstallationId,
      scope: "MAIN_REFEREE",
      generation: genesis.generation,
      recordCount: records.length,
      terminalSequence: terminal.originSequence,
      terminalRecordId: terminal.recordId,
    };
    const manifest = JSON.stringify({
      schema: manifestSchema,
      ...bindings,
      records: records.map((item, index) => ({ recordId: parsed[index].recordId, sha256: sha256Hex(item) })),
      evidence: evidence.map((item) => ({
        evidenceId: JSON.parse(item).evidenceId,
        type: "temporal-fixture",
        sha256: sha256Hex(item),
      })).sort((a, b) => a.evidenceId < b.evidenceId ? -1 : a.evidenceId > b.evidenceId ? 1 : 0),
    });
    const raw = JSON.stringify({ schema: envelopeSchema, manifest, records, evidence });
    if (utf8Bytes(raw).length > maxExportBytes) return null;
    const expectedReceipt = JSON.stringify({
      schema: receiptSchema,
      ...bindings,
      exportHash: sha256Hex(manifest),
    });
    return Object.freeze({ raw, expectedReceipt, matchId: genesis.matchId, phoneInstallationId, watchInstallationId });
  } catch {
    return null;
  }
}

// Same loopback POST, deadline and strict UTF-8 response adapter as configuration
// delivery. Explicitly invoked by the fixture harness, not routed by app-side.
export async function returnFixtureMemory({ sealed, association, requestId, url, fetchImpl }) {
  if (!sealed || !association || !validVisualId(requestId) ||
      !validVisualId(association.associationId) ||
      association.phoneInstallationId !== sealed.phoneInstallationId ||
      association.watchInstallationId !== sealed.watchInstallationId) return { ok: false, reason: "memory-scope" };
  const binding = {
    requestId,
    matchId: sealed.matchId,
    phoneInstallationId: sealed.phoneInstallationId,
    watchInstallationId: sealed.watchInstallationId,
    associationId: association.associationId,
  };
  const body = JSON.stringify({ protocolVersion: 1, operation, ...binding, export: sealed.raw });
  if (utf8Bytes(body).length > maxPacketBytes) return { ok: false, reason: "memory-size" };
  try {
    return await fetchWithDeadline(async () => {
      const response = await fetchImpl({ url, method: "POST", headers: { "Content-Type": "application/json" }, body });
      const reply = await readConfigurationHttpBody(response);
      if (response.status === 200 && reply?.ok === true && reply.disposition === "verified" &&
          Object.keys(reply).length === Object.keys(binding).length + 3 &&
          Object.keys(binding).every((key) => reply[key] === binding[key]) &&
          reply.receipt === sealed.expectedReceipt) return { ok: true, receipt: reply.receipt };
      if (response.status === 409 && reply?.ok === false && reply.disposition === "refused" &&
          Object.keys(reply).length === 3 && typeof reply.reason === "string") {
        return { ok: false, reason: reply.reason };
      }
      return { ok: false, reason: "memory-ack" };
    }, PROVISION_DEADLINE_MS);
  } catch {
    return { ok: false, reason: "memory-link" };
  }
}
