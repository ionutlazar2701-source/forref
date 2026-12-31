import { appendMotion, deviceLabel } from "../../../utils/physical_series";
import { metrics } from "../../../utils/chrome";
import { liveDistanceKm } from "../../../utils/watch_surface";
import { recordPulse } from "../../../utils/training_pulse";
import { cancelTrainingPress } from "../../../utils/training_press";
import { screenMark } from "../../../utils/screen_trace";
import { Geolocation, HeartRate } from "@zos/sensor";
import { GESTURE_LEFT, GESTURE_RIGHT, KEY_BACK, KEY_EVENT_CLICK, onGesture, onKey } from "@zos/interaction";
import { back, replace } from "@zos/router";
import { clear, logDevice, paintBase, setWidgetText } from "../../../utils/chrome";
import { liveUtc } from "../../../utils/utc_segment";
import { t } from "../../../utils/text";
import { createCueHost } from "../../../utils/training_cue_host";
import { countdownLead, cueAt, cueGeneration, phaseCue } from "../../../utils/training_cues";
import { deliverCue } from "../../../utils/training_cue_store";
import { stopCountdown, trainingPulse } from "../../../utils/training_haptic";
import { beginTrainingTiming, endTrainingTiming, observeTrainingTiming, saveTrainingCheckpoint } from "../../../utils/training_runtime";
import {
  confirmTrainingStep, endTraining, formatTrainingClock, pauseTraining, projectTraining, resumeTraining,
} from "../../../utils/training_session";
import {
  emptyTrainingBody, makeTrackRoom, metricsRecord, observeHeart, observePosition, bodyFromRecord, restoreAnchor,
} from "../../../utils/training_metrics";
import { createTrainingSensors } from "../../../utils/training_sensors";
import { createTrainingDisplay } from "../../../utils/training_display";
import { flushTrainingPulse, trainingPulseSeries, discardUnfinishedTraining, unfinishedSnapshot, liveTrainingReader, saveTrainingExecution, saveTrainingTrack, trainingExecution, trainingTrack } from "../../../utils/training_store";
import { trainingControls, trainingDots, trainingInk, trainingLive, trainingStatus } from "../../../utils/training_surface";

import { clearGps, replayGps, replayPulse } from "../../../utils/training_gps";

function readId(params) {
  try { return (typeof params === "string" ? JSON.parse(params) : params)?.executionId; }
  catch { return null; }
}

function liveValues(view, bpm, record) {
  return {
    timer: formatTrainingClock(view.remainingMs == null ? view.elapsedMs : Math.ceil(view.remainingMs / 1000) * 1000),
    heart: String(bpm ?? "—"),
    distance: record?.trackPoints >= 2 ? liveDistanceKm(record.distanceMeters) : "—",
  };
}

