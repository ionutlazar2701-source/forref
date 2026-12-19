import { cancelTrainingPress } from "../../../utils/training_press";
import { screenMark } from "../../../utils/screen_trace";
import { Geolocation, HeartRate } from "@zos/sensor";
import { GESTURE_LEFT, GESTURE_RIGHT, KEY_BACK, KEY_EVENT_CLICK, onGesture, onKey } from "@zos/interaction";
import { back, replace } from "@zos/router";
import { clear, logDevice, paintBase, setWidgetText, textAt } from "../../../utils/chrome";
import { deviceNow } from "../../../utils/clock_device";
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
import { discardUnfinishedTraining, unfinishedSnapshot, liveTrainingReader, saveTrainingExecution, saveTrainingTrack, trainingExecution, trainingTrack } from "../../../utils/training_store";
import { trainingAction, trainingCaption, trainingDots, trainingLabel, trainingMono, trainingStageLine, trainingStatus } from "../../../utils/training_surface";
import { TEXT_SECONDARY } from "../../../utils/theme";

// Drop cues that cannot be observed near their boundary. This window
// has no effect on elapsed time, session state, or result admission.
const cueWindowMs = 1800;

function readId(params) {
  try { return (typeof params === "string" ? JSON.parse(params) : params)?.executionId; }
  catch { return null; }
}

function liveValues(view, bpm, record) {
  return {
    timer: formatTrainingClock(view.remainingMs == null ? view.elapsedMs : Math.ceil(view.remainingMs / 1000) * 1000),
    heart: String(bpm ?? "—"),
    distance: record?.trackPoints >= 2 ? (record.distanceMeters / 1000).toFixed(2) : "—",
  };
}

function live(m, view, values) {
  paintBase(m);
  trainingStageLine(m, m.round ? 62 : m.originY, 38, view.step.name.toUpperCase(),
    32, { prominent: true });
  const y = 104;
  const timerSize = values.timer.length > 5 ? 66 : 80;
  const timer = trainingStageLine(m, y, 91, values.timer, timerSize, { mono: true });
  const center = Math.floor(m.width / 2);
  const heart = textAt(center - 116, y + 94, 63, 32, values.heart, 25, TEXT_SECONDARY, true, trainingMono);
  textAt(center - 55, y + 98, 36, 27, "bpm", 17, TEXT_SECONDARY);
  const distance = textAt(center - 4, y + 94, 100, 32, values.distance, 25, TEXT_SECONDARY, true, trainingMono);
  textAt(center + 96, y + 98, 30, 27, "km", 17, TEXT_SECONDARY);
  const context = view.paused ? t("trainPaused") : view.step?.repeatTotal ?
    t("trainRound") + " " + view.step.repeatIndex + " / " + view.step.repeatTotal : "";
  if (context) trainingStageLine(m, y + 130, 34, context, 21, { secondary: true });
  trainingStageLine(m, y + 172, 28, t(view.next ? "trainNext" : "trainFinalPhase"), 18, { secondary: true });
  if (view.next) {
    trainingStageLine(m, y + 200, 44, view.next.name, 32);
    if (view.next.durationMs != null) {
      trainingStageLine(m, y + 244, 38, formatTrainingClock(view.next.durationMs), 32, { mono: true });
    }
  }
  return { timer, heart, distance };
}

