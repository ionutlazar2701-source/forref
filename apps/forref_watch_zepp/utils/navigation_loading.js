import * as ui from "@zos/ui";
import { drawScreenWidget, ownsScreenWidget, removeScreenWidget } from "./chrome.js";
import { afterPaint } from "./screen_yield.js";
import { t } from "./entry_text.js";
import { CANVAS, TEXT_PRIMARY } from "./theme.js";
import { semibold } from "./watch_surface.js";

// Figma 118:155. The phase artwork is exported at 70 x 14 for both geometries.
// The 320 ms hold and 160 ms transition determine cadence, never readiness.
const PHASE_MS = 320 + 160;

// Keep the last complete frame visible while Zepp switches pages. Stop
// callbacks, but leave native widget disposal to the outgoing route.
export function freezeLoading(page) {
  const panel = page._loadingPanel;
  if (!panel) return;
  panel.stopped = true;
  if (panel.timer != null && typeof clearTimeout === "function") clearTimeout(panel.timer);
  panel.timer = null;
}

export function dismissLoading(page) {
  const panel = page._loadingPanel;
  page._opening = page._loadingPanel = null;
  if (!panel) return;
  if (panel.timer != null && typeof clearTimeout === "function") clearTimeout(panel.timer);
  removeScreenWidget(panel.root);
}

export function paintLoading(page, m, workout, top = m.originY) {
  dismissLoading(page);
  try {
    return animatedLoading(page, m, workout, top);
  } catch (error) {
    if (workout) throw error;
    // Keep the match route usable if Zepp cannot allocate a modal container.
    dismissLoading(page);
    const root = drawScreenWidget(ui.widget.TEXT, {
      x: 0, y: top, w: m.width, h: m.height - top, text: t("loadingMatch"),
      text_size: 28, color: TEXT_PRIMARY, align_h: ui.align.CENTER_H, align_v: ui.align.CENTER_V,
    });
    return page._loadingPanel = { root };
  }
}

function animatedLoading(page, m, workout, top) {
  // Positions in Figma are relative to the whole display. Child positions
  // are relative to a viewport that excludes the Zepp status bar.
  const h = m.height - top;
  const scale = Math.min(m.width / (m.round ? 480 : 390), m.height / (m.round ? 480 : 450));
  const px = n => Math.round(n * scale);
  const x = w => Math.round((m.width - px(w)) / 2);
  const root = drawScreenWidget(ui.widget.VIEW_CONTAINER, {
    x: 0, y: top, w: m.width, h, scroll_enable: 0, bounce: 0, modal: 1,
  });
  const panel = page._loadingPanel = { root };
  root.createWidget(ui.widget.FILL_RECT, { x: 0, y: 0, w: m.width, h, color: CANVAS });
  const lines = t(workout ? "loadingWorkout" : "loadingMatch").split("\n");
  const y = Math.round(m.height / 2) - top - px(lines.length === 2 ? 60 : 41);
  const img = root.createWidget(ui.widget.IMG, {
    x: x(70), y, w: px(70), h: px(14), auto_scale: true, src: "ui/loading-0.png",
  });
  const width = m.round ? 374 : 342;
  lines.forEach((text, i) => root.createWidget(ui.widget.TEXT, {
    x: x(width), y: y + px(40 + i * 38), w: px(width), h: px(42),
    text, text_size: px(32), color: TEXT_PRIMARY, font: semibold,
    align_h: ui.align.CENTER_H, align_v: ui.align.CENTER_V, text_style: ui.text_style.ELLIPSIS,
  }));
  let phase = 0;
  const advance = () => {
    if (panel.stopped || page._loadingPanel !== panel || !ownsScreenWidget(root)) return;
    phase = (phase + 1) % 3;
    try {
      img.setProperty(ui.prop.SRC, "ui/loading-" + phase + ".png");
      panel.timer = setTimeout(advance, PHASE_MS);
    } catch { /* A static frame is safe on firmware without image updates. */ }
  };
  if (ui.prop?.SRC != null && typeof setTimeout === "function") {
    try { panel.timer = setTimeout(advance, PHASE_MS); }
    catch { /* Timer exhaustion must not block navigation. */ }
  }
  return panel;
}

export function beginLoading(page, m, workout, open, top) {
  if (page._opening) return;
  const ticket = page._opening = paintLoading(page, m, workout, top);
  afterPaint(() => {
    if (page._opening !== ticket) return;
    try {
      open();
    } catch (error) {
      dismissLoading(page);
      throw error;
    }
  }, 32);
}
