import { parseAssignmentEnvelopeV2 } from "./assignment_envelope.js";
import { assignmentDigestName, assignmentFileName } from "./assignment_store.js";
import { openAssignedPreGame, readAssignedSportingScope } from "./assigned_pre_game.js";
import { inspectHistoricalEvidence, probeHistoricalFile } from "./historical_evidence.js";
import { durablePath } from "./installation_continuity.js";
import { INSTALLATION_FILE, readInstallationId } from "./installation_id.js";
import { classifyStoredFile } from "./match_lifecycle.js";
import { transferAdmissionName, transferRootName } from "./match_registry.js";
import { sha256Hex } from "./sha256_hex.js";
import { evidenceFileSystem, readCompatibleEvidence } from "./verified_file_evidence.js";

const namespace = "forref_watch_match_memory_v1.";
const schema = "forref.empty-match-memory.v1";
const preparations = new WeakMap();

function encode(value) {
  return JSON.stringify(value).replace(/[^\x00-\x7f]/g, (c) =>
    "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));
}

function unavailable(reason) {
  return { status: "Unavailable", reason };
}

function uncertain(reason) {
  return { status: "OutcomeUnknown", reason };
}

function evidenceReader(fs) {
  if (!fs || typeof fs.readFileSync !== "function" || typeof fs.statSync !== "function") return null;
  const evidence = evidenceFileSystem(fs);
  return {
    read: (name) => readCompatibleEvidence(evidence, name),
    probe: (name) => probeHistoricalFile(evidence, name),
  };
}

function extraSportingEvidence(read, matchId) {
  return [
    "forref_watch_controlled_declaration_v1." + matchId + ".txt",
    "forref_watch_controlled_goal_draft_v1." + matchId + ".txt",
    namespace + matchId + ".journal",
  ].some((name) => read(name).status !== "absent");
}

function metadataNames(matchId) {
  return ["forref_assignment_v2." + matchId + ".memory", namespace + matchId + ".frontier"];
}

// Observe a fresh local scope before either generation of assignment is stored.
// The caller retains the preparation while committing the normal assignment
// on this same filesystem. A retry or restore cannot manufacture preparation.
export function prepareEmptyMatchMemory({ fs, canonicalAssignment }) {
  const reader = evidenceReader(fs);
  if (!reader) return unavailable("storage-unavailable");
  const document = parseAssignmentEnvelopeV2(canonicalAssignment).document;
  if (!document || document.canonical !== canonicalAssignment) {
    return unavailable("assignment-invalid");
  }
  const { matchId } = document;
  const root = transferRootName(matchId);
  if (!root) return unavailable("match-id");
  const { read, probe } = reader;
  const installation = readInstallationId({ read: () => read(INSTALLATION_FILE) });
  if (!installation.ok || installation.id !== document.recipientInstallationId) {
    return unavailable("installation-mismatch");
  }
  const history = inspectHistoricalEvidence(matchId, probe);
  if (!history.ok) return unavailable(history.reason);
  if (extraSportingEvidence(read, matchId)) return uncertain("sporting-evidence-present");
  const scopeFiles = [
    root,
    transferAdmissionName(matchId),
    assignmentFileName(matchId),
    assignmentDigestName(matchId),
    ...metadataNames(matchId),
  ];
  if (scopeFiles.some((name) => read(name).status !== "absent")) {
    return unavailable("scope-not-proven-new");
  }

  let pending = preparations.get(fs);
  if (!pending) {
    pending = new Map();
    preparations.set(fs, pending);
  }
  if (pending.has(matchId)) return unavailable("preparation-exists");
  const receipt = Object.freeze({});
  pending.set(matchId, { receipt, assignmentHash: document.contentHash });
  return { status: "Prepared", receipt };
}

function inspect(fs, matchId, admit) {
  const reader = evidenceReader(fs);
  if (!reader) return { result: unavailable("storage-unavailable") };
  if (!transferRootName(matchId)) return { result: unavailable("match-id") };
  const { read, probe } = reader;
  const admitted = admit({
    matchId,
    installation: { read: () => read(INSTALLATION_FILE) },
    openProvision: (root, admission) => ({
      readRoot: () => read(root),
      readAdmission: () => read(admission),
    }),
    readAssignment: read,
    probe,
  });
  if (!admitted.ok) return { result: unavailable(admitted.reason) };
  if (extraSportingEvidence(read, matchId)) {
    return { result: uncertain("sporting-evidence-present") };
  }

  const view = admitted.view;
  const identity = {
    matchId: view.matchId,
    assignmentHash: view.assignmentHash,
    writerInstallationId: view.recipientInstallationId,
    principalId: view.principalId,
    generation: view.generation,
  };
  const frontier = { originSequence: 0, recordCount: 0 };
  const body = encode({ schema, identity, frontier });
  const memoryId = sha256Hex(body);
  const [anchorName, frontierName] = metadataNames(matchId);
  const files = [
    { name: anchorName, text: encode({ schema, memoryId }) },
    { name: frontierName, text: body },
  ];
  const exact = evidenceFileSystem(fs, true);
  if (files.some(({ name }) => classifyStoredFile(exact, name).status !== "absent")) {
    return { result: uncertain("memory-evidence-outside-durable-path") };
  }
  const reads = files.map(({ name }) => classifyStoredFile(exact, durablePath(name)));
  if (reads.every((entry, index) => entry.status === "ok" && entry.text === files[index].text)) {
    const teamBindings = { homeTeamId: view.homeTeamId, awayTeamId: view.awayTeamId };
    return { result: { status: "VerifiedEmpty", memoryId, identity, frontier, teamBindings } };
  }
  if (reads.every((entry) => entry.status === "absent")) {
    return { result: unavailable("memory-unestablished"), files, identity, exact };
  }
  return { result: uncertain("memory-evidence-missing-or-conflicting") };
}

/** Revalidates the assignment and frontier without writing or creating files. */
export function readEmptyMatchMemory({ fs, matchId }) {
  return inspect(fs, matchId, readAssignedSportingScope).result;
}

/**
 * Initializes one proved first assignment. Incomplete evidence must survive
 * for inspection, since a missing counterpart could also be established loss.
 */
export function initializeEmptyMatchMemory({ fs, matchId, receipt }) {
  const checked = inspect(fs, matchId, openAssignedPreGame);
  if (!checked.files) return checked.result;
  if (typeof fs.writeFileSync !== "function") return unavailable("storage-unavailable");

  const pending = preparations.get(fs);
  const preparation = pending && pending.get(matchId);
  if (!preparation || preparation.receipt !== receipt ||
      preparation.assignmentHash !== checked.identity.assignmentHash) {
    return unavailable("fresh-assignment-required");
  }
  pending.delete(matchId);

  for (const { name, text } of checked.files) {
    const path = durablePath(name);
    try {
      const result = fs.writeFileSync({ path, data: text, options: { encoding: "utf8" } });
      if (typeof result === "number" && result < 0) return uncertain("memory-write");
    } catch (error) {
      return uncertain("memory-write");
    }
    const back = classifyStoredFile(checked.exact, path);
    if (back.status !== "ok" || back.text !== text) return uncertain("memory-readback");
  }
  return readEmptyMatchMemory({ fs, matchId });
}
