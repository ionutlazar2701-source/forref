import { replace } from "@zos/router";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { deviceNow } from "../../../utils/clock_device";
import { t } from "../../../utils/text";
import { paintPlanPreview, trainingPlanDuration } from "../../../utils/training_list";
import { startTraining, trainingHash } from "../../../utils/training_session";
import { beginTrainingTiming } from "../../../utils/training_runtime";
import { trainingPulse } from "../../../utils/training_haptic";
import { saveTrainingExecution, trainingExecutions, trainingPlan, trainingRequestId } from "../../../utils/training_store";
import { TEXT_WARNING } from "../../../utils/theme";

function describe(block, inset = false) {
  return {
    label: block.role === "repeat" ? block.name + " · " + block.repetitions + " ×" : block.name,
    duration: trainingPlanDuration({ blocks: [block] }),
    inset,
  };
}

function readId(params) {
  let data = params;
  if (typeof params === "string") {
    try { data = JSON.parse(params); } catch (err) { data = {}; }
  }
  return data && typeof data.planId === "string" ? data.planId : "";
}

Page({
  onInit(params) {
    this._planId = readId(params);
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
    const metrics = logDevice("train-warm");
    bindBack(false);
    clear();
    const plan = trainingPlan(this._planId);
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
    let start;
    const inventory = trainingExecutions();
    const open = inventory.items.filter((item) => !item.end);
    const ticket = this._ticket = {};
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
    paintPlanPreview(metrics, plan.name, trainingPlanDuration(plan), rows, start);
  },
});
