// HW-004 diagnostic. One volatile trace for a user-selected Verify connection.
// Payloads, IDs, paths, descriptors and exception messages are never logged.
const replyCodes = new Set([
  "expired", "cancelled", "canceled", "superseded", "session-expired", "session-cancelled",
  "timeout", "transport", "connection-refused", "association", "association-mismatch",
  "association-revoked", "association-storage", "visual-response", "http-refusal",
  "operation", "message", "protocol-version", "visual-binding", "replace-required",
  "storage", "identity", "session", "candidate", "watch-mismatch", "not-pending", "not-approved", "no-session",
]);

export function diagnosticReplyReason(reason) {
  return replyCodes.has(reason) ? reason : "peer-refusal";
}

export function diagnosticPairState(state) {
  if (!state) return "installation";
  if (!state.ok) return state.evidence === "unreadable" ? "unreadable" : "conflict";
  return state.pending ? "pending" : state.paired ? "paired" : state.revoked ? "revoked" : "absent";
}

export function diagnosticValueType(value) {
  if (value === null) return "null";
  if (value instanceof ArrayBuffer) return "array-buffer";
  if (ArrayBuffer.isView(value)) return "typed-view";
  return typeof value === "object" ? "other" : typeof value;
}

export function diagnosticNumber(value) {
  return Number.isSafeInteger(value) ? value : diagnosticValueType(value);
}

export function diagnosticDescriptor(value) {
  const type = diagnosticValueType(value);
  return {
    type: type === "other" ? Array.isArray(value) ? "array" : "object" : type,
    valid: Number.isInteger(value) && value >= 0,
    error: Number.isSafeInteger(value) && value < 0 ? value : "-",
  };
}

export function createVpcDiagnostic(log = (line) => console.log(line)) {
  const outcome = { passed: "-", failed: "-", reason: "-", requested: null, written: null, final: "-", open: null };
  return {
    step(stage, status, reason, detail = {}) {
      if (stage === "D08") outcome.open = { ...detail };
      if (stage === "D09") {
        if (Number.isSafeInteger(detail.requested) && detail.requested >= 0) outcome.requested = detail.requested;
        if (Number.isSafeInteger(detail.written)) outcome.written = detail.written;
      }
      if ((stage === "D13" || stage === "D14") && detail.state) outcome.final = detail.state;
      if (outcome.failed === "-" && status === "ok") outcome.passed = stage;
      if (outcome.failed === "-" && status === "fail") {
        outcome.failed = stage;
        outcome.reason = reason;
      }
      try {
        const fields = Object.keys(detail).map((key) => key + "=" + detail[key]);
        log(["FORREF_VPC_DIAG", stage, status, reason, ...fields].join(" "));
      } catch (_) {
        // Telemetry must not stop or change an association attempt.
      }
    },
    summary() { return { ...outcome }; },
  };
}

// Observe the exact native calls already made by the existing append helper.
// Return the original values and rethrow original exceptions, unchanged.
export function observeVpcAppend(fs, trace, prefix, appended) {
  let readType = "-";
  const expected = prefix + appended;
  let exactness = { prefix: "-", expectedLength: expected.length, length: "-", exact: "-" };
  return {
    O_WRONLY: fs.O_WRONLY, O_CREAT: fs.O_CREAT, O_APPEND: fs.O_APPEND,
    openSync(args) {
      const flags = {
        flag: diagnosticNumber(args.flag),
        wr: diagnosticNumber(fs.O_WRONLY), create: diagnosticNumber(fs.O_CREAT), append: diagnosticNumber(fs.O_APPEND),
      };
      trace.step("D08", "begin", "open", flags);
      try {
        const value = fs.openSync(args);
        const descriptor = diagnosticDescriptor(value);
        trace.step("D08", descriptor.valid ? "ok" : "fail", descriptor.valid ? "descriptor-valid" : "descriptor-invalid",
          { ...flags, ...descriptor });
        return value;
      } catch (error) {
        trace.step("D08", "fail", "open-exception", { ...flags, type: "exception", error: "-" });
        throw error;
      }
    },
    writeSync(args) {
      const requested = args.options.length;
      trace.step("D09", "begin", "write", { requested });
      try {
        const value = fs.writeSync(args);
        const ok = value === requested;
        trace.step("D09", ok ? "ok" : "fail", ok ? "write-complete" : "write-count",
          { requested, written: Number.isSafeInteger(value) ? value : "-", type: diagnosticValueType(value) });
        return value;
      } catch (error) {
        trace.step("D09", "fail", "write-exception", { requested });
        throw error;
      }
    },
    closeSync(args) {
      trace.step("D10", "begin", "close");
      try {
        const value = fs.closeSync(args);
        trace.step("D10", value === 0 ? "ok" : "fail", value === 0 ? "close-complete" : "close-result",
          { result: Number.isSafeInteger(value) ? value : "-", type: diagnosticValueType(value) });
        return value;
      } catch (error) {
        trace.step("D10", "fail", "close-exception");
        throw error;
      }
    },
    readFileSync(args) {
      try {
        const raw = observeVpcRead(fs, args, trace, "append-read");
        readType = diagnosticValueType(raw);
        if (typeof raw === "string") {
          exactness = { prefix: raw.startsWith(prefix), expectedLength: expected.length, length: raw.length, exact: raw === expected };
        }
        return raw;
      } catch (error) {
        readType = "exception";
        throw error;
      }
    },
    readType() { return readType; },
    exactness() { return exactness; },
  };
}

export function observeVpcRead(fs, args, trace, source) {
  trace.step("D11", "begin", source);
  try {
    const raw = fs.readFileSync(args);
    const type = diagnosticValueType(raw);
    // VPC canonical evidence is ASCII. Only typed byte containers expose native byte lengths.
    const length = type === "array-buffer" || type === "typed-view" ? raw.byteLength :
      type === "string" ? raw.length : "-";
    trace.step("D11", "info", source, { type, length });
    return raw;
  } catch (error) {
    trace.step("D11", "info", "read-exception", { source });
    throw error;
  }
}
