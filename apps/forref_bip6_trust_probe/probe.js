// All byte strings below are public fixtures, never credentials.
export const SUPPORTED = "SUPPORTED";
export const UNSUPPORTED = "UNSUPPORTED";
export const UNVERIFIED = "UNVERIFIED";
export const RESTART_SLOT = "ssr002b2b.public-wrapped-fixture.v1";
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

function hmacTrial(crypto, key, message, expected, keyEncrypt) {
  const options = { private_key: key };
  if (keyEncrypt !== undefined) options.key_encrypt = keyEncrypt;
  const creation = createInstance(crypto, "HMAC_SHA_256", options);
  return { create: creation.result, digest: digestAnswer(creation, message, expected) };
}

function hmacTrials(crypto) {
  const message = "Hi There";
  const expected = "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7";
  // Run independently, even when the first RFC 4231 vector fails.
  const one = hmacTrial(crypto, new Uint8Array(20).fill(0x0b), ascii(message), expected, 0);
  const two = hmacTrial(crypto, ascii("Jefe"), ascii("what do ya want for nothing?"),
    "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843", 0);
  // Change one input factor at a time relative to case 1.
  const omit = hmacTrial(crypto, new Uint8Array(20).fill(0x0b), ascii(message), expected);
  const sdk = hmacTrial(crypto, Array(20).fill(0x0b), Array.from(ascii(message)), expected);
  return { one, two, omit, sdk };
}

function decodeFixture(raw) {
  if (typeof raw !== "string" || raw.length < 32 || raw.length > 512 ||
      raw.length % 2 !== 0 || /[^0-9a-f]/.test(raw) ||
      raw === hex(fixtureKey())) return null;
  return Uint8Array.from(raw.match(/../g), (pair) => Number.parseInt(pair, 16));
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
    const encoded = hex(bytes);
    if (encoded === hex(fixtureKey())) return { result: unverified("UNCHANGED", detail) };
    return { encoded, result: ok(detail) };
  } catch (error) {
    return { result: exception(error) };
  }
}

function wrappedHmac(crypto, raw) {
  const key = decodeFixture(raw);
  if (key == null) return { create: unverified("BLOCKED"), digest: unverified("BLOCKED") };
  return hmacTrial(crypto, key, fixtureMessage(), fixtureMac, 1);
}

export function inspectProbe({ crypto, openStorage, level }) {
  let factory;
  try {
    factory = available(crypto?.createCrypto) ? ok("FN") : unavailable("NO-API");
  } catch (error) {
    factory = exception(error);
  }
  const aes = createInstance(crypto, "AES_CBC", { key_bit_length: 128 });
  const aesGenerated = aesKey(aes);
  const hmac = hmacTrials(crypto);
  const puf = wrappedFixture(crypto);
  const interoperability = wrappedHmac(crypto, puf.encoded);
  const plainVerified = hmac.one.digest.status === SUPPORTED && hmac.two.digest.status === SUPPORTED;
  let canSeed = false;
  let reopen = unavailable("NO-API");
  if (available(openStorage)) {
    try {
      const stored = openStorage().getItem(RESTART_SLOT);
      canSeed = stored === undefined && plainVerified && interoperability.digest.status === SUPPORTED;
      reopen = stored === undefined ? unverified("EMPTY")
        : !plainVerified ? unverified("BLOCKED")
          : decodeFixture(stored) == null ? unverified("FIXTURE")
            : wrappedHmac(crypto, stored).digest;
    } catch (error) {
      reopen = exception(error);
    }
  }
  return {
    entropy: entropyStatus(level), factory, aes: aes.result, aesGenerated, hmac,
    puf: puf.result, interoperability, reopen, canSeed,
  };
}

// Only an explicit button press stages one wrapped PUBLIC fixture. A later
// app launch only reads it. It never silently re-seeds or repairs an artifact.
export function seedRestartFixture({ crypto, openStorage }) {
  return test(() => {
    const storage = openStorage();
    if (storage.getItem(RESTART_SLOT) !== undefined) return false;
    const hmac = hmacTrials(crypto);
    if (hmac.one.digest.status !== SUPPORTED || hmac.two.digest.status !== SUPPORTED) {
      return false;
    }
    const { encoded: wrapped } = wrappedFixture(crypto);
    if (wrappedHmac(crypto, wrapped).digest.status !== SUPPORTED) return false;
    storage.setItem(RESTART_SLOT, wrapped);
    return openStorage().getItem(RESTART_SLOT) === wrapped;
  });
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
