import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { createHmac } from "node:crypto";
import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { registerHooks } from "node:module";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import { createRunner, MARKER_SLOT, readAttempt, STEPS } from "../attempt.js";
import { manualOperations, QR_FIXTURE, renderPublicQr, SUPPORTED, UNSUPPORTED, UNVERIFIED } from "../probe.js";

const publicKey = Buffer.from(Array.from({ length: 32 }, (_, i) => i));
const fakeWrap = Buffer.alloc(32, 0x7e);
const buffer = (data) => Uint8Array.from(data).buffer;
const good = { status: SUPPORTED, code: "OK", detail: "AB:32" };
const oldSlot = "ssr002b2b.public-wrapped-fixture.v1";

function storage() {
  const slots = new Map([[oldSlot, "preserve"]]);
  const open = () => ({
    getItem: (key) => slots.get(key),
    setItem: (key, value) => slots.set(key, value),
  });
  return { slots, open };
}

// Node supplies the independent digest oracle. The wrapped bytes are only a fixture.
function fixtureCrypto(onCall) {
  return {
    alg: { HMAC_SHA_256: "hmac", AES_CBC: "aes" },
    encryptKey(key) {
      onCall("puf-wrap");
      assert.deepEqual(Buffer.from(key), publicKey);
      return buffer(fakeWrap);
    },
    createCrypto(algorithm, opts) {
      if (algorithm === "aes") {
        onCall("aes-create");
        assert.deepEqual(opts, { key_bit_length: 128 });
        return { createChiper() {
          onCall("aes-key");
          return { private_key: new ArrayBuffer(16), private_key_length: 16 };
        } };
      }
      const wrapped = opts.key_encrypt === 1;
      onCall(wrapped ? "puf-hmac-create" : "hmac-create");
      const key = Buffer.from(opts.private_key);
      assert.deepEqual(key, wrapped ? fakeWrap : Buffer.alloc(20, 0x0b));
      return { encrypt(message) {
        onCall(wrapped ? "puf-hmac-compute" : "hmac-compute");
        const digest = createHmac("sha256", wrapped ? publicKey : key).update(message).digest();
        return { length: digest.length, md_content: buffer(digest) };
      } };
    },
  };
}

test("each tap has at most one crypto call, after the exact marker is verified", () => {
  const { open, slots } = storage();
  const calls = [];
  const runner = createRunner(open, manualOperations(fixtureCrypto((step) => {
    calls.push(step);
    assert.deepEqual(readAttempt(open), {
      state: "interrupted", step, attempt: STEPS.indexOf(step) + 1, result: null,
    });
  })));
  assert.equal(readAttempt(open).state, "empty");
  assert.deepEqual(calls, []);
  for (const [i, step] of STEPS.entries()) {
    assert.equal(runner.run(step), "RECORDED");
    const record = readAttempt(open);
    assert.equal(record.step, step);
    assert.equal(record.attempt, i + 1);
    assert.equal(record.result.code, "OK");
    assert.equal(record.state, "recorded");
    assert.equal(calls.length, i);
  }
  assert.deepEqual(calls, STEPS.slice(1));
  assert.deepEqual(readAttempt(open).result,
    { status: SUPPORTED, code: "OK", detail: "AB:32 L:32 M:Y" });
  assert.equal(slots.get(oldSlot), "preserve");
  assert.equal(slots.get(MARKER_SLOT).includes(fakeWrap.toString("hex")), false);
  assert.deepEqual([...slots.keys()].sort(), [MARKER_SLOT, oldSlot].sort());
});

test("missing prerequisites never auto-create handles, and PUF is independent of HMAC", () => {
  const { open } = storage();
  const calls = [];
  const crypto = fixtureCrypto((step) => calls.push(step));
  const create = crypto.createCrypto;
  crypto.createCrypto = (id, opts) => {
    if (id === "hmac" && opts.key_encrypt === 0) {
      calls.push("failed-hmac-create");
      throw new TypeError("raw native diagnostic material");
    }
    return create(id, opts);
  };
  const runner = createRunner(open, manualOperations(crypto));
  for (const step of ["aes-key", "hmac-compute", "puf-hmac-create", "puf-hmac-compute"]) {
    assert.equal(runner.run(step), "RECORDED");
    assert.equal(readAttempt(open).result.code, "BLOCKED");
  }
  assert.deepEqual(calls, []);
  runner.run("hmac-create");
  assert.deepEqual(readAttempt(open).result, { status: UNVERIFIED, code: "THROW", detail: "TYPE" });
  assert.deepEqual(calls, ["failed-hmac-create"]);
  runner.run("puf-wrap");
  assert.deepEqual(calls, ["failed-hmac-create", "puf-wrap"]);
  runner.run("puf-hmac-create");
  assert.deepEqual(calls, ["failed-hmac-create", "puf-wrap", "puf-hmac-create"]);
  runner.run("puf-hmac-compute");
  assert.equal(readAttempt(open).result.code, "OK");
  runner.run("puf-hmac-compute");
  assert.equal(readAttempt(open).result.code, "BLOCKED");
});

