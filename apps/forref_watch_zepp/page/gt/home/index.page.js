import { push } from "@zos/router";
import { logDevice, bindBack, clear, paintBase, zoneButton } from "../../../utils/chrome";
import { layoutSyncHome } from "../../../utils/geometry";
import { t, language } from "../../../utils/text";
import { paintBrandDivider } from "../../../utils/brand_divider";
import { TEXT_PRIMARY, TEXT_SECONDARY } from "../../../utils/theme";

const primaryFont = "fonts/home-inter-bold.ttf";
const secondaryFont = "fonts/inter-semibold.ttf";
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
        text: t(label), size: secondary ? (m.round ? 26.4 : 24) : (m.round ? 50 : 48),
        color: secondary ? TEXT_SECONDARY : TEXT_PRIMARY,
        font: secondary ? secondaryFont : primaryFont,
      });
    }
    for (const y of layout.dividers) paintBrandDivider(m, y);
  },
});
