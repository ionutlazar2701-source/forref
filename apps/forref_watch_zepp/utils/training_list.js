import * as ui from "@zos/ui";
import { bindTrainingPress, cancelTrainingPress, pressedInk, trainingButton, TRAIN_PRESS } from "./training_press.js";
import { drawScreenWidget, paintBase } from "./chrome.js";
import { place } from "./geometry.js";
import { formatTrainingClock } from "./training_session.js";
import { medium } from "./watch_surface.js";
import { trainingAction, trainingLabel, trainingMono } from "./training_surface.js";
import { ACCENT, CANVAS, TEXT_PRIMARY, TEXT_SECONDARY } from "./theme.js";

export function trainingPlanDuration(plan) {
  // Sum each validated group once. Expanding every repetition is only
  // needed when the training execution is created.
  let total = 0;
  for (const block of plan.blocks) {
    if (block.role === "repeat") {
      for (const child of block.blocks) {
        if (child.durationMs == null) return "—";
        total += block.repetitions * child.durationMs;
      }
    } else {
      if (block.durationMs == null) return "—";
      total += block.durationMs;
    }
  }
  return formatTrainingClock(total);
}

// SCROLL_LIST only reports a completed selection. Use the same native
// scrolling viewport as short lists, recycling one small set of row widgets.
// A row that moves while the finger is down must not open its new workout.
function workoutRows(m, y, bottom, rows) {
  const long = rows.length > 8;
  const { x, w, h } = place(m, y, bottom - y, m.round ? 320 : 342);
  const size = long ? 28 : m.round ? 36 : 34;
  const capacity = Math.max(1, Math.floor((w - 10) / (size * 0.62)));
  let height = 0;
  const layout = rows.map(row => {
    const rowHeight = long ? 111 : Math.max(112, Math.ceil(row.label.length / capacity) * (size + 8) + 40);
    const box = { x: 0, y: height, w, h: rowHeight };
    height += rowHeight;
    return box;
  });
  const count = long ? Math.min(rows.length, Math.ceil(h / layout[0].h) + 3) : rows.length;
  const cells = [];
  let first = 0;
  let cancelRow;
  function scroll(info) {
    if (cancelRow) cancelRow();
    if (count === rows.length || cells.length !== count || !Number.isFinite(info?.yoffset)) return;
    const start = Math.max(0, Math.min(rows.length - count, Math.floor(Math.abs(info.yoffset) / layout[0].h) - 1));
    if (start === first) return;
    first = start;
    for (let i = first; i < first + count; i++) cells[i % count](i);
  }
  const viewport = drawScreenWidget(ui.widget.VIEW_CONTAINER, {
    x, y, w, h, scroll_enable: height > h ? 1 : 0, bounce: 0, modal: 0,
    scroll_frame_func: scroll, scroll_complete_func: scroll,
  });
  const put = (type, props) => viewport.createWidget(type, props);
  put(ui.widget.FILL_RECT, { x: 0, y: 0, w, h: Math.max(h, height), color: CANVAS });
  const heldDetail = pressedInk(TEXT_SECONDARY);
  for (let index = 0; index < count; index++) {
    let current = index;
    let touched;
    const content = (i, detail) => ({
      x: 5, y: layout[i].y + (detail ? layout[i].h - 34 : 2),
      w: w - 10, h: detail ? 30 : layout[i].h - 36,
      text: detail ? rows[i].detail : rows[i].label,
    });
    const text = (detail, color, text_size) => put(ui.widget.TEXT, {
      ...content(index, detail), color, text_size, font: "fonts/inter-regular.ttf",
      align_h: m.round || long ? ui.align.CENTER_H : ui.align.LEFT, align_v: ui.align.CENTER_V,
      text_style: ui.text_style.WRAP,
    });
    const bg = put(ui.widget.FILL_RECT, { ...layout[index], color: CANVAS });
    const name = text(false, TEXT_PRIMARY, size);
    const detail = text(true, TEXT_SECONDARY, long ? 18 : 20);
    if (!long && index < count - 1) put(ui.widget.FILL_RECT, {
      x: 0, y: layout[index].y + layout[index].h - 1, w, h: 1, color: 0x26363b,
    });
    const button = put(ui.widget.BUTTON, {
      ...layout[index], normal_src: "ui/row-touch.png", press_src: "ui/row-touch.png",
      click_func: () => { if (touched == null || touched === current) rows[current].action(); },
    });
    bindTrainingPress(button, down => {
      if (down) touched = current;
      cancelRow = down ? () => {
        touched = -1;
        cancelTrainingPress();
      } : null;
      bg.setProperty(ui.prop.COLOR, down ? TRAIN_PRESS : CANVAS);
      name.setProperty(ui.prop.COLOR, down ? pressedInk(TEXT_PRIMARY) : TEXT_PRIMARY);
      detail.setProperty(ui.prop.COLOR, down ? heldDetail : TEXT_SECONDARY);
    });
    cells.push(i => {
      if (i === current) return;
      bg.setProperty(ui.prop.MORE, layout[i]);
      name.setProperty(ui.prop.MORE, content(i, false));
      detail.setProperty(ui.prop.MORE, content(i, true));
      button.setProperty(ui.prop.MORE, layout[i]);
      current = i;
    });
  }
  return viewport;
}

