import test from "node:test";
import assert from "node:assert/strict";
import { statSync } from "node:fs";
import { register } from "node:module";
import { inside } from "../utils/geometry.js";
import { ACCENT, CANVAS, TEXT_PRIMARY, TEXT_SECONDARY } from "../utils/theme.js";
import { emitKey, KEY_BACK, KEY_EVENT_CLICK, liveWidgets, pushes, resetWidgets, prop } from "./platform/zos_bundle.js";

register("./platform/zos_hooks.js", import.meta.url);
let page;
globalThis.Page = (spec) => { page = spec; };
await import("../page/gt/home/index.page.js");
delete globalThis.Page;

function render(t, { locale = "", device } = {}) {
  const app = { globalData: { display: "A", localeTest: locale } };
  globalThis.getApp = () => app;
  globalThis.testDeviceInfo = device;
  t.after(() => {
    resetWidgets();
    pushes.length = 0;
    delete globalThis.getApp;
    delete globalThis.testDeviceInfo;
  });
  page.build();
  return (type) => liveWidgets().filter((node) => node.type === type).map((node) => node.props);
}

test("Bip 6 paints four rows in the chosen order and each full touch target opens the right page", (t) => {
  const widgets = render(t);
  const rows = widgets("button");
  assert.deepEqual(widgets("text").map(({ text }) => text), ["SYNC", "TRAIN", "OFFICIATE", "SETTINGS"]);
  assert.deepEqual(widgets("text").map(({ text_size, color }) => [text_size, color]), [
    [20, TEXT_SECONDARY], [40.8, TEXT_PRIMARY], [40.8, TEXT_PRIMARY], [20, TEXT_SECONDARY],
  ]);
  assert.equal(rows.length, 4);
  assert.ok(rows.every((row, i) => i === 0 || rows[i-1].y + rows[i-1].h <= row.y));
  const targets = ["page/gt/sync/index.page", "page/gt/train/index.page", "page/gt/select/index.page", "page/gt/settings/index.page"];
  const tap = (x, y) => {
    const top = liveWidgets().reverse().find(({ props: p }) =>
      p.x <= x && x < p.x + p.w && p.y <= y && y < p.y + p.h);
    top?.props.click_func?.();
  };
  rows.forEach(({ x, y, w, h, normal_src, press_src }, i) => {
    assert.ok(inside({ width: 390, height: 450 }, x, y, w, h));
    const label = widgets("text")[i];
    const font = label.font;
    assert.equal(normal_src, "ui/row-touch.png");
    assert.equal(press_src, normal_src);
    assert.equal(font, i === 1 || i === 2 ? "fonts/home-inter-bold.ttf" : "fonts/home-aux.ttf");
    assert.equal(label.y - y - Math.round((h - label.h) / 2), [0, 2, -9, 0][i]);
    const button = liveWidgets().filter(node => node.type === "button")[i];
    const initial = { ...label };
    for (const release of ["up", "out"]) {
      button.emit("down");
      assert.deepEqual(label, { ...initial, color: ACCENT });
      button.emit(release);
      assert.deepEqual(label, initial);
      assert.deepEqual(pushes, []);
    }
    assert.ok(statSync(new URL("../assets/gt.s/" + font, import.meta.url)).size > 0);
    for (const [tapX, tapY] of [[x, y], [x + w / 2, y + h / 2], [x + w - 1, y + h - 1]]) {
      tap(tapX, tapY);
      assert.deepEqual(pushes.splice(0).map(p => p.url), [targets[i]]);
      page.onHide(); // Simulate leaving Home before testing the next touch.
      page.onShow();
      assert.equal(widgets("view-container").length, 0);
    }
  });
  assert.equal(emitKey(KEY_BACK, KEY_EVENT_CLICK), false);
  assert.equal(widgets("fill")[0].color, CANVAS);
  assert.deepEqual(widgets("image"), []);
  assert.deepEqual(rows.slice(1).map((row, i) => row.y - rows[i].y - rows[i].h), [3, 0, 3]);
  for (const i of [0, 2]) tap(195, rows[i].y + rows[i].h);
  assert.equal(pushes.length, 0);
  const count = liveWidgets().length;
  page.build();
  assert.equal(liveWidgets().length, count, "returning home does not stack input widgets");
});

