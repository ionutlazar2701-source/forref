import { diagnosticValueType } from "./vpc_diagnostic.js";

// FES-01 only. These names are the complete writable sandbox scope.
const RECORD = "data://forref_fes001_record.json";
const ABSENT = "data://forref_fes001_absent.json";
const LONG = '{"schema":"forref.fes-file-record.v1","probe":"long","payload":"ABCDEFGHIJKLMNOPQRSTUVWXYZ23456789"}';
const SHORT = '{"schema":"forref.fes-file-record.v1","probe":"short"}';
const INVALID = "{";
const BODIES = { long: LONG, short: SHORT, invalid: INVALID };

function missing(error) {
  return error?.code === "ENOENT" || /ENOENT|No such file|not found/.test(String(error?.message || error));
}

function inspect(fs, path) {
  const observed = { stat: "unreadable", size: "-", read: "exception", text: null };
  try {
    const value = fs.statSync({ path });
    if (value === undefined) observed.stat = "absent";
    else if (value && Number.isSafeInteger(value.size) && value.size >= 0) {
      observed.stat = "present";
      observed.size = value.size;
    }
  } catch (error) {
    observed.stat = missing(error) ? "absent" : "unreadable";
  }
  try {
    const raw = fs.readFileSync({ path, options: { encoding: "utf8" } });
    if (typeof raw === "string") {
      observed.read = "string";
      observed.text = raw;
    } else observed.read = raw == null ? "absent" : diagnosticValueType(raw);
  } catch (error) {
    observed.read = missing(error) ? "absent" : "exception";
  }
  return observed;
}

function result(classification, extra) {
  return {
    classification, bytes: "-", stat: "-", equal: false, trailing: "-", writeReturn: "-", ...extra,
  };
}

function classify(observed, expected) {
  if (observed.stat === "absent" && (observed.read === "absent" || observed.text == null)) {
    return result("missing", { bytes: 0, stat: 0 });
  }
  if (typeof observed.text !== "string" || observed.stat !== "present") return result("unreadable", { stat: observed.size });
  let parsed = true;
  try { JSON.parse(observed.text); } catch (_) { parsed = false; }
  const trailing = observed.size !== observed.text.length;
  const equal = expected != null && observed.text === expected && !trailing;
  const classification = trailing ? "trailing" : equal && expected === LONG ? "exact-long"
    : equal && expected === SHORT ? "exact-short" : parsed ? "mismatch" : "malformed";
  return result(classification, { bytes: observed.text.length, stat: observed.size, equal, trailing });
}

function replace(fs, body) {
  let writeReturn;
  try {
    writeReturn = diagnosticValueType(fs.writeFileSync({ path: RECORD, data: body, options: { encoding: "utf8" } }));
  } catch (_) {
    return result("write-failed", { writeReturn: "exception" });
  }
  return { ...classify(inspect(fs, RECORD), body), writeReturn };
}

// No caller-supplied path exists. READ and MISSING perform no write.
export function runFesFileCheck(fs, action) {
  if (action === "missing") return classify(inspect(fs, ABSENT), null);
  if (Object.prototype.hasOwnProperty.call(BODIES, action)) return replace(fs, BODIES[action]);
  if (action === "read") {
    const observed = inspect(fs, RECORD);
    const expected = observed.text === LONG ? LONG : observed.text === SHORT ? SHORT : null;
    return classify(observed, expected);
  }
  return result("refused");
}
