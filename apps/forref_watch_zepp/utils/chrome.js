import * as hmUI from "@zos/ui";
import { getDeviceInfo, SCREEN_SHAPE_ROUND } from "@zos/device";
import { onKey, KEY_BACK, KEY_EVENT_CLICK } from "@zos/interaction";
import { back } from "@zos/router";
import { SQUARE_STATUS_BAR, SAFE_MARGIN, inside, layoutStack, place } from "./geometry";
import { localeChoice } from "./entry_text";
import { ACCENT, CANVAS, TEXT_PRIMARY, TEXT_WARNING, styleFor } from "./theme";
import { installationLineSize } from "./installation_label";

const shellOwned = [];
const digitOwned = [];

function drop(list) {
  while (list.length) {
    hmUI.deleteWidget(list.pop());
  }
}

export function metrics() {
  const info = getDeviceInfo();
  const round = info.screenShape === SCREEN_SHAPE_ROUND;
  const pad = Math.round(info.width * (round ? 0.2 : 0.06));
  return {
    width: info.width,
    height: info.height,
    screenShape: info.screenShape,
    deviceName: info.deviceName,
    keyNumber: info.keyNumber,
    keyType: info.keyType,
    deviceSource: info.deviceSource,
    round: round,
    pad: pad,
    contentW: info.width - pad * 2,
    originY: round ? 0 : SQUARE_STATUS_BAR,
    safeMargin: SAFE_MARGIN,
    statusBar: round ? 0 : SQUARE_STATUS_BAR,
    shapeName: round ? "ROUND" : "RECT",
  };
}

export function logDevice(pageName) {
  const m = metrics();
  console.log(
    "FORREF_DEVICE page=" +
      pageName +
      " width=" +
      m.width +
      " height=" +
      m.height +
      " shape=" +
      m.shapeName +
      " screenShape=" +
      m.screenShape +
      " keyNumber=" +
      m.keyNumber +
      " keyType=" +
      m.keyType +
      " deviceSource=" +
      m.deviceSource +
      " deviceName=" +
      m.deviceName +
      " statusBar=" +
      m.statusBar +
      " safeMargin=" +
      m.safeMargin
  );
  const loc = localeChoice();
  console.log(
    "FORREF_LOCALE page=" +
      pageName +
      " code=" +
      loc.code +
      " lang=" +
      loc.lang +
      " reason=" +
      loc.reason
  );
  return m;
}

// A route may share this module with a child page that cleared its widgets.
export function ownsScreenWidget(node) {
  return !!node && shellOwned.includes(node);
}

export function clear() {
  drop(digitOwned);
  drop(shellOwned);
}

export function clearDigits() {
  drop(digitOwned);
}

export function drawScreenWidget(kind, properties) {
  const node = hmUI.createWidget(kind, properties);
  if (!node) throw new Error("Screen widget unavailable");
  shellOwned.push(node);
  return node;
}

// A child route may already have cleared the shared shell.
export function removeScreenWidget(node) {
  const index = shellOwned.indexOf(node);
  if (index < 0) return;
  shellOwned.splice(index, 1);
  hmUI.deleteWidget(node);
}

export function paintBase(m) {
  return drawScreenWidget(hmUI.widget.FILL_RECT, {
    x: 0,
    y: m.originY,
    w: m.width,
    h: m.height - m.originY,
    color: CANVAS,
  });
}

export function setWidgetText(node, value) {
  if (!node || typeof node.setProperty !== "function" || !hmUI.prop || hmUI.prop.TEXT == null) {
    return false;
  }
  try {
    return node.setProperty(hmUI.prop.TEXT, value) !== false;
  } catch {
    return false;
  }
}

export function textAt(x, y, w, h, value, size, color, digits, font) {
  const node = hmUI.createWidget(hmUI.widget.TEXT, {
    x: x,
    y: y,
    w: w,
    h: h,
    color: color || TEXT_PRIMARY,
    text: value,
    text_size: size,
    ...(font ? { font } : {}),
    align_h: hmUI.align.CENTER_H,
    align_v: hmUI.align.CENTER_V,
    text_style: hmUI.text_style.WRAP,
  });
  (digits === true ? digitOwned : shellOwned).push(node);
  return node;
}

export function text(m, value, y, h, size, color) {
  return textAt(m.pad, y, m.contentW, h, value, size, color);
}