test("R1 shape and length mismatches still report metadata without exposing bytes", () => {
  const { open } = storage();
  const operations = manualOperations({
    alg: { AES_CBC: 1, HMAC_SHA_256: 2 },
    createCrypto(id) {
      if (id === 1) return { createChiper: () => ({
        private_key: new Uint8Array(16).fill(42), private_key_length: "private",
      }) };
      return { encrypt: () => ({ md_content: createHmac("sha256", Buffer.alloc(20, 0x0b))
        .update("Hi There").digest(), length: 256 }) };
    },
    encryptKey: () => buffer(publicKey),
  });
  const runner = createRunner(open, operations);
  runner.run("aes-create");
  runner.run("aes-key");
  assert.deepEqual(readAttempt(open).result,
    { status: UNVERIFIED, code: "SHAPE", detail: "U8:16 L:STR" });
  runner.run("hmac-create");
  runner.run("hmac-compute");
  assert.deepEqual(readAttempt(open).result,
    { status: UNVERIFIED, code: "SHAPE", detail: "U8:32 L:256 M:Y" });
  runner.run("puf-wrap");
  assert.equal(readAttempt(open).result.code, "UNCHANGED");
});

test("unreadable, corrupt or unverified arming prevents native execution", () => {
  let calls = 0;
  const operations = { api: () => { calls++; return good; } };
  for (const open of [
    () => { throw Error("offline"); },
    () => ({ getItem: () => "{torn", setItem: assert.fail }),
    () => ({ getItem: () => undefined, setItem() { throw Error("write"); } }),
    () => ({ getItem: () => undefined, setItem() {} }),
  ]) {
    const runner = createRunner(open, operations);
    assert.equal(runner.run("api"), "ARM-UNVERIFIED");
    assert.equal(runner.run("api"), "LOCKED");
  }
  assert.equal(calls, 0);
});

test("failed completion keeps the incomplete marker and locks further calls on that screen", () => {
  const { open } = storage();
  let writes = 0;
  const adapter = () => ({
    getItem: open().getItem,
    setItem(key, value) {
      if (++writes === 2) throw Error("cut before completion");
      open().setItem(key, value);
    },
  });
  let runner = createRunner(adapter, { api: () => {
    assert.equal(runner.run("puf-wrap"), "BUSY");
    return good;
  } });
  assert.equal(runner.run("api"), "SAVE-UNVERIFIED");
  assert.equal(runner.run("api"), "LOCKED");
  assert.deepEqual(readAttempt(open), { state: "interrupted", step: "api", attempt: 1, result: null });
  runner = createRunner(open, { api: () => good });
  assert.equal(readAttempt(open).state, "interrupted");
  assert.equal(runner.run("api"), "RECORDED");
  assert.equal(readAttempt(open).attempt, 2);
  runner.dispose();
  assert.equal(runner.run("api"), "CLOSED");
});

test("an abrupt process exit preserves the exact attempted step without resuming it", (t) => {
  const root = mkdtempSync(join(tmpdir(), "forref-hw002-r2-"));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const path = join(root, "marker");
  const moduleUrl = new URL("../attempt.js", import.meta.url).href;
  const child = spawnSync(process.execPath, ["--input-type=module", "-e", `
    import { readFileSync, writeFileSync } from "node:fs";
    import { createRunner, readAttempt } from ${JSON.stringify(moduleUrl)};
    const path = process.argv[1];
    const open = () => ({
      getItem() { try { return readFileSync(path, "utf8"); } catch (e) {
        if (e.code !== "ENOENT") throw e;
      } },
      setItem(_, value) { writeFileSync(path, value); },
    });
    createRunner(open, { "puf-wrap": () => {
      process.exit(readAttempt(open).step === "puf-wrap" ? 79 : 1);
    } }).run("puf-wrap");
  `, path], { encoding: "utf8" });
  assert.equal(child.status, 79, child.stderr);
  const open = () => ({ getItem: () => readFileSync(path, "utf8"), setItem: assert.fail });
  const reopened = createRunner(open, { "puf-wrap": assert.fail });
  assert.deepEqual(readAttempt(open), {
    state: "interrupted", step: "puf-wrap", attempt: 1, result: null,
  });
  reopened.dispose();
});

