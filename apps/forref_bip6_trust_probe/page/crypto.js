// The landing page and public QR page do not import this native module.
import * as crypto from "@zos/crypto";
import { createRunner, STEPS } from "../attempt.js";
import { manualOperations } from "../probe.js";
import { attemptDisplay, openStorage } from "./attempt_ui.js";
import { button, getText, text } from "./ui.js";

let runner;
Page({
  build() {
    runner?.dispose();
    runner = createRunner(openStorage, manualOperations(crypto));
    const mounted = runner;
    const display = attemptDisplay(72);
    text(getText("manual"), 40, { centered: true });
    display.show();
    STEPS.forEach((step, index) => {
      button(`${index + 1}. ${getText(step)}`, 127 + 36 * index, () => {
        if (runner === mounted) display.show(mounted.run(step));
      }, 32);
    });
  },
  onDestroy() {
    runner?.dispose();
    runner = undefined;
  },
});