function previewRows(m, y, bottom, rows) {
  const box = place(m, y, bottom - y, m.width - (m.round ? 152 : 48));
  const size = 25;
  const lineHeight = size + 8;
  const labelCapacity = (width) => Math.max(1, Math.floor(width / (size * 0.62)));
  const heights = rows.map(({ label, duration }) => Math.max(43,
    Math.ceil(label.length / labelCapacity(duration ? box.w - 118 : box.w)) * lineHeight + 10));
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
  rows.forEach(({ label, duration, inset }, index) => {
    const h = heights[index];
    if (duration) {
      text(label, top + 2, h - 4, size, TEXT_PRIMARY, { x: inset ? 20 : 5, w: box.w - 114, align_h: ui.align.LEFT });
      text(duration, top + 2, h - 4, 22, TEXT_PRIMARY, {
        x: box.w - 104, w: 99, font: trainingMono, align_h: ui.align.RIGHT,
      });
    } else {
      text(label, top + 2, h - 4, size, TEXT_PRIMARY);
    }
    if (index < rows.length - 1) put(ui.widget.FILL_RECT, { x: 0, y: top + h - 1, w: box.w, h: 1, color: 0x26363b });
    top += h;
  });
  return viewport;
}

export function paintPreparedPlans(m, title, rows) {
  paintBase(m);
  const top = m.round ? 54 : m.originY;
  trainingLabel(m, top, 36, title, m.round ? 22 : 20, TEXT_SECONDARY, "fonts/inter-semibold.ttf");
  const bottom = m.height - (m.round ? 63 : 18);
  return workoutRows(m, top + 43, bottom, rows);
}

export function paintPlanPreview(m, title, duration, rows, start) {
  paintBase(m);
  const top = m.round ? 60 : m.originY;
  trainingLabel(m, top, 37, title.toUpperCase(), m.round ? 22 : 20, TEXT_SECONDARY, "fonts/inter-semibold.ttf");
  trainingLabel(m, top + 40, 68, duration, 65, TEXT_PRIMARY, trainingMono);
  // W03 positions the START label at y=377 with a 44 px line on both
  // reference displays. Keep a wider touch target inside the curved edge.
  const scale = Math.min(m.width / (m.round ? 480 : 390), m.height / (m.round ? 480 : 450));
  const footer = Math.round(368 * scale);
  previewRows(m, top + 110, start ? footer : m.height - 65, rows);
  if (start?.action && start.primary) {
    const h = Math.round(62 * scale);
    const { x, w } = place(m, footer, h, Math.round((m.round ? 270 : 354) * scale));
    trainingButton({ x, y: footer, w, h }, start.label, Math.round(40 * scale), medium, ACCENT, start.action);
  } else if (start?.action) {
    trainingAction(m, footer, 62, start.label, start.action, { fontSize: m.round ? 22 : 20, color: ACCENT });
  }
}
