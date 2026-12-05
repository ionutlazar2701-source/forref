import { createHmac } from "node:crypto";
import assert from "node:assert/strict";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { registerHooks } from "node:module";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import {
  entropyStatus, inspectProbe, QR_FIXTURE, renderPublicQr, RESTART_SLOT,
  seedRestartFixture, SUPPORTED, UNSUPPORTED, UNVERIFIED,
} from "../probe.js";

const publicKey = Buffer.from(Array.from({ length: 32 }, (_, i) => i));
const opaqueTestHandle = Buffer.alloc(32, 0x7e);
const buffer = (data) => Uint8Array.from(data).buffer;

// Node's native HMAC is an independent oracle. The opaque handle is a mock of
// the firmware boundary, not a crypto or storage protection implementation.
function fixtureCrypto() {
  return {
    alg: { HMAC_SHA_256: "hmac", AES_CBC: "aes" },
    encryptKey(key) {
      assert.deepEqual(Buffer.from(key), publicKey);
      return buffer(opaqueTestHandle);
    },
    createCrypto(algorithm, opts) {
      if (algorithm === "aes") {
        return { createChiper: () => ({ private_key: new ArrayBuffer(16), private_key_length: 16 }) };
      }
      const key = Buffer.from(opts.private_key);
      if (opts.key_encrypt && !key.equals(opaqueTestHandle)) return undefined;
      return {
        encrypt(message) {
          const mac = createHmac("sha256", opts.key_encrypt ? publicKey : key)
            .update(Buffer.from(message)).digest();
          return { length: mac.length, md_content: buffer(mac) };
        },
      };
    },
  };
}

test("API_LEVEL 4.2 never borrows Zepp OS 5.0 entropy capabilities", () => {
  assert.equal(entropyStatus("4.2"), UNSUPPORTED);
  assert.equal(entropyStatus("4.2.0"), UNSUPPORTED);
  assert.equal(entropyStatus("5.0"), UNVERIFIED);
  assert.equal(entropyStatus(undefined), UNVERIFIED);
  assert.equal(entropyStatus("not reported"), UNVERIFIED);
  const result = inspectProbe({ crypto: fixtureCrypto(), level: "4.2" });
  assert.equal(result.aesGenerated.status, SUPPORTED);
  assert.equal(result.entropy, UNSUPPORTED);
});

test("native HMAC matches RFC vectors; PUF result uses exact known HMAC", () => {
  const crypto = fixtureCrypto();
  const result = inspectProbe({ crypto });
  assert.deepEqual(result.hmac.one.digest, { status: SUPPORTED, code: "OK", detail: "AB:32 L:32 M:Y" });
  assert.equal(result.hmac.two.digest.status, SUPPORTED);
  assert.equal(result.hmac.omit.digest.status, SUPPORTED);
  assert.equal(result.hmac.sdk.digest.status, SUPPORTED);
  assert.equal(result.puf.status, SUPPORTED);
  assert.equal(result.interoperability.digest.status, SUPPORTED);
  assert.equal(inspectProbe({ crypto: {} }).hmac.one.create.status, UNSUPPORTED);
  assert.equal(inspectProbe({ crypto: { ...crypto, encryptKey: undefined } }).puf.code, "NO-API");
  assert.equal(inspectProbe({ crypto: { ...crypto, encryptKey: () => buffer(publicKey) } }).puf.code,
    "UNCHANGED");
  const badMac = { ...crypto, createCrypto: () => ({
    encrypt: () => ({ md_content: new ArrayBuffer(32), length: 32 }),
  }) };
  const failed = inspectProbe({ crypto: badMac });
  assert.equal(failed.hmac.one.digest.code, "KAT");
  assert.equal(failed.puf.status, SUPPORTED);
  assert.equal(failed.interoperability.digest.code, "KAT");
});

