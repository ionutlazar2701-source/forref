import { forgetWarmup, readWarmup, storeWarmup } from "./match_warmup.js";
import { parseTrainingPlan, trainingHash } from "./training_session.js";
import {
  confirmTrainingCleanup, prepareTrainingResult, retireWarmupCopy, recoverTrainingCleanup, retainOfferedTrainingPlan,
  retainedTrainingDelivery, retainTrainingDelivery,
  trainingExecutions, trainingLink, trainingRequestId,
} from "./training_store.js";
import { TRAINING_PULL, TRAINING_RESULT, TRAINING_STORED } from "./training_wire.js";

// Zepp bundles every page separately. Keep the Train store and plan parser
// outside the match screen. Neither hook performs I/O until invoked.
export const matchWarmup = { read: readWarmup, sync: syncMatchWarmup };

export async function syncTraining(ask, isCurrent = () => true, matches = []) {
  const link = trainingLink();
  return exchangeTraining(ask, link, isCurrent, matches);
}

export async function syncTrainingResult(execution, ask, link, isCurrent) {
  if (execution?.warmup) return "uncertain";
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

// Both the match page and Home Sync use this after the phone has accepted
// the journal. A plain Train receipt cannot acknowledge a match warm-up.
export async function syncMatchWarmup(match, { request, association, isCurrent }, transfer) {
  function absent() {
    if (transfer) transfer.warmup = "absent";
    return true;
  }
  const saved = readWarmup(match.matchId, match);
  if (!saved) return false;
  if (saved.absent) return absent();
  const link = association();
  const current = () => isCurrent() && sameTrainingPeer(link) &&
    link.phoneInstallationId === match.phoneInstallationId && link.watchInstallationId === match.watchInstallationId;
  if (!current() || !recoverTrainingCleanup()) return false;
  const sessions = trainingExecutions();
  if (!sessions.ok || sessions.unreadable) return false;
  const items = sessions.items.filter(item => item.warmup?.matchId === match.matchId);
  if (items.length === 0) return absent();
  const [item] = items;
  if (items.length !== 1 || !item.end || item.planHash !== saved.planHash ||
      item.warmup.phoneInstallationId !== link.phoneInstallationId ||
      item.warmup.watchInstallationId !== link.watchInstallationId) return false;
  const prepared = prepareTrainingResult(item);
  if (!prepared) return false;
  const send = confirmedSender((method, params) => request({ method, params }), current);
  const answer = await correlatedResult(prepared, link, send);
  if (answer !== "confirmed" || !current()) return false;
  if (transfer) transfer.warmup = "received";
  return confirmTrainingCleanup(prepared);
}

async function correlatedResult(prepared, link, send) {
  const { warmup, ...execution } = prepared.payload;
  const params = { requestId: trainingRequestId(), ...link, execution };
  if (warmup) params.warmupMatchId = warmup.matchId;
  const reply = await send(TRAINING_RESULT, params);
  if (reply?.ok === true && reply.synced === true && reply.requestId === params.requestId &&
      reply.warmupMatchId === params.warmupMatchId && reply.executionId === execution.executionId && reply.planHash === execution.planHash &&
      (reply.disposition === "received" || reply.disposition === "duplicate")) return "confirmed";
  // Mobile's v1 conflict refusal has no echoed request ID. Storage and
  // transport errors can leave a completed phone write with no receipt.
  return reply?.ok === false && reply.reason === "conflict" &&
    (reply.requestId === undefined || reply.requestId === params.requestId) ? "refused" : "uncertain";
}

async function receiveWarmups(query, pull, scope, send, current, assigned, recorded) {
  // Older phones don't implement the manifest. Omission never revokes a plan.
  if (!query.warmupMatches || pull.warmups === undefined) return true;
  if (pull.requestId !== query.requestId || !pull.warmups ||
      Object.keys(pull.warmups).length !== query.warmupMatches.length) return false;
  for (const id of query.warmupMatches) {
    if (!current()) return false;
    const hash = pull.warmups[id];
    const saved = readWarmup(id, query);
    if (!saved || (recorded.has(id) && saved.planHash !== hash)) return false;
    if (hash === null) {
      if (!saved.absent && !forgetWarmup(id, query)) return false;
      continue;
    }
    if (typeof hash !== "string" || !/^[0-9a-f]{64}$/.test(hash)) return false;
    let plan = saved.plan;
    if (saved.planHash !== hash) {
      const request = { ...scope(), warmupMatchId: id, planHash: hash };
      const reply = await send(TRAINING_PULL, request);
      if (!current() || reply?.ok !== true || reply.requestId !== request.requestId ||
          reply.warmupMatchId !== id || reply.planHash !== hash) return false;
      if (!Array.isArray(reply.plans) || reply.plans.length !== 1) return false;
      plan = parseTrainingPlan(reply.plans[0]);
      if (!plan || !storeWarmup(id, query, plan, hash)) return false;
    }
    if (!retireWarmupCopy(plan, hash)) return false;
    assigned.add(hash);
  }
  return true;
}

// Only acknowledged plans leave the phone queue. A failed batch must
// remain retryable without repeatedly requesting the same entries.
async function receivePlans(scope, send, current, result, matches, recorded) {
  const assigned = new Set();
  let offset = 0;
  let pending = Infinity;
  do {
    const query = scope();
    if (offset < matches.length) query.warmupMatches = matches.slice(offset, offset + 32);
    const pull = await send(TRAINING_PULL, query);
    // Earlier v1 phones omitted correlation on plan replies. Never accept a
    // mismatched echo or downgrade a correlated pull to an unscoped receipt.
    const legacy = pull?.requestId === undefined;
    const valid = pull?.ok === true && (legacy || pull.requestId === query.requestId) &&
      Array.isArray(pull.plans) && Array.isArray(pull.hashes) &&
      pull.plans.length === pull.hashes.length;
    if (!valid) return false;
    if (!legacy && pull.inventory === 1) {
      result.inventory = true;
      result.preferences = pull.preferences || null;
    }
    if (!await receiveWarmups(query, pull, scope, send, current, assigned, recorded)) return false;
    offset += 32;
    const remaining = pull.remaining ?? 0;
    if (!Number.isSafeInteger(remaining) || remaining < 0 || (remaining && !pull.plans.length) ||
        remaining + pull.plans.length > pending) return false;
    // Fetch all match assignments before acknowledging any queued Train
    // copies, including those prepared by the previous phone release.
    if (offset < matches.length && pull.warmups !== undefined) continue;
    offset = matches.length;
    let ok = true;
    for (const [index, value] of pull.plans.entries()) {
      if (!current()) return false;
      const plan = parseTrainingPlan(value);
      const planHash = pull.hashes[index];
      if (!plan || trainingHash(plan) !== planHash) { ok = false; continue; }
      if (!assigned.has(planHash) && !retainOfferedTrainingPlan(plan, planHash)) { ok = false; continue; }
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

async function exchangeTraining(ask, link, isCurrent, matches) {
  const result = { ok: false, stored: 0, sessions: [] };
  if (!link || typeof ask !== "function" || !isCurrent()) return result;
  const scope = () => ({ requestId: trainingRequestId(), ...link });
  const current = () => isCurrent() && sameTrainingPeer(link);
  const send = confirmedSender(ask, current);

  let ok = recoverTrainingCleanup();
  const executions = trainingExecutions();
  if (!executions.ok || executions.unreadable) ok = false;
  const recorded = new Set(executions.items.filter(item => item.warmup).map(item => item.warmup.matchId));
  if (!await receivePlans(scope, send, current, result, ok ? matches : [], recorded)) ok = false;

  if (!current()) return result;
  for (const execution of executions.items) {
    if (!execution.end || execution.warmup) continue;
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
