// Isolated diagnostic metadata. No crypto module, keys, or device identifiers.
export const MARKER_SLOT = "hw002.r2.attempt.v1";
export const STEPS = Object.freeze([
  "api", "aes-create", "aes-key", "hmac-create", "hmac-compute",
  "puf-wrap", "puf-hmac-create", "puf-hmac-compute",
]);

const DISPOSITIONS = ["SUPPORTED", "UNSUPPORTED", "UNVERIFIED"];
const CODES = [
  "OK", "NO-API", "NO-ALG", "NO-METHOD", "RETURN", "BLOCKED",
  "THROW", "SHAPE", "SIZE", "LENGTH", "KAT", "UNCHANGED",
];
const type = "(?:AB|U8|VIEW|ARR|OBJ|NUM|STR|BOOL|FN|NULL|UNDEF|OTHER)";
const detailFormat = new RegExp(
  `^(?:|TYPE|RANGE|REF|OTHER|C:[YN] A:[YN] H:[YN] P:[YN]|` +
  `${type}(?::n?(?:\\d{1,5}|${type}))?(?: L:(?:\\d{1,5}|${type}))?(?: M:[YN])?)$`,
);

function safeResult(value) {
  if (!DISPOSITIONS.includes(value?.status) || !CODES.includes(value?.code) ||
      typeof value?.detail !== "string" || value.detail.length > 40 ||
      /[\r\n]/.test(value.detail) || !detailFormat.test(value.detail)) {
    return { status: "UNVERIFIED", code: "RETURN", detail: "OTHER" };
  }
  return { status: value.status, code: value.code, detail: value.detail };
}

function encode(step, attempt, result) {
  return JSON.stringify({ schema: 1, step, attempt, result });
}

function decode(raw) {
  if (raw === undefined) return { state: "empty" };
  if (typeof raw !== "string" || raw.length > 256) return { state: "uncertain" };
  try {
    const value = JSON.parse(raw);
    if (!STEPS.includes(value.step) || !Number.isSafeInteger(value.attempt) || value.attempt < 1) {
      return { state: "uncertain" };
    }
    const result = value.result === null ? null : safeResult(value.result);
    if (raw !== encode(value.step, value.attempt, result)) return { state: "uncertain" };
    return { state: result === null ? "interrupted" : "recorded",
      step: value.step, attempt: value.attempt, result };
  } catch {
    return { state: "uncertain" };
  }
}

export function readAttempt(openStorage) {
  try {
    return decode(openStorage().getItem(MARKER_SLOT));
  } catch {
    return { state: "uncertain" };
  }
}

export function createRunner(openStorage, operations) {
  let busy = false;
  let locked = false;
  const put = (raw) => {
    try {
      openStorage().setItem(MARKER_SLOT, raw);
      return openStorage().getItem(MARKER_SLOT) === raw;
    } catch {
      return false;
    }
  };
  return {
    dispose() {
      operations = undefined;
    },
    run(step) {
      if (busy) return "BUSY";
      if (locked) return "LOCKED";
      if (!operations) return "CLOSED";
      if (!STEPS.includes(step)) return "UNKNOWN";
      busy = true;
      try {
        const previous = readAttempt(openStorage);
        const attempt = (previous.attempt ?? 0) + 1;
        if (previous.state === "uncertain" || !Number.isSafeInteger(attempt) ||
            !put(encode(step, attempt, null))) {
          locked = true;
          return "ARM-UNVERIFIED";
        }
        let result;
        try {
          result = safeResult(operations[step]());
        } catch {
          result = { status: "UNVERIFIED", code: "THROW", detail: "OTHER" };
        }
        if (!put(encode(step, attempt, result))) {
          locked = true;
          return "SAVE-UNVERIFIED";
        }
        return "RECORDED";
      } finally {
        busy = false;
      }
    },
  };
}