test("sanitizes staged results and detects missing, thrown, alternate and short crypto outputs", () => {
  const crypto = fixtureCrypto();
  const withAes = (create) => inspectProbe({ crypto: { ...crypto,
    createCrypto: (alg, opts) => alg === "aes" ? create() : crypto.createCrypto(alg, opts),
  } });
  assert.equal(withAes(() => undefined).aes.detail, "UNDEF");
  assert.equal(withAes(() => undefined).aesGenerated.code, "BLOCKED");
  assert.equal(withAes(() => ({})).aesGenerated.code, "NO-METHOD");
  assert.equal(withAes(() => ({ createChiper: () => null })).aesGenerated.detail, "NULL");
  assert.deepEqual(withAes(() => ({ createChiper() { throw new RangeError("NEVER SHOW"); } }))
    .aesGenerated, { status: UNVERIFIED, code: "THROW", detail: "RANGE" });
  const key = new Uint8Array(16).fill(42);
  assert.deepEqual(withAes(() => ({ createChiper: () => ({
    private_key: key, private_key_length: "NEVER SHOW",
  }) })).aesGenerated, { status: UNVERIFIED, code: "SHAPE", detail: "U8:16 L:STR" });
  assert.equal(key.some((byte) => byte !== 0), false);
  assert.equal(withAes(() => ({ createChiper: () => ({
    private_key: new ArrayBuffer(15), private_key_length: 15,
  }) })).aesGenerated.code, "SIZE");
  assert.equal(withAes(() => ({ createChiper: () => ({
    private_key: new ArrayBuffer(16),
  }) })).aesGenerated.code, "LENGTH");
  const puf = (encryptKey) => inspectProbe({ crypto: { ...crypto, encryptKey } }).puf;
  assert.equal(puf(() => undefined).code, "RETURN");
  assert.equal(puf(() => new Uint8Array(32)).detail, "U8:32");
  assert.equal(puf(() => new ArrayBuffer(8)).code, "SIZE");
  assert.equal(puf(() => { throw "NEVER SHOW"; }).detail, "OTHER");
});

test("HMAC options and input types are distinct; vector two and PUF survive vector one failure", () => {
  const crypto = fixtureCrypto();
  const seen = [];
  const result = inspectProbe({ crypto: { ...crypto, createCrypto(id, opts) {
    if (id === "aes") return crypto.createCrypto(id, opts);
    seen.push([opts.private_key.length, Array.isArray(opts.private_key), opts.key_encrypt]);
    if (opts.private_key.length === 20 && opts.key_encrypt === 0) {
      throw new TypeError("NEVER SHOW");
    }
    return crypto.createCrypto(id, opts);
  } } });
  assert.deepEqual(seen, [
    [20, false, 0], [4, false, 0], [20, false, undefined], [20, true, undefined], [32, false, 1],
  ]);
  assert.equal(result.hmac.one.create.detail, "TYPE");
  assert.equal(result.hmac.one.digest.code, "BLOCKED");
  assert.equal(result.hmac.two.digest.status, SUPPORTED);
  assert.equal(result.hmac.omit.digest.status, SUPPORTED);
  assert.equal(result.hmac.sdk.digest.status, SUPPORTED);
  assert.equal(result.puf.status, SUPPORTED);
  assert.equal(result.interoperability.digest.status, SUPPORTED);
  const noFactory = inspectProbe({ crypto: { encryptKey: crypto.encryptKey } });
  assert.equal(noFactory.factory.status, UNSUPPORTED);
  assert.equal(noFactory.puf.status, SUPPORTED);
  assert.equal(noFactory.interoperability.create.code, "NO-API");
});

test("a correct digest in an undocumented view or with false metadata is visible but not accepted", () => {
  const crypto = fixtureCrypto();
  const examine = (mutate) => inspectProbe({ crypto: { ...crypto, createCrypto(id, opts) {
    const original = crypto.createCrypto(id, opts);
    return id === "hmac" ? { encrypt: (msg) => mutate(original.encrypt(msg)) } : original;
  } } }).hmac.one.digest;
  assert.deepEqual(examine(({ md_content, length }) => ({
    md_content: new Uint8Array(md_content), length,
  })), { status: UNVERIFIED, code: "SHAPE", detail: "U8:32 L:32 M:Y" });
  assert.deepEqual(examine((digest) => ({ ...digest, length: 256 })),
    { status: UNVERIFIED, code: "LENGTH", detail: "AB:32 L:256 M:Y" });
  assert.equal(examine(() => undefined).detail, "UNDEF");
  assert.equal(examine(() => { throw new TypeError("NEVER SHOW"); }).detail, "TYPE");
});

