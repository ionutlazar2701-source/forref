import { createTimer, stopTimer } from "@zos/timer";
import { back, replace } from "@zos/router";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { t } from "../../../utils/text";
import { trainingPulse } from "../../../utils/training_haptic";
import {
  confirmTrainingStep,
  endTraining,
  formatTrainingClock,
  pauseTraining,
  projectTraining,
  resumeTraining,
} from "../../../utils/training_session";
import { saveTrainingExecution, trainingExecution } from "../../../utils/training_store";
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
    this._step = "";
    this._confirmEnd = false;
    this._timer = 0;
    this._left = false;
  },
  build() {
    this._metrics = logDevice("train-live");
    bindBack(false);
    this.tick();
    if (this._left || this._timer) return;
    this._timer = createTimer(250, 1000, () => this.tick());
  },
  onDestroy() {
    if (this._timer) stopTimer(this._timer);
    this._timer = 0;
  },
  finish(session) {
    if (this._left) return;
    this._left = true;
    if (this._timer) stopTimer(this._timer);
    this._timer = 0;
    replace({ url: "page/gt/train-done/index.page", params: JSON.stringify({ executionId: session.executionId }) });
  },
  tick() {
    clear();
    const session = trainingExecution(this._executionId);
    const view = session && projectTraining(session, Date.now());
    if (!session || !view || !view.ok) {
      stack(this._metrics, t("trainLive"), [
        { label: t("trainUncertain"), color: TEXT_WARNING },
        { label: t("back"), action: () => back() },
      ]);
      return;
    }
    if (!session.end && view.finished) {
      const closed = endTraining(session, Date.now(), "completed");
      const saved = closed && saveTrainingExecution(closed);
      if (!saved) {
        stack(this._metrics, t("trainLive"), [
          { label: t("trainNotSaved"), color: TEXT_WARNING },
          { label: t("back"), action: () => back() },
        ]);
        return;
      }
      this.finish(saved);
      return;
    }
    if (session.end) {
      this.finish(session);
      return;
    }
    const step = view.step;
    if (step && step.key !== this._step) {
      this._step = step.key;
      trainingPulse(step.role);
    }
    const rows = [];
    rows.push({
      label: step && step.durationMs != null ? formatTrainingClock(view.remainingMs) : formatTrainingClock(view.elapsedMs),
    });
    if (step && step.repeatTotal) rows.push({ label: t("trainRep") + " " + step.repeatIndex + "/" + step.repeatTotal });
    if (view.next) {
      rows.push({
        label: t("trainNext") + " " + view.next.name + " " + (view.next.durationMs ? formatTrainingClock(view.next.durationMs) : ""),
        fitText: true,
      });
    }
    if (step && step.durationMs == null && !view.paused) {
      rows.push({ label: t("trainBlockDone"), name: "train-block-done", action: () => this.apply(confirmTrainingStep) });
    }
    rows.push({
      label: view.paused ? t("trainResume") : t("trainPause"),
      name: "train-pause",
      action: () => this.apply(view.paused ? resumeTraining : pauseTraining),
    });
    if (this._confirmEnd) {
      rows.push({ label: t("trainConfirmEnd"), name: "train-end-confirm", action: () => this.apply((item, now) => endTraining(item, now, "ended-early")) });
    } else {
      rows.push({ label: t("trainEnd"), name: "train-end", action: () => { this._confirmEnd = true; this.tick(); } });
    }
    rows.push({ label: t("back"), action: () => back() });
    stack(this._metrics, step ? step.name : t("trainLive"), rows);
  },
  apply(change) {
    const session = trainingExecution(this._executionId);
    const next = session && change(session, Date.now());
    const saved = next && saveTrainingExecution(next);
    if (!saved) return;
    if (saved.end) this.finish(saved);
    else this.tick();
  },
});
