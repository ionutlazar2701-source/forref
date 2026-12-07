// VPC-001 carries a phone-generated comparison code, never a match receipt.
export const VISUAL_PAIR_POLL = "WATCH_TRANSPORT_VISUAL_PAIR_POLL_V1";
export const VISUAL_PAIR_ACK = "WATCH_TRANSPORT_VISUAL_PAIR_ACK_V1";
export const VISUAL_PAIR_RECONCILE = "WATCH_TRANSPORT_VISUAL_RECONCILE_V1";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const CODE = /^[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{5}$/;

export function validVisualId(value) {
  return typeof value === "string" && value.length === 36 && UUID.test(value);
}

export function visualIdentity(value) {
  if (!value || !validVisualId(value.sessionId) || !validVisualId(value.phoneInstallationId) ||
      !validVisualId(value.watchInstallationId) || value.phoneInstallationId === value.watchInstallationId) return null;
  return {
    sessionId: value.sessionId,
    phoneInstallationId: value.phoneInstallationId,
    watchInstallationId: value.watchInstallationId,
  };
}

export function visualTuple(value) {
  const identity = visualIdentity(value);
  return identity && typeof value.code === "string" && value.code.length === 5 && CODE.test(value.code)
    ? { ...identity, code: value.code }
    : null;
}

export function sameVisualTuple(left, right) {
  return sameVisualIdentity(left, right) && left.code === right.code;
}

export function sameVisualIdentity(left, right) {
  return !!left && !!right && left.sessionId === right.sessionId &&
    left.phoneInstallationId === right.phoneInstallationId && left.watchInstallationId === right.watchInstallationId;
}

export function validVisualMode(mode) {
  return mode === "pair" || mode === "upgrade" || mode === "replace";
}

export function refusalCode(value, fallback = "visual-response") {
  return typeof value === "string" && /^[a-z][a-z0-9-]{0,63}$/.test(value) ? value : fallback;
}

function exactKeys(value, keys) {
  return !!value && typeof value === "object" && !Array.isArray(value) &&
    Object.keys(value).length === keys.length && keys.every((key) => Object.prototype.hasOwnProperty.call(value, key));
}

const RECONCILE_KEYS = ["sessionId", "phoneInstallationId", "watchInstallationId", "revoked"];

export function readVisualReply(method, body, params) {
  if (!body || (body.durable === true || body.saved === true || body.d1Certified === true)) return null;
  if (body.ok === false && refusalCode(body.reason, "")) return { ok: false, reason: body.reason };
  if (body.ok !== true) return null;
  if (method === VISUAL_PAIR_RECONCILE) {
    if (!exactKeys(body, ["ok", "disposition", ...RECONCILE_KEYS]) || body.disposition !== "verified" ||
        !visualIdentity(body) || !sameVisualIdentity(body, params) || typeof body.revoked !== "boolean" ||
        (params.revoked && !body.revoked)) return null;
    return { ok: true, disposition: "verified", ...visualIdentity(body), revoked: body.revoked };
  }
  if (method === VISUAL_PAIR_ACK) {
    const tuple = visualTuple(body);
    return tuple ? { ok: true, ...tuple } : null;
  }
  const visual = body.visual;
  const tuple = visualTuple(visual);
  if (!tuple || !Number.isSafeInteger(visual.remainingMs) || visual.remainingMs < 0 || visual.remainingMs > 60000 ||
      (visual.phase !== "compare" && visual.phase !== "approved") || !validVisualMode(visual.mode)) return null;
  return { ok: true, visual: { ...tuple, remainingMs: visual.remainingMs, phase: visual.phase, mode: visual.mode } };
}

export function visualGatewayPacket(method, params) {
  if (!params || typeof params !== "object" || Array.isArray(params)) return null;
  if (method === VISUAL_PAIR_RECONCILE) {
    const identity = visualIdentity(params);
    if (!identity || !exactKeys(params, RECONCILE_KEYS) || typeof params.revoked !== "boolean") return null;
    return { protocolVersion: 1, operation: "pair.visual.reconcile", ...identity, revoked: params.revoked };
  }
  if (method !== VISUAL_PAIR_POLL && method !== VISUAL_PAIR_ACK) return null;
  const poll = method === VISUAL_PAIR_POLL;
  const keys = Object.keys(params);
  let fields;
  if (poll && keys.length === 1 && keys[0] === "watchInstallationId" && validVisualId(params.watchInstallationId)) {
    fields = { watchInstallationId: params.watchInstallationId };
  } else {
    fields = visualTuple(params);
    if (!fields || keys.length !== 4 || keys.some((key) => !Object.prototype.hasOwnProperty.call(fields, key))) return null;
  }
  return { protocolVersion: 1, operation: poll ? "pair.visual.poll" : "pair.visual.ack", ...fields };
}
