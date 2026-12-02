export const CONTROLLED_ACTIVATION_FILE = "forref_controlled_activation_v1.txt";

/// The file must contain exactly `controlled`. Any other text stays closed.
export function readControlledActivation(readText) {
  let read;
  try {
    read = typeof readText === "function" ? readText() : null;
  } catch (err) {
    return false;
  }
  if (!read || read.status !== "ok" || typeof read.text !== "string") return false;
  return read.text.trim() === "controlled";
}
