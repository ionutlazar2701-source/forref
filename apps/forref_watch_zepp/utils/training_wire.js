export const warmupName = id => "forref_match_warmup." + id + ".json";
export const TRAINING_PULL = "WATCH_TRANSPORT_TRAINING_PULL_V1";
export const TRAINING_STORED = "WATCH_TRANSPORT_TRAINING_STORED_V1";
export const TRAINING_RESULT = "WATCH_TRANSPORT_TRAINING_RESULT_V1";

const operation = {
  WATCH_SNAPSHOT_V1: "watch.snapshot",
  [TRAINING_PULL]: "training.plan.pull",
  [TRAINING_STORED]: "training.plan.stored",
  [TRAINING_RESULT]: "training.result.push",
};

export function trainingOperation(method) {
  return operation[method] || "";
}
