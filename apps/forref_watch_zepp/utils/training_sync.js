import { trainingHash } from "./training_session.js";
import {
  saveTrainingPlan,
  trainingExecutions,
  trainingLink,
  trainingRequestId,
} from "./training_store.js";
import { TRAINING_PULL, TRAINING_RESULT, TRAINING_STORED } from "./training_wire.js";

export function syncTraining(ask) {
  const link = trainingLink();
  if (!link || typeof ask !== "function") return Promise.resolve(false);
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
      let chain = Promise.resolve(true);
      finished.forEach((execution) => {
        chain = chain.then((ok) => ask(TRAINING_RESULT, { ...scope(), execution: execution }).then((reply) => ok && !!(reply && reply.ok)));
      });
      return chain.then((synced) => plansStored && synced);
    })
    .catch(() => false);
}
