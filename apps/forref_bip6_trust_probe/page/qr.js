import * as ui from "@zos/ui";
import { renderPublicQr, UNVERIFIED } from "../probe.js";
import { getText, text } from "./ui.js";

Page({
  build() {
    text(getText("qr_title"), 39, { centered: true });
    const status = renderPublicQr(ui);
    text(`${getText("qr_widget")}: ${status}`, 63, { centered: true, size: 19 });
    text(`${getText("phone_scan")}: ${UNVERIFIED}`, 370, { centered: true, size: 19 });
  },
});
