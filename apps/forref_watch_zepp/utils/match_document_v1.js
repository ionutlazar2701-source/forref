import { parseAssignmentEnvelopeV2 } from "./assignment_envelope.js";
import { sha256Hex } from "./sha256_hex.js";

export const MATCH_GENESIS_SCHEMA_V1 = "forref.match-genesis.v1";
export const MATCH_DOCUMENT_SCHEMA_V1 = "forref.match-document.v1";
export const CONFIGURATION_RECEIPT_SCHEMA_V1 = "forref.configuration-receipt.v1";

const INSTALLATION_ID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

// Pure wire values only: no persistence, authority, or proof of current
// history. The caller must establish the issuance and import prerequisites.
export function buildMatchDocumentV1(headerCanonical) {
  const { document: header } = parseAssignmentEnvelopeV2(headerCanonical, true);
  return header ? fromHeader(headerCanonical, header) : null;
}

function fromHeader(headerCanonical, header) {
  const genesisFields = {
    schema: MATCH_GENESIS_SCHEMA_V1,
    matchId: header.matchId,
    assignmentHash: header.contentHash,
    principalId: header.principalId,
    writerInstallationId: header.recipientInstallationId,
    generation: 1,
    originSequence: 0,
    recordCount: 0,
  };
  const genesisCanonical = JSON.stringify(genesisFields);
  const genesis = Object.freeze({
    ...genesisFields,
    canonical: genesisCanonical,
    genesisHash: sha256Hex(genesisCanonical),
  });
  const canonical = JSON.stringify({
    schema: MATCH_DOCUMENT_SCHEMA_V1,
    header: headerCanonical,
    genesis: genesisCanonical,
    records: [],
  });
  return Object.freeze({ headerCanonical, genesis, canonical, documentHash: sha256Hex(canonical) });
}

export function parseMatchGenesisV1(raw, headerCanonical) {
  const document = buildMatchDocumentV1(headerCanonical);
  return document && document.genesis.canonical === raw ? document.genesis : null;
}

// Compare the entire input against the only valid encoding from the Header.
// JSON.parse alone would silently accept duplicate names and alternate bytes.
export function parseMatchDocumentV1(raw, options) {
  return parseMatchDocumentWithHeaderV1(raw, options)?.document ?? null;
}

export function parseMatchDocumentWithHeaderV1(raw, {
  expectedRecipientInstallationId,
  expectedMatchId = null,
  expectedPrincipalId = null,
  expectedAssignmentHash = null,
} = {}) {
  if (typeof raw !== "string") return null;
  let decoded;
  try {
    decoded = JSON.parse(raw);
  } catch {
    return null;
  }
  if (!decoded || typeof decoded.header !== "string") return null;
  const { document: header } = parseAssignmentEnvelopeV2(decoded.header, true);
  if (!header) return null;
  const document = fromHeader(decoded.header, header);
  const { genesis } = document;
  if (genesis.writerInstallationId !== expectedRecipientInstallationId ||
      (expectedMatchId !== null && genesis.matchId !== expectedMatchId) ||
      (expectedPrincipalId !== null && genesis.principalId !== expectedPrincipalId) ||
      (expectedAssignmentHash !== null && genesis.assignmentHash !== expectedAssignmentHash) ||
      document.canonical !== raw) {
    return null;
  }
  return { document, header };
}

// The assigned Watch is the ACK sender; the document issuer is its recipient.
// These fields are not an authenticated or durable receipt by themselves.
export function configurationReceiptBindingsV1(headerCanonical, issuerInstallationId) {
  const document = buildMatchDocumentV1(headerCanonical);
  if (!document || typeof issuerInstallationId !== "string" ||
      issuerInstallationId.length !== 36 ||
      !INSTALLATION_ID.test(issuerInstallationId) ||
      issuerInstallationId === document.genesis.writerInstallationId) {
    return null;
  }
  const { genesis } = document;
  return JSON.stringify({
    schema: CONFIGURATION_RECEIPT_SCHEMA_V1,
    matchId: genesis.matchId,
    assignmentHash: genesis.assignmentHash,
    genesisHash: genesis.genesisHash,
    documentHash: document.documentHash,
    principalId: genesis.principalId,
    writerInstallationId: genesis.writerInstallationId,
    generation: genesis.generation,
    issuerInstallationId,
  });
}
