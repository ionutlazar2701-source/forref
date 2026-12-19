import { screenMark } from "../../../utils/screen_trace";
import { beginLoading, dismissLoading } from "../../../utils/navigation_loading";
import { push } from "@zos/router";
import { bindBack, clear, logDevice, ownsScreenWidget, setWidgetText, stack } from "../../../utils/chrome";
import { afterPaint, readInSlices } from "../../../utils/screen_yield";
import { t } from "../../../utils/text";
import { paintPreparedPlans, trainingPlanDuration } from "../../../utils/training_list";
import { trainingListRows } from "../../../utils/training_store";
import { TEXT_WARNING } from "../../../utils/theme";
import { trainingStatus } from "../../../utils/training_surface";

Page({
  onInit() { this._needsRefresh = false; },
  build() {
    screenMark("train.build");
    this._metrics = logDevice("train");
    bindBack(false);
    clear();
    stack(this._metrics, t("trainListTitle"), [{ label: t("trainLoading") }]);
    this.load();
  },
  onShow() {
    if (!this._metrics || !this._needsRefresh) return;
    this._needsRefresh = false;
    if (this._summaries) this.paint(this._summaries);
    this.load();
  },
  onHide() { this._loading = null; dismissLoading(this); this._needsRefresh = true; },
  onDestroy() { this.onHide(); this._summaries = this._rows = null; },
  load() {
    const ticket = this._loading = {};
    afterPaint(() => {
      if (this._loading !== ticket) return;
      readInSlices(trainingListRows(trainingPlanDuration), () => this._loading === ticket, (inventory) => {
        this._loading = null;
        this.paint(inventory);
      });
    });
  },
  paint({ plans, executions }) {
    if (!plans.ok || !executions.ok || plans.unreadable || executions.unreadable) {
      this._summaries = this._rows = null;
      clear();
      trainingStatus(this._metrics, t("trainListTitle"), t("trainStorageUnavailable"), t("trainRecoveryRequired"));
      return;
    }
    const old = this._summaries;
    this._summaries = { plans, executions };
    if (old && this._rows && ownsScreenWidget(this._heading) &&
        plans.items.length === old.plans.items.length && executions.items.length === old.executions.items.length &&
        plans.items.every((plan, i) => {
          const prior = old.plans.items[i];
          return plan.planId === prior.planId && plan.name === prior.name && plan.duration === prior.duration;
        }) && executions.items.every((item, i) => {
          const prior = old.executions.items[i];
          return item.executionId === prior.executionId && item.planId === prior.planId && item.planName === prior.planName &&
            item.startedAtUtc === prior.startedAtUtc && item.end?.reason === prior.end?.reason;
        }) && setWidgetText(this._heading, t("trainListTitle"))) return;
    clear();
    const visit = this._rows = {};
    const route = (page, params, label) => () => {
      if (this._rows !== visit || this._opening || this._needsRefresh) return;
      screenMark("train.tap");
      this._loading = null;
      beginLoading(this, this._metrics, label, () => {
        push({
          url: "page/gt/" + page + "/index.page", params: JSON.stringify(params),
        });
      });
      screenMark("train.label");
    };
    const executionsNewest = executions.items.slice().sort((a, b) => b.startedAtUtc - a.startedAtUtc);
    const open = executionsNewest.filter((item) => !item.end);
    if (open.length > 1) {
      stack(this._metrics, t("trainListTitle"), [{ label: t("trainUncertain"), color: TEXT_WARNING }]);
      return;
    }
    const rows = executionsNewest.map((item) => ({
      label: item.planName,
      detail: t(!item.end ? "trainInProgress" : item.end.reason === "completed" ? "trainComplete" : "trainEndedEarly"),
      action: route(item.end ? "train-done" : "train-live", { executionId: item.executionId, name: item.planName }, item.planName),
    }));
    const recorded = new Set(executionsNewest.map((item) => item.planId));
    for (const plan of plans.items) {
      if (recorded.has(plan.planId)) continue;
      rows.push({ label: plan.name, detail: plan.duration + " · " + t("trainPlanned"),
        action: route("train-warm", { planId: plan.planId, name: plan.name, duration: plan.duration }, plan.name) });
    }
    if (!rows.length) {
      trainingStatus(this._metrics, t("trainListTitle"), t("trainNoPlans"), t("trainPrepareOnPhone"));
      return;
    }
    this._heading = paintPreparedPlans(this._metrics, t("trainListTitle"), rows);
  },
});
