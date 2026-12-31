// Disposable rows for the Officiate list. The received document namespace
// alone supplies membership. No participant, clock or authorization data.
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { durablePath } from "./installation_continuity.js";
import { sha256Hex } from "./sha256_hex.js";
import { validVisualId } from "./visual_pair_wire.js";

const limit = 1536;
export const matchIndexName = id => "forref_match_index_v1." + id + ".json";
const path = id => durablePath(matchIndexName(id));
const digest = value => typeof value === "string" && /^[a-f0-9]{64}$/.test(value);
const label = value => typeof value === "string" && value.length > 0 && value.length <= 80 && value === value.trim();

export function indexRow(watchId, matchId, { header, document, phoneInstallationId }) {
  return {
    watchId, matchId, phoneInstallationId, documentHash: document.documentHash,
    assignmentHash: header.contentHash, homeName: header.homeName,
    awayName: header.awayName, halfDurationMs: header.halfDurationMs,
  };
}

export function storeIndexRow(fs, row) {
  const json = JSON.stringify(row).replace(/[^\x00-\x7f]/g, c => "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));
  const text = sha256Hex(json) + "\n" + json;
  const file = path(row.matchId);
  return readExchangeFile(fs, file, limit).text === text || writeExchangeFile(fs, file, text, limit);
}

export function readIndexRow(fs, watchId, matchId) {
  if (!validVisualId(matchId) || !validVisualId(watchId)) return null;
  const { text } = readExchangeFile(fs, path(matchId), limit);
  if (!text || text[64] !== "\n") return null;
  const json = text.slice(65);
  if (sha256Hex(json) !== text.slice(0, 64)) return null;
  try {
    const row = JSON.parse(json);
    if (row?.watchId !== watchId || Object.keys(row).length !== 8 || row.matchId !== matchId ||
        !validVisualId(row.phoneInstallationId) || row.phoneInstallationId === watchId ||
        !digest(row.documentHash) || !digest(row.assignmentHash) ||
        !label(row.homeName) || !label(row.awayName) ||
        !Number.isSafeInteger(row.halfDurationMs) || row.halfDurationMs < 1) return null;
    return row;
  } catch { return null; }
}
