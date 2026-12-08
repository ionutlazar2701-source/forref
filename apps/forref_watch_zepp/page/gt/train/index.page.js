import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { back, push } from "@zos/router";
import { attachDeviceMessaging } from "../../../utils/device_messaging";
import { bindBack, clear, logDevice, scrollList } from "../../../utils/chrome";
import { afterPaint } from "../../../utils/screen_yield";
import { t } from "../../../utils/text";
import { formatTrainingClock, plannedDurationMs, projectTraining } from "../../../utils/training_session";
import { trainingExecutions, trainingLink, trainingPlans } from "../../../utils/training_store";
import { syncTraining } from "../../../utils/training_sync";
import { TEXT_WARNING } from "../../../utils/theme";

function ask(method, params) {
  const lookup = globalThis.getApp;
  const app = typeof lookup === "function" ? lookup() : null;
  const plugin = typeof appPlugin === "function" ? appPlugin : null;
  let messaging = null;
  try {
    messaging = app ? attachDeviceMessaging(app, plugin, 1) : null;
  } catch (err) {
    messaging = null;
  }
  if (!messaging || typeof messaging.request !== "function") return Promise.resolve(null);
  return messaging.request({ method: method, params: params }, { timeout: 8000 }).catch(() => null);
}

Page({
  onInit() {
    this._notice = "";
    this._busy = false;
  },
  build() {
    this._metrics = logDevice("train");
    bindBack(false);
    this.paint();
    afterPaint(() => this.exchange());
  },
  paint() {
    clear();
    const plans = trainingPlans();
    const executions = trainingExecutions();
    const rows = [];
    if (!plans.ok || !executions.ok || plans.unreadable || executions.unreadable) {
      rows.push({ label: t("trainUnreadable"), color: TEXT_WARNING });
    }
    const open = (executions.items || []).filter((item) => !item.end && projectTraining(item, Date.now()).ok);
    if (open.length) {
      const latest = open.sort((left, right) => right.startedAtUtc - left.startedAtUtc)[0];
      rows.push({
        label: t("trainResume") + " · " + latest.planName,
        name: "train-resume",
        action: () => push({ url: "page/gt/train-live/index.page", params: JSON.stringify({ executionId: latest.executionId }) }),
      });
    }
    const items = plans.ok ? plans.items : [];
    items.forEach((plan, index) => {
      rows.push({
        label: plan.name + " · " + formatTrainingClock(plannedDurationMs(plan)),
        name: "train-plan-" + index,
        action: () => push({ url: "page/gt/train-warm/index.page", params: JSON.stringify({ planId: plan.planId }) }),
      });
    });
    if (!items.length) rows.push({ label: t("trainEmpty") });
    rows.push({ label: this._notice || t("trainSync"), name: "train-sync", action: () => this.exchange() });
    rows.push({ label: t("back"), action: () => back() });
    scrollList(this._metrics, t("trainTitle"), rows, 2);
  },
  exchange() {
    if (this._busy) return;
    if (!trainingLink()) {
      this._notice = t("trainSyncWait");
      this.paint();
      return;
    }
    this._busy = true;
    syncTraining(ask).then((result) => {
      this._busy = false;
      this._notice = result && result.ok ? t("trainSyncDone") : t("trainSyncWait");
      this.paint();
    });
  },
});
