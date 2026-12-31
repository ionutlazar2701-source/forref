import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { durablePath } from "./installation_continuity.js";
import { MAX_RETURN_STEPS } from "./rehearsal_return_wire.js";

// Derived read segments, separate from the immutable v1 files. The eighth
// original is the anchor: its previous digest binds the preceding seven.
// Encoded steps are canonical single-line ASCII. No new wire encoding.
export const SEGMENT_SIZE = 8;
export const STEP_LIMIT = 2304;
export const SEGMENT_PREFIX = "forref_rehearsal_v1_segment.";
const limit = (STEP_LIMIT + 1) * (SEGMENT_SIZE - 1);
export const segmentName = (id, end) => SEGMENT_PREFIX + id + "." + end + ".txt";

export function readSegment(fs, id, end) {
  const { text } = readExchangeFile(fs, durablePath(segmentName(id, end)), limit);
  if (!text) return null;
  const rows = text.split("\n", SEGMENT_SIZE + 1);
  if (rows.length !== SEGMENT_SIZE) return null;
  const prefix = rows.shift();
  if (!prefix || rows.some(row => !row || row.length + prefix.length > STEP_LIMIT)) return null;
  return rows.map(row => prefix + row);
}

export function storeSegment(fs, id, end, rows) {
  if (end < SEGMENT_SIZE || end > MAX_RETURN_STEPS || end % SEGMENT_SIZE || rows.length !== SEGMENT_SIZE - 1) return false;
  const path = durablePath(segmentName(id, end));
  // Factor the repeated schema, match, writer and document digest once.
  // Slice the original bytes so escaping and field order are preserved.
  const split = rows[0].indexOf(',"seq":');
  if (split < 1) return false;
  const prefix = rows[0].slice(0, split);
  if (!rows.every(row => row.startsWith(prefix))) return false;
  const text = prefix + "\n" + rows.map(row => row.slice(split)).join("\n");
  return readExchangeFile(fs, path, limit).text === text || writeExchangeFile(fs, path, text, limit);
}

// Backfill or repair only after a full successful original-file replay.
// storeSegment leaves an identical segment untouched.
export function indexSegments(fs, id, steps) {
  for (let end = SEGMENT_SIZE; end <= steps.length; end += SEGMENT_SIZE) {
    storeSegment(fs, id, end, steps.slice(end - SEGMENT_SIZE, end - 1));
  }
}
