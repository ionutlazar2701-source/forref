import test from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync, statSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("..", import.meta.url));

function importSpecifiers(source) {
  return [...source.matchAll(/from\s+"([^"]+)"/g)].map((match) => match[1]);
}

function walkFile(absolute, seen, files) {
  if (seen.has(absolute)) return;
  seen.add(absolute);
  files.push(absolute);
  const source = readFileSync(absolute, "utf8");
  for (const spec of importSpecifiers(source)) {
    if (!spec.startsWith(".")) continue;
    const next = resolve(dirname(absolute), spec);
    walkFile(next.endsWith(".js") ? next : next + ".js", seen, files);
  }
}

function listJs(dir, acc) {
  for (const name of readdirSync(dir)) {
    const absolute = join(dir, name);
    if (statSync(absolute).isDirectory()) listJs(absolute, acc);
    else if (name.endsWith(".js")) acc.push(absolute);
  }
  return acc;
}

test("Watch boot stays ZML-free and only explicit transport pages import its plugin", () => {
  const app = readFileSync(join(root, "app.js"), "utf8");
  assert.equal(app.includes("App({"), true);
  assert.equal(app.includes("openDeviceApp"), false);
  assert.equal(app.includes("startForegroundClock"), true);
  assert.equal(app.includes("setWakeUpRelaunch"), true);
  const entries = [join(root, "app.js")];
  listJs(join(root, "page"), entries);
  listJs(join(root, "app-service"), entries);
  const seen = new Set();
  const files = [];
  for (const entry of entries) walkFile(entry, seen, files);
  const link = join(root, "page/gt/link/index.page.js");
  const provision = join(root, "page/gt/provision/index.page.js");
  const select = join(root, "page/gt/select/index.page.js");
  const rehearsal = join(root, "page/gt/match-rehearsal/index.page.js");
  const sync = join(root, "page/gt/sync/index.page.js");
  const trainingSync = join(root, "page/gt/train-done/index.page.js");
  const transportPages = new Set([link, provision, select, rehearsal, sync, trainingSync]);
  const specs = files
    .filter((file) => !transportPages.has(file))
    .flatMap((file) => importSpecifiers(readFileSync(file, "utf8")));
  const offenders = specs.filter((spec) => spec.includes("@zeppos/zml") || spec.includes("device_messaging") || spec.includes("device_app"));
  assert.deepEqual(offenders, []);
  for (const file of transportPages) {
    const source = readFileSync(file, "utf8");
    assert.equal(source.includes('from "@zeppos/zml/3.0/module/messaging/plugin/app"'), true);
    assert.equal(source.includes("base-app"), false);
  }
  const selectSource = readFileSync(select, "utf8");
  assert.equal(selectSource.includes("activateSelectedMatch"), false);
  assert.equal(selectSource.includes("SUBMIT_WATCH_LOCK_V1"), false);
  assert.equal(selectSource.includes("startControlledActivation"), true);
  const bootFiles = files.filter((file) => file.endsWith("/app.js") || file.includes("/app-service/") || file.endsWith("/home/index.page.js"));
  const bootText = bootFiles.map((file) => readFileSync(file, "utf8")).join("\n");
  assert.equal(bootText.includes("@zeppos/zml"), false);
  const side = readFileSync(join(root, "app-side/index.js"), "utf8");
  assert.equal(side.includes("@zeppos/zml/base-side"), true);
});

test("the loading route and match pages stay within their Officiate dependencies", () => {
  for (const route of ["select", "match-entry", "match-rehearsal"]) {
    const files = [];
    walkFile(join(root, "page/gt", route, "index.page.js"), new Set(), files);
    const excluded = ["text.js"];
    if (route !== "match-rehearsal") excluded.push("match_text.js");
    if (route === "match-entry") {
      excluded.push("device_messaging.js", "received_match_documents.js", "match_rehearsal.js",
        "training_store.js", "match_list_surface.js", "rehearsal_master_surface.js", "assignment_store.js");
    }
    for (const name of excluded) assert.ok(!files.includes(join(root, "utils", name)), route + " imported " + name);
  }
});

test("opening a match does not bundle the Train store or its synchronization stack", () => {
  const files = [];
  walkFile(join(root, "page/gt/match-rehearsal/index.page.js"), new Set(), files);
  for (const name of ["training_store.js", "training_sync.js", "training_session.js"]) {
    assert.ok(!files.includes(join(root, "utils", name)), name);
  }
});

test("watch startup exposes the real warm-up hooks to separately bundled match pages", async t => {
  const { register } = await import("node:module");
  register(new URL("./platform/zos_hooks.js", import.meta.url));
  let app;
  globalThis.App = spec => { app = spec; };
  globalThis.forrefDeferTimers = true;
  globalThis.getApp = () => ({ _options: app });
  t.after(() => {
    app?.onDestroy();
    delete globalThis.App;
    delete globalThis.getApp;
    delete globalThis.forrefDeferTimers;
    delete globalThis.forrefDeferredTimer;
  });
  await import("../app.js");
  app.onCreate();
  const { appGlobalData } = await import("../utils/state.js");
  const { readWarmup } = await import("../utils/match_warmup.js");
  const { syncMatchWarmup } = await import("../utils/training_sync.js");
  assert.equal(appGlobalData().matchWarmup.read, readWarmup);
  assert.equal(appGlobalData().matchWarmup.sync, syncMatchWarmup);
});
