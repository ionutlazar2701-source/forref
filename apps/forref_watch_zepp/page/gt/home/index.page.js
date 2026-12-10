import { push } from "@zos/router";
import { logDevice, bindBack, clear, paintBase, zoneButton, gradientRule } from "../../../utils/chrome";
import { layoutSyncHome } from "../../../utils/geometry";
import { t, language } from "../../../utils/text";
import { ACCENT, DIVIDER, TEXT_PRIMARY, TEXT_SECONDARY } from "../../../utils/theme";

const font = "fonts/home-mode-medium.ttf";
const options = [
  ["sync", "homeSync", "sync", true],
  ["train", "homeTrain", "train", false],
  ["officiate", "homeOfficiate", "select", false],
  ["settings", "homeSettings", "settings", true],
];

Page({
  onInit() {
    console.log("FORREF_PAGE home language=" + language());
  },
  build() {
    const m = logDevice("home");
    bindBack(true);
    clear();
    paintBase(m);
    const layout = layoutSyncHome(m);
    for (const [slot, label, route, secondary] of options) {
      const { x, y, w, h } = layout[slot];
      zoneButton(x, y, w, h, () => push({ url: "page/gt/" + route + "/index.page" }), "home-" + slot, m, {
        text: t(label), size: secondary ? 20 : 32,
        color: secondary ? TEXT_SECONDARY : TEXT_PRIMARY,
        ...(m.round ? {} : { font }),
      });
    }
    for (const mark of layout.dividers) gradientRule(mark, ACCENT, DIVIDER);
  },
});
