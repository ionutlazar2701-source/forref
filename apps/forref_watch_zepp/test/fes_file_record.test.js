import assert from "node:assert/strict";
import * as fs from "node:fs";
import { register } from "node:module";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import { runFesFileCheck } from "../utils/fes_file_record.js";
import { durablePath } from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { PAIR_CORRELATION_FILE } from "../utils/provision_bridge.js";
import { platformFile, platformPaths, resetPlatformFiles, setOpenOverride, writeFileSync } from "./platform/fs_backend.js";
import { liveWidgets, resetWidgets } from "./platform/zos_bundle.js";

const record = "data://forref_fes001_record.json";
const absent = "data://forref_fes001_absent.json";
const retained = ["forref_pair_visual_v1.stage", "forref_watch_goal_example.journal", "forref_watch_installation_v1.txt"];
const longBody = '{"schema":"forref.fes-file-record.v1","probe":"long","payload":"ABCDEFGHIJKLMNOPQRSTUVWXYZ23456789"}';
const shortBody = '{"schema":"forref.fes-file-record.v1","probe":"short"}';

function sandbox(t, write = (path, data) => fs.writeFileSync(path, data)) {
  const dir = fs.mkdtempSync(join(tmpdir(), "forref-fes-file-"));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  for (const name of retained) fs.writeFileSync(join(dir, name), "retain");
  const calls = [];
  const resolve = (path) => {
    assert.ok(path === record || path === absent, path);
    return join(dir, path.slice("data://".length));
  };
  return {
    calls, resolve,
    verify() {
      assert.deepEqual(fs.readdirSync(dir).filter((name) => !name.startsWith("forref_fes001_")).sort(), [...retained].sort());
      for (const name of retained) assert.equal(fs.readFileSync(join(dir, name), "utf8"), "retain");
      assert.equal(fs.existsSync(resolve(absent)), false);
    },
    fs: {
      statSync({ path }) { return fs.statSync(resolve(path), { throwIfNoEntry: false }); },
      readFileSync({ path }) { return fs.readFileSync(resolve(path), "utf8"); },
      writeFileSync({ path, data }) { calls.push(path); write(resolve(path), data); },
    },
  };
}

test("replacement is complete and a shorter record removes the previous tail", (t) => {
  const box = sandbox(t);
  assert.deepEqual(runFesFileCheck(box.fs, "missing"), {
    classification: "missing", bytes: 0, stat: 0, equal: false, trailing: "-", writeReturn: "-",
  });
  const written = runFesFileCheck(box.fs, "long");
  assert.equal(written.classification, "exact-long");
  assert.equal(written.writeReturn, "undefined");
  assert.equal(fs.readFileSync(box.resolve(record), "utf8"), longBody);
  assert.equal(fs.statSync(box.resolve(record)).size, longBody.length);
  const replaced = runFesFileCheck(box.fs, "short");
  assert.equal(replaced.classification, "exact-short");
  assert.equal(fs.readFileSync(box.resolve(record), "utf8"), shortBody);
  assert.equal(fs.statSync(box.resolve(record)).size, shortBody.length);
  assert.ok(shortBody.length < longBody.length);
  assert.equal(runFesFileCheck(box.fs, "invalid").classification, "malformed");
  assert.equal(fs.readFileSync(box.resolve(record), "utf8"), "{");
  const reopened = { ...box.fs };
  assert.equal(runFesFileCheck(reopened, "read").classification, "malformed");
  assert.equal(runFesFileCheck(reopened, "delete").classification, "refused");
  assert.deepEqual(box.calls, [record, record, record]);
  box.verify();
});

test("retained tail and inconsistent size are distinct failures; an unreadable target is not rewritten", (t) => {
  const box = sandbox(t, (path, data) => fs.writeFileSync(path, fs.existsSync(path) ? fs.readFileSync(path) + data : data));
  assert.equal(runFesFileCheck(box.fs, "long").classification, "exact-long");
  const retainedTail = runFesFileCheck(box.fs, "short");
  assert.equal(retainedTail.classification, "malformed");
  assert.equal(retainedTail.equal, false);
  assert.equal(retainedTail.stat, longBody.length + shortBody.length);
  const hiddenTail = runFesFileCheck({
    statSync: () => ({ size: shortBody.length + 4 }),
    readFileSync: () => shortBody,
    writeFileSync() {},
  }, "short");
  assert.equal(hiddenTail.classification, "trailing");
  assert.equal(hiddenTail.equal, false);
  const different = runFesFileCheck({
    statSync: () => ({ size: 2 }),
    readFileSync: () => "{}",
    writeFileSync() {},
  }, "short");
  assert.equal(different.classification, "mismatch");
  const unreadable = runFesFileCheck({
    statSync() { throw new Error("storage"); },
    readFileSync() { throw new Error("storage"); },
    writeFileSync() { assert.fail("read must not replace"); },
  }, "read");
  assert.equal(unreadable.classification, "unreadable");
  assert.equal(runFesFileCheck({
    statSync() { return undefined; },
    readFileSync() { throw new Error("storage"); },
  }, "missing").classification, "unreadable");
  box.verify();
});

register(new URL("./platform/zos_hooks.js", import.meta.url));

test("the manual screen uses only its scratch file and survives a new page visit", async () => {
  let page;
  globalThis.Page = (spec) => { page = spec; };
  globalThis.getApp = () => ({ globalData: {} });
  await import("../page/gt/provision/index.page.js");
  resetPlatformFiles();
  setOpenOverride(() => assert.fail("whole-file qualification must not open a descriptor"));
  writeFileSync({ path: durablePath(INSTALLATION_FILE), data: "11111111-1111-4111-8111-111111111111" });
  writeFileSync({ path: durablePath(PAIR_CORRELATION_FILE), data: "historical" });
  const labels = () => liveWidgets().map(({ props }) => props && props.text);
  const press = (label) => liveWidgets().find(({ props }) => props?.text === label).props.click_func();
  const open = () => {
    resetWidgets();
    const visit = { ...page };
    visit.onInit();
    visit.build();
    press("PHONE CONNECTION");
    return visit;
  };
  const first = open();
  press("FILE RECORD");
  press("CHECK MISSING");
  assert.ok(labels().includes("missing"));
  assert.equal(platformPaths().some((path) => path.endsWith("forref_fes001_absent.json")), false);
  press("WRITE LONG");
  assert.ok(labels().includes("exact-long"));
  assert.equal(platformFile(record), longBody);
  press("REPLACE SHORT");
  assert.ok(labels().includes("exact-short"));
  assert.equal(platformFile(record), shortBody);
  assert.equal(platformFile(durablePath(PAIR_CORRELATION_FILE)), "historical");
  first.onDestroy();
  const reopened = open();
  press("FILE RECORD");
  press("READ RETAINED");
  assert.ok(labels().includes("exact-short"));
  assert.equal(platformFile(record), shortBody);
  reopened.onDestroy();
});
