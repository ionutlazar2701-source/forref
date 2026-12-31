import * as ui from "@zos/ui";
import { bindTrainingPress } from "./training_press.js";
import { paintBase } from "./chrome.js";
import { initials, interCodeWidth, marker } from "./match_list_surface.js";
import { localeChoice, t } from "./match_text.js";
import { ACCENT, TEXT_PRIMARY, TEXT_SECONDARY, TEXT_WARNING } from "./theme.js";
import { liveDistanceKm, medium, regular, semibold, textWidth, watchSurface } from "./watch_surface.js";

export const muted = 0x969696;
export const disabled = 0x737373;
export const blue = 0x159bd8;
export const mono = "fonts/match-clock.ttf";
export const bold = "fonts/match-bold.ttf";
export const ro = () => localeChoice().lang === "ro-RO";
function teamName(name, kit) {
  if (kit?.abbreviation) return kit.abbreviation;
  const code = initials(name);
  // Keep a single-word name readable when there is no abbreviation.
  return code.length > 1 ? code : name;
}

export const sides = header => [teamName(header.homeName, header.presentation?.home),
  teamName(header.awayName, header.presentation?.away)];
export const score = current => current.home + " – " + current.away;
export const result = (header, current) => sides(header).join(" " + score(current) + " ");

export function screen(m, title, size = 22.4, y = m.round ? 90 : 79) {
  paintBase(m);
  const s = watchSurface(m);
  if (title) s.line(s.lane(y, Math.ceil(size * 1.28), m.round ? 312 : 350), title, size, { font: semibold, color: muted });
  return s;
}

export const symbols = "fonts/officiate-symbols.ttf";

export function matchTarget(s, box, action, labels = [], color = TEXT_PRIMARY) {
  const button = s.draw(ui.widget.BUTTON, {
    ...box, normal_src: "ui/row-touch.png", press_src: "ui/row-touch.png", click_func: action,
  });
  const held = color === ACCENT ? TEXT_PRIMARY : ACCENT;
  if (labels.length) bindTrainingPress(button, down => {
    for (const label of labels) label.setProperty(ui.prop.COLOR, down ? held : color);
  });
  return button;
}

export function command(s, box, label, size, action, color = TEXT_PRIMARY, font = semibold, wrap = false) {
  const node = s.line(box, label, size, { color: action ? color : disabled, font, wrap });
  if (action) matchTarget(s, box, action, [node], color);
  return node;
}

export function matchWarning(s, y, warning) {
  if (!warning) return;
  s.line(s.lane(y, 22, s.round ? 268 : 352), t(warning), 15, { color: TEXT_WARNING });
}

export function stripe(s, header, index, x, y) {
  const kit = index ? header.presentation?.away : header.presentation?.home;
  marker(s, x, y - 19, kit?.primary);
  marker(s, x, y, kit?.secondary);
}

// Zepp can report a narrower system-font width for the bundled Inter fonts.
// Reserve the entire slot for text, as on W05. Only the marker positions and
// the size of longer labels depend on estimated advances, never the clip box.
export function teamLine(s, box, text, size, font = medium, color = TEXT_PRIMARY) {
  const code = text.toUpperCase().replace(/[ĂÂ]/g, "A").replace(/Î/g, "I")
    .replace(/Ș/g, "S").replace(/Ț/g, "T");
  const width = interCodeWidth(code, size) * (font === bold ? 1.04 : 1);
  const fitted = Math.min(size, Math.max(14, Math.floor(size * (box.w - 8) / Math.max(1, width))));
  const node = s.line(box, text, fitted, { font, color, fit: false });
  return { node, span: Math.min(box.w, Math.ceil(width * fitted / size)) };
}

export function teamLabel(s, header, index, cx, cy, size = 34) {
  const center = cx + (index ? -10 : 10);
  const { node, span } = teamLine(s, { x: center - 62, y: cy - 22, w: 124, h: 44 }, sides(header)[index], size);
  stripe(s, header, index, index ? center + span / 2 + 7 : center - span / 2 - 19, cy);
  return node;
}

export function matchDots(m, active, select, small = false, count = 3) {
  const s = watchSurface(m);
  const cy = (m.round ? 427 : 420) + (active === 0 && count === 3 ? 6 : 0);
  const d = small ? 5 : 10;
  for (let i = 0; i < count; i++) {
    const offset = i - (count - 1) / 2;
    const cx = s.width / 2 + offset * 20;
    s.draw(ui.widget.FILL_RECT, { x: cx - d / 2, y: cy - d / 2, w: d, h: d,
      radius: s.px(d / 2), color: active === i ? ACCENT : 0x64748b });
    if (select) {
      // Divide adjacent dots at their midpoint, with extra hit area outside.
      const left = cx - (i === 0 ? 34 : 10);
      const right = cx + (i === count - 1 ? 34 : 10);
      matchTarget(s, { x: left, y: cy - 15, w: right - left, h: 30 }, () => select(i));
    }
  }
}

