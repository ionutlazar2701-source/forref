import * as ui from "@zos/ui";
import { drawScreenWidget, paintBase } from "./chrome.js";
import { place } from "./geometry.js";
import { expandTrainingPlan, formatTrainingClock } from "./training_session.js";
import { trainingAction, trainingLabel, trainingMono } from "./training_surface.js";
import { ACCENT, CANVAS, TEXT_PRIMARY, TEXT_SECONDARY } from "./theme.js";

export function trainingPlanDuration(plan) {
  const steps = expandTrainingPlan(plan);
  if (steps.some((step) => step.durationMs == null)) return "—";
  return formatTrainingClock(steps.reduce((ms, step) => ms + step.durationMs, 0));
}

function paintRows(m, y, bottom, rows, preview) {
  const box = place(m, y, bottom - y, m.width - (m.round ? 152 : 48));
  const size = preview ? 25 : m.round ? 36 : 34;
  const lineHeight = size + 8;
  const labelCapacity = (width) => Math.max(1, Math.floor(width / (size * 0.62)));
  const heights = rows.map(({ label, detail, duration }) => Math.max(preview ? 43 : 112,
    Math.ceil(label.length / labelCapacity(duration ? box.w - 118 : box.w)) * lineHeight + (detail ? 30 : 0) + 10));
  const contentH = heights.reduce((total, h) => total + h, 0);
  const viewport = drawScreenWidget(ui.widget.VIEW_CONTAINER, {
    x: box.x, y, w: box.w, h: box.h, scroll_enable: contentH > box.h ? 1 : 0, bounce: 0, modal: 0,
  });
  const put = (kind, props) => viewport.createWidget(kind, props);
  put(ui.widget.FILL_RECT, { x: 0, y: 0, w: box.w, h: Math.max(box.h, contentH), color: CANVAS });
  const left = m.round ? ui.align.CENTER_H : ui.align.LEFT;
  const text = (value, top, h, fontSize, color, props = {}) => put(ui.widget.TEXT, {
    x: 5, y: top, w: box.w - 10, h, text: value, text_size: fontSize, color,
    align_h: left, align_v: ui.align.CENTER_V, text_style: ui.text_style.WRAP,
    font: "fonts/inter-regular.ttf", ...props,
  });
  let top = 0;
  rows.forEach(({ label, detail, action, duration, inset }, index) => {
    const h = heights[index];
    if (duration) {
      text(label, top + 2, h - 4, size, TEXT_PRIMARY, { x: inset ? 20 : 5, w: box.w - 114, align_h: ui.align.LEFT });
      text(duration, top + 2, h - 4, 22, TEXT_PRIMARY, {
        x: box.w - 104, w: 99, font: trainingMono, align_h: ui.align.RIGHT,
      });
    } else {
      text(label, top + 2, h - (detail ? 34 : 4), size, TEXT_PRIMARY);
    }
    if (detail) text(detail, top + h - 34, 30, 20, TEXT_SECONDARY);
    if (index < rows.length - 1) put(ui.widget.FILL_RECT, { x: 0, y: top + h - 1, w: box.w, h: 1, color: 0x26363b });
    if (action) put(ui.widget.BUTTON, { x: 0, y: top, w: box.w, h, normal_src: "ui/row-touch.png",
      press_src: "ui/row-touch.png", click_func: action });
    top += h;
  });
}

export function paintPreparedPlans(m, title, rows) {
  paintBase(m);
  const top = m.round ? 54 : m.originY;
  trainingLabel(m, top, 36, title, m.round ? 22 : 20, TEXT_SECONDARY, "fonts/inter-semibold.ttf");
  paintRows(m, top + 43, m.height - (m.round ? 63 : 18), rows, false);
}

export function paintPlanPreview(m, title, duration, rows, start) {
  paintBase(m);
  const top = m.round ? 60 : m.originY;
  trainingLabel(m, top, 37, title.toUpperCase(), m.round ? 22 : 20, TEXT_SECONDARY, "fonts/inter-semibold.ttf");
  trainingLabel(m, top + 40, 68, duration, 65, TEXT_PRIMARY, trainingMono);
  const footer = m.height - (m.round ? 116 : 87);
  paintRows(m, top + 110, start ? footer : m.height - 65, rows, true);
  if (start) {
    trainingAction(m, footer, 62, start.label, start.action, { fontSize: m.round ? 22 : 20, color: ACCENT });
  }
}