test("restart evidence is explicit, read-only on inspection, and never auto-repaired", (t) => {
  const directory = mkdtempSync(join(tmpdir(), "forref-trust-probe-"));
  t.after(() => rmSync(directory, { recursive: true, force: true }));
  const path = join(directory, "fixture.json");
  let writes = 0;
  const openStorage = () => {
    let rows;
    try { rows = JSON.parse(readFileSync(path, "utf8")); } catch (error) {
      if (error.code !== "ENOENT") throw error;
      rows = {};
    }
    return {
      getItem: (key) => rows[key],
      setItem(key, value) {
        writes++;
        rows[key] = value;
        writeFileSync(path, JSON.stringify(rows));
      },
    };
  };
  const probe = { crypto: fixtureCrypto(), openStorage, level: "4.2" };
  assert.equal(inspectProbe(probe).reopen.code, "EMPTY");
  assert.equal(inspectProbe(probe).canSeed, true);
  assert.equal(writes, 0);
  assert.equal(seedRestartFixture(probe), SUPPORTED);
  const persisted = readFileSync(path, "utf8");
  assert.equal(persisted.includes(publicKey.toString("hex")), false);
  const reopened = { ...probe, crypto: fixtureCrypto() };
  assert.equal(inspectProbe(reopened).reopen.status, SUPPORTED);
  assert.equal(inspectProbe(reopened).canSeed, false);
  assert.equal(seedRestartFixture(reopened), UNVERIFIED);
  for (const raw of ["truncated", "aa".repeat(32), publicKey.toString("hex")]) {
    writeFileSync(path, JSON.stringify({ [RESTART_SLOT]: raw }));
    assert.equal(inspectProbe(reopened).reopen.status, UNVERIFIED);
    assert.equal(inspectProbe(reopened).canSeed, false);
    assert.equal(seedRestartFixture(reopened), UNVERIFIED);
    assert.equal(readFileSync(path, "utf8"), JSON.stringify({ [RESTART_SLOT]: raw }));
  }
  assert.equal(writes, 1);
});

test("read-back failure does not certify the fixture", () => {
  const openStorage = () => ({ getItem: () => undefined, setItem() {} });
  assert.equal(seedRestartFixture({ crypto: fixtureCrypto(), openStorage }), UNVERIFIED);
  assert.equal(inspectProbe({
    crypto: fixtureCrypto(), openStorage: () => { throw new Error("storage"); },
  }).reopen.status, UNVERIFIED);
});

test("QR renders only the immutable public fixture; widget absence/failure is explicit", () => {
  const ui = { widget: { QRCODE: 4 }, createWidget(type, props) {
    assert.equal(type, 4);
    assert.equal(props.content, QR_FIXTURE);
    assert.match(props.content, /^FORREF-TRUST-PROBE-V1:PUBLIC-ONLY:/);
    assert.equal(props.bg_w > props.w && props.bg_h > props.h, true);
    return {};
  } };
  assert.equal(renderPublicQr(ui), SUPPORTED);
  assert.equal(renderPublicQr({ widget: {} }), UNSUPPORTED);
  assert.equal(renderPublicQr({ ...ui, createWidget: () => undefined }), UNVERIFIED);
});

