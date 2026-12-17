import { screenMark } from "../../../utils/screen_trace";
import { replace } from "@zos/router";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { deviceNow } from "../../../utils/clock_device";
import { afterPaint, readInSlices } from "../../../utils/screen_yield";
import { t } from "../../../utils/text";
import { paintPlanPreview, trainingPlanDuration } from "../../../utils/training_list";
import { startTraining, trainingHash } from "../../../utils/training_session";
import { beginTrainingTiming } from "../../../utils/training_runtime";
import { trainingPulse } from "../../../utils/training_haptic";
import { previewExecutions, saveTrainingExecution, trainingExecutions, trainingPlan, trainingRequestId } from "../../../utils/training_store";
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
    this._label = typeof plan.name === "string" ? plan.name : "";
    this._duration = typeof plan.duration === "string" ? plan.duration : "";
    this._notice = "";
    this._hidden = false;
    this._starting = false;
  },
  onHide() { this._hidden = true; this._ticket = null; },
  onDestroy() { this._ticket = null; },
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
    clear();
    const ticket = this._ticket = {};
    const preview = this._label ? [{ label: this._label, fitText: true }] : [];
    if (this._duration) preview.push({ label: this._duration });
    stack(metrics, t("trainTitle"), [...preview, { label: t("trainLoading") }]);
    afterPaint(() => {
      if (this._ticket === ticket) this.preview(metrics, ticket);
    });
  },
  preview(metrics, ticket) {
    const plan = trainingPlan(this._planId);
    screenMark("train-warm.plan");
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
    // Show the plan before inspecting unrelated sessions. No command is
    // exposed while the active-session check is outstanding.
    const duration = trainingPlanDuration(plan);
    paintPlanPreview(metrics, plan.name, duration, rows, { label: t("trainLoading") });
    screenMark("train-warm.preview");
    const current = () => this._ticket === ticket;
    afterPaint(() => {
      if (!current()) return;
      readInSlices(previewExecutions(), current, (inventory) =>
        this.showActions(metrics, ticket, plan, duration, rows, inventory));
    });
  },
  showActions(metrics, ticket, plan, duration, rows, inventory) {
    let start;
    const open = inventory.items.filter((item) => !item.end);
    const navigate = (id) => {
      if (this._ticket !== ticket) return;
      this._ticket = null;
      replace({ url: "page/gt/train-live/index.page", params: JSON.stringify({ executionId: id }) });
    };
    if (!inventory.ok || inventory.unreadable || open.length > 1) {
      rows.push({ label: t("trainUncertain"), color: TEXT_WARNING });
    } else if (open[0]?.planId === plan.planId) {
      start = { label: t("trainResume"), action: () => navigate(open[0].executionId) };
    } else if (open.length) {
      rows.push({ label: t("trainOtherActive"), color: TEXT_WARNING });
    } else {
      start = {
        label: t("trainStartShort"),
        action: () => {
          if (this._ticket !== ticket || this._starting) return;
          this._starting = true;
          const current = trainingPlan(this._planId);
          const all = trainingExecutions();
          if (!current || trainingHash(current) !== trainingHash(plan) || !all.ok || all.unreadable || all.items.some((item) => !item.end)) {
            this._starting = false;
            this._notice = t("trainUncertain");
            this.build();
            return;
          }
          const now = deviceNow();
          const executionId = trainingRequestId();
          const session = all.items.some((item) => item.executionId === executionId) ? null : startTraining(current, executionId, now);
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
    clear();
    paintPlanPreview(metrics, plan.name, duration, rows, start);
    screenMark(start ? "train-warm.ready" : "train-warm.blocked");
  },
});
