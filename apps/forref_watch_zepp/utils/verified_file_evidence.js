import { durablePath } from "./installation_continuity.js";
import { classifyStoredFile } from "./match_lifecycle.js";

const unreadable = { status: "unreadable", text: "" };

function missingFile(error) {
  if (error && error.code) return error.code === "ENOENT";
  return /ENOENT|No such file|not found/.test(String(error && error.message ? error.message : error));
}

function exactAscii(raw) {
  if (raw == null || typeof raw === "string") return raw;
  if (typeof raw.data === "string") return raw.data;
  const bytes = raw instanceof ArrayBuffer ? new Uint8Array(raw) :
    ArrayBuffer.isView(raw) ? new Uint8Array(raw.buffer, raw.byteOffset, raw.byteLength) : null;
  if (!bytes) return false;
  let text = "";
  for (let i = 0; i < bytes.length; i += 1) {
    if (bytes[i] > 127) return false;
    text += String.fromCharCode(bytes[i]);
  }
  return text;
}

// The existing classifier decodes readable payloads before consulting stat.
// Keep a non-absence exception visible to it even when stat reports absence.
export function evidenceFileSystem(fs, ascii = false) {
  return {
    readFileSync(request) {
      try {
        const raw = fs.readFileSync(request);
        return ascii ? exactAscii(raw) : raw;
      } catch (error) {
        if (missingFile(error)) throw error;
        return false;
      }
    },
    statSync(request) {
      try {
        return fs.statSync(request);
      } catch (error) {
        return missingFile(error) ? undefined : {};
      }
    },
  };
}

export function readCompatibleEvidence(fs, name) {
  const local = classifyStoredFile(fs, durablePath(name));
  const legacy = classifyStoredFile(fs, name);
  if (local.status === "absent") return legacy;
  if (legacy.status === "absent") return local;
  if (local.status === "ok" && legacy.status === "ok" && local.text === legacy.text) return local;
  return unreadable;
}