test("diagnostic manifest is separate from FORREF and has no service, camera, or identity access", () => {
  const readManifest = (p) => JSON.parse(readFileSync(new URL(p, import.meta.url), "utf8"));
  const probe = readManifest("../app.json");
  const operational = readManifest("../../forref_watch_zepp/app.json");
  assert.notEqual(probe.app.appId, operational.app.appId);
  assert.notEqual(probe.app.version.name, operational.app.version.name);
  assert.equal(probe.app.appId, 29566049);
  assert.deepEqual(probe.app.version, { code: 50, name: "1.0.50" });
  assert.deepEqual(probe.permissions, ["device:os.local_storage"]);
  assert.deepEqual(Object.keys(probe.targets.bip.module), ["page"]);
  assert.equal(probe.runtime.apiVersion.target, "4.0");
});

test("actual page callbacks distinguish widget creation, offline scan and post-stage reopen", async (t) => {
  const views = [];
  const mounted = [];
  const destinations = [];
  const store = new Map();
  globalThis.Page = (page) => views.push(page);
  globalThis.probeTest = {
    crypto: fixtureCrypto(), mounted, destinations, store,
  };
  const fakes = {
    "@zos/crypto": "export const { alg, createCrypto, encryptKey } = globalThis.probeTest.crypto;",
    "@zos/settings": 'export const getSystemInfo = () => ({ minAPI: "4.2", osVersion: "5.0", firmwareVersion: "1.2.3" });',
    "@zos/storage": `export class LocalStorage {
      getItem(k) { return globalThis.probeTest.store.get(k); }
      setItem(k, v) { globalThis.probeTest.store.set(k, v); }
    }`,
    "@zos/router": "export const push = (arg) => globalThis.probeTest.destinations.push(arg.url);",
    "@zos/i18n": "export const getText = (key) => key;",
    "@zos/ui": `
      export const widget = { TEXT: "text", BUTTON: "button", QRCODE: "qr" }, align = {};
      export function createWidget(type, props) {
        const view = { type, ...props };
        globalThis.probeTest.mounted.push(view);
        return view;
      }
      export function deleteWidget(view) { view.removed = true; }
    `,
  };
  const hook = registerHooks({
    resolve(specifier, context, next) {
      if (!Object.hasOwn(fakes, specifier)) return next(specifier, context);
      return { shortCircuit: true, url: `data:text/javascript,${encodeURIComponent(fakes[specifier])}` };
    },
  });
  t.after(() => {
    hook.deregister();
    delete globalThis.Page;
    delete globalThis.probeTest;
  });
  await import("../page/index.js");
  await import("../page/qr.js");
  views[0].build();
  const text = () => mounted.filter((x) => x.type === "text").map((x) => x.text);
  assert.ok(text().includes("OS 5.0 / API 4.2 / FW 1.2.3"));
  assert.ok(text().includes("entropy: UNSUPPORTED"));
  assert.ok(text().includes("crypto_factory: OK FN"));
  assert.ok(text().includes("aes_key: OK AB:16 L:16"));
  assert.ok(text().includes("hmac_1: C:OK OK AB:32 L:32 M:Y"));
  assert.ok(text().includes("puf_wrap: OK AB:32"));
  assert.ok(text().includes("wrapped: C:OK OK AB:32 L:32 M:Y"));
  assert.ok(text().includes("reopen: EMPTY"));
  assert.equal(store.size, 0);
  const seed = mounted.find((x) => x.text === "seed");
  seed.click_func();
  seed.click_func();
  assert.equal(seed.removed, true);
  assert.equal(store.size, 1);
  assert.ok(text().includes("staged"));
  assert.ok(!text().some((x) => x.startsWith("reopen: OK")));
  mounted.find((x) => x.text === "qr_button").click_func();
  assert.deepEqual(destinations, ["page/qr"]);
  views[1].build();
  assert.ok(text().includes("qr_widget: SUPPORTED"));
  assert.ok(text().includes("phone_scan: UNVERIFIED"));
  assert.equal(mounted.find((x) => x.type === "qr").content, QR_FIXTURE);
  assert.equal(text().some((x) => x.includes(opaqueTestHandle.toString("hex"))), false);
  mounted.length = 0;
  views[0].build();
  assert.ok(text().includes("reopen: OK AB:32 L:32 M:Y"));
  assert.ok(!mounted.some((x) => x.text === "seed"));
});
