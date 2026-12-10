import test from "node:test";
import assert from "node:assert/strict";
import { statSync } from "node:fs";
import { register } from "node:module";
import { inside } from "../utils/geometry.js";
import { ACCENT, CANVAS, DIVIDER, TEXT_PRIMARY, TEXT_SECONDARY } from "../utils/theme.js";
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
  assert.deepEqual(rows.map(({ text }) => text), ["SYNC", "Train", "Officiate", "Settings"]);
  assert.deepEqual(rows.map(({ text_size, color }) => [text_size, color]), [
    [20, TEXT_SECONDARY], [32, TEXT_PRIMARY], [32, TEXT_PRIMARY], [20, TEXT_SECONDARY],
  ]);
  assert.equal(widgets("text").length, 0, "no text layer can cover a touch target");
  assert.equal(widgets("image").length, 0);
  assert.ok(rows.every((row, i) => i === 0 || rows[i-1].y + rows[i-1].h < row.y));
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
    assert.equal(font, "fonts/home-mode-medium.ttf");
    assert.ok(statSync(new URL("../assets/gt.s/" + font, import.meta.url)).size > 0);
    for (const [tapX, tapY] of [[x, y], [x + w / 2, y + h / 2], [x + w - 1, y + h - 1]]) {
      tap(tapX, tapY);
      assert.deepEqual(pushes.splice(0), [{ url: targets[i] }]);
    }
  });
  assert.equal(emitKey(KEY_BACK, KEY_EVENT_CLICK), false);
  const [canvas, ...strips] = widgets("fill");
  assert.equal(canvas.color, CANVAS);
  const separators = [...new Set(strips.map(({ y }) => y))];
  assert.equal(separators.length, 3);
  for (const y of separators) {
    const line = strips.filter((strip) => strip.y === y);
    const left = line[0].x;
    const right = line.at(-1).x + line.at(-1).w;
    assert.equal(line[0].color, ACCENT);
    assert.equal(line.at(-1).color, DIVIDER);
    assert.ok(right - left <= 195);
    assert.ok(Math.abs((left + right) / 2 - 195) <= 1);
    tap(195, y);
    assert.equal(pushes.length, 0);
  }
  const count = liveWidgets().length;
  page.build();
  assert.equal(liveWidgets().length, count, "returning home does not stack input widgets");
});

test("rectangular home has Romanian labels", (t) => {
  const widgets = render(t, { locale: "ro-RO" });
  assert.deepEqual(widgets("button").map(({ text }) => text), ["SYNC", "Antrenează", "Arbitrează", "Setări"]);
});

test("round Home centers the same destinations and keeps targets out of the curved edge", (t) => {
  const view = { width: 480, height: 480, screenShape: 1, round: true };
  const widgets = render(t, { device: view });
  const rows = widgets("button");
  assert.deepEqual(rows.map(({ text }) => text), ["SYNC", "Train", "Officiate", "Settings"]);
  rows.forEach(({ x, y, w, h }) => assert.ok(inside(view, x, y, w, h)));
  const strips = widgets("fill").slice(1);
  assert.equal(new Set(strips.map(({ y }) => y)).size, 3);
  for (const y of new Set(strips.map((strip) => strip.y))) {
    assert.ok(strips.filter((strip) => strip.y === y).reduce((sum, strip) => sum + strip.w, 0) <= 240);
  }
});
