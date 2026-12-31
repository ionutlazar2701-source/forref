import { BUILD_VERSION } from "../utils/build_stamp.js";
import test from "node:test";
import assert from "node:assert/strict";
import { register } from "node:module";
import {
  liveWidgets, resetWidgets, emitKey, emitGesture, pushes, backs, KEY_BACK, KEY_EVENT_CLICK, GESTURE_LEFT,
} from "./platform/zos_bundle.js";
import * as fs from "./platform/fs_backend.js";
import { createDeviceAssociation } from "../utils/device_association.js";
import { durablePath, DEVICE_ASSOCIATION_FILE } from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { ACCENT, TEXT_PRIMARY, TEXT_SECONDARY } from "../utils/theme.js";

register(new URL("./platform/zos_hooks.js", import.meta.url));
const { settingsWindow, SETTINGS_ORIGIN } = await import("../utils/settings_surface.js");
const { clear, metrics } = await import("../utils/chrome.js");
const { t } = await import("../utils/text.js");
const pages = {};
for (const name of ["settings", "display", "link", "provision"]) {
  globalThis.Page = page => { pages[name] = page; };
  await import("../page/gt/" + name + "/index.page.js");
}

const app = {};
globalThis.getApp = () => app;
const installation = "22222222-2222-4222-8222-222222222222";
const put = (name, data) => fs.writeFileSync({ path: durablePath(name), data, options: { encoding: "utf8" } });
function reset(round = false, localeTest = "") {
  clear();
  resetWidgets();
  fs.resetPlatformFiles();
  pushes.length = 0;
  app.globalData = { display: "A", localeTest };
  globalThis.testDeviceInfo = round ? { screenShape: 1, width: 480, height: 480 } : { screenShape: 0, width: 390, height: 450 };
  put(INSTALLATION_FILE, installation);
}
function visit(name, params = SETTINGS_ORIGIN) {
  const page = Object.create(pages[name]);
  page.onInit?.(params);
  page.build();
  return page;
}
const widgets = type => liveWidgets().filter(node => node.type === type);
const texts = () => widgets("text").map(node => node.props.text);
const tap = i => widgets("button")[i].props.click_func();
const nativeBack = () => assert.equal(emitKey(KEY_BACK, KEY_EVENT_CLICK), true);
function checkWindow() {
  const [viewport] = widgets("view-container");
  const { x, y, w, h, scroll_enable } = viewport.props;
  const height = viewport.children[0].props.h;
  assert.equal(scroll_enable, Number(height > h));
  assert.equal(texts().includes(t("back")), false);
  assert.equal(texts().some(s => /[›»❯]/.test(s)), false);
  const m = metrics();
  assert.ok(y >= m.originY && y + h <= m.height);
  assert.equal(x * 2 + w, m.width);
  if (m.round) {
    for (const edge of [y, y + h]) assert.ok(Math.hypot(w / 2, edge - 240) < 240);
  }
  for (const child of viewport.children) {
    const box = child.props;
    assert.ok(box.y >= 0 && box.y + box.h <= height && box.x >= 0 && box.x + box.w <= w);
  }
  let end = 0;
  for (const { props } of widgets("button")) {
    assert.ok(props.y >= end && props.h >= 44 && props.h <= h);
    end = props.y + props.h;
  }
}

