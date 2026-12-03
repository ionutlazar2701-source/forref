import { CONTROLLED_CAPTURE_NAMESPACE, controlledCanonical, controlledFile } from "./controlled_match_memory.js";
import { sha256Hex } from "./sha256_hex.js";

export const CAPTURE_LEDGER_CAPACITY = 1024;
export const CAPTURE_LEDGER_FRAME_BYTES = 8192;

export function openCaptureLedger(fs, matchId, scope, namespace = CONTROLLED_CAPTURE_NAMESPACE) {
  const name = namespace + matchId;
  const file = controlledFile(fs, name + ".ledger");
  const frontier = controlledFile(fs, name + ".frontier");
  const limit = CAPTURE_LEDGER_CAPACITY * CAPTURE_LEDGER_FRAME_BYTES;

  return {
    read() {
      const bytes = file.read(limit);
      const lines = bytes.split("\n");
      if (lines.pop() !== "" || lines.length > CAPTURE_LEDGER_CAPACITY) throw new Error("ledger-framing");
      const hashes = [];
      let head = scope;
      const rows = lines.map((line) => {
        if (line.length >= CAPTURE_LEDGER_FRAME_BYTES) throw new Error("ledger-frame-size");
        const hash = sha256Hex(head + "\n" + line.slice(65));
        if (line.slice(0, 65) !== hash + " ") throw new Error("ledger-integrity");
        const row = JSON.parse(line.slice(65));
        if (controlledCanonical(row) !== line.slice(65)) throw new Error("ledger-canonical");
        hashes.push(hash + "\n");
        head = hash;
        return row;
      });
      const witnessed = frontier.read(CAPTURE_LEDGER_CAPACITY * 65);
      if (hashes.join("") !== witnessed) throw new Error("ledger-frontier");
      return { bytes, head, rows, witnessed };
    },

    append(current, row, reserve = 0) {
      const body = controlledCanonical(row);
      const hash = sha256Hex(current.head + "\n" + body);
      const line = hash + " " + body + "\n";
      const witness = hash + "\n";
      if (line.length > CAPTURE_LEDGER_FRAME_BYTES) return "ledger-frame-size";
      if (current.rows.length + 1 + reserve > CAPTURE_LEDGER_CAPACITY) return "ledger-capacity";
      try {
        if (file.append(line).status !== "ok" || frontier.append(witness).status !== "ok") {
          return "ledger-write-unknown";
        }
        const back = this.read();
        if (back.bytes !== current.bytes + line || back.witnessed !== current.witnessed + witness) {
          return "ledger-write-unknown";
        }
      } catch (error) {
        return "ledger-write-unknown";
      }
      return "";
    },
  };
}

export function indexCaptureLedger(rows, prefix = []) {
  const submissions = new Map();
  const observations = new Map();
  const annotations = new Map();
  const confirmed = [...prefix];
  let pending = null;
  for (const row of rows) {
    if (pending && row.kind !== "receipt") throw new Error("ledger-pending-order");
    switch (row.kind) {
      case "submit":
        if (submissions.has(row.entry.captureIntentId) ||
            row.entry.record.originSequence !== confirmed.length + 1) throw new Error("ledger-submission");
        if (row.observationId !== null) {
          const observation = observations.get(row.observationId);
          if (!observation || observation.reconciliation.status !== "unresolved") throw new Error("ledger-observation-link");
          observation.reconciliation = { status: "pending", recordId: row.entry.record.recordId };
        }
        submissions.set(row.entry.captureIntentId, row);
        pending = row;
        break;
      case "receipt":
        if (pending?.entry.record.recordId !== row.recordId) throw new Error("ledger-receipt");
        confirmed.push(pending.entry);
        if (pending.reason) annotations.set(row.recordId, pending.reason);
        if (pending.observationId !== null) {
          observations.get(pending.observationId).reconciliation = { status: "reconciled", recordId: row.recordId };
        }
        pending = null;
        break;
      case "reason":
        if (annotations.has(row.recordId) ||
            !confirmed.some(({ record }) => record.recordId === row.recordId)) throw new Error("ledger-reason");
        annotations.set(row.recordId, row.reason);
        break;
      case "observe":
        if (observations.has(row.observation.observationId)) throw new Error("ledger-observation");
        observations.set(row.observation.observationId, {
          ...row.observation,
          reconciliation: { status: "unresolved" },
        });
        break;
      default:
        throw new Error("ledger-kind");
    }
  }
  return { submissions, observations, annotations, confirmed, pending };
}

// Both kickoff transitions and sporting events use the same one-record path.
export function commitReceiptedRecord(memory, state, entry) {
  const committed = state.sport.status === "read"
    ? memory.append(entry)
    : memory.recoverWitness(entry, state.confirmed);
  if (committed.status !== "local-record-verified" && committed.status !== "replay") {
    return { reason: committed.reason };
  }
  if (controlledCanonical(committed.entries) !== controlledCanonical([...state.confirmed, entry])) {
    return { reason: "history-frontier-mismatch" };
  }
  const reason = state.ledger.append(state.stored, { kind: "receipt", recordId: entry.record.recordId });
  return { reason, replay: committed.status === "replay", recordsVerified: committed.entries.length };
}
