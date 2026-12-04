import { durablePath, readDurableText } from "./installation_continuity.js";
import { parseAssignmentEnvelopeV2 } from "./assignment_envelope.js";

export function assignmentFileName(matchId) {
  return "forref_assignment_v2." + matchId + ".txt";
}

export function assignmentDigestName(matchId) {
  return "forref_assignment_v2." + matchId + ".digest";
}

function retainDigest(store, matchId, hash) {
  const name = assignmentDigestName(matchId);
  const existing = store.read(name);
  if (!existing || existing.status === "unreadable") return "assignment-unreadable";
  if (existing.status === "ok") {
    if (String(existing.text).trim() === hash) return "";
    return "conflict";
  }
  if (existing.status !== "absent") return "assignment-unreadable";
  const wrote = store.write(name, hash);
  const back = store.read(name);
  if (!wrote || !wrote.ok || !back || back.status !== "ok" || String(back.text).trim() !== hash) {
    return "assignment-readback";
  }
  return "";
}

export function commitVerifiedAssignment(store, canonical, installationId) {
  const parsed = parseAssignmentEnvelopeV2(canonical);
  const document = parsed.document;
  if (!document) return { ok: false, reason: parsed.reason || "assignment", matchId: "" };
  if (document.recipientInstallationId !== installationId) {
    return { ok: false, reason: "recipient", matchId: document.matchId };
  }
  const name = assignmentFileName(document.matchId);
  const existing = store.read(name);
  if (!existing || existing.status === "unreadable") {
    return { ok: false, reason: "assignment-unreadable", matchId: document.matchId };
  }
  if (existing.status === "ok") {
    if (existing.text === document.canonical) {
      const digest = retainDigest(store, document.matchId, document.contentHash);
      if (digest) return { ok: false, reason: digest, matchId: document.matchId };
      return { ok: true, reason: "replay", matchId: document.matchId };
    }
    const prior = parseAssignmentEnvelopeV2(existing.text).document;
    if (prior && prior.recipientInstallationId !== document.recipientInstallationId) {
      return { ok: false, reason: "recipient", matchId: document.matchId };
    }
    return { ok: false, reason: "conflict", matchId: document.matchId };
  }
  const wrote = store.write(name, document.canonical);
  const read = store.read(name);
  if (!wrote || !wrote.ok || !read || read.status !== "ok" || read.text !== document.canonical) {
    return { ok: false, reason: "assignment-readback", matchId: document.matchId };
  }
  const digest = retainDigest(store, document.matchId, document.contentHash);
  if (digest) return { ok: false, reason: digest, matchId: document.matchId };
  return { ok: true, reason: "committed", matchId: document.matchId };
}

export function readVerifiedAssignment(store, matchId) {
  const name = assignmentFileName(matchId);
  const read = store.read(name);
  if (!read || read.status === "absent") return { status: "absent", document: null, reason: "" };
  if (read.status !== "ok") return { status: "unreadable", document: null, reason: "assignment-unreadable" };
  const parsed = parseAssignmentEnvelopeV2(read.text);
  if (!parsed.document) {
    if (parsed.reason && parsed.reason !== "schema") {
      return { status: "incomplete", document: null, reason: "assignment-incomplete" };
    }
    return { status: "corrupt", document: null, reason: "assignment-corrupt" };
  }
  if (parsed.document.matchId !== matchId) {
    return { status: "corrupt", document: null, reason: "assignment-corrupt" };
  }
  return { status: "ok", document: parsed.document, reason: "" };
}

export function fileAssignmentStore(fs) {
  return {
    read(name) {
      const read = readDurableText(fs, name);
      if (!read || read.status === "absent") return { status: "absent", text: "" };
      if (read.status !== "ok") return { status: "unreadable", text: "" };
      return { status: "ok", text: String(read.text) };
    },
    write(name, text) {
      try {
        fs.writeFileSync({ path: durablePath(name), data: text, options: { encoding: "utf8" } });
        return { ok: true };
      } catch (err) {
        return { ok: false };
      }
    },
  };
}