test("market identity is unchanged and public QR payload remains the physically checked fixture", () => {
  const manifest = JSON.parse(readFileSync(new URL("../app.json", import.meta.url), "utf8"));
  assert.equal(manifest.app.appId, 29566049);
  assert.deepEqual(manifest.app.version, { code: 51, name: "1.0.51" });
  assert.deepEqual(manifest.permissions, ["device:os.local_storage"]);
  assert.deepEqual(manifest.targets.bip.module, {
    page: { pages: ["page/index", "page/qr", "page/crypto"] },
  });
  assert.equal(manifest.runtime.apiVersion.target, "4.0");
  assert.equal(renderPublicQr({
    widget: { QRCODE: 4 },
    createWidget(type, props) {
      assert.equal(type, 4);
      assert.equal(props.content,
        "FORREF-TRUST-PROBE-V1:PUBLIC-ONLY:0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz");
      assert.equal(props.content, QR_FIXTURE);
      return {};
    },
  }), SUPPORTED);
  assert.equal(renderPublicQr({ widget: {} }), UNSUPPORTED);
});

test("actual launch and QR callbacks do not load crypto; manual page calls it only on a marked tap", async (t) => {
  const mounted = [];
  const pages = [];
  const destinations = [];
  const { open, slots } = storage();
  const calls = [];
  let imports = 0;
  globalThis.Page = (page) => pages.push(page);
  globalThis.App = (app) => assert.deepEqual(app, {});
  globalThis.probeTest = {
    crypto: fixtureCrypto((step) => {
      assert.equal(readAttempt(open).step, step);
      assert.equal(readAttempt(open).state, "interrupted");
      calls.push(step);
    }),
    mounted, destinations, open,
  };
  const fakes = {
    "@zos/crypto": "export const { alg, createCrypto, encryptKey } = globalThis.probeTest.crypto;",
    "@zos/settings": 'export const getSystemInfo = () => ({ minAPI: "4.2", osVersion: "5.0", firmwareVersion: "1.2.3" });',
    "@zos/storage": "export function LocalStorage() { return globalThis.probeTest.open(); }",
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
      if (specifier === "@zos/crypto") imports++;
      return { shortCircuit: true, url: `data:text/javascript,${encodeURIComponent(fakes[specifier])}` };
    },
  });
  t.after(() => {
    hook.deregister();
    delete globalThis.Page;
    delete globalThis.App;
    delete globalThis.probeTest;
  });
  // An incomplete marker must be displayed, not replayed.
  slots.set(MARKER_SLOT, '{"schema":1,"step":"puf-wrap","attempt":4,"result":null}');
  const stored = slots.get(MARKER_SLOT);
  await import("../app.js");
  await import("../page/index.js");
  await import("../page/qr.js");
  const [landing, qr] = pages;
  landing.onShow();
  landing.build();
  landing.onShow();
  const text = () => mounted.filter((x) => x.type === "text" && !x.removed).map((x) => x.text);
  assert.ok(text().includes("OS 5.0 / API 4.2 / FW 1.2.3"));
  assert.ok(text().includes("marker_interrupted #4 · puf-wrap"));
  mounted.find((x) => x.text === "qr_button").click_func();
  qr.build();
  assert.equal(mounted.find((x) => x.type === "qr").content, QR_FIXTURE);
  assert.equal(imports, 0);
  assert.deepEqual(calls, []);
  assert.equal(slots.get(MARKER_SLOT), stored);
  mounted.find((x) => x.text === "manual").click_func();
  assert.deepEqual(destinations, ["page/qr", "page/crypto"]);
  await import("../page/crypto.js");
  pages[2].build();
  assert.equal(imports, 1);
  assert.deepEqual(calls, []);
  assert.equal(slots.get(MARKER_SLOT), stored);
  const tap = mounted.find((x) => x.text === "6. puf-wrap").click_func;
  tap();
  assert.deepEqual(calls, ["puf-wrap"]);
  assert.ok(text().includes("marker_recorded #5 · puf-wrap"));
  pages[2].onDestroy();
  tap();
  assert.deepEqual(calls, ["puf-wrap"]);
  landing.onShow();
  assert.ok(text().includes("marker_recorded #5 · puf-wrap"));
});
