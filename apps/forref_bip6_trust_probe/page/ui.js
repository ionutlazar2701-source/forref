import { getText } from "@zos/i18n";
import { align, createWidget, widget } from "@zos/ui";

export { getText };
export const BUILD = "SSR-002B.2B / 1.0.49 (49)";
const background = 0x152934;

export function text(value, y, { x = 25, w = 340, size = 21, centered = false } = {}) {
  return createWidget(widget.TEXT, {
    x, y, w, h: 28, text: value, text_size: size, color: 0xffffff,
    align_h: centered ? align.CENTER_H : align.LEFT, align_v: align.CENTER_V,
  });
}

export function button(label, y, click_func) {
  return createWidget(widget.BUTTON, {
    x: 45, y, w: 300, h: 40, radius: 12, text: label, text_size: 21,
    color: 0xffffff, normal_color: background, press_color: 0x264758, click_func,
  });
}
