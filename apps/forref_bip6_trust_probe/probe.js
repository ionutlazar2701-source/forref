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

function bytes(value) {
  return value instanceof ArrayBuffer ? new Uint8Array(value) : null;
}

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

function matchingHmac(crypto, key, message, expected, wrapped = false) {
  const result = crypto.createCrypto(crypto.alg.HMAC_SHA_256, {
    private_key: key,
    key_encrypt: wrapped ? 1 : 0,
  })?.encrypt(message);
  const data = bytes(result?.md_content);
  return result?.length === 32 && data?.byteLength === 32 && hex(data) === expected;
}

function canHmac(crypto) {
  return available(crypto?.createCrypto) && crypto?.alg?.HMAC_SHA_256 != null;
}

function hmacSelfTest(crypto) {
  if (!canHmac(crypto)) return UNSUPPORTED;
  // RFC 4231 cases 1 and 2, both full 256-bit results.
  return test(() => matchingHmac(crypto, new Uint8Array(20).fill(0x0b), ascii("Hi There"),
    "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7") &&
    matchingHmac(crypto, ascii("Jefe"), ascii("what do ya want for nothing?"),
      "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"));
}

function aesKeyApi(crypto) {
  if (!available(crypto?.createCrypto) || crypto?.alg?.AES_CBC == null) return UNSUPPORTED;
  // API shape only. A 16-byte result is not evidence of secure generation.
  return test(() => {
    const output = crypto.createCrypto(crypto.alg.AES_CBC, { key_bit_length: 128 })
      ?.createChiper();
    const key = bytes(output?.private_key);
    if (key == null) return false;
    const correctSize = key.byteLength === 16;
    key.fill(0);
    return correctSize;
  });
}

function decodeFixture(raw) {
  if (typeof raw !== "string" || raw.length < 32 || raw.length > 512 ||
      raw.length % 2 !== 0 || /[^0-9a-f]/.test(raw) ||
      raw === hex(fixtureKey())) return null;
  return Uint8Array.from(raw.match(/../g), (pair) => Number.parseInt(pair, 16));
}

function wrappedFixture(crypto) {
  const wrapped = bytes(crypto.encryptKey(fixtureKey()));
  if (wrapped == null || wrapped.byteLength < 16 || wrapped.byteLength > 256) return null;
  const encoded = hex(wrapped);
  return decodeFixture(encoded) == null ? null : encoded;
}

function validWrappedHmac(crypto, raw) {
  const key = decodeFixture(raw);
  return key != null && matchingHmac(crypto, key, fixtureMessage(), fixtureMac, true);
}

export function inspectProbe({ crypto, openStorage, level }) {
  const hmac = hmacSelfTest(crypto);
  const puf = !available(crypto?.encryptKey) ? UNSUPPORTED
    : hmac !== SUPPORTED ? UNVERIFIED : test(() => {
      const wrapped = wrappedFixture(crypto);
      return wrapped != null && validWrappedHmac(crypto, wrapped);
    });
  let canSeed = false;
  const reopen = !available(openStorage) ? UNSUPPORTED : test(() => {
    const stored = openStorage().getItem(RESTART_SLOT);
    canSeed = stored === undefined && puf === SUPPORTED;
    return hmac === SUPPORTED && stored !== undefined && validWrappedHmac(crypto, stored);
  });
  return { entropy: entropyStatus(level), aesKeyApi: aesKeyApi(crypto), hmac, puf, reopen, canSeed };
}

// Only an explicit button press stages one wrapped PUBLIC fixture. A later
// app launch only reads it. It never silently re-seeds or repairs an artifact.
export function seedRestartFixture({ crypto, openStorage }) {
  return test(() => {
    const storage = openStorage();
    if (storage.getItem(RESTART_SLOT) !== undefined || hmacSelfTest(crypto) !== SUPPORTED) {
      return false;
    }
    const wrapped = wrappedFixture(crypto);
    if (wrapped == null || !validWrappedHmac(crypto, wrapped)) return false;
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
