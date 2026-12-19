import * as ui from "@zos/ui";
import { drawScreenWidget } from "./chrome.js";
import { ACCENT, CANVAS, TEXT_PRIMARY } from "./theme.js";

// FWATCH 150:322. Zepp BUTTON takes opaque RGB, so composite the 18%
// accent over the background and the glyphs separately, once per color.
export const TRAIN_PRESS = 0x0b2322;
const pressedWhite = 0xdcf4f3;
export function pressedInk(color) {
  if (color === TEXT_PRIMARY) return pressedWhite;
  if (color === CANVAS) return TRAIN_PRESS;
  const blend = shift => Math.round(((color >> shift) & 255) * 0.82 + ((ACCENT >> shift) & 255) * 0.18);
  return (blend(16) << 16) | (blend(8) << 8) | blend(0);
}

// Zepp owns tap admission. These listeners only paint, even on a long hold.
// A drag, a different target or leaving the page also releases the tint.
let release;
export function cancelTrainingPress() {
  if (release) release();
}

export function bindTrainingPress(button, paint) {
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
    if (release === restore) return;
    cancelTrainingPress();
    release = restore;
    update(true);
  });
  button.addEventListener(ui.event.CLICK_UP, restore);
  button.addEventListener(ui.event.MOVE_OUT, restore);
}

export function trainingButton(box, label, size, font, color, action) {
  const button = drawScreenWidget(ui.widget.BUTTON, {
    ...box, radius: 0, normal_color: CANVAS, press_color: TRAIN_PRESS,
    text: label, color, text_size: size, font, text_w: box.w - 16, click_func: action,
  });
  // The accent START text already matches the overlay. Keep the native
  // pressed background functional even without dynamic text properties.
  if (color !== ACCENT && ui.prop.MORE != null) {
    const held = pressedInk(color);
    bindTrainingPress(button, down => button.setProperty(ui.prop.MORE, { ...box, color: down ? held : color }));
  }
  return button;
}
