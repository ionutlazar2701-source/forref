import { readFileSync, writeFileSync } from "@zos/fs";
import { push, back } from "@zos/router";
import { logDevice, bindBack, clear, stack } from "../../../utils/chrome";
import { afterPaint } from "../../../utils/screen_yield";
import { readDurableText } from "../../../utils/installation_continuity";
import { CONTROLLED_ACTIVATION_FILE, controlledActivationStatus, enableControlledActivation } from "../../../utils/selected_gate";
import { t } from "../../../utils/text";
import { state } from "../../../utils/state";
import { TEXT_WARNING } from "../../../utils/theme";

function gateFs() {
  return { readFileSync: readFileSync, writeFileSync: writeFileSync };
}

function gateLabel() {
  const status = controlledActivationStatus(() => readDurableText(gateFs(), CONTROLLED_ACTIVATION_FILE));
  if (status === "controlled") return t("activationGateOpen");
  if (status === "unverified") return t("activationGateUnverified");
  return t("activationGateClosed");
}

let gateText = "";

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
  stack(m, t("settings"), [
    { label: t("tempDefault") + " " + mode, color: TEXT_WARNING },
    { label: t("displayTitle"), action: () => push({ url: "page/gt/display/index.page" }), name: "settings-display" },
    { label: localeLabel(), action: () => cycleLocale(), name: "settings-locale" },
    { label: gateText || t("activationGateReading"), name: "settings-activation-gate", action: () => enableGate() },
    { label: t("provision"), action: () => push({ url: "page/gt/provision/index.page" }), name: "settings-provision" },
    { label: t("link"), action: () => push({ url: "page/gt/link/index.page" }), name: "settings-link" },
    { label: t("cautions"), action: () => push({ url: "page/gt/cautions/index.page" }), name: "settings-g1" },
    { label: t("neutral"), action: () => push({ url: "page/gt/neutral/index.page" }), name: "settings-g2" },
    { label: t("back"), action: () => back(), name: "settings-back" },
  ]);
}

function refreshGate() {
  gateText = gateLabel();
  paint();
}

Page({
  build() {
    bindBack(false);
    paint();
    afterPaint(refreshGate);
  },
});