Page({
  onInit(params) {
    screenMark("train-live.init");
    this._executionId = readId(params);
    this._readLive = liveTrainingReader(this._executionId);
    this._sheet = 1;
    this._confirmEnd = false;
    this._body = emptyTrainingBody();
    this._points = [];
    this._lastFlush = 0;
    this._sensors = createTrainingSensors({ Geolocation, HeartRate });
  },
  build() {
    screenMark("train-live.build");
    if (this._left) return;
    this._metrics = logDevice("train-live");
    onKey({ callback: (key, event) => {
      if (key !== KEY_BACK || event !== KEY_EVENT_CLICK || this._left) return false;
      if (this._reviewDiscard) { this.cancelDiscard(); return true; }
      if (!this._view) return false;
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
      const session = this._readLive();
      this.startRefresh(session);
      screenMark(this._view ? "train-live.ready" : "train-live.blocked");
      return;
    }
    this.onShow();
  },
  onShow() {
    // A surviving JS handle need not mean Zepp retained the native timer.
    // Replace it and invalidate any pending callback from the previous visit.
    this.startRefresh();
  },
  startRefresh(initial) {
    if (this._left || !this._ready) return;
    this.stopRefresh();
    this.tick(false, initial);
    if (this._left) return;
    // Same foreground refresh as Match Live. Each tick reads the UTC anchor.
    const refresh = this._refresh = {};
    refresh.timer = setInterval(() => {
      if (this._refresh === refresh) this.tick();
    }, 1000);
  },
  stopRefresh() {
    const refresh = this._refresh;
    this._refresh = null;
    if (refresh) clearInterval(refresh.timer);
  },
  onHide() {
    cancelTrainingPress();
    this._blocked = this._reviewDiscard = null;
    this.stopRefresh();
    if (!this._left && this._view?.status === "running") saveTrainingCheckpoint(this._readLive());
    this._prior = null;
    this._paint = null;
    this._controls = null;
    this._livePaint = null;
  },
  selectSheet(index) {
    this._sheet = index;
    this._confirmEnd = false;
    this.paint();
  },
  release() {
    this.onHide();
    this._sensors.stop();
  },
  onDestroy() {
    if (!this._left && this._view?.status === "running") {
      saveTrainingCheckpoint(this.persist(trainingExecution(this._executionId)));
    }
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
    if (this._points.length) {
      if (!saveTrainingTrack(session.executionId, this._points, this._savedPoints === this._points.length)) return session;
      this._savedPoints = this._points.length;
    }
    return saveTrainingExecution({ ...session, metrics: record }) || session;
  },
  observation(session, now) {
    if (!session) return null;
    const tail = session.pauses[session.pauses.length - 1];
    return tail?.resumedAtUtc === null ? tail.atUtc : observeTrainingTiming(session, now);
  },
  tick(deliverCues = true, initial) {
    if (this._left) return;
    const session = initial === undefined ? this._readLive() : initial;
    if (session?.end) { this.finish(session); return; }
    // A wake can precede the first readable execution. Restore metrics
    // and sensors once, when the execution actually becomes available.
    if (session && !this._restored) {
      this._restored = true;
      this._body = bodyFromRecord(session.metrics);
      const track = trainingTrack(this._executionId);
      this._points = track?.points.slice() ?? [];
      restoreAnchor(this._body, this._points);
      // A reopened recording always starts a separate spatial segment.
      this._body.held = true;
      screenMark("train-live.restored");
      this._sensors.start();
      screenMark("train-live.sensors");
    }
    const utc = deviceNow();
    const now = this.observation(session, utc);
    const view = now === null ? null : projectTraining(session, now);
    this._view = view?.ok ? view : null;
    if (!this._view) {
      this._prior = null;
      this._body.held = true;
      // Do not replace confirmation buttons every second. A changed record
      // invalidates both the review and the old touch callbacks.
      const waiting = !!session && utc == null;
      // Give a waking RTC one refresh before offering deliberate discard.
      const blocked = session && now === null && (!waiting || this._waiting) ? session : null;
      if (blocked && this._blocked === blocked && waiting === this._waiting) return;
      this._waiting = waiting;
      this._blocked = blocked;
      this._reviewDiscard = null;
      this.paint();
      return;
    }
    this._waiting = false;
    this._blocked = this._reviewDiscard = null;
    const timely = deliverCues && this._prior && now - this._prior.at <= cueWindowMs;
    if (view.finished) {
      const completed = endTraining(this.persist(session), now, "completed");
      const saved = completed && saveTrainingExecution(completed);
      if (saved) this.finish(saved, timely && now - saved.end.atUtc < 1000 ? "complete" : null);
      else {
        this._view = null;
        this.paint("trainNotSaved");
      }
      return;
    }
    if (!view.paused) {
      if (!this._prior || now - this._prior.at > cueWindowMs) this._body.held = true;
      this.sample(session, now);
      if (now - this._lastFlush >= 5000) {
        this._lastFlush = now;
        saveTrainingCheckpoint(this.persist(session));
      }
    } else {
      this._bpm = null;
      this._body.held = true;
    }
    this.alert(view, now, timely);
    this.paint();
  },
  alert(view, now, timely) {
    const seconds = view.remainingMs == null ? null : Math.ceil(view.remainingMs / 1000);
    const prior = this._prior;
    this._prior = view.paused ? null : { step: view.step?.key, index: view.stepIndex, seconds, at: now };
    if (!timely || !prior || !this._prior) return;
    const role = view.step?.role;
    if (prior.step !== view.step?.key) {
      if (view.stepIndex === prior.index + 1 && view.elapsedMs < 1000 &&
          (role === "work" || role === "recovery" || role === "cooldown")) trainingPulse(role);
    } else if (seconds >= 1 && seconds <= 3 && prior.seconds > seconds) {
      trainingPulse("approaching");
    }
  },
  paint(error) {
    const view = this._view;
    const showLive = view && this._sheet === 1 && !this._confirmEnd;
    const values = showLive && liveValues(view, this._bpm, metricsRecord(this._body));
    const key = showLive ? [view.step.key, view.paused, values.timer.length].join("/") : null;
    if (showLive && this._livePaint?.key === key &&
        Object.keys(values).every((name) => setWidgetText(this._livePaint.nodes[name], values[name]))) return;
    const controls = !showLive && view && [this._confirmEnd, view.paused, view.step?.key].join("/");
    if (controls && this._controls === controls) return;
    this._controls = controls;
    cancelTrainingPress();
    clear();
    this._livePaint = null;
    const ticket = this._paint = {};
    const action = (act) => () => { if (!this._left && this._paint === ticket) act(); };
    if (!view) {
      const actions = [];
      if (this._reviewDiscard) {
        trainingStatus(this._metrics, t("trainTitle"), t("trainDiscardQuestion"), t("trainNoResult"), [
          { label: t("trainCancel"), action: action(() => this.cancelDiscard()) },
          { label: t("trainDiscard"), action: action(() => this.discard()) },
        ]);
        return;
      }
      if (this._blocked) actions.push({
        label: t("trainDiscardOffer"), action: action(() => {
          this._reviewDiscard = unfinishedSnapshot(this._blocked);
          this.paint(this._reviewDiscard ? null : "trainDiscardFailed");
        }),
      });
      const retrying = !error && this._waiting;
      trainingStatus(this._metrics, t("trainTitle"), t(retrying ? "clockRetry" : error || "trainTimeUncertain"),
        retrying ? "" : t("trainRecoveryRequired"), actions);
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
      this._livePaint = { key, nodes: live(m, view, values) };
    } else {
      paintBase(m);
      trainingCaption(m, t("trainControls"));
      const y = 138;
      trainingAction(m, y, 64, t(view.paused ? "trainResume" : "trainPause").toUpperCase(),
        action(() => this.apply(view.paused ? resumeTraining : pauseTraining, view.paused ? "resume" : "pause")), { fontSize: 32 });
      trainingAction(m, y + 108, 64, t("trainStop").toUpperCase(), action(() => { this._confirmEnd = true; this.paint(); }), { fontSize: 32 });
      if (!view.paused && view.step?.durationMs == null) {
        trainingAction(m, y + 182, 48, t("trainBlockDone"), action(() => this.apply(confirmTrainingStep)));
      } else if (view.paused) {
        trainingLabel(m, m.round ? 352 : 346, 35, t("trainPaused"), 18, TEXT_SECONDARY);
      }
    }
    trainingDots(m, this._sheet, (index) => action(() => this.selectSheet(index))());
  },

  cancelDiscard() {
    this._reviewDiscard = null;
    this.paint();
  },
  discard() {
    const approval = this._reviewDiscard;
    this._reviewDiscard = null;
    const item = this._blocked;
    if (!item || this.observation(item, deviceNow()) !== null) {
      this._blocked = null;
      this.tick(false);
      return;
    }
    if (!discardUnfinishedTraining(item, approval)) {
      this.paint("trainDiscardFailed");
      return;
    }
    this._left = true;
    this.release();
    endTrainingTiming(item.executionId);
    back();
  },
  apply(change, cue) {
    const session = trainingExecution(this._executionId);
    if (!session || session.end) return;
    const utc = deviceNow();
    const paused = session.pauses[session.pauses.length - 1]?.resumedAtUtc === null;
    const observed = this.observation(session, utc);
    if (observed === null) { this.tick(false); return; }
    const at = paused && cue === "stop" ? Math.max(observed, utc ?? observed) : cue === "resume" ? utc : observed;
    const next = change(this.persist(session), at);
    const saved = next && (cue !== "resume" || beginTrainingTiming(next, at)) && saveTrainingExecution(next);
    if (!saved) { this.tick(); return; }
    if (saved.end) { this.finish(saved, cue); return; }
    if (cue === "resume") {
      this._confirmEnd = false;
      this._sheet = 1;
    }
    if (cue) {
      this._prior = null;
      trainingPulse(cue);
    }
    this.tick(!cue);
  },
});
