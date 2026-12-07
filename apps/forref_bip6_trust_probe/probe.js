// All byte strings below are public fixtures, never credentials.
export const SUPPORTED = "SUPPORTED";
export const UNSUPPORTED = "UNSUPPORTED";
export const UNVERIFIED = "UNVERIFIED";
export const QR_FIXTURE =
  "FORREF-TRUST-PROBE-V1:PUBLIC-ONLY:0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";

const ascii = (text) => Uint8Array.from(text, (c) => c.charCodeAt(0));
const hex = (bytes) => Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
const fixtureKey = () => Uint8Array.from({ length: 32 }, (_, i) => i);
const fixtureMessage = () => ascii("FORREF public PUF test");
const fixtureMac = "a8217d511e0d7edc20cc83d0a7dfb622298e5cdd8120580f1cbe98ecfd36611d";

function available(fn) {
  return typeof fn === "function";
}

function test(execute) {
  try {
    return execute() === true ? SUPPORTED : UNVERIFIED;
  } catch {
    return UNVERIFIED;
  }
}

export function entropyStatus(level) {
  // Only runtime API_LEVEL, never osVersion. Do not import an API 5 symbol
  // into a build that must load on API 4.x.
  const parsed = typeof level === "string" && /^(\d+)\.\d+(?:\.\d+)?$/.exec(level);
  return parsed && Number(parsed[1]) < 5 ? UNSUPPORTED : UNVERIFIED;
}

const report = (status, code, detail = "") => ({ status, code, detail });
const ok = (detail) => report(SUPPORTED, "OK", detail);
const unavailable = (code) => report(UNSUPPORTED, code);
const unverified = (code, detail) => report(UNVERIFIED, code, detail);

function exception(error) {
  // Never read a native exception's message, name, stack, or thrown value.
  return unverified("THROW", error instanceof TypeError ? "TYPE"
    : error instanceof RangeError ? "RANGE"
      : error instanceof ReferenceError ? "REF" : "OTHER");
}

function kind(value) {
  if (value === null) return "NULL";
  if (value === undefined) return "UNDEF";
  if (value instanceof ArrayBuffer) return "AB";
  if (value instanceof Uint8Array) return "U8";
  if (ArrayBuffer.isView(value)) return "VIEW";
  if (Array.isArray(value)) return "ARR";
  return { object: "OBJ", number: "NUM", string: "STR", boolean: "BOOL",
    function: "FN" }[typeof value] || "OTHER";
}

function shape(value) {
  const type = kind(value);
  if (type === "AB" || type === "U8" || type === "VIEW") return `${type}:${lengthField(value.byteLength)}`;
  if (type === "ARR") return `ARR:n${lengthField(value.length)}`;
  return type;
}

// Only report length metadata, never serialized runtime objects or byte contents.
const lengthField = (n) => Number.isInteger(n) && n >= 0 && n <= 65535 ? n : kind(n);
const algorithm = (value) => typeof value === "number" || typeof value === "string";

function createInstance(crypto, name, options) {
  try {
    if (!available(crypto?.createCrypto)) return { result: unavailable("NO-API") };
    const id = crypto.alg?.[name];
    if (!algorithm(id)) return { result: unavailable("NO-ALG") };
    const instance = crypto.createCrypto(id, options);
    if (kind(instance) !== "OBJ") return { result: unverified("RETURN", kind(instance)) };
    return { instance, result: ok("OBJ") };
  } catch (error) {
    return { result: exception(error) };
  }
}

function aesKey(creation) {
  if (!creation.instance) return unverified("BLOCKED");
  try {
    if (!available(creation.instance.createChiper)) return unavailable("NO-METHOD");
    const output = creation.instance.createChiper();
    if (kind(output) !== "OBJ") return unverified("RETURN", kind(output));
    const key = output.private_key;
    const type = kind(key);
    const detail = `${shape(key)} L:${lengthField(output.private_key_length)}`;
    // Drop generated material. Shape success is not a secure-entropy claim.
    if (type === "AB" || type === "U8") {
      const view = type === "AB" ? new Uint8Array(key) : key;
      const size = view.byteLength;
      view.fill(0);
      if (type === "AB" && size === 16) {
        return typeof output.private_key_length === "number" ? ok(detail) : unverified("LENGTH", detail);
      }
    }
    return unverified(type === "AB" ? "SIZE" : "SHAPE", detail);
  } catch (error) {
    return exception(error);
  }
}

