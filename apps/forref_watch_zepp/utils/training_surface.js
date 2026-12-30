import { formatTrainingClock } from "./training_session.js";
import { t } from "./text.js";
import * as ui from "@zos/ui";
import { drawScreenWidget, paintBase, removeScreenWidget, rule, textAt } from "./chrome.js";
import { bindTrainingPress, trainingButton } from "./training_press.js";
import { medium, textWidth } from "./watch_surface.js";
import { place } from "./geometry.js";
import { ACCENT, CANVAS, TEXT_PRIMARY, TEXT_SECONDARY } from "./theme.js";

export const trainingMono = "fonts/training-mono.ttf";
const inter = "fonts/inter-regular.ttf";
const semi = "fonts/inter-semibold.ttf";

// Change only the app's RGB channels and icon opacity. A full-screen shade
// would intercept the first tap or swipe and cover the native status bar.
function muted(rgb) {
  return (Math.round((rgb >> 16 & 255) / 5) << 16) |
    (Math.round((rgb >> 8 & 255) / 5) << 8) | Math.round((rgb & 255) / 5);
}

export function trainingInk(wake) {
  const paints = [];
  function watch(node, color, kind, box) {
    if (!node) return;
    if (kind !== ui.widget.BUTTON) {
      try { node.addEventListener(ui.event.CLICK_DOWN, wake); } catch { /* Gestures and lift still work. */ }
    }
    if (kind === ui.widget.IMG) {
      paints.push(dim => node.setProperty(ui.prop.MORE, { alpha: dim ? 51 : 255 }));
    } else if (color != null && color !== CANVAS) {
      paints.push(dim => {
        const base = typeof color === "function" ? color() : color;
        const tint = dim ? muted(base) : base;
        if (kind === ui.widget.BUTTON) {
          node.setProperty(ui.prop.MORE, { x: box.x, y: box.y, w: box.w, h: box.h, color: tint });
        } else node.setProperty(ui.prop.COLOR, tint);
      });
    }
  }
  function tint(dim) {
    for (const paint of paints) {
      try { paint(dim); } catch { /* Unsupported property or retired group child. */ }
    }
  }
  return { watch, wake, tint };
}

export function trainingLabel(m, y, h, value, size, color = TEXT_PRIMARY, font = inter) {
  const box = place(m, y, h, m.width - (m.round ? 132 : 48));
  return textAt(box.x, y, box.w, h, value, size, color, false, font);
}

function fitLabel(m, y, h, value, preferred) {
  const box = place(m, y, h, m.width - (m.round ? 132 : 48));
  // Uppercase captions need a wider fallback on firmware without font measurement.
  const estimate = value === value.toUpperCase() ? Array.from(value).length * preferred * 0.69 : 0;
  const measured = Math.max(estimate, textWidth(value, preferred, semi));
  return Math.min(preferred, Math.floor(preferred * (box.w - 8) / measured));
}

export function trainingCaption(m, value) {
  const y = m.round ? 62 : m.originY;
  return trainingLabel(m, y, 34, value, fitLabel(m, y, 34, value, m.round ? 22 : 20), TEXT_SECONDARY, semi);
}

// Training stages have fixed single-line lanes. Long plan-supplied names
// shrink within the lane, with ellipsis reserved for names that still do not fit.
export function trainingStageLine(m, y, h, value, preferred, { prominent = false, secondary = false, mono = false, ink } = {}) {
  const box = place(m, y, h, m.width - (m.round ? 132 : 48));
  const font = mono ? trainingMono : prominent ? medium : inter;
  const widthAt = (size) => {
    try {
      const bounds = ui.getTextLayout(value, { text_size: size, font_name: font, wrapped: 0 });
      if (bounds?.width > 0) return bounds.width;
    } catch { /* Older firmware can still render the fixed lane. */ }
    return Array.from(value).length * size * 0.75;
  };
  let size = preferred;
  while (size > 16 && widthAt(size) > box.w - 8) size -= 1;
  const color = secondary ? TEXT_SECONDARY : TEXT_PRIMARY;
  const node = drawScreenWidget(ui.widget.TEXT, {
    x: box.x, y, w: box.w, h, text: value, text_size: size, font,
    color,
    align_h: ui.align.CENTER_H, align_v: ui.align.CENTER_V, text_style: ui.text_style.ELLIPSIS,
  });
  if (ink) ink.watch(node, color);
  return node;
}

