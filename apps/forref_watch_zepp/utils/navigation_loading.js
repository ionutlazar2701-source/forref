import * as ui from "@zos/ui";
import { drawScreenWidget, removeScreenWidget } from "./chrome.js";
import { afterPaint } from "./screen_yield.js";
import { t } from "./text.js";
import { ACCENT, CANVAS, TEXT_PRIMARY } from "./theme.js";

// Reserve a frame on the source page before Zepp loads the next JS bundle.
// Only navigation pays this delay. Journal slices and sport timers do not.
const FRAME_MS = 64;

export function dismissLoading(page) {
  const panel = page._opening;
  page._opening = null;
  if (panel) removeScreenWidget(panel);
}

export function beginLoading(page, m, detail, open) {
  if (page._opening) return;
  // Keep the underlying list and its scroll offset intact for Back.
  const panel = page._opening = drawScreenWidget(ui.widget.VIEW_CONTAINER, {
    x: 0, y: 0, w: m.width, h: m.height, scroll_enable: 0, bounce: 0, modal: 1,
  });
  panel.createWidget(ui.widget.FILL_RECT, { x: 0, y: 0, w: m.width, h: m.height, color: CANVAS });
  const center = Math.round((m.height + m.originY) / 2);
  const scale = Math.min(m.width / 390, (m.height - m.originY) / 386);
  function line(text, offset, size, color) {
    panel.createWidget(ui.widget.TEXT, {
      x: m.pad, y: center + Math.round(offset * scale), w: m.contentW, h: Math.round(52 * scale),
      text, text_size: Math.round(size * scale), color, align_h: ui.align.CENTER_H,
      align_v: ui.align.CENTER_V, text_style: ui.text_style.ELLIPSIS,
    });
  }
  line(t("navigationLoading"), detail ? -50 : -26, 34, ACCENT);
  if (detail) line(detail, 2, 23, TEXT_PRIMARY);
  afterPaint(() => {
    if (page._opening !== panel) return;
    try {
      open();
    } catch (error) {
      dismissLoading(page);
      throw error;
    }
  }, FRAME_MS);
}
