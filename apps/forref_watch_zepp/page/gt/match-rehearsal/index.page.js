import { appGlobalData } from "../../../utils/state";
import { paintLoading, dismissLoading } from "../../../utils/navigation_loading";
import { screenMark } from "../../../utils/screen_trace";
import { readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "@zos/fs";
import { onKey, onGesture, KEY_BACK, KEY_EVENT_CLICK, KEY_EVENT_LONG_PRESS, GESTURE_LEFT, GESTURE_RIGHT } from "@zos/interaction";
import { back, push, replace } from "@zos/router";
import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { notifyPeriod, periodDeadline, schedulePeriod } from "../../../utils/match_alerts";
import { activityPulse } from "../../../utils/activity_haptic";
import { afterPaint, readInSlices } from "../../../utils/screen_yield";
import { clear, logDevice, setWidgetText, stack } from "../../../utils/chrome";
import { createDeviceAssociation } from "../../../utils/device_association";
import { nextLinkVisit, requestWithLinkRecovery, retireLinkVisit } from "../../../utils/device_messaging";
import { readDurableInstallation } from "../../../utils/installation_continuity";
import { indexRow, storeIndexRow } from "../../../utils/match_index";
import { takeSelection } from "../../../utils/match_list_view";
import { createMatchRehearsal, MAX_ADDED_TIME_MS, rehearsalActions, rehearsalBreakFace, rehearsalClockStage, rehearsalDisplay, rehearsalFace, rehearsalPeriod, rehearsalRunning } from "../../../utils/match_rehearsal";
import { formatTelemetryLine, gpsStatusKey, hrStatusKey, noteClockCommit, pulseTelemetry } from "../../../utils/telemetry";
import { newProvisionRequestId, PROVISION_PAGE_TIMEOUT_MS } from "../../../utils/provision_request";
import { createReceivedMatchDocuments } from "../../../utils/received_match_documents";
import { exchangeRehearsal, readRehearsalReceipt, removeRehearsalFromWatch } from "../../../utils/rehearsal_archive";
import {
  liveDigits, paintControls, paintCautions, paintCoinToss, paintFinalMatch, paintHalfTime, paintMatchConfirmation, paintMatchDecision,
  paintMatchRun, paintMatchStatus, paintMatchSync, paintPreMatch, paintStartMatch,
} from "../../../utils/rehearsal_master_surface";
import { paintEvent, paintMatchEvents, previousEvent } from "../../../utils/officiate_events";
import { newWarmup, paintIncident, paintWarmup, previousIncident } from "../../../utils/officiate_pregame";
import { cancelTrainingPress } from "../../../utils/training_press";
import { matchDots, result, sides } from "../../../utils/master_watch";
import { readMatchPresentation } from "../../../utils/match_presentation";
import { REHEARSAL_LAW12_VERSION, YELLOW } from "../../../utils/rehearsal_discipline";
import { localeChoice, t } from "../../../utils/match_text";
import { TEXT_WARNING } from "../../../utils/theme";
import { createVoiceSession, readTranscript } from "../../../utils/voice_capture";
import { interpretVoiceEvent } from "../../../utils/voice_event";
import { asVoiceBytes } from "../../../utils/voice_opus";
import { voiceTranscriptReply, voiceTranscriptRequest } from "../../../utils/voice_transcript_wire";

const fs = { readFileSync, readdirSync, rmSync, statSync, writeFileSync };
const documents = createReceivedMatchDocuments(fs);
const pairStore = createDeviceAssociation(fs);
const rehearsal = createMatchRehearsal({ fs, documents,
  installation: () => readDurableInstallation(fs) });
const labels = {
  PAUSE: "pause", RESUME: "resume",
  END_FIRST_HALF: "matchEndPeriod", FULL_TIME: "matchEndGame", FINISH: "finish",
  EMERGENCY_FINISH: "emergencyEnd", END_FIRST_HALF_AT_LIMIT: "endFirst", FULL_TIME_AT_LIMIT: "fullTime",
  SUSPEND_GAME: "matchSuspend", RESUME_GAME: "resumeGame",
};
const confirmActions = { END_FIRST_HALF: true, FULL_TIME: true, SUSPEND_GAME: true };
const controlOrder = ["RESUME_GAME", "END_FIRST_HALF", "FULL_TIME", "SUSPEND_GAME", "PAUSE", "RESUME"];
const phases = {
  READY: "clockReady", FIRST_HALF_RUNNING: "period1", FIRST_HALF_PAUSED: "paused",
  FIRST_HALF_SUSPENDED: "matchSuspended", HALF_TIME: "halfTime", SECOND_HALF_RUNNING: "period2",
  SECOND_HALF_PAUSED: "paused", SECOND_HALF_SUSPENDED: "matchSuspended", FULL_TIME: "fullTimeState",
};

function phaseKey(current) {
  const phase = current.clock.phase;
  if (current.extraTime && phase === "FIRST_HALF_RUNNING") return "extraFirst";
  if (current.extraTime && phase === "SECOND_HALF_RUNNING") return "extraSecond";
  return phases[phase];
}

function actionLabel(current, action) {
  if (current.extraTime) {
    if (action === "END_FIRST_HALF" || action === "END_FIRST_HALF_AT_LIMIT") return t("endExtraFirst");
    if (action === "FULL_TIME" || action === "FULL_TIME_AT_LIMIT") return t("endExtraSecond");
    if (action === "FINISH") return t("masterFullTime");
  }
  return t(labels[action]);
}

function line(current) {
  const now = Date.now();
  const stage = rehearsalClockStage(current, now);
  const phase = t(current.clock.phase === "ABANDONED" ? "emergencyEnded" : current.finished ? "rehearsalComplete" :
    stage === "limit" ? "addedTimeLimit" : phaseKey(current));
  return phase + " · " + liveDigits(rehearsalFace(current, now) || t("timeUnverified")).digits;
}

function cancelLabel() {
  return localeChoice().lang === "ro-RO" ? "ANULEAZĂ" : "CANCEL";
}

function conditionLine() {
  const reading = pulseTelemetry();
  const hr = reading.hrFresh ? t("hrValue") : t(hrStatusKey(reading.hrState));
  return formatTelemetryLine(reading, {
    lang: localeChoice().lang,
    prefix: t("distancePrefix"),
    none: t("distanceNone"),
    hrValue: t("hrValue"),
    hr,
    gps: t(gpsStatusKey(reading.gpsState)),
  });
}

function followRehearsal(page, shown) {
  const clock = shown.current.clock;
  const ids = Array.isArray(clock.appliedIntentIds) ? clock.appliedIntentIds.slice() : [];
  if (clock.phase !== "READY" || shown.current.kickoffTeamId) ids.push("KICK_OFF-" + shown.binding.matchId);
  const boot = clock.phase !== "READY" && page.conditionBooted !== true;
  const closed = clock.periodSlot === 2 ? clock.secondHalfClosedMs : clock.firstHalfClosedMs;
  const activity = {
    matchId: shown.binding.matchId, documentHash: shown.binding.documentHash,
    period: rehearsalPeriod(shown.current), limit: clock.halfLimitMs + MAX_ADDED_TIME_MS,
    anchor: rehearsalRunning(shown.current) && !shown.current.finished ? clock.openStartUtc - closed : null,
  };
  noteClockCommit({ phase: clock.phase, trust: clock.trust, appliedIntentIds: ids }, "", { boot, activity });
  if (clock.phase !== "READY") page.conditionBooted = true;
}

function currentPeer() {
  const identity = readDurableInstallation(fs);
  if (!identity.ok) return null;
  const pair = pairStore.read(identity.id);
  if (pair.status !== "paired") return null;
  const { sessionId, phoneInstallationId, watchInstallationId } = pair.tuple;
  return { associationId: sessionId, phoneInstallationId, watchInstallationId };
}

Page({
  onInit(params) {
    console.log("FORREF_OPEN detail-init");
    screenMark("match-rehearsal.init");
    try {
      const selection = typeof params === "string" ? JSON.parse(params) : params;
      this.matchId = selection?.matchId;
      this.fromList = selection?.fromList === true;
    } catch { this.matchId = null; }
    this.conditionBooted = false;
    this.timeAlerts = new Set();
    this.sheet = 1;
    this.carousel = false;
  },
  build() {
    screenMark("match-rehearsal.build");
    this.metrics = logDevice("match-rehearsal");
    onKey({ callback: (key, event) => {
      if (this.voiceButton(event)) return true;
      if (key !== KEY_BACK || event !== KEY_EVENT_CLICK || !this.exit) return false;
      this.exit();
      return true;
    } });
    onGesture({ callback: (event) => {
      if (event !== GESTURE_LEFT && event !== GESTURE_RIGHT) return false;
      const left = event === GESTURE_LEFT;
      if (this.choice === "WARMUP" && this.warm?.mode === "active") {
        this.warm.sheet = left ? 1 : 0;
        this.paint();
        return true;
      }
      if (left && this.choice === "TEAM_EVENT" && ["red", "yellow"].includes(this.event.kind) &&
          !this.event.subject && !this.event.mode) {
        this.teamEvent({ ...this.event, mode: "officials" });
        return true;
      }
      if (this.carousel) return this.moveSheet(left ? 1 : -1);
      if (!left && this.exit) { this.exit(); return true; }
      return false;
    } });
    this.open();
  },
  onShow() {
    if (this.metrics && !this.opening && !this.view && !this.exit) this.open();
  },
  onHide() {
    // A temporary display sleep must not throw away the warm-up anchor.
    if (this.hiddenWarm && !this.view && !this.opening) return;
    this.hiddenWarm = this.warm?.mode === "active" || this.warm?.mode === "end" ? this.warm : null;
    this.release();
  },
  onDestroy() { this.release(); },
  release() {
    cancelTrainingPress();
    this.warm?.sensors.stop();
    this.warm = null;
    this.incident = null;
    this.carousel = false;
    dismissLoading(this);
    this.opening = null;
    this.archived = null;
    this.removeFromSync = false;
    this.voiceWait = 0;
    this.voiceBusy = false;
    this.cancelVoice(false);
    if (this.returnJob) retireLinkVisit(this.returnJob.app, this.returnJob.visit);
    this.returnJob = null;
    this.stopTick();
    this.view = null;
    this.presentation = null;
    this.choice = null;
    this.review = null;
    this.event = null;
    this.exit = null;
  },
  stopTick() {
    if (this.tick != null) clearInterval(this.tick);
    if (this.periodTimer != null) clearTimeout(this.periodTimer);
    this.periodTimer = null;
    if (this.conditionTick != null) clearTimeout(this.conditionTick);
    if (this.metricsTick != null) clearInterval(this.metricsTick);
    this.metricsTick = null;
    this.tick = null;
    this.conditionTick = null;
    this.conditionNode = null;
    this.conditionText = null;
  },
  attachCondition(rows, title) {
    const line = conditionLine();
    const ownRow = {
      label: line,
      fitText: true,
      onText: (widget) => {
        this.conditionNode = widget;
        this.conditionText = conditionLine;
      },
    };
    if (rows.length < 9) {
      rows.unshift(ownRow);
      return title;
    }
    return line;
  },
  startCondition() {
    let previous = this.conditionText ? this.conditionText() : "";
    const refresh = () => {
      const next = this.conditionText ? this.conditionText() : "";
      if (next !== previous && setWidgetText(this.conditionNode, next)) previous = next;
      this.conditionTick = setTimeout(refresh, 1000);
    };
    this.conditionTick = setTimeout(refresh, 1000);
  },
  cancelVoice(paint) {
    if (this.voice && this.voice.listening()) {
      const capture = this.voice.stop();
      if (capture.ok) this.voice.discard(capture.path);
    }
    this.listening = false;
    if (paint) this.paint();
  },
  voiceButton(event) {
    if (this.voiceBusy) return event === KEY_EVENT_LONG_PRESS;
    if (event === KEY_EVENT_LONG_PRESS) {
      if (this.listening) return this.finishVoice();
      if (!this.voiceReady()) return false;
      return this.beginVoice();
    }
    if (this.listening && event === KEY_EVENT_CLICK) return this.finishVoice();
    return false;
  },
  voiceReady() {
    if (!this.carousel || this.choice || !this.view?.ok) return false;
    return rehearsalActions(this.view.current, Date.now(), this.view.seq).includes("DISCIPLINE");
  },
  beginVoice() {
    this.voice = createVoiceSession();
    const started = this.voice.start("data://forref_voice_v1." + this.matchId + ".opus");
    if (!started.ok) {
      this.voiceNote = "voiceUnavailable";
      this.paint();
      return true;
    }
    this.listening = true;
    this.voiceNote = null;
    this.paint();
    return true;
  },
  finishVoice() {
    const capture = this.voice ? this.voice.stop() : { ok: false };
    this.listening = false;
    if (!capture.ok) {
      this.voiceNote = "voiceUnrecorded";
      this.paint();
      return true;
    }
    const heard = readTranscript(capture);
    const bytes = heard.ok ? null : this.voiceBytes(capture.path);
    if (this.voice) this.voice.discard(capture.path);
    if (heard.ok || !bytes || !bytes.length) {
      this.applyVoice(heard.ok ? heard : { ok: false });
      return true;
    }
    const wait = this.voiceWait = (this.voiceWait || 0) + 1;
    this.voiceBusy = true;
    this.voiceNote = "voiceReading";
    this.paint();
    const ask = this.phoneTranscript
      ? this.phoneTranscript(bytes)
      : this.askPhone(bytes);
    Promise.resolve(ask).then((reply) => {
      if (this.voiceWait !== wait) return;
      this.voiceBusy = false;
      this.applyVoice(reply && reply.ok ? reply : { ok: false });
    }, () => {
      if (this.voiceWait !== wait) return;
      this.voiceBusy = false;
      this.applyVoice({ ok: false });
    });
    return true;
  },
  applyVoice(heard) {
    const draft = heard.ok ? interpretVoiceEvent(heard.transcript, this.view?.header) : null;
    if (!heard.ok) this.voiceNote = "voiceUnread";
    else if (!draft?.ok) this.voiceNote = "voiceUnmatched";
    else {
      this.voiceDraft = draft;
      this.choice = "VOICE_CARD";
      this.voiceNote = null;
    }
    this.paint();
  },
  voiceBytes(path) {
    try { return asVoiceBytes(readFileSync({ path })); } catch { return null; }
  },
  askPhone(bytes) {
    const message = voiceTranscriptRequest(this.matchId, bytes);
    if (!message) return Promise.resolve({ ok: false, reason: "message" });
    const app = typeof globalThis.getApp === "function" ? globalThis.getApp() : null;
    if (!app) return Promise.resolve({ ok: false, reason: "transport" });
    const visit = nextLinkVisit(app);
    console.log("FORREF_VOICE phone=ask bytes=" + bytes.length);
    let pending;
    try {
      pending = requestWithLinkRecovery({
        app, plugin: appPlugin, visit, message, timeout: message.timeout,
        isCurrent: () => app.globalData?.linkVisit === visit,
      });
    } catch {
      retireLinkVisit(app, visit);
      return Promise.resolve({ ok: false, reason: "transport" });
    }
    const finish = (reply) => {
      retireLinkVisit(app, visit);
      const heard = voiceTranscriptReply(reply);
      console.log("FORREF_VOICE phone=" + (heard ? "transcript" : "unread"));
      return heard || { ok: false, reason: "speech" };
    };
    return pending.then(finish, () => finish(null));
  },
  moveSheet(delta) {
    if (!this.carousel) return false;
    const next = Math.min(2, Math.max(0, this.sheet + delta));
    if (next !== this.sheet) {
      this.sheet = next;
      this.paint();
    }
    return true;
  },
  showSheet(index) {
    if (!this.carousel || this.sheet === index) return;
    this.sheet = index;
    this.paint();
  },
  leaveMatch() {
    this.release();
    // Other entry points (including Provision) still own a real back stack.
    if (this.fromList) {
      try { return replace({ url: "page/gt/match-entry/index.page", params: '{"list":true}' }); }
      catch { /* The parent is Home if Zepp cannot reopen the list. */ }
    }
    back();
  },
  open(selection) {
    this.choice = null;
    this.review = null;
    this.event = null;
    const opening = this.opening = {};
    let preview = selection;
    const current = () => this.opening === opening;
    const present = (view, archived) => {
      const loaded = view.ok ? view : archived;
      // A stale row cannot route a tap to another configuration or issuer.
      if (preview?.documentHash && loaded?.ok && (
        preview.documentHash !== loaded.binding.documentHash || preview.watchId !== loaded.binding.watchId ||
        preview.phoneInstallationId !== loaded.phoneInstallationId || preview.homeName !== loaded.header.homeName ||
        preview.awayName !== loaded.header.awayName || preview.halfDurationMs !== loaded.header.halfDurationMs ||
        preview.assignmentHash !== loaded.header.contentHash)) {
        storeIndexRow(fs, indexRow(loaded.binding.watchId, this.matchId, {
          header: loaded.header, document: loaded.binding, phoneInstallationId: loaded.phoneInstallationId,
        }));
        view = { ok: false, reason: "stale-index" };
        archived = null;
      }
      dismissLoading(this);
      this.archived = archived;
      this.view = view;
      if (this.hiddenWarm && view.ok && view.current.clock.phase === "READY") {
        this.choice = "WARMUP";
        this.warm = this.hiddenWarm;
        if (this.warm.started != null) this.warm.sensors.start();
      }
      this.hiddenWarm = null;
      // Reuse the already verified display metadata only on the originating
      // tap and only after checking the exact configuration above.
      this.presentation = null;
      if (view.ok || archived?.ok) {
        const hash = loaded.header.contentHash;
        const kit = preview?.presentation;
        this.presentation = preview?.documentHash && (kit === null ||
          (kit?.matchId === this.matchId && kit.assignmentHash === hash))
          ? kit : readMatchPresentation(fs, this.matchId, hash);
      }
      screenMark("match-rehearsal.presentation");
      if (view.ok) this.updatePeriodAlert(view.current, Date.now(), false);
      this.paint();
      console.log(view.ok || archived?.ok ? "FORREF_OPEN detail-ready" : "FORREF_OPEN detail-blocked");
      screenMark(view.ok || archived?.ok ? "match-rehearsal.ready" : "match-rehearsal.blocked");
    };
    const failed = () => {
      if (!current()) return;
      // Invalidate every partial action. Retry re-verifies the same match.
      this.release();
      clear();
      screenMark("match-rehearsal.open-error");
      const leave = this.exit = () => {
        if (this.exit === leave) this.leaveMatch();
      };
      stack(this.metrics, t("rehearsalTitle"), [
        { label: t("rehearsalUnavailable"), fitText: true, color: TEXT_WARNING },
        { label: t("matchRetry"), action: () => { if (this.exit === leave) this.open(preview); } },
        { label: t("back"), action: leave },
      ]);
    };
    const ready = (view, archived) => {
      if (!current()) return;
      try {
        present(view, archived);
        this.opening = null;
      } catch { failed(); }
    };
    const read = (archived, publish) => {
      if (!current()) return;
      try { readInSlices(rehearsal.display(this.matchId, archived), current, publish, failed); }
      catch { failed(); }
    };
    try {
      clear();
      if (!preview) preview = takeSelection(this.matchId);
      if (preview?.unstarted && documents.hasRecent(this.matchId)) {
        const view = rehearsal.preGame(this.matchId);
        if (view.reason !== "defer" && view.reason !== "archived") {
          if (view.ok) screenMark("match-rehearsal.pregame");
          return ready(view, null);
        }
      }
      paintLoading(this, this.metrics, false);
      this.exit = () => { if (current()) this.leaveMatch(); };
      screenMark("match-rehearsal.preview");
      afterPaint(() => read(false, view => {
        if (view.reason === "archived") read(true, archived => ready(view, archived));
        else ready(view, null);
      }));
    } catch { failed(); }
  },
  commit(expected, action, team, discipline, details) {
    if (expected !== this.view) return;
    this.choice = null;
    this.event = null;
    const outcome = rehearsal.perform(this.matchId, expected, action, Date.now(), team, discipline, details);
    this.view = outcome.ok ? outcome : rehearsal.load(this.matchId);
    if (action === "OBSERVATION") this.choice = "PRE";
    if (outcome.ok) {
      if (!["GOAL", "DISCIPLINE", "SUBSTITUTION", "OBSERVATION", "SELECT_KICKOFF", "CHANGE_KICKOFF"].includes(action)) {
        this.updatePeriodAlert(outcome.current, Date.now(), false);
      }
      if (["START_GAME", "END_FIRST_HALF", "END_FIRST_HALF_AT_LIMIT", "START_SECOND_HALF",
        "FULL_TIME", "FULL_TIME_AT_LIMIT", "START_EXTRA_TIME"].includes(action)) this.sheet = 1;
      if (["GOAL", "DISCIPLINE", "SUBSTITUTION", "OBSERVATION"].includes(action)) {
        activityPulse("recorded");
        this.sheet = 1;
        if (action === "SUBSTITUTION") {
          this.choice = "TEAM_EVENT";
          this.event = { team, kind: "sub", mode: "summary" };
        }
      } else if (["START_GAME", "START_SECOND_HALF", "START_EXTRA_TIME", "RESUME", "RESUME_GAME",
        "PAUSE", "SUSPEND_GAME"].includes(action)) {
        activityPulse("interval");
      } else if (["END_FIRST_HALF", "END_FIRST_HALF_AT_LIMIT", "FULL_TIME", "FULL_TIME_AT_LIMIT",
        "FINISH", "EMERGENCY_FINISH"].includes(action)) activityPulse("complete");
    }
    if (!outcome.ok && (action === "FINISH" || action === "FULL_TIME" || action === "FULL_TIME_AT_LIMIT")) {
      this.choice = action === "FINISH" ? "FINISH_UNKNOWN" : "PERIOD_UNKNOWN";
    }
    this.paint(outcome.ok ? null : "rehearsalNotRecorded");
  },
  updatePeriodAlert(current, now, audible) {
    const stage = rehearsalClockStage(current, now);
    const period = rehearsalPeriod(current);
    if (!audible) schedulePeriod(this.matchId, period, current.clock, stage, now);
    if (stage !== "added" && stage !== "limit") return;
    const mark = period + ":" + stage;
    if (!this.timeAlerts.has(mark)) {
      if (stage === "added") notifyPeriod(this.matchId, period, now, audible);
      else if (audible) activityPulse("period");
    }
    this.timeAlerts.add(mark);
    if (stage === "limit") this.timeAlerts.add(rehearsalPeriod(current) + ":added");
  },
  watchActive(shown, active, warning, update) {
    const { current, seq } = shown;
    if (current.finished || !rehearsalRunning(current)) return;
    const signature = rehearsalActions(current, Date.now(), seq).join("|");
    const deadline = periodDeadline(current.clock);
    // Align the foreground cue with the actual millisecond boundary even
    // when the 500 ms UI refresh started partway through a second.
    const align = now => {
      const remaining = deadline - now;
      if (remaining > 0 && remaining <= 1500 && this.periodTimer == null && typeof setTimeout === "function") {
        this.periodTimer = setTimeout(() => {
          if (!active()) return;
          this.periodTimer = null;
          this.updatePeriodAlert(current, Date.now(), true);
        }, remaining);
      }
    };
    align(Date.now());
    this.tick = setInterval(() => {
      if (!active()) return;
      const now = Date.now();
      this.updatePeriodAlert(current, now, true);
      align(now);
      if (signature !== rehearsalActions(current, now, seq).join("|")) this.paint(warning);
      else if (update) update(now);
    }, 500);
  },
  async syncFinished(remove) {
    if (this.returnJob) return;
    const app = typeof getApp === "function" ? getApp() : null;
    if (!app) return this.paint(remove ? "rehearsalRemovalUnconfirmed" : "matchDisconnected");
    const visit = nextLinkVisit(app);
    const job = this.returnJob = { app, visit };
    const isCurrent = () => this.returnJob === job && appGlobalData(app)?.linkVisit === visit;
    let issue = "matchDisconnected";
    const options = {
      fs, documents, association: currentPeer, allocate: newProvisionRequestId, isCurrent,
      request: async (message) => {
        const answer = await requestWithLinkRecovery({
          app, plugin: appPlugin, visit, message, timeout: PROVISION_PAGE_TIMEOUT_MS,
          isCurrent: () => {
            const current = currentPeer();
            return isCurrent() && current?.associationId === message.params.associationId &&
              current.phoneInstallationId === message.params.phoneInstallationId &&
              current.watchInstallationId === message.params.watchInstallationId;
          },
        });
        // A claimed receipt still has to pass all scope, head and count checks.
        if (answer?.disposition === "received" || answer?.disposition === "duplicate") issue = "matchUncertain";
        else if (answer) issue = "trainTransferInterrupted";
        return answer;
      },
    };
    this.choice = remove ? null : "MATCH_SYNC";
    this.paint();
    let ok = false;
    try {
      if (remove) {
        const { receipt } = readRehearsalReceipt(fs, this.matchId);
        if (receipt) ok = await removeRehearsalFromWatch({ ...options, receipt });
      } else {
        const info = rehearsal.exportFinished(this.matchId);
        const confirmWarmup = appGlobalData(app)?.matchWarmup?.sync;
        if (info && typeof confirmWarmup === "function") ok = await exchangeRehearsal({ ...options, info, confirmWarmup });
        else issue = "matchUncertain";
      }
    } catch { /* Reopening retries using local evidence and the phone replica. */ }
    if (this.returnJob !== job) return;
    this.returnJob = null;
    retireLinkVisit(app, visit);
    this.paint(ok ? null : remove ? "rehearsalRemovalUnconfirmed" : issue);
  },
  visualHeader(header) {
    // Do not mutate the replay header or carry kits across assignments.
    const presentation = this.presentation;
    return presentation && presentation.assignmentHash === header.contentHash ? { ...header, presentation } : header;
  },
  paintReceipt(receipt, warning, exit) {
    const rows = [];
    const identity = readDurableInstallation(fs);
    const stored = documents.read(receipt.watchInstallationId, receipt.matchId);
    const verifiedScope = identity.ok && identity.id === receipt.watchInstallationId &&
      stored.status === "read" && stored.document.documentHash === receipt.documentHash &&
      stored.phoneInstallationId === receipt.phoneInstallationId;
    const active = () => this.exit === exit && !this.returnJob;
    const button = (key, action, name, fill) => rows.push({
      label: t(key), action: () => { if (active()) action(); }, name, fill,
    });
    if (verifiedScope) {
      rows.push({ label: sides(this.visualHeader(stored.header)).join(" – "), fitText: true });
      const archived = this.archived?.ok && this.archived.key === receipt.head &&
        this.archived.seq === receipt.count && this.archived.binding.documentHash === receipt.documentHash
        ? this.archived : rehearsal.inspectArchived(receipt.matchId);
      if (archived.ok) this.archived = archived;
      if (archived.ok && archived.current.clock.phase === "FULL_TIME" && !warning &&
          !this.choice && !this.returnJob) {
        return paintFinalMatch(this.metrics, this.visualHeader(archived.header), archived.current, {
          events: () => { if (active()) this.openMatchEvents(); },
          sync: () => { if (active()) { this.choice = "MATCH_SYNC"; this.paint(); } },
        });
      }
      if (archived.ok && archived.current.clock.phase === "ABANDONED") {
        rows.push({ label: line(archived.current), color: TEXT_WARNING, fitText: true });
      }
    }
    const removed = identity.ok && identity.id === receipt.watchInstallationId && stored.status === "absent";
    rows.push({ label: t(removed ? "rehearsalRemoved" : verifiedScope ? "rehearsalSynchronized" : "rehearsalUnavailable"), fitText: true });
    if (warning) rows.push({ label: t(warning), fitText: true, color: TEXT_WARNING });
    if (this.returnJob) rows.push({ label: t("rehearsalRemoving"), fitText: true });
    else if (verifiedScope && this.choice === "REMOVE") {
      rows.push({ label: t("rehearsalRemoveConfirm"), fitText: true });
      button("rehearsalRemove", () => this.syncFinished(true), "rehearsal-confirm-remove", "red");
    } else if (verifiedScope) {
      button("rehearsalRemove", () => { this.choice = "REMOVE"; this.paint(); }, "rehearsal-remove");
    }
    rows.push({ label: this.choice === "REMOVE" ? cancelLabel() : t("back"), action: exit });
    stack(this.metrics, this.attachCondition(rows, t("rehearsalTitle")), rows);
    if (this.conditionNode) this.startCondition();
  },
  teamEvent(event) {
    // Keep the originating carousel page until the event actually commits.
    this.event = event;
    this.choice = event ? "TEAM_EVENT" : null;
    this.paint();
  },
  openMatchEvents() {
    // A read-only sheet can reuse the current visit. Writes, sync and removal
    // always re-open the persisted journal and check the exact frontier.
    const match = this.view?.ok ? this.view : this.archived;
    if (!match?.ok) return;
    this.review = { match, category: null };
    this.choice = "MATCH_EVENTS";
    this.paint();
  },
  paintControls(shown, actions, warning, active) {
    const current = shown.current;
    const showStatus = current.clock.phase.includes("PAUSED") || current.clock.phase.includes("SUSPENDED") ||
      rehearsalClockStage(current, Date.now()) === "unverified";
    const controls = controlOrder.filter(key => actions.includes(key)).map(key => ({
      label: actionLabel(current, key), action: () => {
        if (!active()) return;
        if (confirmActions[key]) {
          this.choice = key;
          this.paint();
        } else this.commit(shown, key);
      },
    }));
    paintControls(this.metrics, warning ? t(warning) : showStatus ? line(current) : null, controls);
    matchDots(this.metrics, 0, index => { if (active()) this.showSheet(index); });
    this.watchActive(shown, active, warning);
  },
  paint(warning) {
    cancelTrainingPress();
    this.stopTick();
    this.carousel = false;
    clear();
    const shown = this.view;
    const choice = this.choice;
    const rows = [];
    const active = () => this.exit === exit;
    const exit = this.exit = () => {
      if (!active()) return;
      if (choice === "MATCH_EVENTS") {
        if (this.review.category) this.review.category = null;
        else { this.review = null; this.choice = null; }
        this.paint();
        return;
      }
      if (this.returnJob) return;
      if (choice === "REMOVE" && this.removeFromSync) {
        this.removeFromSync = false;
        this.choice = "MATCH_SYNC";
        return this.paint();
      }
      if (choice === "TEAM_EVENT") return this.teamEvent(previousEvent(this.event));
      if (choice === "INCIDENTS") {
        this.incident = previousIncident(this.incident);
        if (!this.incident) this.choice = "PRE";
        return this.paint();
      }
      if (choice === "WARMUP") {
        if (this.warm.mode === "end") this.warm.mode = "active";
        else if (this.warm.mode === "active") this.warm.mode = "end";
        else if (this.warm.details && this.warm.mode === "preview") this.warm.details = false;
        else {
          this.warm.sensors.stop();
          this.warm = null;
          this.choice = "PRE";
        }
        return this.paint();
      }
      if (choice === "TOSS") { this.choice = "PRE"; return this.paint(); }
      if (choice === "PRE") { return this.leaveMatch(); }
      if (!choice && shown?.ok && shown.current.clock.phase === "READY" && shown.current.kickoffTeamId) {
        this.choice = "TOSS";
        return this.paint();
      }
      if (this.listening) {
        this.cancelVoice(true);
        return;
      }
      if (this.voiceNote && !choice) {
        this.voiceWait = 0;
        this.voiceBusy = false;
        this.voiceNote = null;
        this.paint();
        return;
      }
      if (choice) {
        this.choice = null;
        this.voiceDraft = null;
        this.paint();
      }
      else { this.leaveMatch(); }
    };
    if (choice === "MATCH_EVENTS") {
      const match = this.review.match;
      const snapshot = match?.ok ? { ...match, header: this.visualHeader(match.header) } : match;
      return paintMatchEvents(this.metrics, snapshot, this.review.category, (category) => {
        if (!active()) return;
        this.review.category = category;
        this.paint();
      });
    }
    if (choice === "FINISH_UNKNOWN" || choice === "PERIOD_UNKNOWN") {
      return paintMatchStatus(this.metrics, choice === "FINISH_UNKNOWN", () => { if (active()) this.open(); });
    }
    if (choice === "MATCH_SYNC") {
      const { receipt, status } = readRehearsalReceipt(fs, this.matchId);
      const uncertain = warning === "matchUncertain" || status === "uncertain";
      const verified = receipt && rehearsal.inspectArchived(this.matchId).ok;
      if (receipt && !verified) return this.paintReceipt(receipt, warning, exit);
      return paintMatchSync(this.metrics, {
        message: t(verified ? "matchReceived" : this.returnJob ? "matchSending" :
          uncertain ? "matchUncertain" : warning || "matchReadySync"),
        detail: t(verified ? "matchOnPhone" : this.returnJob ? "matchWait" : uncertain ? "trainConfirmationPending" : "matchOnWatch"),
        action: t(verified ? "back" : this.returnJob ? "matchSendingLabel" : uncertain ? "matchCheck" : warning ? "matchRetry" : "matchSyncNow"),
        invoke: this.returnJob ? null : () => {
          if (!active()) return;
          if (verified) { this.choice = null; this.paint(); }
          else this.syncFinished(false);
        },
        remove: verified && !this.returnJob ? () => {
          if (!active()) return;
          this.removeFromSync = true;
          this.choice = "REMOVE";
          this.paint();
        } : null,
      });
    }
    // The local receipt outlives removal, including a partially removed
    // rehearsal whose action chain can no longer be replayed.
    if (shown?.reason !== "stale-index" && (!shown?.ok || shown.current.finished)) {
      const { receipt } = readRehearsalReceipt(fs, this.matchId);
      if (receipt) return this.paintReceipt(receipt, warning, exit);
    }
    if (!shown?.ok) {
      return stack(this.metrics, t("rehearsalTitle"), [
        { label: t("rehearsalUnavailable"), color: TEXT_WARNING, fitText: true },
        { label: t("back"), action: exit },
      ]);
    }

    const { current } = shown;
    const header = this.visualHeader(shown.header);
    followRehearsal(this, shown);
    const actions = rehearsalActions(current, Date.now(), shown.seq);
    const halfTime = current.clock.phase === "HALF_TIME";
    const preGame = current.clock.phase === "READY" && (!current.kickoffTeamId || choice === "PRE");
    const guarded = (act) => (...args) => { if (active()) act(...args); };
    const choose = (next) => { this.choice = next; this.paint(); };
    if (["END_FIRST_HALF", "FULL_TIME", "END_FIRST_HALF_AT_LIMIT", "FULL_TIME_AT_LIMIT", "FINISH"].includes(choice)) {
      // The clock may have reached the stoppage limit while awaiting a tap.
      if (!actions.includes(choice)) return choose(null);
      paintMatchConfirmation(this.metrics, guarded(() => this.commit(shown, choice)), exit);
      this.watchActive(shown, active, warning);
      return;
    }
    if (choice === "TOSS") {
      return paintCoinToss(this.metrics, header, [header.homeTeamId, header.awayTeamId].map(team => guarded(() => {
        if (team === current.kickoffTeamId) return choose(null);
        this.commit(shown, current.kickoffTeamId ? "CHANGE_KICKOFF" : "SELECT_KICKOFF", team);
      })));
    }
    if (choice === "INCIDENTS") {
      return paintIncident(this.metrics, header, this.incident,
        guarded(draft => { this.incident = draft; this.paint(); }),
        guarded((team, observation) => this.commit(shown, "OBSERVATION", team, undefined, { observation })));
    }
    if (choice === "WARMUP") {
      const job = paintWarmup(this.metrics, this.warm, active, () => this.paint(), guarded(() => {
        this.warm.sensors.stop();
        this.warm = null;
        choose("PRE");
      }));
      if (active() && this.warm.mode === "active" && this.warm.started != null) this.tick = job;
      return;
    }
    if (choice === "TEAM_EVENT") {
      if (!actions.includes("GOAL") && !actions.includes("DISCIPLINE")) return this.teamEvent(null);
      paintEvent(this.metrics, header, current, this.event, actions, active,
        guarded(event => this.teamEvent(event)), guarded((...args) => this.commit(shown, ...args)));
      this.watchActive(shown, active, warning);
      return;
    }
    if ((!choice || choice === "PRE") && !this.listening && !this.voiceNote && !this.returnJob) {
      if (preGame) {
        return paintPreMatch(this.metrics, header, {
          incident: guarded(() => { this.incident = {}; choose("INCIDENTS"); }),
          warmup: guarded(() => {
            const warmup = { matchId: this.matchId, phoneInstallationId: shown.phoneInstallationId,
              watchInstallationId: shown.binding.watchId };
            const saved = appGlobalData()?.matchWarmup?.read(this.matchId, warmup);
            if (!saved) return this.paint("trainUnreadable");
            if (saved.plan) {
              return push({ url: "page/gt/train-warm/index.page",
                params: JSON.stringify({ planId: saved.plan.planId, warmup }) });
            }
            this.warm = newWarmup();
            choose("WARMUP");
          }),
          kickoff: guarded(() => choose("TOSS")),
        }, warning);
      }
      if (current.clock.phase === "READY") {
        return paintStartMatch(this.metrics, header, current,
          actions.includes("START_GAME") ? guarded(() => this.commit(shown, "START_GAME")) : null, warning);
      }
      if (halfTime && actions.includes("START_SECOND_HALF")) {
        const face = () => rehearsalBreakFace(current, Date.now());
        const node = paintHalfTime(this.metrics, face() || t("timeUnverified"), {
          start: guarded(() => this.commit(shown, "START_SECOND_HALF")),
          events: guarded(() => this.openMatchEvents()),
          summary: result(header, current),
          extraTime: current.extraTime,
          warning,
        });
        if (current.extraTime || face() !== "00:00") this.tick = setInterval(() => {
          if (!active()) return;
          const next = face();
          setWidgetText(node, next || t("timeUnverified"));
          if (!current.extraTime && next === "00:00") this.stopTick();
        }, 500);
        return;
      }
      if (current.clock.phase === "FULL_TIME") {
        if (current.finished) {
          return paintFinalMatch(this.metrics, header, current, {
            events: guarded(() => this.openMatchEvents()), sync: guarded(() => choose("MATCH_SYNC")), warning,
          });
        }
        if (actions.includes("FINISH")) return paintMatchDecision(this.metrics, header, current, {
          finish: guarded(() => choose("FINISH")),
          startExtra: actions.includes("START_EXTRA_TIME") ? guarded(() => this.commit(shown, "START_EXTRA_TIME")) : null,
          warning,
        });
      }
      const stage = rehearsalClockStage(current, Date.now());
      if (this.sheet === 0 && !current.finished && !halfTime && !["limit", "unverified"].includes(stage)) {
        this.carousel = true;
        return this.paintControls(shown, actions, warning, active);
      }
      if (this.sheet === 2 && !current.finished && !halfTime && !["limit", "unverified"].includes(stage)) {
        this.carousel = true;
        paintCautions(this.metrics, header, current, {
          select: actions.includes("DISCIPLINE") || actions.includes("GOAL") ?
            [header.homeTeamId, header.awayTeamId].map((team) => guarded(() => this.teamEvent({ team }))) : [],
          swipeTo: guarded((index) => this.showSheet(index)),
        });
        this.watchActive(shown, active, warning);
        return;
      }
      if (this.sheet === 1 && current.clock.phase !== "ABANDONED" && !preGame &&
          !["unverified", "limit"].includes(stage)) {
        this.carousel = true;
        const face = () => rehearsalDisplay(current, Date.now(), appGlobalData()?.preferences) || t("timeUnverified");
        const canRecord = actions.includes("GOAL") || actions.includes("DISCIPLINE");
        const nodes = paintMatchRun(this.metrics, header, current, {
          phase: t(phaseKey(current)), face: face(), condition: pulseTelemetry(), warning,
          select: canRecord ? [header.homeTeamId, header.awayTeamId].map((team) =>
            guarded(() => this.teamEvent({ team }))) : [],
          swipeTo: guarded((index) => this.showSheet(index)),
        });
        this.metricsTick = setInterval(() => { if (active()) nodes.metrics(pulseTelemetry()); }, 1000);
        this.watchActive(shown, active, warning, () => {
          const next = liveDigits(face());
          if (nodes.mark !== next.mark || !setWidgetText(nodes.clock, next.digits)) this.paint(warning);
        });
        return;
      }
    }
    let title = t(preGame ? "preGame" : halfTime ? "halfTime" : "liveMatch");
    const button = (label, action, name, fill) => rows.push({
      label, name, fill, action: () => { if (active()) action(); },
    });
    if (this.listening) {
      title = t("voiceListening");
      rows.push({ label: t("voiceSpeak"), fitText: true });
    } else if (choice === "VOICE_CARD" && this.voiceDraft) {
      const draft = this.voiceDraft;
      title = t("voiceTitle");
      const teamName = sides(header)[draft.teamId === header.homeTeamId ? 0 : 1];
      const person = draft.participantId ? "#" + draft.shirt + " " + (draft.name || "") : t("unlistedPlayer") + " · #" + draft.shirt;
      rows.push({ label: t(draft.sanction === YELLOW ? "yellowCard" : "redCard"), fitText: true });
      rows.push({ label: teamName, fitText: true });
      rows.push({ label: person.trim(), fitText: true });
      rows.push({ label: t(draft.code), fitText: true });
      button(t("voiceConfirm"), () => {
        const ready = this.voiceDraft;
        this.voiceDraft = null;
        this.commit(shown, "DISCIPLINE", ready.teamId, {
          sanction: ready.sanction, kind: ready.kind, participantId: ready.participantId,
          code: ready.code, catalogueVersion: REHEARSAL_LAW12_VERSION,
        }, ready.kind === "PARTICIPANT" ? { shirtNumber: ready.shirt } : {});
      }, "rehearsal-voice-confirm", "primary");
    } else if (this.voiceNote) {
      title = t("voiceTitle");
      rows.push({ label: t(this.voiceNote), color: TEXT_WARNING, fitText: true });
    } else if (choice) {
      rows.push({ label: t(choice === "EMERGENCY_FINISH" ? "emergencyConfirm" : "confirmStep") +
        (choice === "EMERGENCY_FINISH" ? "" : " " + actionLabel(current, choice)), fitText: true });
      button(actionLabel(current, choice), () => this.commit(shown, choice), "rehearsal-confirm-" + choice, "red");
    } else {
      rows.push({ label: result(header, current), fitText: true });
      rows.push({ label: line(current), fitText: true });
      if (warning) rows.push({ label: t(warning), color: TEXT_WARNING, fitText: true });
      if (current.finished) {
        if (this.returnJob) rows.push({ label: t("rehearsalSending"), fitText: true });
        else button(t("rehearsalSync"), () => this.syncFinished(false), "rehearsal-sync", "primary");
      } else {
        for (const action of ["END_FIRST_HALF_AT_LIMIT", "FULL_TIME_AT_LIMIT", "EMERGENCY_FINISH"]) {
          if (actions.includes(action)) button(actionLabel(current, action), () => choose(action), "rehearsal-clock-" + action, "caution");
        }
      }
    }
    button(choice ? cancelLabel() : t("back"), exit, "rehearsal-back");
    stack(this.metrics, this.attachCondition(rows, title), rows);
    this.watchActive(shown, active, warning);
    if (this.conditionNode) this.startCondition();
  },
});
