import { back } from "@zos/router";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { t } from "../../../utils/text";
import { formatTrainingClock, projectTraining } from "../../../utils/training_session";
import { formatTrainingMeasure } from "../../../utils/training_metrics";
import { trainingExecution } from "../../../utils/training_store";
import { TEXT_WARNING } from "../../../utils/theme";

function readId(params) {
  let data = params;
  if (typeof params === "string") {
    try { data = JSON.parse(params); } catch (err) { data = {}; }
  }
  return data && typeof data.executionId === "string" ? data.executionId : "";
}

Page({
  onInit(params) {
    this._executionId = readId(params);
  },
  build() {
    this._metrics = logDevice("train-done");
    bindBack(false);
    this.paint();
  },
  paint() {
    clear();
    const session = trainingExecution(this._executionId);
    const view = session && session.end && projectTraining(session, session.end.atUtc);
    const summary = session && view?.ok && session.end ? {
        planName: session.planName,
        status: t(session.end.reason === "completed" ? "trainComplete" : "trainEndedEarly"),
        warning: session.end.reason !== "completed",
        recorded: t("trainRecorded") + " " + formatTrainingClock(view.activeMs),
        measure: formatTrainingMeasure(session.metrics, { hr: t("trainHr"), km: t("trainKm"), kmh: t("trainKmh") }, null),
        blocks: t("trainBlocks") + " " + view.completedSteps + "/" + view.totalSteps,
        reps: view.repeatSeen ? t("trainRep") + " " + view.repeatDone + "/" + view.repeatSeen : t("trainBody"),
      } : null;
    if (!summary) {
      stack(this._metrics, t("trainDone"), [
        { label: t("trainUncertain"), color: TEXT_WARNING },
        { label: t("back"), action: () => back() },
      ]);
      return;
    }
    const rows = [
      { label: summary.status, color: summary.warning ? TEXT_WARNING : undefined },
      { label: summary.recorded },
      { label: summary.measure, fitText: true },
      { label: summary.blocks },
      { label: summary.reps },
    ];
    rows.push({ label: t("trainSyncAtHome"), fitText: true });
    rows.push({ label: t("back"), name: "train-done-back", action: () => back() });
    stack(this._metrics, summary.planName, rows);
  },
});
