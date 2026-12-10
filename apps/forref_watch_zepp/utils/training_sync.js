import { parseTrainingPlan, trainingHash } from "./training_session.js";
import {
  confirmTrainingCleanup, prepareTrainingResult, recoverTrainingCleanup, retainOfferedTrainingPlan,
  trainingExecutions, trainingLink, trainingRequestId,
} from "./training_store.js";
import { TRAINING_PULL, TRAINING_RESULT, TRAINING_STORED } from "./training_wire.js";

export async function syncTraining(ask, isCurrent = () => true) {
  const link = trainingLink();
  const result = { ok: false, stored: 0, sessions: [] };
  if (!link || typeof ask !== "function" || !isCurrent()) return result;
  const scope = () => ({ requestId: trainingRequestId(), ...link });
  const current = () => {
    const peer = trainingLink();
    return isCurrent() && peer?.associationId === link.associationId &&
      peer.phoneInstallationId === link.phoneInstallationId && peer.watchInstallationId === link.watchInstallationId;
  };
  const send = async (method, params) => {
    if (!current()) return null;
    try {
      const reply = await ask(method, params);
      return current() ? reply : null;
    } catch { return null; }
  };

  let ok = recoverTrainingCleanup();
  const pull = await send(TRAINING_PULL, scope());
  const valid = pull?.ok === true && Array.isArray(pull.plans) && Array.isArray(pull.hashes) &&
    pull.plans.length === pull.hashes.length;
  if (!valid) ok = false;
  for (const [index, value] of (valid ? pull.plans : []).entries()) {
    if (!current()) return result;
    const plan = parseTrainingPlan(value);
    const planHash = pull.hashes[index];
    if (!plan || trainingHash(plan) !== planHash) { ok = false; continue; }
    if (!retainOfferedTrainingPlan(plan, planHash)) { ok = false; continue; }
    const reply = await send(TRAINING_STORED, {
      ...scope(), planId: plan.planId, revision: plan.revision, planHash,
    });
    if (reply?.ok === true && reply.stored === true && reply.planId === plan.planId && reply.revision === plan.revision) {
      result.stored++;
    } else ok = false;
  }

  if (!current()) return result;
  const executions = trainingExecutions();
  if (!executions.ok || executions.unreadable) ok = false;
  for (const execution of executions.items) {
    if (!execution.end) continue;
    if (!current()) return result;
    const prepared = prepareTrainingResult(execution);
    if (!prepared) { ok = false; continue; }
    const params = { ...scope(), execution: prepared.payload };
    const reply = await send(TRAINING_RESULT, params);
    const accepted = reply?.ok === true && reply.synced === true &&
      reply.requestId === params.requestId && reply.executionId === execution.executionId &&
      reply.planHash === execution.planHash &&
      (reply.disposition === "received" || reply.disposition === "duplicate");
    const removed = accepted && confirmTrainingCleanup(prepared);
    if (!removed) ok = false;
    result.sessions.push({ executionId: execution.executionId, confirmed: accepted, removed });
  }
  return { ...result, ok: ok && current() };
}
