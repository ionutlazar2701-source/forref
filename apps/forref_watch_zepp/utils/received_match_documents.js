import { indexRow, matchIndexName, readIndexRow, storeIndexRow } from "./match_index.js";
import { storeMatchPresentation } from "./match_presentation.js";
import { MAX_DOCUMENT_BYTES } from "./controlled_document_wire.js";
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { durablePath, RECEIVED_DOCUMENT_PREFIX } from "./installation_continuity.js";
import { parseMatchDocumentWithHeaderV1 } from "./match_document_v1.js";
import { readRehearsalReceipt } from "./rehearsal_archive.js";
import { appGlobalData } from "./state.js";
import { utf8Bytes } from "./sha256_hex.js";
import { validVisualId } from "./visual_pair_wire.js";

const schema = "forref.received-document.v1";
const limit = MAX_DOCUMENT_BYTES * 3 + 512; // ASCII-escaped UTF-8 content and envelope.
const suffix = ".json";
const pathFor = (id) => durablePath(RECEIVED_DOCUMENT_PREFIX + id + suffix);

function encode(phoneId, document) {
  return JSON.stringify({
    schema, phoneInstallationId: phoneId, documentHash: document.documentHash, canonical: document.canonical,
  }).replace(/[^\x00-\x7f]/g, (c) => "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));
}

// Shared by the list and the detail page. Compare the entire envelope after
// reading it from storage, including the issuer, digest and canonical bytes.
// Bound retained memory even for very large rosters.
// Zepp can load page bundles separately. Keep one bounded set per app,
// including the verified read-back from Sync. Never send it through the router.
const local = {};
const memory = () => appGlobalData() || local;
function remember(watchId, matchId, text, value) {
  if (text.length > 20000) return;
  const { header } = value;
  if (header.participants) {
    for (const person of header.participants) Object.freeze(person);
    Object.freeze(header.participants);
  }
  if (header.competitionRules) Object.freeze(header.competitionRules);
  Object.freeze(header);
  promote(Object.freeze({ watchId, matchId, text, value: Object.freeze(value) }));
}

function promote(entry) {
  const data = memory();
  const recent = (data.receivedDocuments || []).filter(row => row.matchId !== entry.matchId);
  recent.unshift(entry);
  while (recent.length > 3 || recent.reduce((n, row) => n + row.text.length, 0) > 24000) recent.pop();
  data.receivedDocuments = Object.freeze(recent);
}

function parse(canonical, watchId, matchId) {
  if (typeof canonical !== "string" || utf8Bytes(canonical).length > MAX_DOCUMENT_BYTES) return null;
  return parseMatchDocumentWithHeaderV1(canonical, { expectedRecipientInstallationId: watchId, expectedMatchId: matchId });
}

// Configuration copies are not a Match Memory port, receipt, or readiness
// proof. This namespace has no sporting writer and is never read by one.
export function createReceivedMatchDocuments(fs, { indexOnSync = false } = {}) {
  function read(watchId, matchId, keep = true, cachedOnly = false) {
    if (!validVisualId(matchId) || !validVisualId(watchId)) return { status: "uncertain" };
    const stored = readExchangeFile(fs, pathFor(matchId), limit);
    if (stored.status !== "read") return stored;
    const recent = memory().receivedDocuments;
    const known = recent?.find((row) => row.watchId === watchId && row.matchId === matchId && row.text === stored.text);
    if (known) {
      if (keep && recent[0] !== known) promote(known);
      return known.value;
    }
    if (cachedOnly) return { status: "miss" };
    try {
      const { canonical, phoneInstallationId } = JSON.parse(stored.text);
      const parsed = parse(canonical, watchId, matchId);
      const { document, header } = parsed || {};
      if (document && validVisualId(phoneInstallationId) && phoneInstallationId !== watchId &&
          encode(phoneInstallationId, document) === stored.text) {
        const result = { status: "read", document, header, phoneInstallationId };
        if (keep) remember(watchId, matchId, stored.text, result);
        return result;
      }
    } catch { /* Leave uncertain bytes in place. */ }
    return { status: "uncertain" };
  }
  return {
    read,
    readForList(watchId, matchId, index, files) {
      if (files.has(matchIndexName(matchId))) {
        const cached = readIndexRow(fs, watchId, matchId);
        if (cached) return cached;
      }
      // Install an index lazily for old Sync copies or a damaged cache.
      const result = read(watchId, matchId, index < 2);
      if (result.status !== "read") return null;
      const row = indexRow(watchId, matchId, result);
      storeIndexRow(fs, row);
      return row;
    },
    // Do not carry a full roster through module evaluation. Only a small
    // verified envelope can take the pre-game shortcut. This is a cache
    // budget, not an admission limit. All originals stay on disk.
    keepSelected(id) {
      const data = memory();
      if (data.receivedDocuments) {
        data.receivedDocuments = Object.freeze(data.receivedDocuments.filter(row => row.matchId === id && row.text.length <= 4096));
      }
    },
    hasRecent: (id) => memory().receivedDocuments?.some(row => row.matchId === id),
    readCached: (watchId, matchId) => read(watchId, matchId, false, true),
    ids(files) {
      try {
        if (files === undefined) files = fs.readdirSync({ path: "data://" });
        if (!Array.isArray(files)) return null;
        const ids = new Set();
        for (const entry of files) {
          if (typeof entry !== "string") return null;
          const name = entry.split("/").pop();
          if (!name.startsWith(RECEIVED_DOCUMENT_PREFIX)) continue;
          const id = name.slice(RECEIVED_DOCUMENT_PREFIX.length, -suffix.length);
          if (!name.endsWith(suffix) || !validVisualId(id)) return null;
          ids.add(id);
        }
        return [...ids].sort();
      } catch {
        return null;
      }
    },
    retain({ phoneInstallationId, watchInstallationId, matchId, document, matchPresentation }) {
      if (!validVisualId(phoneInstallationId) || !validVisualId(watchInstallationId) ||
          phoneInstallationId === watchInstallationId || !validVisualId(matchId)) return false;
      const parsed = parse(document?.canonical, watchInstallationId, matchId);
      const verified = parsed?.document;
      if (!verified || verified.documentHash !== document.documentHash) return false;
      const previous = read(watchInstallationId, matchId);
      if (previous.status === "read") {
        if (previous.document.canonical !== verified.canonical || previous.phoneInstallationId !== phoneInstallationId) return false;
      } else {
        const text = encode(phoneInstallationId, verified);
        if (previous.status !== "absent" || readRehearsalReceipt(fs, matchId).status !== "absent" ||
            !writeExchangeFile(fs, pathFor(matchId), text, limit)) return false;
        remember(watchInstallationId, matchId, text, {
          status: "read", document: verified, header: parsed.header, phoneInstallationId,
        });
      }
      storeMatchPresentation(fs, matchId, verified.genesis.assignmentHash, matchPresentation);
      if (indexOnSync) storeIndexRow(fs, indexRow(watchInstallationId, matchId, { ...parsed, phoneInstallationId }));
      return true;
    },
  };
}
