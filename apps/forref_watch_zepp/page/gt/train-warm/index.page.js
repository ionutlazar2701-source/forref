import { back, push } from "@zos/router";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { t } from "../../../utils/text";
import { formatTrainingClock, plannedDurationMs, projectTraining, startTraining } from "../../../utils/training_session";
import { saveTrainingExecution, trainingExecutions, trainingPlan, trainingRequestId } from "../../../utils/training_store";
import { TEXT_WARNING } from "../../../utils/theme";

function describe(block) {
  if (block.role === "repeat") {
    const parts = block.blocks.map((child) => child.name + " " + (child.durationMs ? formatTrainingClock(child.durationMs) : t("trainBlockDone")));
    return block.repetitions + " × " + parts.join(" · ");
  }
  return block.name + " · " + (block.durationMs ? formatTrainingClock(block.durationMs) : t("trainBlockDone"));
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
  },
  build() {
    const metrics = logDevice("train-warm");
    bindBack(false);
    clear();
    const plan = trainingPlan(this._planId);
    const rows = [];
    if (!plan) {
      rows.push({ label: t("trainUnreadable"), color: TEXT_WARNING });
      rows.push({ label: t("back"), action: () => back() });
      stack(metrics, t("trainTitle"), rows);
      return;
    }
    rows.push({ label: t("trainPlanned") + " " + formatTrainingClock(plannedDurationMs(plan)) });
    plan.blocks.slice(0, 4).forEach((block) => rows.push({ label: describe(block), fitText: true }));
    if (this._notice) rows.push({ label: this._notice, color: TEXT_WARNING });
    const open = (trainingExecutions().items || []).filter((item) => !item.end && projectTraining(item, Date.now()).ok);
    if (open.length) {
      const latest = open.sort((left, right) => right.startedAtUtc - left.startedAtUtc)[0];
      rows.push({
        label: t("trainResume"),
        name: "train-resume",
        action: () => push({ url: "page/gt/train-live/index.page", params: JSON.stringify({ executionId: latest.executionId }) }),
      });
    } else {
      rows.push({
        label: t("trainStart"),
        name: "train-start",
        action: () => {
          const session = startTraining(plan, trainingRequestId(), Date.now());
          const saved = session && saveTrainingExecution(session);
          if (!saved) {
            this._notice = t("trainNotSaved");
            this.build();
            return;
          }
          push({ url: "page/gt/train-live/index.page", params: JSON.stringify({ executionId: saved.executionId }) });
        },
      });
    }
    rows.push({ label: t("back"), action: () => back() });
    stack(metrics, plan.name, rows);
  },
});