for (const round of [false, true]) for (const lang of ["en-US", "ro-RO"]) {
  const shape = round ? "480" : "390";
  test("W06 menu, press, route origins and temporary choice " + shape + " " + lang, () => {
    reset(round, lang);
    const root = visit("settings");
    checkWindow();
    assert.equal(widgets("button").length, 7);
    assert.ok(texts().includes("FORREF " + BUILD_VERSION));
    assert.ok(texts().includes(lang === "ro-RO" ? "Limbă" : "Language"));
    assert.ok(texts().includes(t("activationGateClosed")));
    assert.equal(widgets("text")[1].props.text_size, 33);
    assert.equal(widgets("text")[2].props.text_size, 18);
    const label = widgets("text")[1];
    const hit = widgets("button")[0];
    const positions = JSON.stringify(liveWidgets().map(({ props: { x, y, w, h } }) => [x,y,w,h]));
    hit.emit("down");
    assert.equal(label.props.color, ACCENT);
    hit.emit("out");
    assert.equal(label.props.color, TEXT_PRIMARY);
    assert.equal(JSON.stringify(liveWidgets().map(({ props: { x, y, w, h } }) => [x,y,w,h])), positions);
    assert.equal(pushes.length, 0);
    for (const [i, route] of [[2,"provision"],[3,"link"],[5,"cautions"],[6,"neutral"],[0,"display"]]) {
      tap(i);
      assert.equal(pushes.at(-1).url, "page/gt/" + route + "/index.page");
      assert.equal(pushes.at(-1).params, i === 2 || i === 0 ? SETTINGS_ORIGIN : undefined);
    }
    visit("display", pushes.at(-1).params);
    checkWindow();
    assert.equal(widgets("text")[1].props.text_size, 29);
    const [selected, other] = widgets("button");
    selected.emit("down");
    assert.equal(widgets("text")[1].props.color, ACCENT);
    selected.emit("up");
    assert.deepEqual(widgets("image").map(n => n.props.src), ["ui/settings-selected.png", "ui/settings-check.png", "ui/settings-empty.png"]);
    other.emit("down");
    assert.equal(widgets("text")[2].props.color, ACCENT);
    other.emit("up");
    assert.equal(widgets("text")[2].props.color, TEXT_PRIMARY);
    tap(1);
    assert.equal(app.globalData.display, "C");
    assert.equal(backs.length, 1);
    root.onShow();
    assert.ok(texts().includes(t("tempDefault") + " C"));
    visit("display");
    assert.equal(widgets("image")[0].props.src, "ui/settings-empty.png");
    tap(0);
    assert.equal(app.globalData.display, "A");
    assert.equal(backs.length, 2);
  });

  test("W06 connection, documents, native parent, association and diagnostics " + shape + " " + lang, () => {
    reset(round, lang);
    const page = visit("provision");
    checkWindow();
    assert.equal(texts().slice(1, 3).join(""), installation);
    assert.equal(widgets("button").length, 4);
    tap(1);
    checkWindow();
    assert.ok(texts().join(" ").includes(t("documentTrial")));
    tap(1);
    checkWindow();
    assert.ok(texts().join(" ").includes(t("noReceivedMatches")));
    assert.ok(emitGesture(GESTURE_LEFT));
    assert.ok(page._documents && !page._documents.local);
    nativeBack();
    assert.equal(page._documents, null);
    tap(2);
    checkWindow();
    assert.ok(texts().join(" ").includes(t("documentPairAbsent")));
    tap(1);
    checkWindow();
    assert.equal(page._pairing.fileRecordOpen, true);
    nativeBack();
    tap(2);
    checkWindow();
    assert.equal(page._pairing.fsQualification, true);
    nativeBack();
    assert.equal(page._pairing.fsQualification, false);
    put(DEVICE_ASSOCIATION_FILE, "incomplete");
    page.paint();
    assert.ok(texts().join(" ").includes(t("documentPairUnreadable")));
    nativeBack();
    assert.equal(page._pairing, null);
    assert.equal(backs.length, 0);
    nativeBack();
    assert.equal(backs.length, 1);
    page.onDestroy();
  });
}

test("Locale cycle stays in place, refreshes the gate translation and never enables it", () => {
  reset();
  visit("settings");
  for (const expected of ["ro-RO", "en-US", ""]) {
    tap(1);
    assert.equal(app.globalData.localeTest, expected);
    assert.ok(texts().includes(t("activationGateClosed")));
  }
  assert.equal(pushes.length, 0);
  tap(4);
  assert.ok(texts().includes(t("activationGateOpen")));
  nativeBack();
  assert.equal(backs.length, 1);
});

test("Locked option fixtures preserve both indicators and expose no action", () => {
  reset();
  settingsWindow(metrics(), "DISPLAY", [true, false].map(selected => ({
    label: selected ? "A" : "C", selected, disabled: true, action: () => assert.fail(),
  })));
  checkWindow();
  assert.equal(widgets("button").length, 0);
  assert.deepEqual(widgets("text").slice(1).map(n => n.props.color), [ACCENT, TEXT_SECONDARY]);
  assert.equal(widgets("image").length, 3);
});

