import { widget } from "@zos/ui";
import { drawScreenWidget } from "./chrome.js";
import { BRAND_DIVIDER_HEIGHT } from "./geometry.js";

export function paintBrandDivider(m, y) {
  const w = m.round ? 155 : 134;
  return drawScreenWidget(widget.IMG, {
    x: Math.floor((m.width - w) / 2), y, w, h: BRAND_DIVIDER_HEIGHT, src: "ui/brand-divider.png",
  });
}
