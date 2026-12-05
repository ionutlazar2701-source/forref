import * as crypto from "@zos/crypto";
import { getSystemInfo } from "@zos/settings";
import { LocalStorage } from "@zos/storage";
import { push } from "@zos/router";
import { deleteWidget } from "@zos/ui";
import { inspectProbe, seedRestartFixture, SUPPORTED } from "../probe.js";
import { BUILD, button, getText, text } from "./ui.js";

const system = () => {
  try { return getSystemInfo() ?? {}; } catch { return {}; }
};

const version = (value) => typeof value === "string" && /^\d+(?:\.\d+){1,4}$/.test(value)
  ? value : "?";

const summary = ({ code, detail }) => detail ? `${code} ${detail}` : code;
const hmac = ({ create, digest }) => create.status === SUPPORTED
  ? `C:OK ${summary(digest)}` : `C:${summary(create)}`;

Page({
  build() {
    const { minAPI, osVersion, firmwareVersion } = system();
    const probe = { crypto, openStorage: () => new LocalStorage(), level: minAPI };
    const result = inspectProbe(probe);
    text(BUILD, 37, { centered: true });
    text(`OS ${version(osVersion)} / API ${version(minAPI)} / FW ${version(firmwareVersion)}`,
      66, { centered: true, size: 17 });
    [
      ["entropy", result.entropy],
      ["crypto_factory", summary(result.factory)],
      ["aes_create", summary(result.aes)],
      ["aes_key", summary(result.aesGenerated)],
      ["hmac_1", hmac(result.hmac.one)],
      ["hmac_2", hmac(result.hmac.two)],
      ["hmac_omit", hmac(result.hmac.omit)],
      ["hmac_sdk", hmac(result.hmac.sdk)],
      ["puf_wrap", summary(result.puf)],
      ["wrapped", hmac(result.interoperability)],
      ["reopen", summary(result.reopen)],
    ].forEach(([label, value], i) => text(`${getText(label)}: ${value}`, 93 + 22 * i,
      { x: 15, w: 360, size: 17 }));

    if (result.canSeed) {
      let attempted = false;
      const seedButton = button(getText("seed"), 340, () => {
        if (attempted) return;
        attempted = true;
        deleteWidget(seedButton);
        const status = seedRestartFixture(probe);
        text(getText(status === SUPPORTED ? "staged" : "not_staged"),
          346, { centered: true, size: 18 });
      });
    }
    button(getText("qr_button"), 388, () => push({ url: "page/qr" }));
  },
});
