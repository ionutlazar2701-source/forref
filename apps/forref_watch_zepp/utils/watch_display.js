import { readExchangeFile } from "./exchange_file.js";
import { state } from "./state.js";

export const prefsPath = "data://forref_display_v1.json";

export function restoreDisplay(fs, peer) {
  try {
    const saved = JSON.parse(readExchangeFile(fs, prefsPath, 512).text);
    if (peer && saved.association === peer.associationId && valid(saved.value)) {
      state().preferences = saved.value;
      return saved.value;
    }
  } catch { /* No preferences for this association. */ }
  state().preferences = null;
  return null;
}
export function valid(value) {
  return value && ["elapsed", "remaining"].includes(value.time) &&
    ["relative", "continuous"].includes(value.half) && ["system","romanian","english"].includes(value.language);
}
