import * as ui from "@zos/ui";
import { drawScreenWidget } from "./chrome.js";
import { ACCENT, CANVAS } from "./theme.js";

// FWATCH 168:82 changes only the foreground while held.
// Zepp owns tap admission. These listeners only paint, even on a long hold.
// A drag, a different target or leaving the page also releases the tint.
let release;
export function cancelTrainingPress() {
  if (release) release();
}

export function bindTrainingPress(button, paint, wake) {
  if (!button.addEventListener || !ui.event) return;
  const update = down => {
    try { paint(down); } catch { /* Widget retired or firmware lacks live tint. */ }
  };
  const restore = () => {
    if (release !== restore) return;
    release = null;
    update(false);
  };
  button.addEventListener(ui.event.CLICK_DOWN, () => {
    if (wake) wake();
    if (release === restore) return;
    cancelTrainingPress();
    release = restore;
    update(true);
  });
  button.addEventListener(ui.event.CLICK_UP, restore);
  button.addEventListener(ui.event.MOVE_OUT, restore);
}

export function trainingButton(box, label, size, font, color, action, put = drawScreenWidget, wake) {
  let button;
  try {
    button = put(ui.widget.BUTTON, {
      ...box, radius: 0, normal_color: CANVAS, press_color: CANVAS,
      text: label, color, text_size: size, font, text_w: box.w - 16, click_func: action,
    });
  } catch { /* Retry with a transparent hit target, including on Stop review. */ }
  if (!button) {
    const line = put(ui.widget.TEXT, { ...box, text: label, text_size: size, font, color,
      align_h: ui.align.CENTER_H, align_v: ui.align.CENTER_V });
    const hit = put(ui.widget.BUTTON, { ...box, normal_src: "ui/row-touch.png",
      press_src: "ui/row-touch.png", click_func: action });
    bindTrainingPress(hit, down => line.setProperty(ui.prop.COLOR, down ? ACCENT : color), wake);
    return hit;
  }
  if (ui.prop.MORE != null) {
    bindTrainingPress(button, down => button.setProperty(ui.prop.MORE, { ...box, color: down ? ACCENT : color }), wake);
  }
  return button;
}
