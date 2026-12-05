import * as crypto from "@zos/crypto";
import { getSystemInfo } from "@zos/settings";
import { LocalStorage } from "@zos/storage";
import { push } from "@zos/router";
import { deleteWidget } from "@zos/ui";
import { inspectProbe, seedRestartFixture, SUPPORTED, UNVERIFIED } from "../probe.js";
import { BUILD, button, getText, text } from "./ui.js";

const system = () => {
  try { return getSystemInfo() ?? {}; } catch { return {}; }
};

const version = (value) => typeof value === "string" && /^\d+(?:\.\d+){1,4}$/.test(value)
  ? value : "?";

Page({
  build() {
    const { minAPI, osVersion, firmwareVersion } = system();
    const probe = { crypto, openStorage: () => new LocalStorage(), level: minAPI };
    const result = inspectProbe(probe);
    text(BUILD, 37, { centered: true });
    text(`OS ${version(osVersion)} / API ${version(minAPI)} / FW ${version(firmwareVersion)}`,
      66, { centered: true, size: 17 });
    [
      ["channel", UNVERIFIED],
      ["entropy", result.entropy],
      ["key_api", result.aesKeyApi],
      ["hmac", result.hmac],
      ["wrapped", result.puf],
      ["reopen", result.reopen],
      ["freshness", UNVERIFIED],
    ].forEach(([label, status], i) => text(`${getText(label)}: ${status}`, 100 + 29 * i));

    if (result.canSeed) {
      let attempted = false;
      const seedButton = button(getText("seed"), 312, () => {
        if (attempted) return;
        attempted = true;
        deleteWidget(seedButton);
        const status = seedRestartFixture(probe);
        text(getText(status === SUPPORTED ? "staged" : "not_staged"),
          321, { centered: true, size: 18 });
      });
    }
    button(getText("qr_button"), 362, () => push({ url: "page/qr" }));
  },
});
