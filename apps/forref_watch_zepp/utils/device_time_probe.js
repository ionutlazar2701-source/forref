// Names observed on Zepp Time and the monotonic candidates an architecture
// review would have to adopt explicitly. Presence is not a sample.
const MONOTONIC_NAMES = ["getUptime", "getElapsedRealtime", "getMonotonicTime", "uptimeMillis", "elapsedRealtime"];

export const TIME_SOURCE_NAMES = ["getTime"].concat(MONOTONIC_NAMES);

export function probeTimeSources(target) {
  const sources = {};
  for (let i = 0; i < TIME_SOURCE_NAMES.length; i += 1) {
    const name = TIME_SOURCE_NAMES[i];
    sources[name] = target && typeof target[name] === "function" ? "present" : "absent";
  }
  let monotonicPresent = false;
  for (let i = 0; i < MONOTONIC_NAMES.length; i += 1) {
    if (sources[MONOTONIC_NAMES[i]] === "present") monotonicPresent = true;
  }
  return {
    sources: sources,
    utcPresent: sources.getTime === "present",
    monotonicPresent: monotonicPresent,
    adopted: false,
  };
}

export function startSampleFromProbe(probe) {
  const seen = probe || probeTimeSources(null);
  return {
    available: false,
    blocker: seen.monotonicPresent ? "monotonic-present-unadopted" : "zepp-monotonic-absent",
    utcPresent: !!seen.utcPresent,
    monotonicPresent: !!seen.monotonicPresent,
    adopted: false,
  };
}
