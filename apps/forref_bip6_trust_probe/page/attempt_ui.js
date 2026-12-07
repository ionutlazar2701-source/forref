import { LocalStorage } from "@zos/storage";
import { deleteWidget } from "@zos/ui";
import { readAttempt } from "../attempt.js";
import { getText, text } from "./ui.js";

export const openStorage = () => new LocalStorage();

export function attemptDisplay(y) {
  let widgets = [];
  return {
    show(runStatus) {
      widgets.forEach((widget) => deleteWidget(widget));
      const marker = readAttempt(openStorage);
      const row = marker.step === undefined ? getText(`marker_${marker.state}`)
        : `${getText(`marker_${marker.state}`)} #${marker.attempt} · ${getText(marker.step)}`;
      const result = marker.result;
      const detail = runStatus && runStatus !== "RECORDED" ? runStatus
        : result ? `${result.code} ${result.detail}` : "";
      widgets = [
        text(row, y, { x: 15, w: 360, size: 15, centered: true }),
        text(detail, y + 23, { size: 16, centered: true }),
      ];
    },
  };
}
