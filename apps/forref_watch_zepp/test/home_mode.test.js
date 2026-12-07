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

test("Bip 6 paints the three Figma rows and each full touch target opens the right page", (t) => {
  const widgets = render(t);
  const rows = widgets("button");
  assert.deepEqual(rows.map(({ text }) => text), ["Train", "Officiate", "Settings"]);
  assert.deepEqual(rows.map(({ text_size, color }) => [text_size, color]), [
    [32, TEXT_PRIMARY], [32, TEXT_PRIMARY], [20, TEXT_SECONDARY],
  ]);
  assert.equal(widgets("text").length, 0, "no text layer can cover a touch target");
  assert.equal(widgets("image").length, 0);
  assert.deepEqual(rows.map(({ x, y, w, h }) => [x, y, w, h]), [
    [32, 96, 326, 96], [32, 225, 326, 96], [32, 354, 326, 64],
  ]);
  const targets = ["page/gt/train/index.page", "page/gt/select/index.page", "page/gt/settings/index.page"];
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
  assert.ok(strips.every(({ y }) => y === 208 || y === 337));
  for (const y of [208, 337]) {
    const line = strips.filter((strip) => strip.y === y);
    assert.equal(line[0].color, ACCENT);
    assert.equal(line.at(-1).color, DIVIDER);
    let next = 35;
    for (const { x, w, h } of line) {
      assert.equal(x, next);
      assert.equal(h, 2);
      next += w;
    }
    assert.equal(next, 355);
    tap(195, y);
    assert.equal(pushes.length, 0);
  }
  const count = liveWidgets().length;
  page.build();
  assert.equal(liveWidgets().length, count, "returning home does not stack input widgets");
});

test("rectangular home has Romanian labels", (t) => {
  const widgets = render(t, { locale: "ro-RO" });
  assert.deepEqual(widgets("button").map(({ text }) => text), ["Antrenează", "Arbitrează", "Setări"]);
});

test("round home keeps its old order, subtitles and solid rules", (t) => {
  const widgets = render(t, { device: { width: 480, height: 480, screenShape: 1 } });
  assert.deepEqual(widgets("text").map(({ text }) => text), [
    "OFFICIATE", "Start Match & Live Controls",
    "TRAIN", "Fitness & Drills Tracker",
    "SETTINGS", "Installation UUID",
  ]);
  assert.ok(widgets("text").every((label) => !("font" in label)));
  assert.equal(widgets("image").length, 0);
  assert.deepEqual(widgets("fill").map(({ color }) => color), [CANVAS, ACCENT, ACCENT]);
});
