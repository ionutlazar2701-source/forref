import { cancelTrainingPress } from "../../../utils/training_press";
import { screenMark } from "../../../utils/screen_trace";
import { dismissLoading, paintLoading } from "../../../utils/navigation_loading";
import { hideTrainingOpen, openTraining, resetTrainingOpen, takeTrainingOpen, trainingPreview } from "../../../utils/training_open";
import { bindBack, clear, logDevice, removeScreenWidget, stack } from "../../../utils/chrome";
import { afterPaint, readInSlices } from "../../../utils/screen_yield";
import { t } from "../../../utils/text";
import { paintPreparedPlans, trainingPlanDuration } from "../../../utils/training_list";
import { prepareTrainingResult, trainingExecution, trainingListRows } from "../../../utils/training_store";
import { TEXT_WARNING } from "../../../utils/theme";
import { trainingStatus } from "../../../utils/training_surface";

Page({
  onInit(params) {
    this._needsRefresh = false;
    this._initial = takeTrainingOpen("train", params);
  },
  build() {
    screenMark("train.build");
    this._metrics = logDevice("train");
    bindBack(false);
    resetTrainingOpen(this);
    if (this._initial) {
      const inventory = this._initial;
      this._initial = null;
      this.paint(inventory);
      return;
    }
    clear();
    paintLoading(this, this._metrics, true);
    this.load();
  },
  onShow() {
    if (!this._metrics || !this._needsRefresh) return;
    this._needsRefresh = false;
    // Never re-publish the pre-delete inventory while the fresh one is read.
    resetTrainingOpen(this);
    clear();
    paintLoading(this, this._metrics, true);
    this.load();
  },
  onHide() {
    cancelTrainingPress();
    this._loading = this._rows = this._body = null;
    hideTrainingOpen(this);
    this._needsRefresh = true;
  },
  onDestroy() { this.onHide(); },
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
    dismissLoading(this);
    if (!plans.ok || !executions.ok || plans.unreadable || executions.unreadable) {
      this._rows = null;
      clear();
      trainingStatus(this._metrics, t("trainListTitle"), t("trainStorageUnavailable"), t("trainRecoveryRequired"));
      return;
    }
    clear();
    const visit = this._rows = {};
    const route = (page, params) => () => {
      if (this._rows !== visit || this._opening || this._needsRefresh) return;
      screenMark("train.tap");
      this._loading = null;
      // Native scrolling surfaces can sit above a second VIEW_CONTAINER.
      // Retire only the body. The separate title stays visible during I/O.
      removeScreenWidget(this._body);
      this._body = null;
      openTraining(this, this._metrics, page, params, function* () {
        if (page === "train-warm") return yield* trainingPreview(params.planId);
        if (page === "train-done") {
          const item = trainingExecution(params.executionId);
          yield;
          return { result: item?.end ? prepareTrainingResult(item) : null };
        }
        // Live owns its fresh timing, execution and sensor reads.
        return null;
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
      action: route(item.end ? "train-done" : "train-live", { executionId: item.executionId }),
    }));
    const recorded = new Set(executionsNewest.map((item) => item.planId));
    for (const plan of plans.items) {
      if (recorded.has(plan.planId)) continue;
      rows.push({ label: plan.name, detail: plan.duration + " · " + t("trainPlanned"),
        action: route("train-warm", { planId: plan.planId }) });
    }
    if (!rows.length) {
      trainingStatus(this._metrics, t("trainListTitle"), t("trainNoPlans"), t("trainPrepareOnPhone"));
      return;
    }
    this._body = paintPreparedPlans(this._metrics, t("trainListTitle"), rows);
  },
});