// Rows keep their own native scrolling and share the same bounds in all states.
export function matchRows(s, box, entries, height, options = {}) {
  const { w } = box;
  const { left, reasons, wrap, inset = 0 } = options;
  const rows = entries.map(row => {
    const centeredReason = reasons && s.round;
    const width = w - (reasons && !centeredReason ? 39 : 10);
    const size = row.size || 22;
    let lines = 1;
    if (reasons || wrap) {
      let line = "";
      for (const word of row.label.split(" ")) {
        const next = line ? line + " " + word : word;
        if (line && textWidth(next, size, regular) > width - 4) {
          line = word;
          lines++;
        } else line = next;
      }
    }
    const check = centeredReason ? 24 : 0;
    const h = Math.max(row.height || height, lines * Math.ceil(size * 1.17) + check + 12);
    return { ...row, width, size, h, lines, check };
  });
  const total = rows.reduce((acc, r) => acc + r.h, 0);
  const body = s.viewport(box, total + inset);
  let y = inset;
  rows.forEach(({ label, detail, action, size, font, color = TEXT_PRIMARY, selected, h, width, lines, check }, i) => {
    const align = left && !check ? ui.align.LEFT : ui.align.CENTER_H;
    const sub = detail != null;
    const node = body.line({ x: 5, y, w: width, h: h - (sub ? 24 : check) }, label, size,
      { font, color: selected ? ACCENT : color, align, wrap: lines > 1 });
    if (sub) body.line({ x: 5, y: y + h - 30, w: width, h: 22 }, String(detail), 17,
      { color: TEXT_SECONDARY, align });
    if (selected) body.draw(ui.widget.IMG, { x: check ? w / 2 - 7 : w - 24, y: check ? y + h - 24 : y + h / 2 - 5, w: 15, h: 11,
      src: "ui/settings-check.png", auto_scale: true });
    if (i < rows.length - 1 && left) body.divider(0, y + h - 1, w);
    if (action) matchTarget(body, { x: 0, y, w, h }, action, [node], selected ? ACCENT : color);
    y += h;
  });
}

// W08 and W12 share the physical metrics. Update values in place, keeping
// touch targets and the match clock alive as the sensor state changes.
export function matchMetrics(s, y, reading) {
  const x = s.width / 2;
  const icon = (src, cx, size) => s.draw(ui.widget.IMG, {
    x: cx - size / 2, y: y - size / 2, w: size, h: size, auto_scale: true, src: "ui/train-" + src + ".png",
  });
  const label = (left, w, text, units) => s.line({ x: left, y: y - 15, w, h: 30 }, text,
    units ? 17 : 24, { font: medium, color: units ? TEXT_SECONDARY : TEXT_PRIMARY });
  icon("heart", x - 133, 20);
  const heart = label(x - 120, 45, "");
  label(x - 72, 39, "bpm", true);
  const lost = icon("gps-lost", x + 47, 12);
  const ok = icon("gps-ok", x + 47, 12);
  const distance = label(x + 54, 54, "");
  label(x + 110, 30, "km", true);
  let prev = { size: 24 };
  const update = data => {
    const bpm = data.hrFresh ? String(Math.round(data.hrBpm)) : "—";
    const km = data.distanceKnown ? liveDistanceKm(data.distanceMeters) : "—";
    const gps = data.gpsState === "READY" || data.gpsState === "RECOVERED";
    // Keep the 54 px slot, GPS and unit fixed. Fit only values longer than 9.99.
    const size = km.length <= 4 ? 24 : km.length === 5 ? 18 : 15;
    if (bpm !== prev.bpm) heart.setProperty(ui.prop.TEXT, bpm);
    if (size !== prev.size) {
      distance.setProperty(ui.prop.MORE, { text: km, text_size: s.px(size) });
    } else if (km !== prev.km) {
      distance.setProperty(ui.prop.TEXT, km);
    }
    if (gps !== prev.gps) {
      ok.setProperty(ui.prop.VISIBLE, gps);
      lost.setProperty(ui.prop.VISIBLE, !gps);
    }
    prev = { bpm, km, gps, size };
  };
  update(reading);
  return update;
}
