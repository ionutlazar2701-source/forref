import { restoreDisplay } from "../../../utils/watch_display";
import { readFileSync, statSync } from "@zos/fs";
import { hideTrainingOpen, openTraining, resetTrainingOpen } from "../../../utils/training_open";
import { trainingListRows, trainingLink } from "../../../utils/training_store";
import { trainingPlanDuration } from "../../../utils/training_list";
import { beginLoading } from "../../../utils/navigation_loading";
import { push } from "@zos/router";
import { logDevice, bindBack, clear, paintBase, drawScreenWidget, textAt } from "../../../utils/chrome";
import { labelTarget } from "../../../utils/watch_surface";
import { layoutSyncHome } from "../../../utils/geometry";
import { t, language } from "../../../utils/entry_text";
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
    try { restoreDisplay({ readFileSync, statSync }, trainingLink()); } catch { /* OS defaults. */ }
    console.log("FORREF_PAGE home language=" + language());
  },
  onHide() { hideTrainingOpen(this); },
  onShow() { if (this._departing) resetTrainingOpen(this); },
  onDestroy() { hideTrainingOpen(this); },
  build() {
    resetTrainingOpen(this);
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
          if (route === "train") openTraining(this, m, route, {}, () => trainingListRows(trainingPlanDuration));
          else if (route === "select") beginLoading(this, m, false, navigate);
          else navigate();
        }, color);
    }
  },
});
