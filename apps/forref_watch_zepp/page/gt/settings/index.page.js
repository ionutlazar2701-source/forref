import { BUILD_VERSION } from "../../../utils/build_stamp";
import { readFileSync, writeFileSync } from "@zos/fs";
import { push } from "@zos/router";
import { logDevice, bindBack, clear, paintBase } from "../../../utils/chrome";
import { afterPaint } from "../../../utils/screen_yield";
import { readDurableText } from "../../../utils/installation_continuity";
import { CONTROLLED_ACTIVATION_FILE, controlledActivationStatus, enableControlledActivation } from "../../../utils/selected_gate";
import { t } from "../../../utils/text";
import { state } from "../../../utils/state";
import { SETTINGS_ORIGIN, settingsWindow } from "../../../utils/settings_surface";

function gateFs() {
  return { readFileSync: readFileSync, writeFileSync: writeFileSync };
}

function gateKey() {
  const status = controlledActivationStatus(() => readDurableText(gateFs(), CONTROLLED_ACTIVATION_FILE));
  if (status === "controlled") return "activationGateOpen";
  if (status === "unverified") return "activationGateUnverified";
  return "activationGateClosed";
}

let gateMessage = "";

function enableGate() {
  const result = enableControlledActivation(gateFs());
  console.log("FORREF_PROVISION tx=activation-gate status=" + result.status);
  refreshGate();
}

function localeLabel() {
  const mode = state().localeTest || "";
  if (mode === "ro-RO") {
    return t("localeRo");
  }
  if (mode === "en-US") {
    return t("localeEn");
  }
  return t("localeOs");
}

function cycleLocale() {
  const mode = state().localeTest || "";
  state().localeTest = mode === "" ? "ro-RO" : mode === "ro-RO" ? "en-US" : "";
  console.log("FORREF_LOCALE_SET " + (state().localeTest || "OS"));
  paint();
}

function paint() {
  const m = logDevice("settings");
  clear();
  const mode = state().display === "C" ? "C" : "A";
  paintBase(m);
  settingsWindow(m, t("settings"), [
    { label: t("settingsDisplay"), detail: t("tempDefault") + " " + mode, name: "settings-display",
      action: () => push({ url: "page/gt/display/index.page", params: SETTINGS_ORIGIN }) },
    { label: t("settingsLanguage"), detail: localeLabel(), action: cycleLocale, name: "settings-locale" },
    { label: t("settingsConnection"), detail: t("provision"), name: "settings-provision",
      action: () => push({ url: "page/gt/provision/index.page", params: SETTINGS_ORIGIN }) },
    { label: t("settingsLink"), detail: t("linkPing"), action: () => push({ url: "page/gt/link/index.page" }), name: "settings-link" },
    { label: t(gateMessage || "activationGateReading"), kind: "command", name: "settings-activation-gate", action: enableGate },
    { label: t("cautions"), action: () => push({ url: "page/gt/cautions/index.page" }), name: "settings-g1" },
    { label: t("neutral"), action: () => push({ url: "page/gt/neutral/index.page" }), name: "settings-g2" },
    { label: "FORREF " + BUILD_VERSION, kind: "note" },
  ], { rootMenu: true });
}

function refreshGate() {
  gateMessage = gateKey();
  paint();
}

Page({
  build() {
    this._display = state().display;
    bindBack(false);
    paint();
    afterPaint(refreshGate);
  },
  onShow() {
    if (this._display !== state().display) {
      this._display = state().display;
      paint();
    }
  },
});