export function trainingAction(m, y, h, value, action,
  { split = false, fontSize = 34, color = TEXT_PRIMARY, width, offset = 0, put = drawScreenWidget, wake } = {}) {
  const { x, w } = place(m, y, h, Math.min(m.width - 24, width ?? (m.round ? 300 : 342)));
  if (split) rule(x, y - 1, w, 1, 0x26363b);
  if (!action) return trainingLabel(m, y, h, value, fontSize, 0x969696, medium);
  const size = Math.min(fontSize, Math.floor((w - 16) / Math.max(1, value.length) / 0.55));
  return trainingButton({ x, y: y - offset, w, h }, value, size, medium, color, action, put, wake);
}

function dotsY(m) { return m.round ? 425 : 411; }

export function trainingDots(m, selected, select, ink) {
  const y = dotsY(m);
  const dots = [];
  for (const index of [0, 1]) {
    const center = Math.floor(m.width / 2);
    const x = center + (index ? 11 : -11);
    const color = selected === index ? ACCENT : 0x64748b;
    const dot = drawScreenWidget(ui.widget.FILL_RECT, {
      x: x - 5, y: y - 5, w: 10, h: 10, radius: 5, color,
    });
    dots.push(dot);
    if (ink) ink.watch(dot, () => selected === index ? ACCENT : 0x64748b);
    let pressedOn;
    const target = drawScreenWidget(ui.widget.BUTTON, {
      x: center - 40 + index * 40, y: y - 16, w: 40, h: 32,
      normal_src: "ui/row-touch.png", press_src: "ui/row-touch.png", click_func: () => {
        const admitted = pressedOn == null || pressedOn === selected;
        pressedOn = null;
        if (admitted) select(index);
      },
    });
    bindTrainingPress(target, down => {
      if (down) pressedOn = selected;
      dot.setProperty(ui.prop.COLOR, down || selected === index ? ACCENT : 0x64748b);
    }, ink?.wake);
  }
  return index => {
    selected = index;
    dots.forEach((dot, i) => dot.setProperty(ui.prop.COLOR, i === index ? ACCENT : 0x64748b));
  };
}

// The opaque group covers Live only above the two persistent page targets.
// Group children use local coordinates. Standalone widgets use screen coordinates.
function controlsContent(m, view, warning, actions, group, ink) {
  const offset = group ? m.originY : 0;
  const put = (kind, props) => {
    const node = group ? group.createWidget(kind, props) : drawScreenWidget(kind, props);
    if (ink) ink.watch(node, props.color, kind, props);
    return node;
  };
  const label = (y, h, text, size, font = inter) => {
    const { x, w } = place(m, y, h, m.width - (m.round ? 132 : 48));
    put(ui.widget.TEXT, { x, y: y - offset, w, h, text, text_size: size, font, color: TEXT_SECONDARY,
      align_h: ui.align.CENTER_H, align_v: ui.align.CENTER_V, text_style: ui.text_style.ELLIPSIS });
  };
  const button = (y, h, text, callback) =>
    trainingAction(m, y, h, text, callback, { fontSize: h === 64 ? 32 : 34, offset, put, wake: ink?.wake });
  if (group) put(ui.widget.FILL_RECT, { x: 0, y: 0, w: m.width, h: dotsY(m) - 16 - offset, color: CANVAS });
  else {
    const base = paintBase(m);
    if (ink) ink.watch(base);
  }
  label(m.round ? 62 : m.originY, 34, t("trainControls"), m.round ? 22 : 20, semi);
  button(138, 64, t(view.paused ? "trainResume" : "trainPause").toUpperCase(), actions.toggle);
  button(246, 64, t("trainStop").toUpperCase(), actions.stop);
  if (view.paused) label(m.round ? 352 : 346, 35, t("trainPaused"), 18);
  else if (view.step.durationMs == null) button(320, 48, t("trainBlockDone"), actions.advance);
  if (warning) {
    try { label(103, 28, t(warning), 16); }
    catch { console.log("FORREF_TRAIN controls=notice-unavailable"); }
  }
}

export function trainingControls(m, view, warning, actions, { visible, standalone, ink }) {
  if (standalone) {
    controlsContent(m, view, warning, actions, null, ink);
    return null;
  }
  if (ui.widget.GROUP == null || ui.prop.VISIBLE == null) return null;
  let group;
  try {
    group = drawScreenWidget(ui.widget.GROUP, { x: 0, y: m.originY, w: m.width, h: dotsY(m) - 16 - m.originY });
    if (!group) return null;
    const display = show => {
      if (group.setProperty(ui.prop.VISIBLE, show) === false) throw new Error("visibility");
    };
    controlsContent(m, view, warning, actions, group, ink);
    display(visible);
    return display;
  } catch (err) {
    if (group) removeScreenWidget(group);
    console.log("FORREF_TRAIN controls=standalone type=" + err?.name);
    return null;
  }
}

