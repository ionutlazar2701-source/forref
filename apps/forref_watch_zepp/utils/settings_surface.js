import * as ui from "@zos/ui";
import { ACCENT, TEXT_PRIMARY, TEXT_SECONDARY } from "./theme.js";
import { regular, semibold, textWidth, watchSurface } from "./watch_surface.js";

// W06 / 07 Settings. Page params scope the presentation of shared routes.
export const SETTINGS_ORIGIN = "settings";
const RULE = 0x213035;
const COMMAND_TEXT = 0xe5ffff;
const MONO = "fonts/training-mono.ttf";

// Lay out variable-length local labels and diagnostic tokens before sizing
// the scroll content. Never truncate a pairing code or an installation ID.
function linesFor(text, width, size, font) {
  const fits = s => textWidth(s, size, font) <= width - 2;
  if (fits(text)) return [text];
  const lines = [];
  let line = "";
  for (const word of text.split(" ")) {
    const next = line ? line + " " + word : word;
    if (fits(next)) {
      line = next;
      continue;
    }
    if (line) lines.push(line);
    line = word;
    if (fits(word)) continue;
    line = "";
    for (const ch of Array.from(word)) {
      if (line && !fits(line + ch)) {
        lines.push(line);
        line = "";
      }
      line += ch;
    }
  }
  return lines.concat(line);
}

function layout(row, width, last, rootMenu) {
  const kind = row.kind || (row.action ? "option" : "status");
  const option = kind === "option";
  const command = kind === "command";
  const note = kind === "note";
  const choice = row.selected != null;
  const x = note ? 23 : command ? 19 : 8;
  const w = width - x - (command ? 19 : choice ? 41 : 8);
  // Figma W06 uses 33.12/17.94 for primary/secondary menu copy.
  const size = option ? (rootMenu ? 33 : 29) : command ? 22 : note ? 19 : kind === "id" ? 29 : 28;
  const font = note ? regular : kind === "id" ? MONO : semibold;
  const lines = linesFor(row.label, w, size, font);
  const details = row.detail ? linesFor(row.detail, w, 18, regular) : [];
  const step = option ? (rootMenu ? 40 : 35) : command ? 27 : note ? 28 : kind === "id" ? 36 : 34;
  const labelH = lines.length * step;
  const contentH = labelH + (details.length ? 3 + details.length * 23 : 0);
  const h = option ? Math.max(76, contentH + 10) + (last ? 0 : 1)
    : command ? contentH + 22 : note || kind === "id" ? contentH : contentH + 12;
  const margin = command || note ? 10 : 0;
  return { row, kind, choice, lines, details, x, w, size, font, step, h, margin, last };
}

function drawRow(body, width, y, item, px) {
  const { row, kind, choice, lines, details, x, w, size, font, step, h, last } = item;
  const command = kind === "command";
  const box = { x: command ? 8 : 0, y, w: command ? width - 16 : width, h };
  if (command) {
    body.draw(ui.widget.FILL_RECT, { ...box, radius: px(6), color: 0x071516 });
    body.draw(ui.widget.STROKE_RECT, { ...box, radius: px(6), line_width: 1, color: 0x397471 });
  }
  if (kind === "note") body.divider(8, y, 2, 0x468582, h);
  if (kind === "option" && !last) body.divider(0, y + h - 1, width, RULE);
  const color = row.selected ? ACCENT : row.disabled || kind === "note" ? TEXT_SECONDARY
    : command ? COMMAND_TEXT : TEXT_PRIMARY;
  let top = y + (details.length ? 5 : Math.floor((h - lines.length * step) / 2));
  const labels = lines.map(text => {
    const label = body.line({ x, y: top, w, h: step }, text, size, {
      font, color, fit: false, align: command ? ui.align.CENTER_H : ui.align.LEFT,
    });
    top += step;
    return label;
  });
  top += 3;
  for (const text of details) {
    body.line({ x, y: top, w, h: 23 }, text, 18, { color: TEXT_SECONDARY, align: ui.align.LEFT, fit: false });
    top += 23;
  }
  if (choice) {
    const left = width - 30;
    const ringY = y + Math.floor((h - 19) / 2);
    body.draw(ui.widget.IMG, {
      x: left, y: ringY, w: 19, h: 19, auto_scale: true, src: row.selected ? "ui/settings-selected.png" : "ui/settings-empty.png",
    });
    if (row.selected) body.draw(ui.widget.IMG, { x: left + 4, y: ringY + 5, w: 11, h: 8, auto_scale: true, src: "ui/settings-check.png" });
  }
  if (!row.action || row.disabled) return;
  // The selected + pressed variant stays teal. Only change the label
  // color, leaving the hit target and the scroll container in place.
  const button = body.draw(ui.widget.BUTTON, {
    ...box, normal_src: "ui/row-touch.png", press_src: "ui/row-touch.png", click_func: row.action,
  });
  if (row.selected || !button.addEventListener || !ui.event || ui.prop.COLOR == null) return;
  const tint = value => labels.forEach(label => label.setProperty(ui.prop.COLOR, value));
  button.addEventListener(ui.event.CLICK_DOWN, () => tint(ACCENT));
  button.addEventListener(ui.event.CLICK_UP, () => tint(color));
  button.addEventListener(ui.event.MOVE_OUT, () => tint(color));
}

export function settingsWindow(m, title, rows, { rootMenu = false } = {}) {
  const surface = watchSurface(m);
  const width = m.round ? 318 : 326;
  const left = (surface.width - width) / 2;
  // The rectangular Zepp shell reserves the top 64 px for system status.
  const y = m.round ? 63 : 64;
  const header = title.toUpperCase();
  const size = textWidth(header, 25, semibold) > width ? 19 : 25;
  surface.line({ x: left, y: m.round ? y - 2 : y, w: width, h: 33 }, header, size, { font: semibold });
  const items = rows.map((row, i) => layout(row, width, i === rows.length - 1 || rows[i + 1].kind === "note", rootMenu));
  // Keep the first and last scroll positions on whole rows. This also keeps
  // both halves of an installation ID together at the leading edge.
  const available = (m.round ? 415 : 423) - y - 35;
  let height = 5;
  let visible = 0;
  for (const item of items) {
    height += item.h + item.margin;
    if (height <= available) visible = height;
  }
  if (height <= available || visible < available / 2) visible = available;
  let bottom = 5;
  for (let i = items.length - 1; i >= 0; i--) {
    const next = bottom + items[i].h + items[i].margin;
    if (next > visible) break;
    bottom = next;
  }
  const padding = height > visible && bottom > visible / 2 ? visible - bottom + 5 : 0;
  const body = surface.viewport({ x: left, y: y + 35, w: width, h: visible }, height + padding);
  let top = 5;
  for (const item of items) {
    top += item.margin;
    drawRow(body, width, top, item, surface.px);
    top += item.h;
  }
}
