import * as ui from "@zos/ui";
import { t } from "./entry_text.js";
import { ACCENT, TEXT_PRIMARY, TEXT_SECONDARY, TEXT_WARNING } from "./theme.js";
import { medium, textWidth, watchSurface } from "./watch_surface.js";

const neutral = 0x697b83;
const titleColor = 0x969696;

export function initials(name) {
  return String(name || "").split(/[\s./–—-]+/).filter(Boolean)
    .map(word => Array.from(word)[0]).slice(0, 12).join("").toUpperCase() || "–";
}

function schedule(data) {
  const values = [];
  if (data?.date) {
    const [, month, day] = data.date.split("-");
    values.push(Number(day) + " " + t("listMonths").split(" ")[Number(month) - 1]);
  }
  const time = data?.kickoffMinutes;
  if (Number.isInteger(time)) {
    const digits = n => String(n).padStart(2, "0");
    values.push(digits(Math.floor(time / 60)) + ":" + digits(time % 60));
  }
  return values.join(" · ");
}

export function marker(body, x, y, hex) {
  const color = hex ? parseInt(hex, 16) : neutral;
  // A black shirt still needs a visible edge against the true-black canvas.
  const dark = Math.max(color >> 16, (color >> 8) & 255, color & 255) < 48;
  body.divider(x, y, 12, dark ? neutral : color, 19);
  if (dark) body.divider(x + 1, y + 1, 10, color, 17);
}

// Inter Medium advances in hundredths of an em. Keep wide letters inside
// the row even on firmware without custom-font measurement.
const letters = [71, 66, 73, 72, 60, 59, 75, 74, 27, 58, 69, 57, 91, 76, 77, 64, 77, 65, 65, 65, 74, 71, 100, 70, 70, 64];
function codeWidth(code, size) {
  if (typeof ui.getTextLayout === "function") return textWidth(code, size, medium);
  return interCodeWidth(code, size);
}

export function interCodeWidth(code, size) {
  return Array.from(code).reduce((sum, ch) => sum + (letters[ch.charCodeAt(0) - 65] ||
    (ch === " " ? 28 : /[0-9]/.test(ch) ? 66 : 100)), 0) * size / 100;
}

function team(body, name, kit, center, y, home, round) {
  const code = kit?.abbreviation || initials(name);
  const size = round ? 36 : 34;
  const max = round ? 116 : 122;
  const measure = value => codeWidth(value, size);
  const chars = Array.from(code);
  const lines = [code];
  // Split long codes across two balanced lines before reducing the type.
  if (chars.length > 4 && measure(code) > max) {
    let split = Math.ceil(chars.length / 2);
    const space = chars.indexOf(" ");
    if (space > 0 && Math.abs(space - split) <= 1) split = space;
    lines.splice(0, 1, chars.slice(0, split).join("").trim(), chars.slice(split).join("").trim());
  }
  const measured = Math.max(...lines.map(measure));
  const accented = /[^A-Z0-9 ]/.test(code);
  const ceiling = accented && lines.length === 2 ? 27 : size;
  const fontSize = Math.min(ceiling, Math.floor(size * (max - 2) / Math.max(1, measured)));
  const half = Math.min(max / 2, Math.ceil(measured * fontSize / size / 2));
  const x = Math.round(home ? center - half - 21 : center + half + 9);
  marker(body, x, y - 19, kit?.primary);
  marker(body, x, y, kit?.secondary);
  const step = Math.ceil(fontSize * (accented ? 1.32 : 1.1));
  return lines.map((line, i) => body.line({
    x: center - max / 2, y: y + (i - (lines.length - 1) / 2) * step - step / 2,
    w: max, h: step,
  }, line, fontSize, { font: medium, fit: false }));
}

function row(body, { entry, action, status }, top, w, h, round) {
  const data = entry.presentation;
  const y = top + (round ? 50 : 63);
  const inset = round ? 81 : 88;
  const codes = [
    ...team(body, entry.homeName, data?.home, inset, y, true, round),
    ...team(body, entry.awayName, data?.away, w - inset, y, false, round),
  ];
  const aux = { font: medium, color: TEXT_SECONDARY };
  body.line({ x: w / 2 - 18, y: y - 13, w: 36, h: 26 }, t("listVersus"), 18, aux);
  const when = schedule(data);
  const dateY = top + (round ? 96 : 108);
  if (when) body.line({ x: 8, y: dateY - 15, w: w - 16, h: 30 }, when, round ? 22 : 21, aux);
  if (status) body.line({ x: 8, y: dateY + (when ? 15 : -13), w: w - 16, h: 26 }, status, when ? 16 : 20, aux);

  const button = body.draw(ui.widget.BUTTON, {
    x: 0, y: top, w, h, normal_src: "ui/row-touch.png", press_src: "ui/row-touch.png", click_func: action,
  });
  if (button.addEventListener && ui.event && ui.prop.COLOR != null) {
    const tint = color => codes.forEach(node => node.setProperty(ui.prop.COLOR, color));
    button.addEventListener(ui.event.CLICK_DOWN, () => tint(ACCENT));
    button.addEventListener(ui.event.CLICK_UP, () => tint(TEXT_PRIMARY));
    button.addEventListener(ui.event.MOVE_OUT, () => tint(TEXT_PRIMARY));
  }
}

export function matchListSurface(metrics, title, rows, state) {
  const screen = watchSurface(metrics);
  const { round } = screen;
  const h = round ? 140 : 165;
  const box = screen.lane(round ? 260 : 259, 2 * h, round ? 320 : 342);
  // The rectangular OS owns the first 64 px.
  const heading = screen.line(screen.lane(round ? 92 : 79, 30), title, round ? 26.4 : 25.2, { font: medium, color: titleColor });
  const warning = rows.length && state ? 48 : 0;
  const body = screen.viewport(box, rows.length * h + warning);
  if (!rows.length) {
    const unavailable = state === "unavailable";
    const loading = state === "loading";
    const w = box.w - 16;
    const headline = t(loading ? "listLoading" : unavailable ? "listUnavailable" : "listEmpty");
    const detail = t(unavailable ? "listStorage" : "listPrepare");
    const two = !loading && round && (unavailable || textWidth(headline, 32, medium) > w);
    const y = unavailable && round ? 107 : box.h / 2 - 19;
    body.line({ x: 8, y: y - 37, w, h: 74 }, headline, loading ? 23 : 32, { font: medium, wrap: two });
    if (!loading) body.line({ x: 8, y: y + (two ? (unavailable ? 45 : 32) : 20), w, h: two ? 60 : 46 },
      detail, round ? 22 : 21, { color: TEXT_SECONDARY, wrap: two });
    return heading;
  }
  if (warning) body.line({ x: 0, y: 0, w: box.w, h: warning }, t(state === "loading" ? "listLoading" : "matchesKept"), 21,
    { color: state === "loading" ? TEXT_SECONDARY : TEXT_WARNING });
  rows.forEach((value, i) => row(body, value, warning + i * h, box.w, h, round));
  return heading;
}
