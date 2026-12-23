// Shared UTC observation policy. The elapsed projection belongs to each caller.
// Zepp supplies civil UTC, so an accepted reading is UTC_ASSUMED.
// Same civil UTC source as the received-match screen. No callback counting.
export function liveUtc() {
  try {
    const now = Date.now();
    return Number.isSafeInteger(now) && now > 0 ? now : null;
  } catch { return null; }
}

export const SEGMENT_MAX_MS = 6 * 60 * 60 * 1000;

export function utcSegmentFault(openStartUtc, lastUtc, utc) {
  if (openStartUtc == null || utc == null) return "CLOCK_UNAVAILABLE";
  if (utc < openStartUtc || (lastUtc != null && utc < lastUtc)) return "BACKWARD";
  if (utc - openStartUtc > SEGMENT_MAX_MS) return "SEGMENT_OUTSIDE_WINDOW";
  return null;
}

// Pure projection shared by Live Match and Train. Callers validate chronology
// and choose the anchor (kick-off, resume or the start of a training step).
export function liveElapsedMs(closedMs, openStartUtc, utc) {
  const delta = utc - openStartUtc;
  return delta < 0 ? closedMs : closedMs + delta;
}
