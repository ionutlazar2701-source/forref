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

// ZML fragments large watch messages into ~3.5 kB frames. Budget extra
// time only for the outbound sensor data, without serializing the result
// again. The bridge deadline, ACK rules and retry count stay unchanged.
export function trainingTransferTimeout(message, base) {
  if (message?.method !== TRAINING_RESULT) return base;
  const item = message.params?.execution;
  if (!item) return base;
  const sensorBytes = (item.track?.length || 0) * 32 +
    (item.pulseV1?.length || 0) + (item.motionV1?.length || 0);
  const extra = Math.floor(sensorBytes / 3500) * 1000;
  return Math.max(base, Math.min(60000, base + extra));
}
