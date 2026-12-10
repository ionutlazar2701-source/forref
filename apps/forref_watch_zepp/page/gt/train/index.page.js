import { push } from "@zos/router";
import { bindBack, clear, logDevice, scrollList, stack } from "../../../utils/chrome";
import { afterPaint } from "../../../utils/screen_yield";
import { t } from "../../../utils/text";
import { formatTrainingClock, plannedDurationMs, projectTraining } from "../../../utils/training_session";
import { trainingInventory } from "../../../utils/training_store";
import { TEXT_WARNING } from "../../../utils/theme";

Page({
  onInit() { this._needsRefresh = false; },
  build() {
    this._metrics = logDevice("train");
    bindBack(false);
    clear();
    stack(this._metrics, t("trainTitle"), [{ label: t("listLoading") }]);
    this.load();
  },
  onShow() {
    if (!this._metrics || !this._needsRefresh) return;
    this._needsRefresh = false;
    this.load();
  },
  onHide() { this._loading = null; this._needsRefresh = true; },
  onDestroy() { this._loading = null; },
  load() {
    const ticket = this._loading = {};
    afterPaint(() => {
      if (this._loading !== ticket) return;
      this._loading = null;
      this.paint(trainingInventory());
    });
  },
  paint({ plans, executions }) {
    clear();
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
    scrollList(this._metrics, t("trainTitle"), rows, 0);
  },
});