Page({
  onInit(params) {
    screenMark("train-live.init");
    this._executionId = readId(params);
    this._readLive = liveTrainingReader(this._executionId);
    this._cues = createCueHost();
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
    this.bindInputs();
    if (!this._ready) {
      this._ready = true;
      const session = this._readLive();
      this.startRefresh(session);
      screenMark(this._view ? "train-live.ready" : "train-live.blocked");
      return;
    }
    this.onShow();
  },
  bindInputs() {
    this._bindOnWake = false;
    onKey({ callback: (key, event) => {
      if (key !== KEY_BACK || event !== KEY_EVENT_CLICK || this._left) return false;
      if (this._display) this._display.wake();
      if (this._reviewDiscard) { this.cancelDiscard(); return true; }
      if (!this._view) return !!this._waiting && !this._blocked;
      if (this._confirmEnd) this.selectSheet(0);
      return true;
    } });
    onGesture({ callback: (gesture) => {
      if (this._left) return false;
      if (this._display) this._display.wake();
      if (gesture !== GESTURE_LEFT && gesture !== GESTURE_RIGHT) return false;
      // Bip 6 maps a horizontal swipe to Back. Keep the route during a
      // transient clock read, but allow Back on the recovery screen.
      if (!this._view) return !!this._waiting && !this._blocked;
      const at = Date.now();
      const last = this._lastSwipe;
      if (last && last.gesture === gesture && at >= last.at && at - last.at < 120) return true;
      this._lastSwipe = { gesture, at };
      if (this._active?.warmup) this.selectSheet(this._confirmEnd || gesture === GESTURE_RIGHT ? 0 : 1);
      else this.selectSheet(this._confirmEnd || this._sheet === 1 ? 0 : 1);
      return true;
    } });
  },
  onShow() {
    if (!this._left && this._bindOnWake) this.bindInputs();
    this.startRefresh();
  },
  startRefresh(initial) {
    if (this._left || !this._ready) return;
    this.stopRefresh();
    this.tick(initial);
    if (this._left) return;
    // Same foreground refresh as Match Live. Each tick reads the UTC anchor.
    const refresh = this._refresh = {};
    refresh.timer = setInterval(() => {
      if (this._refresh === refresh) this.tick();
    }, 1000);
  },
  stopRefresh() {
    this.cancelAlertTimer();
    const refresh = this._refresh;
    this._refresh = null;
    if (refresh) clearInterval(refresh.timer);
  },
  onHide() {
    if (this._display) this._display.hide();
    this._bindOnWake = true;
    this._lastSwipe = this._panel = this._selectDot = null;
    cancelTrainingPress();
    this._blocked = this._reviewDiscard = null;
    this.stopRefresh();
    if (!this._left && this._active) flushTrainingPulse(this._active, this._series);
    if (!this._left && this._view?.status === "running") saveTrainingCheckpoint(this.persist(this._readLive()));
    this._prior = null;
    this._paint = null;
    this._controls = null;
    this._livePaint = null;
  },
  selectSheet(index) {
    if (this._left || !this._paint || !this._view || (!this._confirmEnd && index === this._sheet)) return;
    cancelTrainingPress();
    this._sheet = index;
    this._confirmEnd = false;
    // The gesture and the dots only change visibility. Never wait for
    // a timer or tear down the current touch target on this path.
    if (this._panel) {
      try {
        this._panel(index === 0);
        this._selectDot(index);
        return;
      } catch {
        this._standalone = true;
        console.log("FORREF_TRAIN controls=visibility-unavailable");
      }
    }
    this._controls = null;
    this.paint();
  },
  release() {
    this.onHide();
    this._sensors.stop();
  },
  onDestroy() {
    if (!this._left && this._active) {
      flushTrainingPulse(this._active, this._series);
      if (this._view?.status === "running") saveTrainingCheckpoint(this.persist(trainingExecution(this._executionId)));
    }
    this._left = true;
    this.release();
  },
  finish(session, cue) {
    if (this._left) return;
    this._left = true;
    this._cues.disarm(session.executionId);
    clearGps(session.executionId);
    endTrainingTiming(session.executionId);
    this.release();
    // The closed files are now authoritative. Drop the live copies before
    // Zepp starts loading the result page and its transport bundle.
    this._series = this._points = this._active = this._readLive = null;
    if (cue) trainingPulse(cue);
    if (session.warmup) return back();
    replace({ url: "page/gt/train-done/index.page", params: JSON.stringify({ executionId: session.executionId }) });
  },
  sample(session, now) {
    const reading = this._sensors.sample();
    const bpm = reading.bpm;
    this._bpm = Number.isFinite(bpm) && bpm >= 30 && bpm <= 230 ? Math.round(bpm) : null;
    recordPulse(this._series, now - session.startedAtUtc, this._bpm);
    this._body = observeHeart(this._body, reading.bpm);
    this._gps = !!reading.fix && Number.isFinite(reading.fix.lat) && Math.abs(reading.fix.lat) <= 90 &&
      Number.isFinite(reading.fix.lon) && Math.abs(reading.fix.lon) <= 180;
    if (!this._gps) return;
    this.position({
      lat: reading.fix.lat, lon: reading.fix.lon, elapsedMs: now - session.startedAtUtc,
    });
  },
  position(point) {
    if (this._body.anchor && this._body.anchor.elapsedMs >= point.elapsedMs) return;
    makeTrackRoom(this._body, this._points);
    const observed = observePosition(this._body, point, true);
    const added = observed.body.distanceMeters - this._body.distanceMeters;
    if (added > 0 && this._body.anchor) {
      appendMotion(this._series, point.elapsedMs, point.elapsedMs - this._body.anchor.elapsedMs, added);
    }
    this._body = observed.body;
    if (observed.broke && this._points.length && this._points[this._points.length - 1] != null) this._points.push(null);
    if (observed.point) this._points.push(observed.point);
  },
  persist(session, finishing = false) {
    if (!session || session.end) return session;
    this._pendingMetrics = false;
    flushTrainingPulse(session, this._series);
    const record = metricsRecord(this._body);
    if (!record) return session;
    this._pendingMetrics = true;
    if (this._points.length) {
      if (!saveTrainingTrack(session.executionId, this._points, this._savedPoints === this._points.length)) return session;
      this._savedPoints = this._points.length;
    }
    // Auto-finish writes the terminal state and metrics together. A failed
    // track/pulse write still defers that commit to the next tick.
    const snapshot = { ...session, metrics: record };
    const saved = finishing ? snapshot : saveTrainingExecution(snapshot);
    this._pendingMetrics = !saved;
    return saved || session;
  },
  observation(session, now) {
    if (!session) return null;
    const tail = session.pauses[session.pauses.length - 1];
    return tail?.resumedAtUtc === null ? tail.atUtc : observeTrainingTiming(session, now);
  },
  tick(initial) {
    if (this._left) return;
    const session = initial === undefined ? this._readLive() : initial;
    if (session?.end) { this.finish(session); return; }
    this._active = session;
    if (session && !this._restored) {
      this._restored = true;
      // Match warm-ups share this route but retain the system display policy.
      if (!session.warmup) this._display = createTrainingDisplay();
      this._body = bodyFromRecord(session?.metrics);
      const track = trainingTrack(this._executionId);
      this._points = track?.points.slice() ?? [];
      restoreAnchor(this._body, this._points);
      // A reopened recording always starts a separate spatial segment.
      this._body.held = true;
      this._lastRead = session.startedAtUtc + (this._body.anchor?.elapsedMs ?? -1);
      screenMark("train-live.restored");
      this._series = trainingPulseSeries(session);
      if (this._series && !this._series.device) {
        try { this._series.device = deviceLabel(metrics()); } catch { /* Optional model. */ }
      }
      this._sensors.start(bpm => {
        if (this._left || this._view?.status !== "running") return;
        const now = liveUtc();
        if (now == null || now < this._observedAt) return;
        // A delayed callback can arrive after the planned finish.
        if (this._view.remainingMs != null &&
            now - this._observedAt >= this._view.remainingMs && projectTraining(this._active, now).finished) return;
        if (Number.isFinite(bpm) && bpm >= 30 && bpm <= 230) {
          recordPulse(this._series, now - session.startedAtUtc, Math.round(bpm));
        }
      });
      screenMark("train-live.sensors");
    }
    const utc = liveUtc();
    const now = this.observation(session, utc);
    const view = now === null ? null : projectTraining(session, now);
    this._view = view?.ok ? view : null;
    if (!this._view) {
      if (this._display) this._display.stop();
      this.cancelAlertTimer();
      stopCountdown();
      this._prior = null;
      this._body.held = true;
      // Do not replace confirmation buttons every second. A changed record
      // invalidates both the review and the old touch callbacks.
      if (session && utc == null && !this._waiting) {
        this._waiting = true;
        this._blocked = this._reviewDiscard = null;
        this.paint("trainCheckTime");
        return;
      }
      if (session && utc != null) this._cues.disarm(this._executionId);
      const blocked = session && now === null ? session : null;
      if (blocked && this._blocked === blocked) return;
      this._blocked = blocked;
      this._reviewDiscard = null;
      this.paint();
      return;
    }
    this._blocked = this._reviewDiscard = null;
    this._observedAt = now;
    this._waiting = false;
    if (!view.paused && now - this._lastRead >= 1800) {
      // Consume actual fixes before auto-finish, once, in elapsed-time order.
      if (this._series) {
        const series = this._series;
        replayPulse(session, session.startedAtUtc + series.last, view.finished ? view.finishedAtUtc : now,
          (ms, bpm) => recordPulse(series, ms, bpm));
      }
      replayGps(session, this._lastRead, view.finished ? view.finishedAtUtc : now,
        point => this.position(point));
    }
    this._lastRead = now;
    if (view.finished) {
      this.cancelAlertTimer();
      if (this._display) this._display.stop();
      const completed = endTraining(this.persist(session, true), now, "completed");
      const saved = completed && !this._pendingMetrics && !this._series?.dirty && saveTrainingExecution(completed);
      if (saved) {
        deliverCue(session, cueAt(session, view, now), now, "page");
        this.finish(saved);
      }
      else {
        this._view = null;
        this.paint("trainNotSaved");
      }
      return;
    }
    this.alert(view, now);
    // Let time-critical haptics run before updating the widget colors.
    if (this._display) this._display.update(view, this._confirmEnd);
    this._cues.arm(session, view, now);
    if (!view.paused) {
      this.sample(session, now);
      if (now - this._lastFlush >= 5000) {
        this._lastFlush = now;
        const saved = this.persist(session);
        if (saveTrainingCheckpoint(saved) && !this._pendingMetrics && this._savedPoints === this._points.length) {
          const minute = Math.floor((now - session.startedAtUtc) / 60000);
          if (minute > 0 && minute !== this._cleanMinute) {
            clearGps(session.executionId, minute);
            this._cleanMinute = minute;
          }
        }
      }
    } else {
      this._gps = false;
      this._bpm = null;
      this._body.held = true;
    }
    this.paint();
  },
  cancelAlertTimer() {
    const job = this._countdown;
    this._countdown = null;
    if (job) clearTimeout(job.timer);
  },
  // The display can lose a refresh, especially on wake. Arm one independent
  // deadline in the last five seconds. This callback never advances a step.
  armAlertTimer(view, now) {
    const end = now + view.remainingMs;
    if (this._countdown && this._countdown.end !== end) this.cancelAlertTimer();
    if (this._countdown || view.remainingMs == null || view.remainingMs > 5500) return;
    const lead = countdownLead(view.step.durationMs);
    const at = end - lead * 1000;
    if (lead < 1 || at <= now) return;
    const job = this._countdown = { end, generation: cueGeneration(this._active) };
    try {
      job.timer = setTimeout(() => {
        if (this._left || this._countdown !== job) return;
        this._countdown = null;
        const item = this._readLive();
        if (!item || item.end || job.generation !== cueGeneration(item)) return;
        const utc = this.observation(item, liveUtc());
        if (utc == null) return;
        const event = cueAt(item, projectTraining(item, utc), utc);
        if (event?.cue === "approaching" && event.end === job.end) {
          deliverCue(item, event, utc, "timer");
          if (this._display) this._display.wake();
        }
      }, Math.max(1, at - (liveUtc() ?? now)));
    } catch { this._countdown = null; } // The refresh still handles the current window.
  },
  alert(view, now) {
    const prior = this._prior;
    this._prior = view.paused ? null : { step: view.step?.key, index: view.stepIndex, at: now };
    if (view.paused) { this.cancelAlertTimer(); return; }
    this.armAlertTimer(view, now);
    if (prior && prior.step !== view.step.key && this._active.steps[prior.index]?.durationMs == null) {
      trainingPulse(phaseCue(view.step.role));
      return;
    }
    const event = cueAt(this._active, view, now);
    if (event) deliverCue(this._active, event, now, "page");
  },
  paint(error) {
    const view = this._view;
    const browsing = view && !this._confirmEnd;
    const warning = browsing && this._cues.warning();
    const controls = view && [this._confirmEnd, view.paused, view.step?.key, warning].join("/");
    const values = browsing && liveValues(view, this._bpm, metricsRecord(this._body));
    const key = browsing && [view.step.key, view.paused, values.timer.length, values.distance.length, this._gps].join("/");
    if (controls && this._controls === controls) {
      if (!this._livePaint) return;
      if (this._livePaint.key === key &&
          Object.keys(values).every(name => setWidgetText(this._livePaint.nodes[name], values[name]))) return;
    }
    cancelTrainingPress();
    if (this._display) this._display.bind(null);
    this._panel = this._selectDot = this._livePaint = null;
    this._paint = null;
    clear();
    this._controls = controls;
    const ticket = this._paint = {};
    const action = act => () => {
      if (this._left || this._paint !== ticket) return;
      if (this._display) this._display.wake();
      this._lastSwipe = null;
      act();
    };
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
      trainingStatus(this._metrics, t("trainTitle"), t(error || "trainTimeUncertain"), error === "trainCheckTime" ? "" : t("trainRecoveryRequired"), actions);
      return;
    }
    const m = this._metrics;
    const stop = action(() => this.apply((item, now) => endTraining(item, now, "ended-early"), "stop"));
    if (this._confirmEnd) {
      trainingStatus(m, t("trainStopTitle"), t(error || "trainStopQuestion"), t("trainStoppedPartial"), [
        { label: t("trainStop"), action: stop },
        { label: t("trainContinue"), action: action(() => this.selectSheet(0)) },
      ]);
      return;
    }
    const control = act => action(() => {
      if (this._sheet === 0 && !this._confirmEnd) act();
    });
    const commands = {
      toggle: control(() => this.apply(view.paused ? resumeTraining : pauseTraining, view.paused ? "resume" : "pause")),
      stop: control(() => { this._confirmEnd = true; this.paint(); }),
      advance: control(() => this.apply(confirmTrainingStep)),
    };
    const wake = this._display && this._display.wake;
    let ink = wake && !view.paused ? trainingInk(wake) : null;
    if (!this._standalone || this._sheet === 1) {
      this._livePaint = { key, nodes: trainingLive(m, view, values, this._gps, ink) };
    }
    if (!this._standalone) {
      this._panel = trainingControls(m, view, warning, commands, { visible: this._sheet === 0, ink });
      if (!this._panel) this._standalone = true;
    }
    if (this._standalone && this._sheet === 0) {
      if (this._livePaint) {
        clear();
        this._livePaint = null;
        if (ink) ink = trainingInk(wake);
      }
      trainingControls(m, view, warning, commands, { standalone: true, ink });
    }
    this._selectDot = trainingDots(m, this._sheet, index => {
      if (this._paint !== ticket) return;
      if (wake) wake();
      this._lastSwipe = null;
      this.selectSheet(index);
    }, ink);
    if (this._display) this._display.bind(ink);
  },

  cancelDiscard() {
    this._reviewDiscard = null;
    this.paint();
  },
  discard() {
    const approval = this._reviewDiscard;
    this._reviewDiscard = null;
    const item = this._blocked;
    if (!item || this.observation(item, liveUtc()) !== null) {
      this._blocked = null;
      this.tick();
      return;
    }
    if (!discardUnfinishedTraining(item, approval)) {
      this.paint("trainDiscardFailed");
      return;
    }
    this._left = true;
    this.release();
    this._cues.disarm(item.executionId);
    clearGps(item.executionId);
    endTrainingTiming(item.executionId);
    back();
  },
  apply(change, cue) {
    const session = trainingExecution(this._executionId);
    if (!session || session.end) return;
    const utc = liveUtc();
    const paused = session.pauses[session.pauses.length - 1]?.resumedAtUtc === null;
    const observed = this.observation(session, utc);
    if (observed === null) { this.tick(); return; }
    const at = paused && cue === "stop" ? Math.max(observed, utc ?? observed) : cue === "resume" ? utc : observed;
    const next = change(this.persist(session), at);
    if (this._pendingMetrics || (next?.end && this._series?.dirty)) {
      this._controls = null;
      this.paint("trainNotSaved");
      return;
    }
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
    this.tick();
  },
});
