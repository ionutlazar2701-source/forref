import { durablePath, readDurableText } from "./installation_continuity.js";

export const CONTROLLED_ACTIVATION_FILE = "forref_controlled_activation_v1.txt";
export const CONTROLLED_ACTIVATION_TEXT = "controlled";

/// The file must contain exactly `controlled`. Any other text stays closed.
export function readControlledActivation(readText) {
  return controlledActivationStatus(readText) === "controlled";
}

/// `controlled` when the read-back is that word. `closed` when the file is
/// absent or contains anything else. `unverified` when the read throws or
/// the bytes cannot be read.
export function controlledActivationStatus(readText) {
  let read;
  try {
    read = typeof readText === "function" ? readText() : null;
  } catch (err) {
    return "unverified";
  }
  if (!read || read.status === "absent") return "closed";
  if (read.status !== "ok" || typeof read.text !== "string") return "unverified";
  return read.text.trim() === CONTROLLED_ACTIVATION_TEXT ? "controlled" : "closed";
}

/**
 * Development-only. Writes `data://forref_controlled_activation_v1.txt` and
 * returns the read-back. It does not run unless a page action calls it.
 * A failed write or a read-back that is not exactly `controlled` is
 * `unverified` and leaves the gate closed.
 */
export function enableControlledActivation(fs) {
  if (!fs || typeof fs.writeFileSync !== "function") return { status: "unverified" };
  try {
    fs.writeFileSync({
      path: durablePath(CONTROLLED_ACTIVATION_FILE),
      data: CONTROLLED_ACTIVATION_TEXT,
      options: { encoding: "utf8" },
    });
  } catch (err) {
    return { status: "unverified" };
  }
  const status = controlledActivationStatus(() => readDurableText(fs, CONTROLLED_ACTIVATION_FILE));
  return { status: status === "controlled" ? "controlled" : "unverified" };
}
