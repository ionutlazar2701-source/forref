import * as ui from "@zos/ui";
import { drawScreenWidget } from "./chrome.js";
import { ACCENT, CANVAS, TEXT_PRIMARY } from "./theme.js";

export const SYNC_SEPARATOR = 0x303030;
export const regular = "fonts/inter-regular.ttf";
export const medium = "fonts/watch-medium.ttf";
export const semibold = "fonts/inter-semibold.ttf";

// The live metrics show the unit separately. Round in metres first so
// half steps such as 15 m display as 0.02 even on binary floating point.
export function liveDistanceKm(meters) {
  if (typeof meters !== "number" || !isFinite(meters) || meters < 0) return "—";
  return (Math.round(meters / 10) / 100).toFixed(2);
}

export function textWidth(value, size, font) {
  try {
    const bounds = ui.getTextLayout(value, { text_size: size, font_name: font, wrapped: 0 });
    if (bounds?.width > 0) return bounds.width;
  } catch { /* Older firmware may lack custom font measurement. */ }
  return Array.from(value).length * size * 0.56;
}

// Leave tap admission, scrolling and cancellation to the native button.
// Only the text below it changes color, never the hit rectangle.
export function labelTarget(put, box, label, action, color = TEXT_PRIMARY) {
  const button = put(ui.widget.BUTTON, {
    ...box, normal_src: "ui/row-touch.png", press_src: "ui/row-touch.png", click_func: action,
  });
  if (button.addEventListener && ui.event && ui.prop.COLOR != null) {
    const restore = () => label.setProperty(ui.prop.COLOR, color);
    button.addEventListener(ui.event.CLICK_DOWN, () => label.setProperty(ui.prop.COLOR, color === ACCENT ? TEXT_PRIMARY : ACCENT));
    button.addEventListener(ui.event.CLICK_UP, restore);
    button.addEventListener(ui.event.MOVE_OUT, restore);
  }
  return button;
}

// Figma coordinates are local to the 390 × 450 and 480 × 480 frames.
// Reserve the native rectangular status inset, including on smaller screens.
export function watchSurface(m) {
  const width = m.round ? 480 : 390;
  const height = m.round ? 480 : 450;
  const scale = Math.min(m.width / width, (m.height - m.originY) / (height - (m.round ? 0 : 64)));
  const px = value => Math.round(value * scale);
  const x = Math.round((m.width - px(width)) / 2);
  const y = Math.round((m.height + m.originY - px(height + (m.round ? 0 : 64))) / 2);

  function surface(put, offsetX, offsetY) {
    function draw(kind, props) {
      const { x, y, w, h } = props;
      return put(kind, {
        ...props, x: offsetX + px(x), y: offsetY + px(y),
        w: Math.max(1, px(x + w) - px(x)), h: Math.max(1, px(y + h) - px(y)),
      });
    }
    function line(box, value, size, { font = regular, color = TEXT_PRIMARY, align = ui.align.CENTER_H,
      wrap = false, fit = true } = {}) {
      const measured = fit && !wrap ? textWidth(value, size, font) : 0;
      const fitted = measured > box.w ? Math.max(14, Math.floor(size * box.w / measured)) : size;
      return draw(ui.widget.TEXT, {
        ...box, text: value, color, font, text_size: px(fitted), align_h: align, align_v: ui.align.CENTER_V,
        text_style: wrap ? ui.text_style.WRAP : ui.text_style.ELLIPSIS,
      });
    }
    function divider(x, y, w, color = 0x26363b, h = 1) {
      draw(ui.widget.FILL_RECT, { x, y, w, h, color });
    }
    function target(box, label, action, color) {
      return labelTarget(draw, box, label, action, color);
    }
    return { draw, line, divider, target };
  }

  const root = surface(drawScreenWidget, x, y);
  function viewport(box, contentHeight) {
    const container = root.draw(ui.widget.VIEW_CONTAINER, {
      ...box, scroll_enable: contentHeight > box.h ? 1 : 0, bounce: 0, modal: 0,
    });
    const body = surface((kind, props) => container.createWidget(kind, props), 0, 0);
    body.draw(ui.widget.FILL_RECT, { x: 0, y: 0, w: box.w, h: Math.max(box.h, contentHeight), color: CANVAS });
    return body;
  }
  const lane = (center, h, w = m.round ? 348 : 342) => ({ x: (width - w) / 2, y: center - h / 2, w, h });
  return { ...root, lane, viewport, width, round: m.round, px };
}