export function button(x, y, w, h, label, onClick, fill, name, info) {
  const fit = info ? (inside(info, x, y, w, h) ? 1 : 0) : -1;
  if (name) {
    console.log(
      "FORREF_HIT name=" + name + " x=" + x + " y=" + y + " w=" + w + " h=" + h + " fit=" + fit
    );
  }
  const tone = styleFor(fill);
  const node = hmUI.createWidget(hmUI.widget.BUTTON, {
    x: x,
    y: y,
    w: w,
    h: h,
    radius: 14,
    normal_color: tone.normal,
    press_color: tone.press,
    color: tone.text,
    text: label,
    text_size: Math.min(
      26,
      Math.max(14, Math.round(h * 0.3)),
      Math.max(14, Math.floor((w - 16) / Math.max(String(label).length, 1) / 0.62))
    ),
    click_func: onClick,
  });
  shellOwned.push(node);
  return node;
}

export function fullButton(m, label, y, h, onClick, fill) {
  return button(m.pad, y, m.contentW, h, label, onClick, fill);
}

// Round keeps the legacy empty zone. Rectangular Home gives the tap target
// its own label; a separate widget on top would intercept Zepp touch events.
export function zoneButton(x, y, w, h, onClick, name, info, label) {
  const fit = info ? (inside(info, x, y, w, h) ? 1 : 0) : -1;
  if (name) {
    console.log("FORREF_HIT name=" + name + " x=" + x + " y=" + y + " w=" + w + " h=" + h + " fit=" + fit);
  }
  const node = hmUI.createWidget(hmUI.widget.BUTTON, {
    x: x,
    y: y,
    w: w,
    h: h,
    radius: 0,
    normal_color: CANVAS,
    press_color: label ? styleFor("neutral").press : CANVAS,
    color: label ? label.color : TEXT_PRIMARY,
    text: label ? label.text : "",
    text_size: label ? label.size : 16,
    ...(label ? { font: label.font, text_w: w - (label.inset ?? 32) } : {}),
    click_func: onClick,
  });
  shellOwned.push(node);
  return node;
}

export function rule(x, y, w, h, color) {
  const node = hmUI.createWidget(hmUI.widget.FILL_RECT, {
    x: x,
    y: y,
    w: w,
    h: h,
    color: color,
  });
  shellOwned.push(node);
  return node;
}

export function gradientRule({ x, y, w, h }, start, end) {
  // Use native color fills so the two-pixel line does not depend on Zeus
  // shrinking a one-pixel image and firmware scaling it back up.
  const steps = Math.min(16, w);
  for (let i = 0; i < steps; i++) {
    const left = Math.floor(w * i / steps);
    const right = Math.floor(w * (i + 1) / steps);
    const mix = steps === 1 ? 0 : i / (steps - 1);
    let color = 0;
    for (const shift of [16, 8, 0]) {
      const a = (start >> shift) & 255;
      const b = (end >> shift) & 255;
      color |= Math.round(a + (b - a) * mix) << shift;
    }
    rule(x + left, y, right - left, h, color);
  }
}

export function bindBack(isRoot) {
  onKey({
    callback: (key, event) => {
      if (key === KEY_BACK && event === KEY_EVENT_CLICK && !isRoot) {
        back();
        return true;
      }
      return false;
    },
  });
}

function listTextSize(width, labels) {
  let longest = 1;
  for (let i = 0; i < labels.length; i += 1) {
    longest = Math.max(longest, String(labels[i] || "").length);
  }
  return Math.min(22, Math.max(14, Math.floor((width - 24) / longest / 0.62)));
}

function typeRuns(rows) {
  const runs = [];
  rows.forEach((row, index) => {
    const warning = row.color === TEXT_WARNING;
    const last = runs[runs.length - 1];
    if (!last || last.warning !== warning) runs.push({ start: index, end: index, warning: warning });
    else last.end = index;
  });
  return runs;
}

