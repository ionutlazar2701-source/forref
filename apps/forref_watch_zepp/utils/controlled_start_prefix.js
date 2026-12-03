import { controlledCanonical } from "./controlled_match_memory.js";
import { exactFields } from "./controlled_match_record.js";
import { preparedRecords, validDeclaration } from "./controlled_start_declaration.js";

export function indexStartPrefix(rows, context, scope, acceptsDeclaration = validDeclaration) {
  if (rows.length === 0) return { receiptCount: 0, rowsConsumed: 0, confirmed: [], pending: null };
  const first = rows[0];
  if (!exactFields(first, ["kind", "declaration", "prepared"]) || first.kind !== "start-intent" ||
      !acceptsDeclaration(first.declaration, context)) return { problem: "declaration-evidence-invalid" };
  const { declaration, prepared } = first;
  if (controlledCanonical(prepared) !== controlledCanonical(preparedRecords(context, declaration, scope))) {
    return { problem: "declaration-evidence-conflict", declaration };
  }
  const receiptCount = Math.min(rows.length - 1, prepared.entries.length);
  for (let index = 0; index < receiptCount; index += 1) {
    const row = rows[index + 1];
    if (!exactFields(row, ["kind", "recordId"]) || row.kind !== "receipt" ||
        row.recordId !== prepared.entries[index].record.recordId) return { problem: "invalid-start-receipt", declaration };
  }
  const entry = prepared.entries[receiptCount];
  return {
    declaration, prepared, receiptCount, rowsConsumed: receiptCount + 1,
    confirmed: prepared.entries.slice(0, receiptCount),
    pending: entry ? { entry } : null,
  };
}
