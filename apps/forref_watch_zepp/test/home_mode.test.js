import test from "node:test";
import assert from "node:assert/strict";
import { statSync } from "node:fs";
import { register } from "node:module";
import { inside } from "../utils/geometry.js";
import { ACCENT, CANVAS, TEXT_PRIMARY, TEXT_SECONDARY } from "../utils/theme.js";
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
  const labels = widgets("text");
  assert.deepEqual(labels.map((label) => label.text), ["Train", "Officiate", "Settings"]);
  assert.deepEqual(labels.map((label) => [label.text_size, label.h, label.color]), [
    [32, 40, TEXT_PRIMARY], [32, 40, TEXT_PRIMARY], [20, 28, TEXT_SECONDARY],
  ]);
  assert.ok(labels.every((label) => label.align_h === "center-h" && label.align_v === "center-v"));
  const rows = widgets("button");
  assert.deepEqual(rows.map(({ x, y, w, h }) => [x, y, w, h]), [
    [32, 96, 326, 96], [32, 225, 326, 96], [32, 354, 326, 64],
  ]);
  rows.forEach((row, i) => {
    const label = labels[i];
    assert.ok(inside({ width: 390, height: 450 }, row.x, row.y, row.w, row.h));
    assert.equal(label.y + label.h / 2, row.y + row.h / 2);
    assert.equal(label.x + label.w / 2, row.x + row.w / 2);
    assert.equal(row.normal_color, CANVAS);
    row.click_func();
  });
  assert.deepEqual(pushes.map(({ url }) => url), [
    "page/gt/train/index.page", "page/gt/select/index.page", "page/gt/settings/index.page",
  ]);
  assert.equal(emitKey(KEY_BACK, KEY_EVENT_CLICK), false);
  assert.deepEqual(widgets("image").map(({ x, y, w, h }) => [x, y, w, h]), [
    [35, 208, 320, 1], [35, 337, 320, 1],
  ]);
  assert.equal(widgets("fill").length, 1);
  assert.equal(widgets("fill")[0].color, CANVAS);
  const assets = [...labels.map(({ font }) => font), ...widgets("image").map(({ src }) => src)];
  assert.deepEqual([...new Set(assets)], ["fonts/home-mode-medium.ttf", "image/home-gradient-divider.png"]);
  for (const asset of new Set(assets)) {
    assert.ok(statSync(new URL("../assets/gt.s/" + asset, import.meta.url)).size > 0);
  }
});

test("rectangular home has Romanian labels", (t) => {
  const widgets = render(t, { locale: "ro-RO" });
  assert.deepEqual(widgets("text").map(({ text }) => text), ["Antrenament", "Arbitraj", "Setări"]);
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