test("Home shows localized Loading before navigation even without the native timer", (t) => {
  const widgets = render(t, { locale: "ro-RO" });
  globalThis.forrefTimerUnavailable = true;
  t.after(() => { delete globalThis.forrefTimerUnavailable; page.onDestroy(); });
  const queued = [];
  t.mock.method(globalThis, "setTimeout", (run, delay) => queued.push({ run, delay }));
  const rows = widgets("button");
  rows[2].click_func();
  rows[1].click_func();
  assert.equal(queued.length, 1);
  assert.ok(queued[0].delay > 0 && queued[0].delay < 50);
  assert.deepEqual(pushes, []);
  assert.equal(widgets("text").at(-1).text, "Se încarcă meciul…");
  assert.equal(widgets("view-container")[0].y, 64);
  assert.equal(widgets("fill")[0].y, 64);
  assert.equal(widgets("image")[0].y + 64, 184);
  page.onHide();
  queued[0].run();
  assert.deepEqual(pushes, []);
  assert.equal(widgets("view-container").length, 0);
  rows[1].click_func();
  assert.deepEqual(widgets("text").slice(-2).map(node => node.text), ["Se încarcă", "antrenamentul…"]);
  queued[1].run();
  queued[1].run();
  assert.deepEqual(pushes.map(p => p.url), ["page/gt/train/index.page"]);
});

test("rectangular home has Romanian labels", (t) => {
  const widgets = render(t, { locale: "ro-RO" });
  assert.deepEqual(widgets("text").map(({ text }) => text), ["SYNC", "ANTRENAMENT", "ARBITREAZĂ", "SETĂRI"]);
});

test("round Home centers the same destinations and keeps targets out of the curved edge", (t) => {
  const view = { width: 480, height: 480, screenShape: 1, round: true };
  const widgets = render(t, { device: view });
  const rows = widgets("button");
  rows[2].click_func();
  const panel = liveWidgets().find(node => node.type === "view-container");
  assert.equal(panel.children[1].props.src, "ui/loading-0.png");
  assert.equal(panel.children[2].props.text, "Loading match…");
  assert.equal(panel.children[2].props.y, 239);
  const dots = panel.children[1].props;
  assert.deepEqual([dots.x, dots.y, dots.w, dots.h], [205, 199, 70, 14]);
  const label = panel.children[2].props;
  assert.ok(inside(view, label.x, label.y, label.w, label.h));
  page.onHide();
  assert.deepEqual(widgets("text").map(({ text }) => text), ["SYNC", "TRAIN", "OFFICIATE", "SETTINGS"]);
  assert.deepEqual(widgets("text").map(({ text_size }) => text_size), [22, 42.5, 42.5, 22]);
  rows.forEach(({ x, y, w, h }) => assert.ok(inside(view, x, y, w, h)));
  assert.deepEqual(widgets("image"), []);
  assert.deepEqual(rows.slice(1).map((row, i) => row.y - rows[i].y - rows[i].h), [3, 0, 3]);
});

test("Loading uses the three Figma frames and cancels animation on exit", t => {
  const timers = [];
  prop.SRC = "src";
  t.after(() => { delete prop.SRC; });
  t.mock.method(globalThis, "setTimeout", (run, delay) => timers.push({ run, delay }));
  t.mock.method(globalThis, "clearTimeout", () => {});
  const widgets = render(t);
  widgets("button")[1].click_func();
  const dots = widgets("image")[0];
  const label = widgets("text").at(-1);
  assert.deepEqual([dots.x, dots.y + 64, dots.w, dots.h], [160, 184, 70, 14]);
  assert.deepEqual([label.text, label.y + 64, label.text_size, label.font],
    ["Loading workout…", 224, 32, "fonts/inter-semibold.ttf"]);
  for (const [i, phase] of [0, 1, 2, 0].entries()) {
    assert.equal(dots.src, "ui/loading-" + phase + ".png");
    assert.equal(timers[i].delay, 480);
    if (i < 3) timers[i].run();
  }
  page.onHide();
  timers[3].run();
  assert.equal(timers.length, 4);
  assert.equal(widgets("image").length, 1);
  page.onShow();
  assert.equal(widgets("image").length, 0);
});

test("Home keeps one workout panel until Train can paint its first list without another timer", async (t) => {
  const widgets = render(t);
  let train;
  globalThis.Page = spec => { train = Object.create(spec); };
  t.after(() => {
    delete globalThis.Page;
    delete globalThis.forrefDeferTimers;
    delete globalThis.forrefDeferredTimer;
  });
  await import("../page/gt/train/index.page.js");
  globalThis.forrefDeferTimers = true;
  widgets("button")[1].click_func();
  const panel = widgets("image")[0];
  assert.ok(panel);
  assert.equal(pushes.length, 0);
  globalThis.forrefDeferredTimer();
  assert.equal(pushes.length, 1);
  page.onHide();
  assert.deepEqual(widgets("image"), [panel]);
  globalThis.forrefDeferredTimer = null;
  train.onInit(pushes[0].params);
  train.build();
  assert.equal(globalThis.getApp().globalData.trainPending, null);
  assert.equal(globalThis.forrefDeferredTimer, null);
  assert.equal(widgets("image").length, 0);
  assert.ok(widgets("text").some(p => p.text === "TRAIN"));
  page.onShow();
});
