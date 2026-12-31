import { validVisualId } from "./visual_pair_wire.js";

export const REHEARSAL_RETURN = "WATCH_TRANSPORT_REHEARSAL_RETURN_V1";
export const MAX_RETURN_STEPS = 256;
export const MAX_RETURN_BATCH = 6000;
const ids = ["requestId", "associationId", "phoneInstallationId", "watchInstallationId", "matchId"];
const seal = ["documentHash", "head", "count"];
export const rehearsalDigest = (value) => typeof value === "string" && /^[0-9a-f]{64}$/.test(value);

function exact(value, keys) {
  return value && typeof value === "object" && Object.keys(value).length === keys.length &&
    keys.every((key) => Object.prototype.hasOwnProperty.call(value, key));
}

export function rehearsalReturnPacket(params) {
  const attachment = params?.activity !== undefined;
  if (!exact(params, [...ids, ...seal, "offset", "steps", ...(attachment ? ["activity", "activityHash"] : [])]) ||
      (attachment && (typeof params.activity !== "string" || params.activity.length > 13000 ||
        !rehearsalDigest(params.activityHash) || params.offset !== 0 || params.steps?.length !== 0)) ||
      !ids.every((key) => validVisualId(params[key])) || params.phoneInstallationId === params.watchInstallationId ||
      !rehearsalDigest(params.documentHash) || !rehearsalDigest(params.head) ||
      !Number.isInteger(params.count) || params.count < 2 || params.count > MAX_RETURN_STEPS ||
      !Number.isInteger(params.offset) || params.offset < 0 || !Array.isArray(params.steps) ||
      params.offset + params.steps.length > params.count ||
      (!params.steps.length && params.offset !== 0) ||
      !params.steps.every((step) => typeof step === "string" && step.length <= 2304 && /^[\x20-\x7f]+$/.test(step)) ||
      JSON.stringify(params.steps).length > MAX_RETURN_BATCH) return null;
  return { protocolVersion: 1, operation: "rehearsal.return", ...params };
}

export function rehearsalReturnReply(params, answer) {
  const attachment = params.activity !== undefined;
  if (!exact(answer, ["ok", "disposition", ...ids, ...seal, "next", ...(attachment ? ["activityHash"] : [])]) ||
      (attachment && answer.activityHash !== params.activityHash) ||
      answer.ok !== true || ![...ids, ...seal].every((key) => answer[key] === params[key])) return null;
  if (attachment && params.activity.startsWith("P2|") && answer.disposition === "staged" && answer.next === 0) return answer;
  if (answer.disposition === "received" && answer.next === params.count) return answer;
  if (answer.disposition === "staged" && params.steps.length &&
      answer.next === params.offset + params.steps.length && answer.next < params.count) return answer;
  return null;
}
