import { beginLoading, dismissLoading } from "../../../utils/navigation_loading";
import { push } from "@zos/router";
import { logDevice, bindBack, clear, paintBase, drawScreenWidget, textAt } from "../../../utils/chrome";
import { labelTarget } from "../../../utils/watch_surface";
import { layoutSyncHome } from "../../../utils/geometry";
import { t, language } from "../../../utils/text";
import { TEXT_PRIMARY, TEXT_SECONDARY } from "../../../utils/theme";

const primaryFont = "fonts/home-inter-bold.ttf";
const secondaryFont = "fonts/home-aux.ttf";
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
  onHide() { dismissLoading(this); },
  onDestroy() { dismissLoading(this); },
  build() {
    dismissLoading(this);
    const m = logDevice("home");
    bindBack(true);
    clear();
    paintBase(m);
    const layout = layoutSyncHome(m);
    const scale = Math.min(m.width / (m.round ? 480 : 390), m.height / (m.round ? 480 : 450));
    for (const [slot, labelKey, route, secondary] of options) {
      const { x, y, w, h } = layout[slot];
      const size = secondary ? (m.round ? 22 : 20) : (m.round ? 42.5 : 40.8);
      const shift = slot === "train" ? 2 : slot === "officiate" ? -9 : 0;
      const color = secondary ? TEXT_SECONDARY : TEXT_PRIMARY;
      const labelHeight = Math.round(size * scale * 1.3);
      const top = y + Math.round((h - labelHeight) / 2 + shift * scale);
      const label = textAt(x, top, w, labelHeight, t(labelKey).toUpperCase(), size * scale, color, false,
        secondary ? secondaryFont : primaryFont);
      labelTarget(drawScreenWidget, { x, y, w, h }, label,
        () => {
          if (this._opening) return;
          const navigate = () => push({ url: "page/gt/" + route + "/index.page" });
          if (route === "train" || route === "select") beginLoading(this, m, route === "train", navigate);
          else navigate();
        }, color);
    }
  },
});
