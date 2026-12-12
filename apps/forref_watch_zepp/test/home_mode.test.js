import test from "node:test";
import assert from "node:assert/strict";
import { statSync } from "node:fs";
import { register } from "node:module";
import { inside } from "../utils/geometry.js";
import { CANVAS, TEXT_PRIMARY, TEXT_SECONDARY } from "../utils/theme.js";
import { emitKey, KEY_BACK, KEY_EVENT_CLICK, liveWidgets, pushes, resetWidgets } from "./platform/zos_bundle.js";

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
  assert.deepEqual(rows.map(({ text }) => text), ["SYNC", "Train", "Officiate", "SETTINGS"]);
  assert.deepEqual(rows.map(({ text_size, color }) => [text_size, color]), [
    [24, TEXT_SECONDARY], [48, TEXT_PRIMARY], [48, TEXT_PRIMARY], [24, TEXT_SECONDARY],
  ]);
  assert.equal(widgets("text").length, 0, "no text layer can cover a touch target");
  assert.ok(rows.every((row, i) => i === 0 || rows[i-1].y + rows[i-1].h <= row.y));
  const targets = ["page/gt/sync/index.page", "page/gt/train/index.page", "page/gt/select/index.page", "page/gt/settings/index.page"];
  const tap = (x, y) => {
    const top = liveWidgets().reverse().find(({ props: p }) =>
      p.x <= x && x < p.x + p.w && p.y <= y && y < p.y + p.h);
    top?.props.click_func?.();
  };
  rows.forEach(({ x, y, w, h, font, normal_color, press_color }, i) => {
    assert.ok(inside({ width: 390, height: 450 }, x, y, w, h));
    assert.equal(normal_color, CANVAS);
    assert.notEqual(press_color, normal_color, "a tap has visible pressed feedback");
    assert.equal(font, i === 1 || i === 2 ? "fonts/home-inter-bold.ttf" : "fonts/inter-semibold.ttf");
    assert.ok(statSync(new URL("../assets/gt.s/" + font, import.meta.url)).size > 0);
    for (const [tapX, tapY] of [[x, y], [x + w / 2, y + h / 2], [x + w - 1, y + h - 1]]) {
      tap(tapX, tapY);
      assert.deepEqual(pushes.splice(0), [{ url: targets[i] }]);
    }
  });
  assert.equal(emitKey(KEY_BACK, KEY_EVENT_CLICK), false);
  assert.equal(widgets("fill")[0].color, CANVAS);
  const dividers = widgets("image");
  assert.deepEqual(dividers.map(({ x, y, w, h }) => [x, y, w, h]), [[128, 132, 134, 3], [128, 325, 134, 3]]);
  for (const { y } of dividers) tap(195, y);
  assert.equal(pushes.length, 0);
  const count = liveWidgets().length;
  page.build();
  assert.equal(liveWidgets().length, count, "returning home does not stack input widgets");
});

test("rectangular home has Romanian labels", (t) => {
  const widgets = render(t, { locale: "ro-RO" });
  assert.deepEqual(widgets("button").map(({ text }) => text), ["SYNC", "Antrenament", "Arbitrează", "SETĂRI"]);
});

test("round Home centers the same destinations and keeps targets out of the curved edge", (t) => {
  const view = { width: 480, height: 480, screenShape: 1, round: true };
  const widgets = render(t, { device: view });
  const rows = widgets("button");
  assert.deepEqual(rows.map(({ text }) => text), ["SYNC", "Train", "Officiate", "SETTINGS"]);
  assert.deepEqual(rows.map(({ text_size }) => text_size), [26.4, 50, 50, 26.4]);
  rows.forEach(({ x, y, w, h }) => assert.ok(inside(view, x, y, w, h)));
  const dividers = widgets("image");
  assert.deepEqual(dividers.map(({ x, y, w, h }) => [x, y, w, h]), [[162.5, 148, 155, 3], [162.5, 335, 155, 3]]);
});
