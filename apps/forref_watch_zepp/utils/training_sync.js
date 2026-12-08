import { trainingHash } from "./training_session.js";
import {
  removeTrainingExecution,
  saveTrainingPlan,
  trainingExecutions,
  trainingLink,
  trainingRequestId,
  trainingTrack,
} from "./training_store.js";
import { TRAINING_PULL, TRAINING_RESULT, TRAINING_STORED } from "./training_wire.js";

function withTrack(execution) {
  const track = trainingTrack(execution.executionId);
  if (!track || !track.points.length) return execution;
  return Object.assign({}, execution, { track: track.points });
}

function confirmed(execution, reply) {
  return !!(reply && reply.ok === true && reply.synced === true &&
    reply.executionId === execution.executionId &&
    reply.planHash === execution.planHash &&
    (reply.disposition === "received" || reply.disposition === "duplicate"));
}

export function syncTraining(ask) {
  const link = trainingLink();
  if (!link || typeof ask !== "function") return Promise.resolve({ ok: false, sessions: [] });
  const scope = () => ({
    requestId: trainingRequestId(),
    associationId: link.associationId,
    phoneInstallationId: link.phoneInstallationId,
    watchInstallationId: link.watchInstallationId,
  });
  return Promise.resolve()
    .then(() => ask(TRAINING_PULL, scope()))
    .then((pulled) => {
      const accepted = !!(pulled && pulled.ok);
      const plans = accepted && Array.isArray(pulled.plans) ? pulled.plans : [];
      const hashes = pulled && Array.isArray(pulled.hashes) ? pulled.hashes : [];
      let stored = accepted && plans.length === hashes.length;
      let chain = Promise.resolve();
      plans.forEach((plan, index) => {
        chain = chain.then(() => {
          const saved = saveTrainingPlan(plan);
          if (!saved || trainingHash(saved) !== hashes[index]) {
            stored = false;
            return null;
          }
          return ask(TRAINING_STORED, {
            ...scope(),
            planId: saved.planId,
            revision: saved.revision,
            planHash: hashes[index],
          }).then((reply) => {
            if (!reply || reply.ok !== true) stored = false;
          });
        });
      });
      return chain.then(() => stored);
    })
    .then((plansStored) => {
      const finished = (trainingExecutions().items || []).filter((item) => item.end);
      const sessions = [];
      let removedAll = true;
      let chain = Promise.resolve();
      finished.forEach((execution) => {
        chain = chain.then(() => ask(TRAINING_RESULT, { ...scope(), execution: withTrack(execution) }).then((reply) => {
          const accepted = confirmed(execution, reply);
          const removed = accepted && removeTrainingExecution(execution.executionId);
          if (!removed) removedAll = false;
          sessions.push({
            executionId: execution.executionId,
            planName: execution.planName,
            reason: execution.end && execution.end.reason,
            removed: removed,
          });
        }));
      });
      return chain.then(() => ({ ok: plansStored && removedAll, sessions: sessions }));
    })
    .catch(() => ({ ok: false, sessions: [] }));
}
