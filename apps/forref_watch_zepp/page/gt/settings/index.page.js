import { readFileSync, writeFileSync } from "@zos/fs";
import { push, back } from "@zos/router";
import { logDevice, bindBack, clear, stack } from "../../../utils/chrome";
import { readDurableText } from "../../../utils/installation_continuity";
import { CONTROLLED_ACTIVATION_FILE, controlledActivationStatus, enableControlledActivation } from "../../../utils/selected_gate";
import { enableControlledCapture, readControlledCapture } from "../../../utils/capture_test_gate";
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

function enableGate() {
  const result = enableControlledActivation(gateFs());
  console.log("FORREF_PROVISION tx=activation-gate status=" + result.status);
  paint();
}

function captureLabel() {
  const status = readControlledCapture(gateFs());
  if (status === "controlled") return t("captureTestOn");
  if (status === "unverified") return t("captureTestUnverified");
  return t("captureTestOff");
}

function enableCapture() {
  const result = enableControlledCapture(gateFs());
  console.log("FORREF_CAPTURE tx=gate status=" + result.status);
  if (result.status === "controlled") {
    push({ url: "page/gt/capture-test/index.page" });
    return;
  }
  paint();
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

let settingsPage = 0;

function paint() {
  const m = logDevice("settings");
  clear();
  const mode = state().display === "C" ? "C" : "A";
  const rows = settingsPage === 0 ? [
    { label: t("tempDefault") + " " + mode, color: TEXT_WARNING },
    { label: t("displayTitle"), action: () => push({ url: "page/gt/display/index.page" }), name: "settings-display" },
    { label: localeLabel(), action: () => cycleLocale(), name: "settings-locale" },
    { label: gateLabel(), name: "settings-activation-gate", action: () => enableGate() },
    { label: captureLabel(), name: "settings-capture-test", action: () => enableCapture() },
    { label: t("provision"), action: () => push({ url: "page/gt/provision/index.page" }), name: "settings-provision" },
    { label: t("link"), action: () => push({ url: "page/gt/link/index.page" }), name: "settings-link" },
    { label: t("cautions"), action: () => push({ url: "page/gt/cautions/index.page" }), name: "settings-g1" },
    { label: t("settingsMore"), action: () => { settingsPage = 1; paint(); }, name: "settings-more" },
  ] : [
    { label: t("neutral"), action: () => push({ url: "page/gt/neutral/index.page" }), name: "settings-g2" },
    { label: t("settings"), action: () => { settingsPage = 0; paint(); }, name: "settings-page" },
    { label: t("back"), action: () => back(), name: "settings-back" },
  ];
  stack(m, t("settings"), rows);
}

Page({
  build() {
    bindBack(false);
    paint();
  },
});
