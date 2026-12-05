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
        return { createChiper: () => ({ private_key: new ArrayBuffer(16) }) };
      }
      const key = Buffer.from(opts.private_key);
      if (opts.key_encrypt && !key.equals(opaqueTestHandle)) return undefined;
      return {
        encrypt(message) {
          const mac = createHmac("sha256", opts.key_encrypt ? publicKey : key)
            .update(message).digest();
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
  assert.equal(result.aesKeyApi, SUPPORTED);
  assert.equal(result.entropy, UNSUPPORTED);
});

test("native HMAC matches RFC vectors; PUF result uses exact known HMAC", () => {
  const crypto = fixtureCrypto();
  assert.equal(inspectProbe({ crypto }).hmac, SUPPORTED);
  assert.equal(inspectProbe({ crypto }).puf, SUPPORTED);
  assert.equal(inspectProbe({ crypto: {} }).hmac, UNSUPPORTED);
  assert.equal(inspectProbe({ crypto: { ...crypto, encryptKey: undefined } }).puf, UNSUPPORTED);
  assert.equal(inspectProbe({ crypto: { ...crypto, encryptKey: () => buffer(publicKey) } }).puf,
    UNVERIFIED);
  const badMac = { ...crypto, createCrypto: () => ({
    encrypt: () => ({ md_content: new ArrayBuffer(32), length: 32 }),
  }) };
  assert.equal(inspectProbe({ crypto: badMac }).hmac, UNVERIFIED);
  assert.equal(inspectProbe({ crypto: badMac }).puf, UNVERIFIED);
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
  assert.equal(inspectProbe(probe).reopen, UNVERIFIED);
  assert.equal(inspectProbe(probe).canSeed, true);
  assert.equal(writes, 0);
  assert.equal(seedRestartFixture(probe), SUPPORTED);
  const persisted = readFileSync(path, "utf8");
  assert.equal(persisted.includes(publicKey.toString("hex")), false);
  const reopened = { ...probe, crypto: fixtureCrypto() };
  assert.equal(inspectProbe(reopened).reopen, SUPPORTED);
  assert.equal(inspectProbe(reopened).canSeed, false);
  assert.equal(seedRestartFixture(reopened), UNVERIFIED);
  for (const raw of ["truncated", "aa".repeat(32), publicKey.toString("hex")]) {
    writeFileSync(path, JSON.stringify({ [RESTART_SLOT]: raw }));
    assert.equal(inspectProbe(reopened).reopen, UNVERIFIED);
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
  }).reopen, UNVERIFIED);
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
  assert.deepEqual(probe.app.version, { code: 49, name: "1.0.49" });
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
  assert.ok(text().includes("wrapped: SUPPORTED"));
  assert.ok(text().includes("reopen: UNVERIFIED"));
  assert.equal(store.size, 0);
  const seed = mounted.find((x) => x.text === "seed");
  seed.click_func();
  seed.click_func();
  assert.equal(seed.removed, true);
  assert.equal(store.size, 1);
  assert.ok(text().includes("staged"));
  assert.ok(!text().includes("reopen: SUPPORTED"));
  mounted.find((x) => x.text === "qr_button").click_func();
  assert.deepEqual(destinations, ["page/qr"]);
  views[1].build();
  assert.ok(text().includes("qr_widget: SUPPORTED"));
  assert.ok(text().includes("phone_scan: UNVERIFIED"));
  assert.equal(mounted.find((x) => x.type === "qr").content, QR_FIXTURE);
  assert.equal(text().some((x) => x.includes(opaqueTestHandle.toString("hex"))), false);
  mounted.length = 0;
  views[0].build();
  assert.ok(text().includes("reopen: SUPPORTED"));
  assert.ok(!mounted.some((x) => x.text === "seed"));
});
