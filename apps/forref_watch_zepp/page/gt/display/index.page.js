import { back } from "@zos/router";
import { logDevice, bindBack, clear, paintBase, stack } from "../../../utils/chrome";
import { settingsWindow, SETTINGS_ORIGIN } from "../../../utils/settings_surface";
import { t } from "../../../utils/text";
import { state } from "../../../utils/state";
import { TEXT_SECONDARY, TEXT_WARNING } from "../../../utils/theme";

function choose(mode) {
  state().display = mode;
  console.log("FORREF_DISPLAY " + mode + " via=back");
  back();
}

Page({
  onInit(params) { this._settings = params === SETTINGS_ORIGIN; },
  build() {
    const m = logDevice("display");
    bindBack(false);
    const current = state().display === "C" ? "C" : "A";
    if (this._settings) {
      clear();
      paintBase(m);
      settingsWindow(m, t("settingsDisplay"), [
        { label: t("settingsA"), selected: current === "A", action: () => choose("A") },
        { label: t("settingsC"), selected: current === "C", action: () => choose("C") },
        { kind: "note", label: t("settingsMemory") + " · " + current },
      ]);
      return;
    }
    stack(m, t("displayTitle"), [
      { label: t("notProduct"), color: TEXT_WARNING },
      { label: t("memoryOnly") + " · " + current, color: TEXT_SECONDARY },
      { label: t("liveA"), action: () => choose("A"), fill: current === "A" ? "selected" : "navigation", name: "display-a" },
      { label: t("liveC"), action: () => choose("C"), fill: current === "C" ? "selected" : "navigation", name: "display-c" },
      { label: t("back"), action: () => back(), name: "display-back" },
    ]);
  },
});
