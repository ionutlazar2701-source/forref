import { align, text_style, widget } from "@zos/ui";
import * as ui from "@zos/ui";
import { drawScreenWidget, paintBase, rule, zoneButton } from "./chrome.js";
import { place } from "./geometry.js";
import { TEXT_PRIMARY } from "./theme.js";

export const MASTER_SECONDARY = 0x969696;
export const MASTER_LINE = 0x26363b;
export const MASTER_MONO = "fonts/training-mono.ttf";
export const MASTER_RED_CARD = 0xff3b30;
export const MASTER_YELLOW_CARD = 0xffd600;
const inter = "fonts/inter-semibold.ttf";
const rowFont = "fonts/inter-regular.ttf";

function fit(value, box, max, font, min = 15) {
  let size = max;
  const widthAt = (current) => {
    try {
      const measured = ui.getTextLayout(value, { text_size: current, font_name: font, wrapped: 0 });
      if (measured?.width > 0) return measured.width;
    } catch { /* Older firmware can still render the fixed box. */ }
    return Array.from(value).length * current * 0.65;
  };
  if (widthAt(size) <= box.w - 8) return size;
  while (size > min && widthAt(size) > box.w - 8) size -= 1;
  return size;
}

function masterBox(m, y, h, width) {
  return place(m, y, h, width || m.width - (m.round ? 132 : 40));
}

export function masterText(m, y, h, value, size, { color = TEXT_PRIMARY, width, font = inter, box } = {}) {
  const pos = box || masterBox(m, y, h, width);
  return drawScreenWidget(widget.TEXT, {
    x: pos.x, y, w: pos.w, h, text: value, text_size: fit(value, pos, size, font, 13),
    color, font, align_h: align.CENTER_H, align_v: align.CENTER_V, text_style: text_style.ELLIPSIS,
  });
}

export function masterAction(m, y, h, value, size, action, { color = TEXT_PRIMARY, box, name } = {}) {
  const pos = box || masterBox(m, y, h);
  if (!action) return masterText(m, y, h, value, size, { box: pos, color: MASTER_SECONDARY });
  return zoneButton(pos.x, y, pos.w, h, action, name, m, {
    text: value, color, font: inter, inset: 12, size: fit(value, pos, size, inter),
  });
}

export function masterTouch(x, y, w, h, action) {
  if (!action) return null;
  return drawScreenWidget(widget.BUTTON, {
    x, y, w, h, normal_src: "ui/row-touch.png", press_src: "ui/row-touch.png", click_func: action,
  });
}

export function masterTitle(m, value, size, y = m.round ? 62 : m.originY) {
  paintBase(m);
  return masterText(m, y, 34, value, size, { color: MASTER_SECONDARY });
}

export function masterSplit(m, y, h, divide, { colored = false } = {}) {
  const box = masterBox(m, y, h);
  const w = Math.floor((box.w - divide) / 2);
  if (divide && !colored) rule(box.x + w, y, divide, h, MASTER_LINE);
  if (divide && colored) {
    drawScreenWidget(widget.IMG, {
      x: (m.width - 3) / 2, y, w: 3, h, src: "ui/brand-divider-vertical.png", auto_scale: true,
    });
  }
  return [{ x: box.x, w }, { x: box.x + box.w - w, w }];
}

// Centered, neutral scroll rows used for match review. A row is the touch
// target. The optional count occupies the second line under its category.
export function masterRows(m, y, rows, { width, bottom, rowHeight = 58, box } = {}) {
  const h = (bottom || m.height - (m.round ? 66 : 22)) - y;
  const { x, w } = box || masterBox(m, y, h, width);
  const viewport = drawScreenWidget(widget.VIEW_CONTAINER, {
    x, y, w, h, scroll_enable: rows.length * rowHeight > h ? 1 : 0, bounce: 0, modal: 0,
  });
  const put = (kind, props) => viewport.createWidget(kind, props);
  put(widget.FILL_RECT, { x: 0, y: 0, w, h: Math.max(h, rows.length * rowHeight), color: 0 });
  rows.forEach(({ label, detail, action, size = 22, color = TEXT_PRIMARY, count }, index) => {
    const top = index * rowHeight;
    const field = (text, left, y, width, h, fontSize, tint, align_h = align.CENTER_H) => put(widget.TEXT, {
      x: left, y, w: width, h, text, font: rowFont, text_size: fit(text, { w: width }, fontSize, rowFont, 13),
      color: tint, align_h, align_v: align.CENTER_V, text_style: text_style.ELLIPSIS,
    });
    const secondary = detail || (count === undefined ? null : String(count));
    field(label, 6, top, w - 12, secondary ? rowHeight - 25 : rowHeight, size, color,
      count === undefined ? align.CENTER_H : align.LEFT);
    if (secondary) field(secondary, 6, top + rowHeight - 26, w - 12, 24,
      count === undefined ? 16 : m.round ? 17.6 : 16.8, MASTER_SECONDARY,
      count === undefined ? align.CENTER_H : align.LEFT);
    if (index < rows.length - 1) put(widget.FILL_RECT, { x: 0, y: top + rowHeight - 1, w, h: 1, color: MASTER_LINE });
    if (action) put(widget.BUTTON, {
      x: 0, y: top, w, h: rowHeight, normal_src: "ui/row-touch.png", press_src: "ui/row-touch.png", click_func: action,
    });
  });
}
