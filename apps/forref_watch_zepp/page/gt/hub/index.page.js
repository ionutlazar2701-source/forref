import { push, back } from "@zos/router";
import { logDevice, bindBack, stack } from "../../../utils/chrome";
import { inspectDeviceLifecycle, resumeDeviceLifecycle } from "../../../utils/match_lifecycle_device";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

function minutes(view) {
  return Math.round(view.halfDurationMs / 60000);
}

Page({
  build() {
    const metrics = logDevice("hub");
    bindBack(false);
    const opened = resumeDeviceLifecycle();
    if (!opened.ok || !opened.view) {
      const evidence = inspectDeviceLifecycle(opened.matchId || "");
      const label = opened.uncertain ? t("lifecycleUncertain") : opened.reason === "lifecycle-held" ? t("lifecycleHeld") : t("noOpenMatch");
      const code = (opened.diagnostic || opened.reason || "hub-reopen") + " owner=" + evidence.owner + " record=" + evidence.record;
      stack(metrics, t("hub"), [
        { label: label, color: TEXT_WARNING },
        { label: code, color: TEXT_WARNING },
        { label: t("back"), action: () => back() },
      ]);
      return;
    }
    const view = opened.view;
    const span = minutes(view);
    stack(metrics, view.homeName, [
      { label: view.awayName },
      { label: span + " + " + span },
      { label: view.running ? t("clockPreview") : t("clockStopped"), color: TEXT_WARNING },
      { label: t("warmup"), name: "hub-warmup", action: () => push({ url: "page/gt/warmup/index.page" }) },
      { label: t("incident"), name: "hub-incident", action: () => push({ url: "page/gt/incident/index.page" }) },
      { label: t("kickOff"), name: "hub-kickoff", action: () => push({ url: "page/gt/toss/index.page" }) },
      { label: t("back"), action: () => back() },
    ]);
  },
});