test("Existing PING verifies sequence and timeout parameter without a second request while pending", async () => {
  reset();
  const link = visit("link");
  let resolve, requests = 0;
  app.globalData.linkSocketVisit = link._visit;
  app.globalData.messaging = {
    onCall() {},
    request(message, { timeout }) {
      assert.equal(timeout, 8000);
      assert.deepEqual(message, { method: "PING", params: { seq: ++requests } });
      return new Promise(r => { resolve = r; });
    },
  };
  assert.ok(texts().includes("READY"));
  for (const seq of [1, 77]) {
    tap(0);
    link.ping();
    await Promise.resolve();
    assert.ok(texts().includes("WAIT"));
    assert.equal(widgets("button").length, 0);
    resolve({ method: "PONG", seq });
    await new Promise(r => setImmediate(r));
    assert.ok(texts().includes(seq === 1 ? "PONG" : "DOWN"));
    checkWindow();
  }
  assert.equal(requests, 2);
  nativeBack();
  link.onDestroy();
});

test("Controls → Display and Sync → Provision keep the original surfaces", () => {
  reset();
  visit("display", "");
  assert.equal(widgets("view-container").length, 0);
  assert.ok(texts().includes(t("displayTitle")));
  assert.ok(widgets("button").some(n => n.props.text === t("back")));
  clear();
  const page = visit("provision", "");
  assert.equal(widgets("view-container").length, 0);
  assert.ok(widgets("button").some(n => n.props.text === t("back")));
  page.openConfiguration();
  assert.ok(widgets("button").some(n => n.props.text === t("back")));
  page.onDestroy();
});

test("Pairing confirmation cancel and document recovery keep the stored tuple and return path", async () => {
  reset(true, "ro-RO");
  const page = visit("provision");
  tap(1);
  await tap(0);
  assert.ok(page._documents.managePairing);
  assert.ok(texts().join(" ").includes(t("documentPairAbsent")));
  tap(2);
  assert.equal(page._pairing.documents, true);
  nativeBack();
  assert.ok(page._documents);
  nativeBack();
  const association = createDeviceAssociation(fs);
  const peer = {
    watchInstallationId: installation,
    phoneInstallationId: "11111111-1111-4111-8111-111111111111",
    sessionId: "33333333-3333-4333-8333-333333333333",
  };
  assert.ok(association.commit(installation, peer));
  const before = fs.platformFile(durablePath(DEVICE_ASSOCIATION_FILE));
  tap(2);
  assert.ok(texts().join(" ").includes(t("associationKept")));
  tap(2);
  checkWindow();
  assert.ok(page._pairing.intent);
  assert.ok(texts().join(" ").includes(t("pairUnpairPrompt")));
  nativeBack();
  assert.equal(page._pairing.intent, null);
  assert.equal(fs.platformFile(durablePath(DEVICE_ASSOCIATION_FILE)), before);
  nativeBack();
  assert.equal(page._pairing, null);
  assert.equal(backs.length, 0);
  page.onDestroy();
});

test("Existing transfer diagnostics, verified summary and long catalogue remain readable after redraw", () => {
  reset(true);
  const page = visit("provision");
  page.finishPrepare(installation, { ok: false, gate: "transfer", reason: "device:timeout" }, true);
  assert.ok(texts().includes("device:timeout"));
  checkWindow();
  page.finishPrepare(installation, {
    ok: true, result: "config-verified", summaryHome: "East", summaryAway: "West", minutes: 45,
  }, true);
  assert.ok(texts().join(" ").includes("East West 45 + 45  " + t("configVerified")));
  checkWindow();
  page.openConfiguration();
  const matches = Array.from({ length: 20 }, (_, i) => ({ matchId: i + 1, label: "Ș".repeat(29) }));
  page._documents.catalogue = { matches };
  page.paint();
  checkWindow();
  assert.equal(widgets("button").length, 22);
  assert.equal(widgets("view-container")[0].props.scroll_enable, 1);
  const count = liveWidgets().length;
  for (let i = 0; i < 10; i++) page.paint();
  assert.equal(liveWidgets().length, count);
  nativeBack();
  assert.equal(widgets("button").length, 4);
  page.onDestroy();
});
