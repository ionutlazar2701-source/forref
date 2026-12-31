// Optional device diagnostics only. Stage names are constants and never
// include the match, plan, sensor data, or session clock.
export function screenMark(stage) {
  if (globalThis.forrefLoadingTrace === true) {
    console.log("FORREF_SCREEN stage=" + stage + " ms=" + Date.now());
  }
}
