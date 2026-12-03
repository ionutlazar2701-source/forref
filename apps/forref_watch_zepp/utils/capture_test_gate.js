import { durablePath, readDurableText } from "./installation_continuity.js";

export const CONTROLLED_CAPTURE_GATE_FILE = "forref_controlled_capture_v1.txt";
export const CONTROLLED_CAPTURE_GATE_TEXT = "controlled";

/// `controlled` when the read-back is that word. `closed` when the file is
/// absent or contains anything else. `unverified` when the bytes cannot be read.
export function controlledCaptureStatus(readText) {
  let read;
  try {
    read = typeof readText === "function" ? readText() : null;
  } catch (err) {
    return "unverified";
  }
  if (!read || read.status === "absent") return "closed";
  if (read.status !== "ok" || typeof read.text !== "string") return "unverified";
  return read.text.trim() === CONTROLLED_CAPTURE_GATE_TEXT ? "controlled" : "closed";
}

export function readControlledCapture(fs) {
  return controlledCaptureStatus(() => readDurableText(fs, CONTROLLED_CAPTURE_GATE_FILE));
}

/**
 * Development-only. Writes `data://forref_controlled_capture_v1.txt` and
 * returns the read-back. A failed write leaves the gate closed.
 */
export function enableControlledCapture(fs) {
  if (!fs || typeof fs.writeFileSync !== "function") return { status: "unverified" };
  try {
    fs.writeFileSync({
      path: durablePath(CONTROLLED_CAPTURE_GATE_FILE),
      data: CONTROLLED_CAPTURE_GATE_TEXT,
      options: { encoding: "utf8" },
    });
  } catch (err) {
    return { status: "unverified" };
  }
  const status = readControlledCapture(fs);
  return { status: status === "controlled" ? "controlled" : "unverified" };
}