function digestAnswer(creation, message, expected) {
  if (!creation.instance) return unverified("BLOCKED");
  try {
    if (!available(creation.instance.encrypt)) return unavailable("NO-METHOD");
    const output = creation.instance.encrypt(message);
    if (kind(output) !== "OBJ") return unverified("RETURN", kind(output));
    const data = output.md_content;
    const type = kind(data);
    const view = type === "AB" ? new Uint8Array(data) : type === "U8" ? data : null;
    const match = view?.byteLength === 32 && hex(view) === expected;
    const detail = `${shape(data)} L:${lengthField(output.length)} M:${match ? "Y" : "N"}`;
    if (type !== "AB") return unverified("SHAPE", detail);
    if (view.byteLength !== 32) return unverified("SIZE", detail);
    if (output.length !== 32) return unverified("LENGTH", detail);
    return match ? ok(detail) : unverified("KAT", detail);
  } catch (error) {
    return exception(error);
  }
}

function wrappedFixture(crypto) {
  try {
    if (!available(crypto?.encryptKey)) return { result: unavailable("NO-API") };
    const output = crypto.encryptKey(fixtureKey());
    const detail = shape(output);
    if (kind(output) !== "AB") {
      return { result: unverified(output == null ? "RETURN" : "SHAPE", detail) };
    }
    const bytes = new Uint8Array(output);
    if (bytes.byteLength < 16 || bytes.byteLength > 256) return { result: unverified("SIZE", detail) };
    if (hex(bytes) === hex(fixtureKey())) return { result: unverified("UNCHANGED", detail) };
    return { bytes, result: ok(detail) };
  } catch (error) {
    return { result: exception(error) };
  }
}

const rfcOne = "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7";

// Nothing runs at construction. Each fixed operation performs at most one
// native crypto call. Handles and the wrapped public input are session-only.
export function manualOperations(crypto) {
  let aes, hmac, wrapped, wrappedHmac;
  return {
    api() {
      try {
        return ok(`C:${available(crypto?.createCrypto) ? "Y" : "N"} ` +
          `A:${algorithm(crypto?.alg?.AES_CBC) ? "Y" : "N"} ` +
          `H:${algorithm(crypto?.alg?.HMAC_SHA_256) ? "Y" : "N"} ` +
          `P:${available(crypto?.encryptKey) ? "Y" : "N"}`);
      } catch (error) {
        return exception(error);
      }
    },
    "aes-create"() {
      aes = createInstance(crypto, "AES_CBC", { key_bit_length: 128 });
      return aes.result;
    },
    "aes-key"() {
      const handle = aes;
      aes = undefined;
      return aesKey(handle ?? {});
    },
    "hmac-create"() {
      hmac = createInstance(crypto, "HMAC_SHA_256", {
        private_key: new Uint8Array(20).fill(0x0b), key_encrypt: 0,
      });
      return hmac.result;
    },
    "hmac-compute"() {
      const handle = hmac;
      hmac = undefined;
      return digestAnswer(handle ?? {}, ascii("Hi There"), rfcOne);
    },
    "puf-wrap"() {
      wrappedHmac = undefined;
      const attempt = wrappedFixture(crypto);
      wrapped = attempt.bytes;
      return attempt.result;
    },
    "puf-hmac-create"() {
      const key = wrapped;
      wrapped = undefined;
      wrappedHmac = key === undefined ? undefined
        : createInstance(crypto, "HMAC_SHA_256", { private_key: key, key_encrypt: 1 });
      return wrappedHmac?.result ?? unverified("BLOCKED");
    },
    "puf-hmac-compute"() {
      const handle = wrappedHmac;
      wrappedHmac = undefined;
      return digestAnswer(handle ?? {}, fixtureMessage(), fixtureMac);
    },
  };
}

// Tests widget creation only. Phone camera decode is a separate local check.
export function renderPublicQr(ui) {
  if (ui.widget.QRCODE == null || !available(ui.createWidget)) return UNSUPPORTED;
  return test(() => ui.createWidget(ui.widget.QRCODE, {
    content: QR_FIXTURE,
    x: 80, y: 112, w: 230, h: 230,
    bg_x: 64, bg_y: 96, bg_w: 262, bg_h: 262,
  }) != null);
}