export function trainingStatus(m, title, status, detail, actions = []) {
  paintBase(m);
  trainingCaption(m, title);
  const y = actions.length ? 128 : 165;
  trainingLabel(m, y, 62, status, fitLabel(m, y, 62, status, 31), TEXT_PRIMARY, semi);
  trainingLabel(m, y + 54, 38, detail, 21, TEXT_SECONDARY);
  actions.forEach(({ label, action }, index) => {
    const y = m.round ? 252 : 256;
    trainingAction(m, index ? y + 80 : y, index ? 62 : 72, label, action,
      { split: index > 0, width: m.round ? (index ? 300 : 320) : 342 });
  });
}

// FWATCH 181:362. Two 140px groups, 36px gap. Keep the image and
// values in separate widgets so ordinary ticks update only the text.
export function trainingLive(m, view, values, gps, ink) {
  const base = paintBase(m);
  if (ink) ink.watch(base);
  const round = m.round;
  trainingStageLine(m, round ? 93 : 69, 38, view.step.name.toUpperCase(),
    32, { prominent: true, secondary: true, ink });
  const timer = trainingStageLine(m, round ? 143 : 121, 90, values.timer,
    values.timer.length > 5 ? 66 : 80, { mono: true, ink });
  const center = Math.floor(m.width / 2);
  const y = round ? 247 : 227;
  const icon = (src, x, size) => {
    const node = drawScreenWidget(ui.widget.IMG, {
      src: "ui/train-" + src + ".png", x, y: y + (28 - size) / 2, w: size, h: size,
    });
    if (ink) ink.watch(node, null, ui.widget.IMG);
  };
  const metric = (x, w, text, size, color, digits) => {
    const node = textAt(x, y, w, 28, text, size, color, digits, medium);
    if (ink) ink.watch(node, color);
    return node;
  };
  const hr = center - 143;
  icon("heart", hr, 20);
  const heart = metric(hr + 23, 48, values.heart, 24, TEXT_PRIMARY, true);
  metric(hr + 73, 39, "bpm", 17, TEXT_SECONDARY, false);
  const extra = Math.max(0, values.distance.length - 3) * 14;
  const km = center + 46 - extra / 2;
  icon(gps ? "gps-ok" : "gps-lost", km, 12);
  const distance = metric(km + 15, 42 + extra, values.distance, 24, TEXT_PRIMARY, true);
  metric(km + 59 + extra, 28, "km", 17, TEXT_SECONDARY, false);

  // Group long plans so the number of Zepp widgets stays bounded.
  const count = Math.min(view.totalSteps, 24);
  const current = Math.floor(view.stepIndex * count / view.totalSteps);
  const width = round ? 292 : 272;
  const pitch = (width + 5) / count;
  for (let i = 0; i < count; i++) {
    const color = i === current ? ACCENT : i < current ? 0x969696 : 0x2e383b;
    const node = drawScreenWidget(ui.widget.FILL_RECT, {
      x: center - width / 2 + Math.round(i * pitch), y: round ? 300 : 282,
      w: Math.round(pitch - 5), h: 7, radius: 4,
      color,
    });
    if (ink) ink.watch(node, color);
  }
  const stage = t("trainStage") + " " + (view.stepIndex + 1) + " / " + view.totalSteps;
  const repeat = view.step.repeatTotal ? " · " + t("trainRound") + " " + view.step.repeatIndex + " / " + view.step.repeatTotal : "";
  trainingStageLine(m, round ? 309 : 291, 28, view.paused ? t("trainPaused") : stage + repeat, 18, { secondary: true, ink });
  trainingStageLine(m, round ? 347 : 331, 28, t(view.next ? "trainNext" : "trainFinalPhase"), 17,
    { secondary: true, prominent: true, ink });
  if (view.next) {
    const duration = view.next.durationMs == null ? "" : " · " + formatTrainingClock(view.next.durationMs);
    trainingStageLine(m, round ? 375 : 359, 28, view.next.name.toUpperCase() + duration, 24, { ink });
  }
  return { timer, heart, distance };
}
