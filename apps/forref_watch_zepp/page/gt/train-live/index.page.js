import { Geolocation, HeartRate } from "@zos/sensor";
import { createTimer, stopTimer } from "@zos/timer";
import { back, replace } from "@zos/router";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { t } from "../../../utils/text";
import { activityPulse } from "../../../utils/activity_haptic";
import {
  confirmTrainingStep,
  endTraining,
  formatTrainingClock,
  pauseTraining,
  projectTraining,
  resumeTraining,
} from "../../../utils/training_session";
import {
  emptyTrainingBody,
  formatTrainingMeasure,
  metricsRecord,
  observeHeart,
  observePosition,
  restoreAnchor,
  bodyFromRecord,
} from "../../../utils/training_metrics";
import { createTrainingSensors } from "../../../utils/training_sensors";
import { saveTrainingExecution, saveTrainingTrack, trainingExecution, trainingTrack } from "../../../utils/training_store";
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
    this._ready = false;
    this._bpm = null;
    this._body = emptyTrainingBody();
    this._points = [];
    this._lastFlush = 0;
    this._sensors = createTrainingSensors({ Geolocation: Geolocation, HeartRate: HeartRate });
  },
  build() {
    this._metrics = logDevice("train-live");
    bindBack(false);
    if (!this._ready) {
      this._ready = true;
      const session = trainingExecution(this._executionId);
      this._body = bodyFromRecord(session && session.metrics);
      const track = trainingTrack(this._executionId);
      this._points = track && track.points ? track.points.slice() : [];
      restoreAnchor(this._body, this._points);
      this._sensors.start();
    }
    this.tick();
    if (this._left || this._timer) return;
    this._timer = createTimer(250, 1000, () => this.tick());
  },
  onDestroy() {
    if (this._timer) stopTimer(this._timer);
    this._timer = 0;
    if (this._sensors) this._sensors.stop();
    if (!this._left) this.persist(trainingExecution(this._executionId), true);
  },
  finish(session) {
    if (this._left) return;
    this._left = true;
    if (this._timer) stopTimer(this._timer);
    this._timer = 0;
    if (this._sensors) this._sensors.stop();
    replace({ url: "page/gt/train-done/index.page", params: JSON.stringify({ executionId: session.executionId }) });
  },
  units() {
    return { hr: t("trainHr"), km: t("trainKm"), kmh: t("trainKmh") };
  },
  sample(session) {
    if (!this._sensors || !session || session.end) return;
    const reading = this._sensors.sample();
    const bpm = typeof reading.bpm === "number" ? Math.round(reading.bpm) : null;
    if (bpm >= 30 && bpm <= 230) this._bpm = bpm;
    this._body = observeHeart(this._body, reading.bpm);
    if (!reading.fix) return;
    const view = projectTraining(session, Date.now());
    const moving = !!(view && view.ok && !view.paused);
    const observed = observePosition(this._body, {
      lat: reading.fix.lat,
      lon: reading.fix.lon,
      elapsedMs: Date.now() - session.startedAtUtc,
    }, moving);
    this._body = observed.body;
    if (!observed.point) return;
    if (observed.broke && this._points.length && this._points[this._points.length - 1] != null) this._points.push(null);
    this._points.push(observed.point);
  },
  persist(session, force) {
    if (!session) return session;
    if (!force && Date.now() - this._lastFlush < 5000) return session;
    this._lastFlush = Date.now();
    const record = metricsRecord(this._body);
    let next = session;
    if (record) {
      next = Object.assign({}, session, { metrics: record });
      const saved = saveTrainingExecution(next);
      if (saved) next = saved;
    }
    if (this._points.length) saveTrainingTrack(session.executionId, this._points);
    return next;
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
    this.sample(session);
    if (!session.end && !view.finished) this.persist(session, false);
    if (!session.end && view.finished) {
      const closed = endTraining(this.persist(session, true), Date.now(), "completed");
      const saved = closed && saveTrainingExecution(closed);
      if (!saved) {
        stack(this._metrics, t("trainLive"), [
          { label: t("trainNotSaved"), color: TEXT_WARNING },
          { label: t("back"), action: () => back() },
        ]);
        return;
      }
      activityPulse("complete");
      this.finish(saved);
      return;
    }
    if (session.end) {
      this.finish(session);
      return;
    }
    const step = view.step;
    if (step && step.key !== this._step) {
      if (this._step) activityPulse("interval");
      this._step = step.key;
    }
    const rows = [];
    rows.push({
      label: step && step.durationMs != null ? formatTrainingClock(view.remainingMs) : formatTrainingClock(view.elapsedMs),
    });
    rows.push({ label: formatTrainingMeasure(metricsRecord(this._body), this.units(), this._bpm), fitText: true });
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
    const session = this.persist(trainingExecution(this._executionId), true);
    const next = session && change(session, Date.now());
    const saved = next && saveTrainingExecution(next);
    if (!saved) return;
    if (saved.end) {
      activityPulse("complete");
      this.finish(saved);
    } else this.tick();
  },
});
