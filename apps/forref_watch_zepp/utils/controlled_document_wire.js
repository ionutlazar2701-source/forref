import { utf8Bytes } from "./sha256_hex.js";
import { refusalCode, validVisualId } from "./visual_pair_wire.js";

export const CONFIGURATION_LIST = "WATCH_TRANSPORT_CONFIGURATION_LIST_V1";
export const CONFIGURATION_FETCH = "WATCH_TRANSPORT_CONFIGURATION_FETCH_V1";
export const CONFIGURATION_STORED = "WATCH_TRANSPORT_CONFIGURATION_STORED_V1";
export const MAX_DOCUMENT_BYTES = 16384;
export const MAX_CONFIGURATION_OFFERS = 3;

const BINDINGS = ["requestId", "phoneInstallationId", "watchInstallationId", "associationId"];
const MAX_REPLY_BYTES = MAX_DOCUMENT_BYTES * 6 + 1024; // JSON string escaping plus envelope

function exactKeys(value, keys) {
  return value && typeof value === "object" && !Array.isArray(value) &&
    Object.keys(value).length === keys.length &&
    keys.every((key) => Object.prototype.hasOwnProperty.call(value, key));
}

export function isControlledConfiguration(method) {
  return method === CONFIGURATION_LIST || method === CONFIGURATION_FETCH || method === CONFIGURATION_STORED;
}

function validHash(hash) {
  return typeof hash === "string" && hash.length === 64 && /^[0-9a-f]{64}$/.test(hash);
}

export function configurationGatewayPacket(method, params) {
  if (!isControlledConfiguration(method)) return null;
  const stored = method === CONFIGURATION_STORED;
  const ids = method === CONFIGURATION_LIST ? BINDINGS : [...BINDINGS, "matchId"];
  if (!exactKeys(params, stored ? [...ids, "documentHash"] : ids) ||
      !ids.every((key) => validVisualId(params[key])) || (stored && !validHash(params.documentHash)) ||
      params.phoneInstallationId === params.watchInstallationId) return null;
  const operation = stored ? "configuration.stored" : method === CONFIGURATION_FETCH ? "configuration.fetch" : "configuration.list";
  return { protocolVersion: 1, operation, ...params };
}

export function configurationRefusal(reason) {
  return { ok: false, disposition: "refused", reason };
}

function validLabel(label) {
  if (typeof label !== "string" || label.length > 256 || !label.trim()) return false;
  // An isolated UTF-16 surrogate has no corresponding UTF-8 scalar.
  try {
    encodeURIComponent(label);
    return true;
  } catch {
    return false;
  }
}

// Both hops check the exact response shape and the request bindings. Only
// the Watch checks the MDL-02 codec and its local installation/association.
export function readConfigurationReply(method, params, body) {
  if (exactKeys(body, ["ok", "disposition", "reason"]) && body.ok === false &&
      body.disposition === "refused" && refusalCode(body.reason, "")) return body;
  if (!isControlledConfiguration(method)) return null;
  if (method === CONFIGURATION_STORED) {
    const fields = [...BINDINGS, "matchId", "documentHash"];
    return exactKeys(body, ["ok", "disposition", ...fields]) && body.ok === true &&
      body.disposition === "stored" && fields.every((key) => body[key] === params[key]) ? body : null;
  }
  const fetch = method === CONFIGURATION_FETCH;
  const keys = ["ok", "disposition", ...BINDINGS, ...(fetch ? ["matchId", "documentHash", "canonical"] : ["matches"])];
  if (fetch && body?.matchPresentation !== undefined) keys.push("matchPresentation");
  if (!exactKeys(body, keys) || body.ok !== true || body.disposition !== "prepared" ||
      !BINDINGS.every((key) => body[key] === params[key])) return null;
  if (fetch) {
    if (body.matchId !== params.matchId || !validHash(body.documentHash) ||
        typeof body.canonical !== "string" || !body.canonical.length ||
        body.canonical.length > MAX_DOCUMENT_BYTES || utf8Bytes(body.canonical).length > MAX_DOCUMENT_BYTES) return null;
  } else {
    if (!Array.isArray(body.matches) || body.matches.length > MAX_CONFIGURATION_OFFERS) return null;
    const seen = new Set();
    for (const row of body.matches) {
      if (!exactKeys(row, ["matchId", "label"]) || !validVisualId(row.matchId) ||
          !validLabel(row.label) || seen.has(row.matchId)) return null;
      seen.add(row.matchId);
    }
  }
  return body;
}

function decodeReplyBytes(bytes) {
  if (bytes.length > MAX_REPLY_BYTES) return null;
  let encoded = "";
  for (const byte of bytes) {
    encoded += byte >= 128 || byte === 37 ? "%" + byte.toString(16).padStart(2, "0") : String.fromCharCode(byte);
  }
  // The URI decoder rejects malformed, overlong and surrogate UTF-8
  // sequences; unlike a default TextDecoder it does not replace them.
  return decodeURIComponent(encoded);
}

export async function readConfigurationHttpBody(response) {
  if (!response) return null;
  try {
    let raw = typeof response.arrayBuffer === "function" ? await response.arrayBuffer() :
      typeof response.text === "function" ? await response.text() : response.body;
    if (raw instanceof ArrayBuffer || ArrayBuffer.isView(raw)) {
      raw = decodeReplyBytes(raw instanceof ArrayBuffer ? new Uint8Array(raw) :
        new Uint8Array(raw.buffer, raw.byteOffset, raw.byteLength));
    } else {
      // Zepp can supply decoded text only. Do not accept potentially
      // substituted bytes; an explicitly JSON-escaped U+FFFD remains valid.
      if (raw && typeof raw === "object") raw = JSON.stringify(raw);
      if (typeof raw !== "string" || raw.length > MAX_REPLY_BYTES || raw.includes("\ufffd")) return null;
      encodeURIComponent(raw); // Refuse raw unpaired surrogates.
    }
    return typeof raw === "string" && raw.length <= MAX_REPLY_BYTES ? JSON.parse(raw) : null;
  } catch {
    return null;
  }
}
