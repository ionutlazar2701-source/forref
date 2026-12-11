import { Geolocation, HeartRate } from "@zos/sensor";
import { GESTURE_LEFT, GESTURE_RIGHT, KEY_BACK, KEY_EVENT_CLICK, onGesture, onKey } from "@zos/interaction";
import { createTimer, stopTimer } from "@zos/timer";
import { replace } from "@zos/router";
import { clear, logDevice, paintBase, textAt } from "../../../utils/chrome";
import { t } from "../../../utils/text";
import { trainingPulse } from "../../../utils/training_haptic";
import { beginTrainingTiming, endTrainingTiming, observeTrainingTiming, saveTrainingCheckpoint } from "../../../utils/training_runtime";
import {
  confirmTrainingStep, endTraining, formatTrainingClock, pauseTraining, projectTraining, resumeTraining,
} from "../../../utils/training_session";
import {
  emptyTrainingBody, metricsRecord, observeHeart, observePosition, bodyFromRecord, restoreAnchor,
} from "../../../utils/training_metrics";
import { createTrainingSensors } from "../../../utils/training_sensors";
import { saveTrainingExecution, saveTrainingTrack, trainingExecution, trainingTrack } from "../../../utils/training_store";
import { trainingAction, trainingCaption, trainingDots, trainingLabel, trainingMono, trainingStatus } from "../../../utils/training_surface";
import { TEXT_PRIMARY, TEXT_SECONDARY } from "../../../utils/theme";

function readId(params) {
  try { return (typeof params === "string" ? JSON.parse(params) : params)?.executionId; }
  catch { return null; }
}

function live(m, view, bpm, record) {
  paintBase(m);
  trainingCaption(m, (view.step?.name || "").toUpperCase());
  const timer = formatTrainingClock(view.remainingMs == null ? view.elapsedMs :
    Math.ceil(view.remainingMs / 1000) * 1000);
  const y = m.round ? 100 : 98;
  const timerSize = timer.length > 5 ? 66 : m.round ? 88 : 83;
  trainingLabel(m, y, 91, timer, timerSize, TEXT_PRIMARY, trainingMono);
  const distance = record?.trackPoints >= 2 ? (record.distanceMeters / 1000).toFixed(2) : "—";
  const center = Math.floor(m.width / 2);
  textAt(center - 116, y + 94, 63, 32, String(bpm ?? "—"), 25, TEXT_SECONDARY, true, trainingMono);
  textAt(center - 55, y + 98, 36, 27, "bpm", 17, TEXT_SECONDARY);
  textAt(center + 3, y + 94, 70, 32, distance, 25, TEXT_SECONDARY, true, trainingMono);
  textAt(center + 70, y + 98, 30, 27, "km", 17, TEXT_SECONDARY);
  const context = view.paused ? t("trainPaused") : view.step?.repeatTotal ?
    t("trainRound") + " " + view.step.repeatIndex + " / " + view.step.repeatTotal : "";
  trainingLabel(m, y + 133, 27, context, 21, TEXT_SECONDARY);
  trainingLabel(m, y + 177, 24, t(view.next ? "trainNext" : "trainFinalPhase"), 18, TEXT_SECONDARY);
  if (view.next) {
    trainingLabel(m, y + 201, 49, view.next.name, 32);
    if (view.next.durationMs != null) {
      trainingLabel(m, y + 250, 35, formatTrainingClock(view.next.durationMs), 32, TEXT_PRIMARY, trainingMono);
    }
  }
}

