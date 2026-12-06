import { DEVICE_ASSOCIATION_FILE, durablePath } from "./installation_continuity.js";
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import {
  VISUAL_PAIR_ACK, VISUAL_PAIR_POLL, VISUAL_PAIR_RECONCILE, refusalCode,
  sameVisualIdentity, sameVisualTuple, validVisualId, visualIdentity, visualTuple,
} from "./visual_pair_wire.js";

const schema = "forref.device-association.v2";
const path = durablePath(DEVICE_ASSOCIATION_FILE);
const limit = 512;

function encode(tuple, revoked) {
  const { sessionId, phoneInstallationId, watchInstallationId } = tuple;
  return JSON.stringify({
    schema, associationId: sessionId, phoneInstallationId, watchInstallationId,
    state: revoked ? "unpaired" : "paired",
  });
}

export function createDeviceAssociation(fs) {
  // An ambiguous write must not become authorization during this process.
  let writeUncertain = false;
  function read(watchId) {
    const raw = readExchangeFile(fs, path, limit);
    if (raw.status === "absent" && !writeUncertain) return { status: "unpaired" };
    if (raw.status === "read" && !writeUncertain) {
      try {
        const row = JSON.parse(raw.text);
        const tuple = visualIdentity({ ...row, sessionId: row.associationId });
        const revoked = row.state === "unpaired";
        if (tuple?.watchInstallationId === watchId && encode(tuple, revoked) === raw.text) {
          return { status: revoked ? "revoked" : "paired", tuple };
        }
      } catch {
        // Retained noncanonical evidence never authorizes matching operations.
      }
    }
    return { status: "uncertain" };
  }
  function replace(tuple, revoked) {
    writeUncertain = !writeExchangeFile(fs, path, encode(tuple, revoked), limit);
    return !writeUncertain;
  }
  return {
    read,
    commit(watchId, candidate) {
      const tuple = visualIdentity(candidate);
      if (!tuple || tuple.watchInstallationId !== watchId) return false;
      const current = read(watchId);
      if (sameVisualIdentity(current.tuple, tuple)) return current.status === "paired";
      return replace(tuple, false);
    },
    revoke(watchId, expected) {
      const current = read(watchId);
      if (!sameVisualIdentity(current.tuple, expected)) return false;
      return current.status === "revoked" || replace(current.tuple, true);
    },
  };
}

const operations = {
  [VISUAL_PAIR_POLL]: "pair.visual.poll",
  [VISUAL_PAIR_ACK]: "pair.visual.ack",
  [VISUAL_PAIR_RECONCILE]: "pair.visual.reconcile",
};

function exact(value, fields) {
  return value && Object.keys(value).length === Object.keys(fields).length &&
    Object.keys(fields).every((key) => Object.prototype.hasOwnProperty.call(value, key));
}

export function associationGatewayPacket(method, params) {
  const operation = Object.prototype.hasOwnProperty.call(operations, method) && operations[method];
  if (!operation || !params) return null;
  const tuple = visualIdentity(params);
  let fields;
  if (method === VISUAL_PAIR_POLL) {
    fields = validVisualId(params.watchInstallationId) && Object.keys(params).length === 1
      ? { watchInstallationId: params.watchInstallationId } : visualTuple(params);
  } else if (method === VISUAL_PAIR_ACK) {
    fields = tuple;
  } else if (tuple && typeof params.revoked === "boolean") {
    fields = { ...tuple, revoked: params.revoked };
  }
  return fields && exact(params, fields) ? { protocolVersion: 2, operation, ...fields } : null;
}

export function readAssociationReply(method, body, params) {
  if (body?.ok === false && refusalCode(body.reason, "")) return { ok: false, reason: body.reason };
  if (body?.ok !== true) return null;
  if (method === VISUAL_PAIR_POLL) {
    const visual = body.visual;
    const tuple = visualTuple(visual);
    const response = { ok: true, disposition: "prepared", visual };
    if (!tuple || !exact(body, response) || body.disposition !== response.disposition ||
        !exact(visual, { ...tuple, remainingMs: 0, phase: "" }) ||
        visual.watchInstallationId !== params.watchInstallationId ||
        (params.sessionId && !sameVisualTuple(params, tuple)) ||
        !Number.isSafeInteger(visual.remainingMs) || visual.remainingMs < 1 || visual.remainingMs > 60000 ||
        !["compare", "approved"].includes(visual.phase)) return null;
    return response;
  }
  if (method !== VISUAL_PAIR_ACK && method !== VISUAL_PAIR_RECONCILE) return null;
  const identity = visualIdentity(body);
  if (!identity || !sameVisualIdentity(identity, params) || body.disposition !== "verified") return null;
  const response = { ok: true, disposition: "verified", ...identity };
  if (method === VISUAL_PAIR_RECONCILE) {
    if (typeof body.revoked !== "boolean" || (params.revoked && !body.revoked)) return null;
    response.revoked = body.revoked;
  }
  return exact(body, response) ? response : null;
}

async function ask(request, method, params) {
  try {
    return readAssociationReply(method, await request({ method, protocolVersion: 2, route: "pair", params }), params) ||
      { ok: false, reason: "visual-response" };
  } catch {
    return { ok: false, reason: "transport" };
  }
}

export async function connectDevice({ store, watchId, request, isCurrent, comparison, now = Date.now }) {
  if (!isCurrent()) return { result: "pair-kept" };
  if (comparison && now() >= comparison.deadline) return { result: "pair-expired" };
  const start = now();
  const reply = comparison?.approved ? null :
    await ask(request, VISUAL_PAIR_POLL, comparison?.tuple || { watchInstallationId: watchId });
  if (!isCurrent()) return { result: "pair-kept" };
  // A stale/unsolicited approved response may never skip visual comparison.
  if (reply && (!reply.ok || (!comparison && reply.visual.phase !== "compare"))) {
    return { result: reply.reason === "session-expired" ? "pair-expired" :
      reply.reason === "transport" ? "phone-unreachable" : "pair-new-code" };
  }
  const tuple = comparison?.tuple || visualTuple(reply.visual);
  const deadline = reply ? Math.min(start + reply.visual.remainingMs, comparison?.deadline ?? Infinity) : comparison.deadline;
  if (now() >= deadline) return { result: "pair-expired" };
  if (reply?.visual.phase === "compare") return { comparison: { tuple, deadline } };
  // This is the only association write on approval. Retries reuse it exactly.
  if (!store.commit(watchId, tuple)) return { result: "pair-failed" };
  const ack = await ask(request, VISUAL_PAIR_ACK, visualIdentity(tuple));
  if (!isCurrent()) return { result: "pair-kept" };
  if (ack.ok) return { result: "paired" };
  if (now() >= deadline || ack.reason === "session-expired") return { result: "pair-new-code" };
  return { comparison: { tuple, deadline, approved: true } };
}

export async function checkDevice({ store, watchId, request, isCurrent }) {
  if (!isCurrent()) return { result: "pair-kept" };
  const current = store.read(watchId);
  if (!current.tuple) return { result: "pair-new-code" };
  const revoked = current.status === "revoked";
  const reply = await ask(request, VISUAL_PAIR_RECONCILE, { ...current.tuple, revoked });
  if (!isCurrent()) return { result: "pair-kept" };
  if (!reply.ok) return { result: "phone-unreachable" };
  if (reply.revoked && !store.revoke(watchId, current.tuple)) return { result: "pair-failed" };
  return { result: reply.revoked ? "pair-unpaired" : "pair-verified" };
}
