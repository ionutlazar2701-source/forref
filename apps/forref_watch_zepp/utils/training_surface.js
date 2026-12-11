import { widget } from "@zos/ui";
import { drawScreenWidget, paintBase, rule, textAt, zoneButton } from "./chrome.js";
import { place } from "./geometry.js";
import { TEXT_PRIMARY, TEXT_SECONDARY } from "./theme.js";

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

export function trainingAction(m, y, h, value, action, { split = false, fontSize = 34, color = TEXT_PRIMARY } = {}) {
  const box = place(m, y, h, m.width - (m.round ? 132 : 48));
  if (split) rule(box.x, y - 1, box.w, 1, 0x26363b);
  if (!action) return trainingLabel(m, y, h, value, fontSize, 0x777777, semi);
  return zoneButton(box.x, y, box.w, h, action, "", m, {
    text: value, size: Math.min(fontSize, Math.floor((box.w - 24) / Math.max(1, value.length) / 0.55)),
    color, font: semi,
  });
}

export function trainingDots(m, selected, select) {
  const y = m.round ? 396 : 392;
  for (const index of [0, 1]) {
    const x = Math.floor(m.width / 2) - 40 + index * 40;
    const active = selected === index;
    const size = active ? 10 : 8;
    drawScreenWidget(widget.IMG, {
      x: x + (40 - size) / 2, y: y + (32 - size) / 2, w: size, h: size,
      src: active ? "ui/training-dot-current.png" : "ui/training-dot-previous.png",
    });
    drawScreenWidget(widget.BUTTON, {
      x, y, w: 40, h: 32, normal_src: "ui/row-touch.png", press_src: "ui/row-touch.png",
      click_func: () => select(index),
    });
  }
}

export function trainingStatus(m, title, status, detail, actions = []) {
  paintBase(m);
  trainingCaption(m, title);
  const y = actions.length ? 128 : 165;
  trainingLabel(m, y, 62, status, 31, TEXT_PRIMARY, semi);
  trainingLabel(m, y + 54, 38, detail, 21, TEXT_SECONDARY);
  actions.forEach(({ label, action }, index) => trainingAction(m, 253 + index * 72, 72, label, action, { split: index > 0 }));
}
