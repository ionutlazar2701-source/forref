import { back } from "@zos/router";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { t } from "../../../utils/text";
import { formatTrainingClock, projectTraining } from "../../../utils/training_session";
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
    const metrics = logDevice("train-done");
    bindBack(false);
    clear();
    const session = trainingExecution(this._executionId);
    const view = session && session.end && projectTraining(session, session.end.atUtc);
    if (!session || !view || !view.ok || !session.end) {
      stack(metrics, t("trainDone"), [
        { label: t("trainUncertain"), color: TEXT_WARNING },
        { label: t("back"), action: () => back() },
      ]);
      return;
    }
    const status = session.end.reason === "completed" ? t("trainComplete") : t("trainEndedEarly");
    stack(metrics, session.planName, [
      { label: status, color: session.end.reason === "completed" ? undefined : TEXT_WARNING },
      { label: t("trainRecorded") + " " + formatTrainingClock(view.activeMs) },
      { label: t("trainBlocks") + " " + view.completedSteps + "/" + view.totalSteps },
      { label: view.repeatSeen ? t("trainRep") + " " + view.repeatDone + "/" + view.repeatSeen : t("trainBody") },
      { label: t("back"), action: () => back() },
    ]);
  },
});