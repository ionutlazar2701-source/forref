import { push } from "@zos/router";
import { logDevice, bindBack, clear, paintBase, textAt, zoneButton, rule, imageAt } from "../../../utils/chrome";
import { layoutHome, layoutRectHome } from "../../../utils/geometry";
import { t, language } from "../../../utils/text";
import { ACCENT, TEXT_PRIMARY, TEXT_SECONDARY } from "../../../utils/theme";

const homeFont = "fonts/home-mode-medium.ttf";
const homeDivider = "image/home-gradient-divider.png";

function openOfficiate() { push({ url: "page/gt/select/index.page" }); }
function openTrain() { push({ url: "page/gt/train/index.page" }); }
function openSettings() { push({ url: "page/gt/settings/index.page" }); }

function paintModeOption(m, zone, label, onClick, name, secondary) {
  const { x, y, w, h } = zone;
  const line = secondary ? 28 : 40;
  zoneButton(x, y, w, h, onClick, name, m);
  textAt(x + 16, y + Math.floor((h - line) / 2), w - 32, line,
    t(label), secondary ? 20 : 32, secondary ? TEXT_SECONDARY : TEXT_PRIMARY, false, homeFont);
}

function paintRectHome(m) {
  const lay = layoutRectHome(m);
  paintModeOption(m, lay.train, "homeTrain", openTrain, "home-train", false);
  paintModeOption(m, lay.officiate, "homeOfficiate", openOfficiate, "home-officiate", false);
  paintModeOption(m, lay.settings, "homeSettings", openSettings, "home-settings", true);
  for (const mark of lay.dividers) imageAt(mark.x, mark.y, mark.w, mark.h, homeDivider);
}

function paintZone(m, lay, zone, lines, title, body, onClick, name) {
  zoneButton(zone.x, zone.y, zone.w, zone.h, onClick, name, m);
  textAt(lines.title.x, lines.title.y, lines.title.w, lines.title.h, title, lay.titleSize, TEXT_PRIMARY);
  textAt(lines.subtitle.x, lines.subtitle.y, lines.subtitle.w, lines.subtitle.h, body, lay.subtitleSize, TEXT_SECONDARY);
}

Page({
  onInit() {
    console.log("FORREF_PAGE home language=" + language());
  },
  build() {
    const m = logDevice("home");
    bindBack(true);
    clear();
    paintBase(m);
    if (!m.round) {
      paintRectHome(m);
      return;
    }
    const lay = layoutHome(m);
    paintZone(m, lay, lay.upper, lay.upperText, t("officiate"), t("officiateBody"), openOfficiate, "home-officiate");
    paintZone(m, lay, lay.middle, lay.middleText, t("train"), t("trainHint"), openTrain, "home-train");
    paintZone(m, lay, lay.lower, lay.lowerText, t("settings"), t("settingsBody"), openSettings, "home-settings");
    rule(lay.divider.x, lay.divider.y, lay.divider.w, lay.divider.h, ACCENT);
    rule(lay.dividerLower.x, lay.dividerLower.y, lay.dividerLower.w, lay.dividerLower.h, ACCENT);
  },
});
