import { diagnosticDescriptor, diagnosticNumber, diagnosticValueType } from "./vpc_diagnostic.js";

const cases = [
  ["1", "data://", "O_WRONLY", true],
  ["2", "", "O_WRONLY", true],
  ["3", "data://", "O_RDWR", true],
  ["4", "", "O_RDWR", true],
  ["5", "data://", "O_RDWR", false],
  ["6", "", "O_RDWR", false],
];
const seed = "BASE\n";
const frame = "ADD\n";
let runNumber = 0;

function presence(fs, path) {
  try {
    const stat = fs.statSync({ path });
    return stat === undefined ? "absent" : stat && Number.isSafeInteger(stat.size) && stat.size >= 0 ? "present" : "unknown";
  } catch (error) {
    return error?.code === "ENOENT" || /^ENOENT\b/.test(error?.message ?? "") ? "absent" : "unknown";
  }
}

function read(fs, path) {
  try {
    const raw = fs.readFileSync({ path, options: { encoding: "utf8" } });
    return { type: diagnosticValueType(raw), text: typeof raw === "string" ? raw : null };
  } catch (_) {
    return { type: "exception", text: null };
  }
}

function measure(fs, path, flag, existing) {
  const result = {
    stage: "scratch-not-absent", openType: "-", error: "-", descriptor: false, requested: "-", written: "-",
    close: "-", read: "-", prefix: "-", exact: "-", cleanup: "-",
  };
  if (presence(fs, path) !== "absent") return result;
  try {
    const prefix = existing ? seed : "";
    if (existing) {
      try {
        fs.writeFileSync({ path, data: seed, options: { encoding: "utf8" } });
      } catch (_) {
        result.stage = "seed-exception";
        return result;
      }
      const prior = read(fs, path);
      if (prior.text !== seed) {
        result.stage = "seed-read-back";
        result.read = prior.type;
        return result;
      }
    }

    let fd;
    try {
      fd = fs.openSync({ path, flag });
    } catch (_) {
      result.stage = "open-exception";
      result.openType = "exception";
      return result;
    }
    const descriptor = diagnosticDescriptor(fd);
    result.openType = descriptor.type;
    result.error = descriptor.error;
    result.descriptor = descriptor.valid;
    if (!descriptor.valid) {
      result.stage = "descriptor-invalid";
      return result;
    }

    result.stage = "pass";
    const buffer = new Uint8Array([65, 68, 68, 10]).buffer;
    result.requested = buffer.byteLength;
    try {
      const written = fs.writeSync({ fd, buffer, options: { offset: 0, length: buffer.byteLength, position: null } });
      result.written = diagnosticNumber(written);
      if (written !== buffer.byteLength) result.stage = "write-count";
    } catch (_) {
      result.stage = "write-exception";
    } finally {
      try {
        result.close = diagnosticNumber(fs.closeSync({ fd }));
      } catch (_) {
        result.close = "exception";
      }
    }
    if (result.stage === "pass" && result.close !== 0) result.stage = "close";
    const back = read(fs, path);
    result.read = back.type;
    result.prefix = back.text !== null && back.text.startsWith(prefix);
    result.exact = back.text === prefix + frame;
    if (result.stage === "pass" && !result.exact) result.stage = "read-back";
    return result;
  } finally {
    if (result.descriptor && result.close !== 0) {
      result.cleanup = "close-uncertain";
    } else {
      const state = presence(fs, path);
      result.cleanup = state;
      if (state === "present") {
        try {
          const code = fs.rmSync({ path });
          result.cleanup = presence(fs, path) === "absent" ? "removed" : diagnosticNumber(code);
        } catch (_) {
          result.cleanup = "exception";
        }
      }
    }
  }
}

// No retained filename or path can be supplied. The matrix runs only after a
// user action, using at most ten short, unique, disposable scratch files.
export function runVpcFsQualification(fs, log = (line) => console.log(line)) {
  const stem = "forref_hw004_r2_scratch_" + Date.now().toString(36) + "_" + (++runNumber);
  return cases.map(([id, scheme, access, append]) => {
    const keys = [access, "O_CREAT", ...(append ? ["O_APPEND"] : [])];
    const values = keys.map((key) => fs[key]);
    const flag = values.every((value) => Number.isSafeInteger(value) && value > 0) && new Set(values).size === values.length
      ? values.reduce((mask, value) => mask | value, 0) : null;
    const base = scheme + stem + "_" + id;
    const row = {
      id, pathKind: scheme || "relative", mode: access, append,
      bits: values.map(diagnosticNumber), flag,
      create: flag === null ? null : measure(fs, base + "_new.tmp", flag, false),
      existing: flag === null || !append ? null : measure(fs, base + "_existing.tmp", flag, true),
    };
    try { log("FORREF_FS_PROBE " + JSON.stringify(row)); } catch (_) { /* diagnostic sink only */ }
    return row;
  });
}
