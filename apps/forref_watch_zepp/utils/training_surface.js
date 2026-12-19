import * as ui from "@zos/ui";
import { drawScreenWidget, paintBase, rule, textAt } from "./chrome.js";
import { bindTrainingPress, pressedInk, trainingButton, TRAIN_PRESS } from "./training_press.js";
import { medium } from "./watch_surface.js";
import { place } from "./geometry.js";
import { ACCENT, TEXT_PRIMARY, TEXT_SECONDARY } from "./theme.js";

export const trainingMono = "fonts/training-mono.ttf";
const inter = "fonts/inter-regular.ttf";
const semi = "fonts/inter-semibold.ttf";

export function trainingLabel(m, y, h, value, size, color = TEXT_PRIMARY, font = inter) {
  const box = place(m, y, h, m.width - (m.round ? 132 : 48));
  return textAt(box.x, y, box.w, h, value, size, color, false, font);
}

export function trainingCaption(m, value) {
  return trainingLabel(m, m.round ? 62 : m.originY, 34, value, m.round ? 22 : 20, TEXT_SECONDARY, semi);
}

// Training stages have fixed single-line lanes. Long plan-supplied names
// shrink within the lane, with ellipsis reserved for names that still do not fit.
export function trainingStageLine(m, y, h, value, preferred, { prominent = false, secondary = false, mono = false } = {}) {
  const box = place(m, y, h, m.width - (m.round ? 132 : 48));
  const font = mono ? trainingMono : prominent ? semi : inter;
  const widthAt = (size) => {
    try {
      const bounds = ui.getTextLayout(value, { text_size: size, font_name: font, wrapped: 0 });
      if (bounds?.width > 0) return bounds.width;
    } catch { /* Older firmware can still render the fixed lane. */ }
    return Array.from(value).length * size * 0.75;
  };
  let size = preferred;
  while (size > 16 && widthAt(size) > box.w - 8) size -= 1;
  return drawScreenWidget(ui.widget.TEXT, {
    x: box.x, y, w: box.w, h, text: value, text_size: size, font,
    color: secondary ? TEXT_SECONDARY : TEXT_PRIMARY,
    align_h: ui.align.CENTER_H, align_v: ui.align.CENTER_V, text_style: ui.text_style.ELLIPSIS,
  });
}

export function trainingAction(m, y, h, value, action,
  { split = false, fontSize = 34, color = TEXT_PRIMARY, width = m.round ? 300 : 342 } = {}) {
  const { x, w } = place(m, y, h, Math.min(m.width - 24, width));
  if (split) rule(x, y - 1, w, 1, 0x26363b);
  if (!action) return trainingLabel(m, y, h, value, fontSize, 0x969696, medium);
  const size = Math.min(fontSize, Math.floor((w - 16) / Math.max(1, value.length) / 0.55));
  return trainingButton({ x, y, w, h }, value, size, medium, color, action);
}

export function trainingDots(m, selected, select) {
  const y = m.round ? 425 : 411;
  for (const index of [0, 1]) {
    const center = Math.floor(m.width / 2);
    const x = center + (index ? 11 : -11);
    const color = selected === index ? ACCENT : 0x64748b;
    const square = drawScreenWidget(ui.widget.FILL_RECT, {
      x: x - 5, y: y - 5, w: 10, h: 10, color: 0,
    });
    const dot = drawScreenWidget(ui.widget.FILL_RECT, {
      x: x - 5, y: y - 5, w: 10, h: 10, radius: 5, color,
    });
    const target = drawScreenWidget(ui.widget.BUTTON, {
      x: center - 40 + index * 40, y: y - 16, w: 40, h: 32,
      normal_src: "ui/row-touch.png", press_src: "ui/row-touch.png", click_func: () => select(index),
    });
    const held = pressedInk(color);
    bindTrainingPress(target, down => {
      square.setProperty(ui.prop.COLOR, down ? TRAIN_PRESS : 0);
      dot.setProperty(ui.prop.COLOR, down ? held : color);
    });
  }
}

export function trainingStatus(m, title, status, detail, actions = []) {
  paintBase(m);
  trainingCaption(m, title);
  const y = actions.length ? 128 : 165;
  trainingLabel(m, y, 62, status, 31, TEXT_PRIMARY, semi);
  trainingLabel(m, y + 54, 38, detail, 21, TEXT_SECONDARY);
  actions.forEach(({ label, action }, index) => {
    const y = m.round ? 252 : 256;
    trainingAction(m, index ? y + 80 : y, index ? 62 : 72, label, action,
      { split: index > 0, width: m.round ? (index ? 300 : 320) : 342 });
  });
}
