import { back } from "@zos/router";
import { logDevice, bindBack, stack } from "../../../utils/chrome";
import { resumeDeviceLifecycle } from "../../../utils/match_lifecycle_device";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

Page({
  build() {
    const metrics = logDevice("incident");
    bindBack(false);
    const opened = resumeDeviceLifecycle();
    const title = opened.ok && opened.view ? opened.view.homeName : t("incident");
    stack(metrics, title, [
      { label: opened.ok && opened.view ? opened.view.awayName : t("incident") },
      { label: t("recordingUnavailable"), color: TEXT_WARNING },
      { label: t("back"), action: () => back() },
    ]);
  },
});
