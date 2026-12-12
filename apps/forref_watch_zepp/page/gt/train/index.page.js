import { push } from "@zos/router";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { afterPaint } from "../../../utils/screen_yield";
import { t } from "../../../utils/text";
import { paintPreparedPlans, trainingPlanDuration } from "../../../utils/training_list";
import { trainingInventory } from "../../../utils/training_store";
import { TEXT_WARNING } from "../../../utils/theme";
import { trainingStatus } from "../../../utils/training_surface";

Page({
  onInit() { this._needsRefresh = false; },
  build() {
    this._metrics = logDevice("train");
    bindBack(false);
    clear();
    stack(this._metrics, t("trainListTitle"), [{ label: t("listLoading") }]);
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
    if (!plans.ok || !executions.ok || plans.unreadable || executions.unreadable) {
      trainingStatus(this._metrics, t("trainListTitle"), t("trainStorageUnavailable"), t("trainRecoveryRequired"));
      return;
    }
    const route = (page, params) => () => push({
      url: "page/gt/" + page + "/index.page", params: JSON.stringify(params),
    });
    const executionsNewest = executions.items.slice().sort((a, b) => b.startedAtUtc - a.startedAtUtc);
    const open = executionsNewest.filter((item) => !item.end);
    if (open.length > 1) {
      stack(this._metrics, t("trainListTitle"), [{ label: t("trainUncertain"), color: TEXT_WARNING }]);
      return;
    }
    const rows = executionsNewest.map((item) => ({
      label: item.planName,
      detail: t(!item.end ? "trainInProgress" : item.end.reason === "completed" ? "trainComplete" : "trainEndedEarly"),
      action: route(item.end ? "train-done" : "train-live", { executionId: item.executionId }),
    }));
    for (const plan of plans.items) {
      if (executionsNewest.some((item) => item.planId === plan.planId)) continue;
      rows.push({ label: plan.name, detail: trainingPlanDuration(plan) + " · " + t("trainPlanned"),
        action: route("train-warm", { planId: plan.planId }) });
    }
    if (!rows.length) {
      trainingStatus(this._metrics, t("trainListTitle"), t("trainNoPlans"), t("trainPrepareOnPhone"));
      return;
    }
    paintPreparedPlans(this._metrics, t("trainListTitle"), rows);
  },
});
