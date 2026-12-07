import { getSystemInfo } from "@zos/settings";
import { push } from "@zos/router";
import { attemptDisplay } from "./attempt_ui.js";
import { BUILD, button, getText, text } from "./ui.js";

const system = () => {
  try { return getSystemInfo() ?? {}; } catch { return {}; }
};

const version = (value) => typeof value === "string" && /^\d+(?:\.\d+){1,4}$/.test(value)
  ? value : "?";

let display;

Page({
  build() {
    const { minAPI, osVersion, firmwareVersion } = system();
    text(BUILD, 37, { centered: true });
    text(`OS ${version(osVersion)} / API ${version(minAPI)} / FW ${version(firmwareVersion)}`,
      66, { centered: true, size: 17 });
    text(getText("idle"), 104, { centered: true, size: 18 });
    display = attemptDisplay(146);
    display.show();
    button(getText("manual"), 253, () => push({ url: "page/crypto" }));
    button(getText("qr_button"), 308, () => push({ url: "page/qr" }));
  },
  onShow() {
    display?.show();
  },
  onDestroy() {
    display = undefined;
  },
});