Page({
  onInit(params) {
    this._executionId = readId(params);
    this._sheet = 1;
    this._confirmEnd = false;
    this._body = emptyTrainingBody();
    this._points = [];
    this._lastFlush = 0;
    this._sensors = createTrainingSensors({ Geolocation, HeartRate });
  },
  build() {
    if (this._left) return;
    this._metrics = logDevice("train-live");
    onKey({ callback: (key, event) => {
      if (key !== KEY_BACK || event !== KEY_EVENT_CLICK || this._left || !this._view) return false;
      if (this._confirmEnd) this.selectSheet(0);
      return true;
    } });
    onGesture({ callback: (gesture) => {
      if (this._left || !this._view || (gesture !== GESTURE_LEFT && gesture !== GESTURE_RIGHT)) return false;
      this.selectSheet(this._confirmEnd || gesture === GESTURE_RIGHT ? 0 : 1);
      return true;
    } });
    if (!this._ready) {
      this._ready = true;
      const session = trainingExecution(this._executionId);
      this._body = bodyFromRecord(session?.metrics);
      const track = trainingTrack(this._executionId);
      this._points = track?.points.slice() ?? [];
      restoreAnchor(this._body, this._points);
      // A reopened recording always starts a separate spatial segment.
      this._body.held = true;
      if (session && !session.end) this._sensors.start();
    }
    this.tick();
    if (this._left || this._timer) return;
    const owner = this._timerOwner = {};
    this._timer = createTimer(250, 1000, () => { if (this._timerOwner === owner) this.tick(); });
  },
  selectSheet(index) {
    this._sheet = index;
    this._confirmEnd = false;
    this.paint();
  },
  release() {
    this._timerOwner = null;
    this._paint = null;
    if (this._timer) stopTimer(this._timer);
    this._timer = 0;
    this._sensors.stop();
  },
  onDestroy() {
    if (!this._left && this._view?.status === "running") this.persist(trainingExecution(this._executionId));
    this._left = true;
    this.release();
  },
  finish(session, cue) {
    if (this._left) return;
    this._left = true;
    endTrainingTiming(session.executionId);
    this.release();
    if (cue) trainingPulse(cue);
    replace({ url: "page/gt/train-done/index.page", params: JSON.stringify({ executionId: session.executionId }) });
  },
  sample(session, now) {
    const reading = this._sensors.sample();
    const bpm = typeof reading.bpm === "number" ? Math.round(reading.bpm) : null;
    this._bpm = bpm >= 30 && bpm <= 230 ? bpm : null;
    this._body = observeHeart(this._body, reading.bpm);
    if (!reading.fix) return;
    const observed = observePosition(this._body, {
      lat: reading.fix.lat, lon: reading.fix.lon, elapsedMs: now - session.startedAtUtc,
    }, true);
    this._body = observed.body;
    if (observed.broke && this._points.length && this._points[this._points.length - 1] != null) this._points.push(null);
    if (observed.point) this._points.push(observed.point);
  },
  persist(session) {
    if (!session || session.end) return session;
    const record = metricsRecord(this._body);
    if (!record) return session;
    if (this._points.length && !saveTrainingTrack(session.executionId, this._points)) return session;
    return saveTrainingExecution({ ...session, metrics: record }) || session;
  },
  observedSession(session, now) {
    const tail = session.pauses[session.pauses.length - 1];
    if (tail && tail.resumedAtUtc == null) return session;
    const timing = observeTrainingTiming(session, now);
    if (timing.status === "observed") return session;
    if (timing.status !== "interrupted") return null;
    const paused = pauseTraining(session, timing.at);
    const saved = paused && saveTrainingExecution(paused);
    if (saved) {
      this._hold = true;
      this._sheet = 0;
      this._prior = null;
      this._confirmEnd = false;
    }
    return saved || null;
  },
  tick(alert = true) {
    if (this._left) return;
    const stored = trainingExecution(this._executionId);
    if (stored?.end) { this.finish(stored); return; }
    const now = Date.now();
    const session = stored && this.observedSession(stored, now);
    const tail = session?.pauses[session.pauses.length - 1];
    const viewAt = tail?.resumedAtUtc === null ? Math.max(now, tail.atUtc) : now;
    const view = session && projectTraining(session, viewAt);
    this._view = view?.ok ? view : null;
    if (!this._view) { this.paint(); return; }
    if (view.finished) {
      const completed = endTraining(this.persist(session), now, "completed");
      const saved = completed && saveTrainingExecution(completed);
      if (saved) this.finish(saved, "complete");
      else {
        this._view = null;
        this.paint("trainNotSaved");
      }
      return;
    }
    if (!view.paused) {
      this.sample(session, now);
      if (now - this._lastFlush >= 5000) {
        this._lastFlush = now;
        saveTrainingCheckpoint(this.persist(session), now);
      }
    } else {
      this._bpm = null;
      this._body.held = true;
    }
    if (alert) this.alert(view);
    this.paint();
  },
  alert(view) {
    const seconds = view.remainingMs == null ? null : Math.ceil(view.remainingMs / 1000);
    const prior = this._prior;
    this._prior = view.paused ? null : { step: view.step?.key, seconds };
    if (!prior || !this._prior) return;
    const role = view.step?.role;
    if (prior.step !== view.step?.key) {
      if (role === "work" || role === "recovery" || role === "cooldown") trainingPulse(role);
    } else if (seconds >= 1 && seconds <= 3 && prior.seconds > seconds) {
      trainingPulse("approaching");
    }
  },
  paint(error) {
    clear();
    const view = this._view;
    const ticket = this._paint = {};
    const action = (act) => () => { if (!this._left && this._paint === ticket) act(); };
    if (!view) {
      trainingStatus(this._metrics, t("trainTitle"), t(error || "trainTimeUncertain"), t("trainRecoveryRequired"));
      return;
    }
    const m = this._metrics;
    const stop = action(() => this.apply((item, now) => endTraining(item, now, "ended-early"), "stop"));
    if (this._confirmEnd) {
      trainingStatus(m, t("trainStopTitle"), t("trainStopQuestion"), t("trainStoppedPartial"), [
        { label: t("trainStop"), action: stop },
        { label: t("trainContinue"), action: action(() => this.selectSheet(0)) },
      ]);
      return;
    }
    if (this._sheet === 1) {
      live(m, view, this._bpm, metricsRecord(this._body));
    } else {
      paintBase(m);
      trainingCaption(m, t("trainTitle"));
      const y = m.round ? 152 : 146;
      trainingAction(m, y, 86, t(view.paused ? "trainResume" : "trainPause"),
        action(() => this.apply(view.paused ? resumeTraining : pauseTraining, view.paused ? "resume" : "pause")));
      trainingAction(m, y + 96, 86, t("trainStop"), action(() => { this._confirmEnd = true; this.paint(); }), { split: true });
      if (!view.paused && view.step?.durationMs == null) {
        trainingAction(m, y + 182, 48, t("trainBlockDone"), action(() => this.apply(confirmTrainingStep)));
      } else if (view.paused) {
        trainingLabel(m, m.round ? 352 : 346, 35, t(this._hold ? "trainTimingHold" : "trainPaused"), 18, TEXT_SECONDARY);
      }
    }
    trainingDots(m, this._sheet, (index) => action(() => this.selectSheet(index))());
  },

  apply(change, cue) {
    const stored = trainingExecution(this._executionId);
    const now = Date.now();
    const session = stored && this.observedSession(stored, now);
    if (!session || session.end) return;
    if (this._hold && cue !== "resume" && cue !== "stop") { this.tick(); return; }
    // Stop only claims the previously observed position after a timing hold.
    const lastPause = session.pauses[session.pauses.length - 1];
    const stopAt = cue === "stop" && lastPause?.resumedAtUtc === null && now < lastPause.atUtc ? lastPause.atUtc : now;
    const next = change(this.persist(session), stopAt);
    const saved = next && saveTrainingExecution(next);
    if (!saved) { this.tick(); return; }
    if (saved.end) { this.finish(saved, cue); return; }
    if (cue === "resume") {
      this._confirmEnd = false;
      this._hold = false;
      this._sheet = 1;
      beginTrainingTiming(saved, now);
    } else if (!cue) {
      saveTrainingCheckpoint(saved, now);
    }
    if (cue) {
      this._prior = null;
      trainingPulse(cue);
    }
    this.tick(!cue);
    if (cue === "resume" && this._view) this.alert(this._view);
  },
});