// A list scrolls. The last `pinCount` rows stay on screen, and a row that
// updates in place stays above the scroll.
export function scrollList(m, title, rows, pinCount, { titleSize, flat = false } = {}) {
  paintBase(m);
  const pin = Math.max(0, Math.min(pinCount || 0, rows.length));
  const pinned = rows.slice(rows.length - pin);
  const rest = rows.slice(0, rows.length - pin);
  const fixed = [];
  const body = [];
  rest.forEach((row) => (row.onText ? fixed : body).push(row));
  const top = m.round ? (flat ? 56 : 28) : SQUARE_STATUS_BAR + 4;
  const titleH = 34;
  const sample = place(m, top, titleH, m.width - (m.round ? 8 : 16));
  const x = sample.x;
  const w = sample.w;
  const heading = textAt(x, top, w, titleH, title, titleSize ?? Math.round(m.width * 0.045), flat ? 0x969696 : ACCENT);
  let y = top + titleH + 4;
  fixed.forEach((row) => {
    const h = 36;
    const size = row.fitText ? installationLineSize(w, h, row.label) : Math.round(m.width * 0.038);
    const node = textAt(x, y, w, h, row.label, size, row.color || TEXT_PRIMARY);
    if (row.onText) row.onText(node);
    y += h + 4;
  });
  const pinH = 48;
  const pinGap = 6;
  const pinSpan = pinned.length ? pinned.length * pinH + (pinned.length - 1) * pinGap : 0;
  const pinY = m.height - 2 - pinSpan;
  const listH = (pinned.length ? pinY - 8 : m.height - (flat && m.round ? 68 : 8)) - y;
  const view = flat ? place(m, y, listH, m.width - (m.round ? 100 : 38)) : { x, w };
  const itemH = 52;
  const itemSpace = 6;
  if (body.length && listH >= itemH) {
    const textSize = listTextSize(view.w, body.map((row) => row.label));
    const tone = styleFor();
    const textView = (color) => [{
      x: 8,
      y: 0,
      w: Math.max(40, view.w - 16),
      h: itemH,
      key: "text",
      color: color,
      text_size: textSize,
      align_h: hmUI.align.CENTER_H,
      align_v: hmUI.align.CENTER_V,
      action: true,
    }];
    const itemConfig = [
      {
        type_id: 1,
        item_height: itemH,
        item_bg_color: flat ? CANVAS : tone.normal,
        item_bg_radius: 14,
        text_view: textView(tone.text),
        text_view_count: 1,
      },
      {
        type_id: 2,
        item_height: itemH,
        item_bg_color: CANVAS,
        item_bg_radius: 14,
        text_view: textView(TEXT_WARNING),
        text_view_count: 1,
      },
    ];
    const runs = typeRuns(body);
    const actions = body.map((row) => (typeof row.action === "function" ? row.action : null));
    const node = hmUI.createWidget(hmUI.widget.SCROLL_LIST, {
      x: view.x,
      y: y,
      w: view.w,
      h: listH,
      item_space: itemSpace,
      item_config: itemConfig,
      item_config_count: itemConfig.length,
      data_array: body.map((row, index) => ({ text: String(row.label), press: actions[index] ? "1" : "0" })),
      data_count: body.length,
      data_type_config: runs.map((run) => ({ start: run.start, end: run.end, type_id: run.warning ? 2 : 1 })),
      data_type_config_count: runs.length,
      item_click_func: (_list, index) => {
        const action = actions[index];
        if (typeof action === "function") action();
      },
    });
    shellOwned.push(node);
    body.forEach((row, index) => {
      if (!row.name) return;
      console.log(
        "FORREF_HIT name=" + row.name + " x=" + view.x + " y=" + (y + index * (itemH + itemSpace)) +
          " w=" + view.w + " h=" + itemH + " fit=1"
      );
    });
  }
  pinned.forEach((row, index) => {
    const rowY = pinY + index * (pinH + pinGap);
    if (row.action) button(x, rowY, w, pinH, row.label, row.action, row.fill, row.name, m);
    else {
      const node = textAt(x, rowY, w, pinH, row.label, Math.round(m.width * 0.038), row.color || TEXT_PRIMARY);
      if (row.onText) row.onText(node);
    }
  });
  return heading;
}

export function stack(m, title, rows) {
  paintBase(m);
  const laid = layoutStack(m, rows.length);
  const guide = laid.rows[0] || { x: m.pad, w: m.contentW };
  textAt(guide.x, laid.titleY, guide.w, laid.titleH, title, Math.round(m.width * 0.045), ACCENT);
  rows.forEach((row, index) => {
    const slot = laid.rows[index];
    if (!slot) {
      return;
    }
    if (row.action) {
      button(slot.x, slot.y, slot.w, slot.h, row.label, row.action, row.fill, row.name || "stack-" + index, m);
    } else {
      const size = row.fitText ? installationLineSize(slot.w, slot.h, row.label) : Math.round(m.width * 0.038);
      const node = textAt(slot.x, slot.y, slot.w, slot.h, row.label, size, row.color || TEXT_PRIMARY);
      if (row.onText) row.onText(node);
    }
  });
}
