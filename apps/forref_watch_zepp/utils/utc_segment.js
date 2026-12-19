// Shared UTC observation policy. The elapsed projection belongs to each caller.
// Zepp supplies civil UTC, so an accepted reading is UTC_ASSUMED.
export const SEGMENT_MAX_MS = 6 * 60 * 60 * 1000;

export function utcSegmentFault(openStartUtc, lastUtc, utc) {
  if (!Number.isSafeInteger(openStartUtc) || !Number.isSafeInteger(utc) ||
      (lastUtc != null && !Number.isSafeInteger(lastUtc))) return "CLOCK_UNAVAILABLE";
  if (utc < openStartUtc || (lastUtc != null && utc < lastUtc)) return "BACKWARD";
  if (utc - openStartUtc > SEGMENT_MAX_MS) return "SEGMENT_OUTSIDE_WINDOW";
  return null;
}
