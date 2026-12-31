import { cancelTrainingPress } from "../../../utils/training_press";
import { previewPlan, takeTrainingOpen, trainingPreview } from "../../../utils/training_open";
import { paintLoading, dismissLoading } from "../../../utils/navigation_loading";
import { screenMark } from "../../../utils/screen_trace";
import { GESTURE_RIGHT, onGesture } from "@zos/interaction";
import { back, replace } from "@zos/router";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { liveUtc } from "../../../utils/utc_segment";
import { afterPaint, readInSlices } from "../../../utils/screen_yield";
import { t } from "../../../utils/text";
import { paintPlanPreview, trainingPlanDuration } from "../../../utils/training_list";
import { startTraining, trainingHash } from "../../../utils/training_session";
import { beginTrainingTiming } from "../../../utils/training_runtime";
import { trainingPulse } from "../../../utils/training_haptic";
import { saveTrainingExecution, trainingExecutions, trainingRequestId } from "../../../utils/training_store";
import { TEXT_WARNING } from "../../../utils/theme";

function describe(block, inset = false) {
  return {
    label: block.role === "repeat" ? block.name + " · " + block.repetitions + " ×" : block.name,
    duration: trainingPlanDuration({ blocks: [block] }),
    inset,
  };
}

function readPlan(params) {
  let data = params;
  if (typeof params === "string") {
    try { data = JSON.parse(params); } catch (err) { data = {}; }
  }
  return data && typeof data.planId === "string" ? data : {};
}

Page({
  onInit(params) {
    screenMark("train-warm.init");
    const plan = readPlan(params);
    this._planId = plan.planId || "";
    this._warmup = plan.warmup;
    this._initial = !this._warmup && takeTrainingOpen("train-warm", plan);
    this._notice = "";
    this._hidden = false;
    this._starting = false;
  },
  onHide() {
    cancelTrainingPress();
    dismissLoading(this);
    this._hidden = true;
    this._ticket = null;
  },
  onDestroy() { this.onHide(); },
  onShow() {
    if (!this._hidden) return;
    this._hidden = false;
    this._starting = false;
    this.build();
  },
  build() {
    screenMark("train-warm.build");
    const metrics = logDevice("train-warm");
    bindBack(false);
    if (this._warmup) onGesture({ callback: event => {
      if (event !== GESTURE_RIGHT || !this._ticket) return false;
      this._ticket = null;
      back();
      return true;
    } });
    const ticket = this._ticket = {};
    if (this._initial) {
      const initial = this._initial;
      this._initial = null;
      this.preview(metrics, ticket, initial);
      return;
    }
    clear();
    paintLoading(this, metrics, true);
    const current = () => this._ticket === ticket;
    afterPaint(() => {
      if (current()) readInSlices(trainingPreview(this._planId, this._warmup), current, data => this.preview(metrics, ticket, data));
    });
  },
  preview(metrics, ticket, { plan, inventory }) {
    screenMark("train-warm.plan");
    dismissLoading(this);
    clear();
    const rows = [];
    if (!plan) {
      rows.push({ label: t("trainUnreadable"), color: TEXT_WARNING });
      stack(metrics, t("trainTitle"), rows);
      return;
    }
    rows.push(...plan.blocks.map((block) => describe(block)));
    for (const group of plan.blocks.filter((block) => block.role === "repeat")) {
      rows.push({ label: group.name + " · " + group.repetitions + " ×" });
      rows.push(...group.blocks.map((child) => describe(child, true)));
    }
    if (this._notice) rows.push({ label: this._notice, color: TEXT_WARNING });
    const duration = trainingPlanDuration(plan);
    screenMark("train-warm.preview");
    let start;
    const open = inventory.items.filter((item) => !item.end);
    const belongs = item => this._warmup
      ? item.warmup?.matchId === this._warmup.matchId &&
        item.warmup.phoneInstallationId === this._warmup.phoneInstallationId &&
        item.warmup.watchInstallationId === this._warmup.watchInstallationId
      : !item.warmup;
    const navigate = (id) => {
      if (this._ticket !== ticket) return;
      this._ticket = null;
      replace({ url: "page/gt/train-live/index.page", params: JSON.stringify({ executionId: id }) });
    };
    if (!inventory.ok || inventory.unreadable || open.length > 1) {
      rows.push({ label: t("trainUncertain"), color: TEXT_WARNING });
    } else if (this._warmup && inventory.items.some(item => belongs(item) && item.end)) {
      rows.push({ label: t("warmDone") });
    } else if (open[0]?.planId === plan.planId && belongs(open[0])) {
      start = { label: t("trainResume"), action: () => navigate(open[0].executionId) };
    } else if (open.length) {
      rows.push({ label: t("trainOtherActive"), color: TEXT_WARNING });
    } else {
      start = {
        label: t("trainStartShort"), primary: true,
        action: () => {
          if (this._ticket !== ticket || this._starting) return;
          this._starting = true;
          const current = previewPlan(this._planId, this._warmup);
          const all = trainingExecutions();
          if (!current || trainingHash(current) !== trainingHash(plan) || !all.ok || all.unreadable ||
              all.items.some(item => !item.end || (this._warmup && belongs(item)))) {
            this._starting = false;
            this._notice = t("trainUncertain");
            this.build();
            return;
          }
          const now = liveUtc();
          const executionId = trainingRequestId();
          const session = all.items.some((item) => item.executionId === executionId) ? null : startTraining(current, executionId, now);
          if (session && this._warmup) session.warmup = this._warmup;
          const saved = session && beginTrainingTiming(session, now) && saveTrainingExecution(session);
          if (!saved) {
            this._starting = false;
            this._notice = t("trainNotSaved");
            this.build();
            return;
          }
          trainingPulse("start");
          navigate(saved.executionId);
        },
      };
    }
    paintPlanPreview(metrics, plan.name, duration, rows, start);
    screenMark(start ? "train-warm.ready" : "train-warm.blocked");
  },
});
