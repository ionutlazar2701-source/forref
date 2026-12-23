import { parseTrainingPlan, trainingHash } from "./training_session.js";
import {
  confirmTrainingCleanup, prepareTrainingResult, recoverTrainingCleanup, retainOfferedTrainingPlan,
  retainedTrainingDelivery, retainTrainingDelivery,
  trainingExecutions, trainingLink, trainingRequestId,
} from "./training_store.js";
import { TRAINING_PULL, TRAINING_RESULT, TRAINING_STORED } from "./training_wire.js";

export async function syncTraining(ask, isCurrent = () => true) {
  const link = trainingLink();
  return exchangeTraining(ask, link, isCurrent);
}

export async function syncTrainingResult(execution, ask, link, isCurrent) {
  const current = () => isCurrent() && sameTrainingPeer(link);
  const prepared = current() && prepareTrainingResult(execution);
  if (!prepared) return "uncertain";
  const state = retainedTrainingDelivery(prepared);
  if (state !== "absent") return state === "verified" ? "confirmed" : "uncertain";
  const outcome = await correlatedResult(prepared, link, confirmedSender(ask, current));
  if (outcome !== "confirmed") return outcome;
  return current() && retainTrainingDelivery(prepared) ? "confirmed" : "uncertain";
}

function sameTrainingPeer(link) {
  const peer = trainingLink();
  return !!link && peer?.associationId === link.associationId &&
    peer.phoneInstallationId === link.phoneInstallationId && peer.watchInstallationId === link.watchInstallationId;
}

function confirmedSender(ask, current) {
  return async (method, params) => {
    if (!current()) return null;
    try {
      const reply = await ask(method, params);
      return current() ? reply : null;
    } catch { return null; }
  };
}

async function correlatedResult(prepared, link, send) {
  const execution = prepared.payload;
  const params = { requestId: trainingRequestId(), ...link, execution };
  const reply = await send(TRAINING_RESULT, params);
  if (reply?.ok === true && reply.synced === true && reply.requestId === params.requestId &&
      reply.executionId === execution.executionId && reply.planHash === execution.planHash &&
      (reply.disposition === "received" || reply.disposition === "duplicate")) return "confirmed";
  // Mobile's v1 conflict refusal has no echoed request ID. Storage and
  // transport errors can leave a completed phone write with no receipt.
  return reply?.ok === false && reply.reason === "conflict" &&
    (reply.requestId === undefined || reply.requestId === params.requestId) ? "refused" : "uncertain";
}

// Only acknowledged plans leave the phone queue. A failed batch must
// remain retryable without repeatedly requesting the same entries.
async function receivePlans(scope, send, current, result) {
  let pending = Infinity;
  do {
    const query = scope();
    const pull = await send(TRAINING_PULL, query);
    // Earlier v1 phones omitted correlation on plan replies. Never accept a
    // mismatched echo or downgrade a correlated pull to an unscoped receipt.
    const legacy = pull?.requestId === undefined;
    const valid = pull?.ok === true && (legacy || pull.requestId === query.requestId) &&
      Array.isArray(pull.plans) && Array.isArray(pull.hashes) &&
      pull.plans.length === pull.hashes.length;
    if (!valid) return false;
    const remaining = pull.remaining ?? 0;
    if (!Number.isSafeInteger(remaining) || remaining < 0 || (remaining && !pull.plans.length) ||
        remaining + pull.plans.length > pending) return false;
    let ok = true;
    for (const [index, value] of pull.plans.entries()) {
      if (!current()) return false;
      const plan = parseTrainingPlan(value);
      const planHash = pull.hashes[index];
      if (!plan || trainingHash(plan) !== planHash) { ok = false; continue; }
      if (!retainOfferedTrainingPlan(plan, planHash)) { ok = false; continue; }
      const receipt = { ...scope(), planId: plan.planId, revision: plan.revision, planHash };
      const reply = await send(TRAINING_STORED, receipt);
      const correlated = (legacy && reply?.requestId === undefined && reply?.planHash === undefined) ||
        (reply?.requestId === receipt.requestId && reply.planHash === planHash);
      if (correlated && reply?.ok === true && reply.stored === true &&
          reply.planId === plan.planId && reply.revision === plan.revision) {
        result.stored++;
      } else ok = false;
    }
    if (!ok) return false;
    pending = remaining;
  } while (pending > 0);
  return true;
}

async function exchangeTraining(ask, link, isCurrent) {
  const result = { ok: false, stored: 0, sessions: [] };
  if (!link || typeof ask !== "function" || !isCurrent()) return result;
  const scope = () => ({ requestId: trainingRequestId(), ...link });
  const current = () => isCurrent() && sameTrainingPeer(link);
  const send = confirmedSender(ask, current);

  let ok = recoverTrainingCleanup();
  if (!await receivePlans(scope, send, current, result)) ok = false;

  if (!current()) return result;
  const executions = trainingExecutions();
  if (!executions.ok || executions.unreadable) ok = false;
  for (const execution of executions.items) {
    if (!execution.end) continue;
    if (!current()) return result;
    const prepared = prepareTrainingResult(execution);
    if (!prepared) { ok = false; continue; }
    const state = retainedTrainingDelivery(prepared);
    if (state !== "absent") {
      if (state !== "verified") ok = false;
      continue;
    }
    const accepted = (await correlatedResult(prepared, link, send)) === "confirmed";
    const removed = accepted && confirmTrainingCleanup(prepared);
    if (!removed) ok = false;
    result.sessions.push({ executionId: execution.executionId, confirmed: accepted, removed });
  }
  return { ...result, ok: ok && current() };
}
