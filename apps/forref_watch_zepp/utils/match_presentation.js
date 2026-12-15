import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { durablePath } from "./installation_continuity.js";
import { sha256Hex } from "./sha256_hex.js";
import { transferRootName } from "./match_registry.js";

// Optional consultation metadata. Never enumerate matches from these files.
const limit = 1024;
export const presentationName = id => "forref_match_display_v1." + id + ".json";

function color(value) {
  return typeof value === "string" && /^[0-9A-Fa-f]{6}$/.test(value) ? value : null;
}

function kit(value) {
  const code = value?.abbreviation;
  const abbreviation = typeof code === "string" && code.length <= 12 &&
    !/[\x00-\x1f\x7f-\x9f\u2028\u2029\ufffd]/.test(code) ? code.trim() : "";
  return { abbreviation, primary: color(value?.primary), secondary: color(value?.secondary) };
}

function normalize(matchId, assignmentHash, data) {
  if (!transferRootName(matchId) || !/^[0-9a-f]{64}$/.test(assignmentHash) ||
      data?.matchId !== matchId || data.assignmentHash !== assignmentHash) return null;
  const { date, kickoffMinutes } = data;
  return {
    matchId, assignmentHash,
    date: typeof date === "string" && /^\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$/.test(date) ? date : null,
    kickoffMinutes: Number.isInteger(kickoffMinutes) && kickoffMinutes >= 0 && kickoffMinutes < 1440 ? kickoffMinutes : null,
    home: kit(data.home), away: kit(data.away),
  };
}

export function storeMatchPresentation(fs, matchId, assignmentHash, data) {
  if (!data) return false;
  const value = normalize(matchId, assignmentHash, data);
  if (!value) return false;
  const path = durablePath(presentationName(matchId));
  const json = JSON.stringify(value).replace(/[^\x00-\x7f]/g, c => "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));
  const text = sha256Hex(json) + "\n" + json;
  return readExchangeFile(fs, path, limit).text === text || writeExchangeFile(fs, path, text, limit);
}

export function readMatchPresentation(fs, matchId, assignmentHash) {
  if (!transferRootName(matchId)) return null;
  const { text } = readExchangeFile(fs, durablePath(presentationName(matchId)), limit);
  if (!text || text[64] !== "\n") return null;
  const json = text.slice(65);
  if (sha256Hex(json) !== text.slice(0, 64)) return null;
  try { return normalize(matchId, assignmentHash, JSON.parse(json)); }
  catch { return null; }
}
