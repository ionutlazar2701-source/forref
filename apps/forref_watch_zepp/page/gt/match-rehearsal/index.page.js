import { deviceNow } from "../../../utils/clock_device";
import { paintLoading, dismissLoading } from "../../../utils/navigation_loading";
import { screenMark } from "../../../utils/screen_trace";
import { readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "@zos/fs";
import { onKey, onGesture, KEY_BACK, KEY_EVENT_CLICK, KEY_EVENT_LONG_PRESS, GESTURE_LEFT, GESTURE_RIGHT } from "@zos/interaction";
import { back } from "@zos/router";
import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { activityPulse } from "../../../utils/activity_haptic";
import { afterPaint, readInSlices } from "../../../utils/screen_yield";
import { clear, logDevice, scrollList, setWidgetText, stack } from "../../../utils/chrome";
import { createDeviceAssociation } from "../../../utils/device_association";
import { nextLinkVisit, requestWithLinkRecovery, retireLinkVisit } from "../../../utils/device_messaging";
import { readDurableInstallation } from "../../../utils/installation_continuity";
import { indexRow, storeIndexRow } from "../../../utils/match_index";
import { takeSelection } from "../../../utils/match_list_view";
import { createMatchRehearsal, rehearsalActions, rehearsalBreakFace, rehearsalClockStage, rehearsalFace, rehearsalRunning } from "../../../utils/match_rehearsal";
import { formatTelemetryLine, gpsStatusKey, hrStatusKey, noteClockCommit, pulseTelemetry } from "../../../utils/telemetry";
import { newProvisionRequestId, PROVISION_PAGE_TIMEOUT_MS } from "../../../utils/provision_request";
import { createReceivedMatchDocuments } from "../../../utils/received_match_documents";
import { exchangeRehearsal, readRehearsalReceipt, removeRehearsalFromWatch } from "../../../utils/rehearsal_archive";
import {
  liveDigits, paintControls, paintIncident, paintReason, paintRoster, paintWarmup, paintCautions, paintCoinToss, paintFinalMatch, paintHalfTime, paintMatchDecision, paintMatchEvents,
  paintMatchRun, paintMatchSelector, paintMatchSync, paintPreMatch, paintStartMatch,
} from "../../../utils/rehearsal_master_surface";
import { matchDots, result, sides } from "../../../utils/master_watch";
import { readMatchPresentation } from "../../../utils/match_presentation";
import { disciplineReasons, PARTICIPANT, RED, REHEARSAL_LAW12_VERSION, TEAM_OFFICIAL, teamParticipants, YELLOW } from "../../../utils/rehearsal_discipline";
import { localeChoice, t } from "../../../utils/text";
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
  START_GAME: "startGame", PAUSE: "pause", RESUME: "resume",
  END_FIRST_HALF: "endFirst", START_SECOND_HALF: "startSecond", FULL_TIME: "fullTime", FINISH: "finish",
  EMERGENCY_FINISH: "emergencyEnd", END_FIRST_HALF_AT_LIMIT: "endFirst", FULL_TIME_AT_LIMIT: "fullTime",
  SUSPEND_GAME: "suspendGame", RESUME_GAME: "resumeGame",
};
const confirmActions = { START_GAME: true, EMERGENCY_FINISH: true, END_FIRST_HALF_AT_LIMIT: true, FULL_TIME_AT_LIMIT: true, END_FIRST_HALF: true, FULL_TIME: true, FINISH: true, SUSPEND_GAME: true };
const controlOrder = ["START_GAME", "PAUSE", "RESUME", "END_FIRST_HALF", "START_SECOND_HALF", "FULL_TIME", "SUSPEND_GAME", "RESUME_GAME", "FINISH", "END_FIRST_HALF_AT_LIMIT", "FULL_TIME_AT_LIMIT", "EMERGENCY_FINISH"];
const phases = {
  READY: "clockReady", FIRST_HALF_RUNNING: "period1", FIRST_HALF_PAUSED: "paused",
  FIRST_HALF_SUSPENDED: "matchSuspended", HALF_TIME: "halfTime", SECOND_HALF_RUNNING: "period2",
  SECOND_HALF_PAUSED: "paused", SECOND_HALF_SUSPENDED: "matchSuspended", FULL_TIME: "fullTimeState",
};

function line(current, now) {
  const stage = rehearsalClockStage(current, now);
  const phase = t(current.clock.phase === "ABANDONED" ? "emergencyEnded" : current.finished ? "rehearsalComplete" :
    stage === "limit" ? "addedTimeLimit" : phases[current.clock.phase]);
  return phase + " · " + (rehearsalFace(current, now) || t("timeUnverified"));
}

function warmupFace(ms) {
  const seconds = Math.floor(ms / 1000);
  return String(Math.floor(seconds / 60)).padStart(2, "0") + ":" + String(seconds % 60).padStart(2, "0");
}

function cancelLabel() {
  return localeChoice().lang === "ro-RO" ? "ANULEAZĂ" : "CANCEL";
}

function cardLabel(sanction) {
  return t(sanction === YELLOW ? "yellowCard" : "redCard");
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
  noteClockCommit({ phase: clock.phase, trust: clock.trust, appliedIntentIds: ids }, "", { boot });
  if (clock.phase !== "READY") page.conditionBooted = true;
}

function participantLabel(participant) {
  const shirt = participant.shirtNumber == null ? "" : "#" + participant.shirtNumber;
  return [shirt, participant.name].filter(Boolean).join(" ");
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
    screenMark("match-rehearsal.init");
    try { this.matchId = (typeof params === "string" ? JSON.parse(params) : params)?.matchId; } catch { this.matchId = null; }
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
    // Bip 6 treats swipe-left as Back. Consume both horizontal swipes only
    // while the live carousel is showing, so the rest of the app keeps Back.
    onGesture({ callback: (event) => {
      if (event === GESTURE_LEFT && this.choice && this.exit) {
        this.exit();
        return true;
      }
      if (!this.carousel) return false;
      if (event === GESTURE_LEFT) return this.moveSheet(1);
      if (event === GESTURE_RIGHT) return this.moveSheet(-1);
      return false;
    } });
    this.open();
  },
  onShow() {
    if (this.metrics && !this.opening && !this.view) this.open();
    else if (this.view?.ok && !this.choice && this.tick != null) {
      // Some Zepp wake paths retain the page but suspend its interval.
      const now = deviceNow();
      if (now != null) this.updatePeriodAlert(this.view.current, now, false);
      this.paint(null, now);
    }
  },
  onHide() { this.release(); },
  onDestroy() { this.release(); },
  release() {
    dismissLoading(this);
    this.opening = null;
    this.archived = null;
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
    this.warmupStarted = null;
    this.warmupElapsed = 0;
  },
  stopTick() {
    if (this.tick != null) clearInterval(this.tick);
    if (this.conditionTick != null) clearTimeout(this.conditionTick);
    this.tick = null;
    this.conditionTick = null;
    this.conditionNode = null;
    this.conditionText = null;
  },
  // Nine rows fit the Bip 6 stack. A tenth row removes every control, so a
  // full screen replaces the practice notice, or the title when that notice
  // is absent. Score, clock and actions stay on their own rows.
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
    // The practice notice yields its slot. Score, clock and actions stay put.
    const notice = rows.find((row) => !row.action && row.label === t("rehearsalOnly"));
    if (notice) {
      notice.label = line;
      notice.onText = ownRow.onText;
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
    return rehearsalActions(this.view.current, deviceNow(), this.view.seq).includes("DISCIPLINE");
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
  open() {
    this.choice = null;
    this.review = null;
    this.event = null;
    this.warmupStarted = null;
    this.warmupElapsed = 0;
    const opening = this.opening = {};
    clear();
    const preview = takeSelection(this.matchId);
    const current = () => this.opening === opening;
    const ready = (view, archived) => {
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
      this.opening = null;
      this.archived = archived;
      this.view = view;
      // Reuse the already verified display metadata only on the originating
      // tap and only after checking the exact configuration above.
      this.presentation = null;
      if (view.ok) {
        const kit = preview?.presentation;
        this.presentation = preview?.documentHash && (kit === null ||
          (kit?.matchId === this.matchId && kit.assignmentHash === view.header.contentHash))
          ? kit : readMatchPresentation(fs, this.matchId, view.header.contentHash);
      }
      screenMark("match-rehearsal.presentation");
      const now = deviceNow();
      if (view.ok && now != null) this.updatePeriodAlert(view.current, now, false);
      this.paint(null, now);
      screenMark(view.ok || archived?.ok ? "match-rehearsal.ready" : "match-rehearsal.blocked");
    };
    if (preview?.unstarted && documents.hasRecent(this.matchId)) {
      const view = rehearsal.preGame(this.matchId);
      if (view.reason !== "defer" && view.reason !== "archived") {
        if (view.ok) screenMark("match-rehearsal.pregame");
        return ready(view, null);
      }
    }
    paintLoading(this, this.metrics, false);
    this.exit = () => { this.release(); back(); };
    screenMark("match-rehearsal.preview");
    afterPaint(() => {
      if (!current()) return;
      readInSlices(rehearsal.display(this.matchId), current, (view) => {
        if (view.reason === "archived") {
          readInSlices(rehearsal.display(this.matchId, true), current, (archived) => ready(view, archived));
        } else ready(view, null);
      });
    });
  },
  commit(expected, action, team, discipline) {
    if (expected !== this.view) return;
    this.choice = null;
    this.event = null;
    const now = deviceNow();
    const outcome = rehearsal.perform(this.matchId, expected, action, now, team, discipline);
    this.view = outcome.ok ? outcome : rehearsal.load(this.matchId);
    if (outcome.ok) {
      this.updatePeriodAlert(outcome.current, now, false);
      if (["START_GAME", "END_FIRST_HALF", "END_FIRST_HALF_AT_LIMIT", "START_SECOND_HALF",
        "FULL_TIME", "FULL_TIME_AT_LIMIT"].includes(action)) this.sheet = 1;
      if (action === "GOAL" || action === "DISCIPLINE") activityPulse("recorded");
      else if (action === "FINISH" || action === "EMERGENCY_FINISH") activityPulse("complete");
    }
    this.paint(outcome.ok ? null : "rehearsalNotRecorded");
  },
  updatePeriodAlert(current, now, audible) {
    const stage = rehearsalClockStage(current, now);
    if (stage !== "added" && stage !== "limit") return;
    const mark = current.clock.periodSlot + ":" + stage;
    if (audible && !this.timeAlerts.has(mark)) activityPulse("period");
    this.timeAlerts.add(mark);
    if (stage === "limit") this.timeAlerts.add(current.clock.periodSlot + ":added");
  },
  watchActive(shown, active, warning, actions, update) {
    const { current, seq } = shown;
    if (current.finished || !rehearsalRunning(current)) return;
    const signature = actions.join("|");
    this.tick = setInterval(() => {
      if (!active()) return;
      const now = deviceNow();
      if (now == null) return this.paint(warning, null);
      this.updatePeriodAlert(current, now, true);
      if (signature !== rehearsalActions(current, now, seq).join("|")) this.paint(warning, now);
      else if (update) update(now);
    }, 500);
  },
  watchBreak(current, active, warning, node, initial, format) {
    if (initial === "00:00") return;
    let previous = initial;
    this.tick = setInterval(() => {
      if (!active()) return;
      const now = deviceNow();
      const face = rehearsalBreakFace(current, now);
      // Rebuild controls and the correct clock font on either side of an
      // unavailable observation. Do not lose the original whistle or add time.
      if (now == null || (previous == null) !== (face == null)) return this.paint(warning, now);
      if (face !== previous && !setWidgetText(node, format(face))) return this.paint(warning, now);
      previous = face;
      if (face === "00:00") this.stopTick();
    }, 500);
  },
  async syncFinished(remove) {
    if (this.returnJob) return;
    const app = typeof globalThis.getApp === "function" ? globalThis.getApp() : null;
    if (!app) return this.paint("rehearsalReturnUnavailable");
    const visit = nextLinkVisit(app);
    const job = this.returnJob = { app, visit };
    const isCurrent = () => this.returnJob === job && app.globalData?.linkVisit === visit;
    const options = {
      fs, documents, association: currentPeer, allocate: newProvisionRequestId, isCurrent,
      request: (message) => requestWithLinkRecovery({
        app, plugin: appPlugin, visit, message, timeout: PROVISION_PAGE_TIMEOUT_MS,
        isCurrent: () => {
          const current = currentPeer();
          return isCurrent() && current?.associationId === message.params.associationId &&
            current.phoneInstallationId === message.params.phoneInstallationId &&
            current.watchInstallationId === message.params.watchInstallationId;
        },
      }),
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
        if (info) ok = await exchangeRehearsal({ ...options, info });
      }
    } catch { /* Reopening retries using local evidence and the phone replica. */ }
    if (this.returnJob !== job) return;
    this.returnJob = null;
    retireLinkVisit(app, visit);
    this.paint(ok ? null : remove ? "rehearsalRemovalUnconfirmed" : "rehearsalReturnUnavailable");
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
      rows.push({ label: stored.header.homeName + " – " + stored.header.awayName, fitText: true });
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
  paintTeamEvent(shown, rows, button) {
    const event = this.event;
    const { header } = shown;
    const teamName = event.team === header.homeTeamId ? header.homeName : header.awayName;
    rows.push({ label: event.sanction ? teamName + " · " + cardLabel(event.sanction) : teamName, fitText: true });
    const select = (kind, participantId = null) =>
      this.teamEvent({ ...event, subject: { kind, participantId } });
    button(t("unnamedOfficial"), () => select(TEAM_OFFICIAL), "rehearsal-unnamed-official");
    teamParticipants(header, event.team).filter(participantLabel).forEach((entry, i) => button(participantLabel(entry),
      () => select(PARTICIPANT, entry.participantId), "rehearsal-participant-" + i));
    button(t("unlistedPlayer"), () => select(PARTICIPANT), "rehearsal-unlisted-player");
    return t("cardRecipient");
  },
  paintCarousel(shown, rows, button, warning, lineText, halfTime, actions, breakText) {
    const { header, current } = shown;
    const sheet = this.sheet;
    if (halfTime) rows.push({ label: breakText,
      onText: (widget) => { this.breakNode = widget; } });
    if (sheet === 0) {
      if (current.clock.phase !== "READY") rows.push({ label: lineText, onText: (widget) => { this.clockNode = widget; } });
      for (const action of controlOrder) {
        if (!actions.includes(action)) continue;
        button(t(labels[action]), () => {
          if (confirmActions[action]) {
            this.choice = action;
            this.paint();
          } else this.commit(shown, action);
        }, "rehearsal-" + action, action === "SUSPEND_GAME" ? "caution" : ["START_GAME", "START_SECOND_HALF", "RESUME_GAME"].includes(action) ? "primary" : undefined);
      }
      if (halfTime) button(t("masterMatchEvents"), () => this.openMatchEvents(), "rehearsal-match-events");
      return t("masterControls");
    }
    if (sheet === 2) {
      const cards = Array.isArray(current.cards) ? current.cards : [];
      const record = actions.includes("DISCIPLINE") || actions.includes("GOAL");
      const recent = current.lastDiscipline?.discipline;
      if (recent && !halfTime) rows.push({ label: t("lastCard") + ": " + cardLabel(recent.sanction) + " · " + t(recent.code), fitText: true });
      if (!cards.length) rows.push({ label: t("sanctionsNone"), fitText: true });
      else {
        for (const card of cards.slice().reverse()) {
          const teamName = card.teamId === header.homeTeamId ? header.homeName : header.awayName;
          rows.push({ label: (card.time || t("timeUnverified")) + " · " + teamName + " · " + cardLabel(card.discipline.sanction) + " · " + t(card.discipline.code), fitText: true });
        }
      }
      if (record) {
        const sameName = header.homeName === header.awayName;
        const teamButton = (key, teamName, id) => button(sameName ? t(key) + " · " + teamName : teamName,
          () => this.teamEvent({ team: id, page: 0 }), "rehearsal-events-" + key);
        teamButton("home", header.homeName, header.homeTeamId);
        teamButton("away", header.awayName, header.awayTeamId);
      }
      return t("masterCautions");
    }
    const ready = current.clock.phase === "READY";
    if (ready) rows.push({ label: header.homeName + " – " + header.awayName, fitText: true });
    rows.push({ label: ready ? current.home + "–" + current.away
      : header.homeName + " " + current.home + " – " + current.away + " " + header.awayName, fitText: true });
    if (ready && actions.includes("START_GAME")) {
      button(t("startGame"), () => { this.choice = "START_GAME"; this.paint(); }, "rehearsal-START_GAME", "primary");
    }
    if (!ready) rows.push({ label: halfTime ? t("breakMatchClock") + " · " + (rehearsalFace(current, current.at) || t("timeUnverified")) : lineText,
      onText: (widget) => { this.clockNode = widget; } });
    for (const action of ["END_FIRST_HALF_AT_LIMIT", "FULL_TIME_AT_LIMIT", "EMERGENCY_FINISH"]) {
      if (actions.includes(action)) button(t(labels[action]), () => { this.choice = action; this.paint(); },
        "rehearsal-clock-" + action, "caution");
    }
    rows.push({ label: t(warning || "rehearsalOnly"), color: TEXT_WARNING, fitText: true });
    return halfTime ? t("halfTime") : t("liveMatch");
  },
  paint(warning, now = deviceNow()) {
    this.stopTick();
    this.carousel = false;
    this.breakNode = null;
    this.clockNode = null;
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
      if (choice === "TEAM_EVENT") {
        const event = this.event;
        if (event.subject) this.teamEvent({ ...event, subject: null, reason: null });
        else if (event.sanction) this.teamEvent({ team: event.team, page: 0 });
        else this.teamEvent(null);
        return;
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
        this.warmupStarted = null;
        this.warmupElapsed = 0;
        this.paint();
      }
      else { this.release(); back(); }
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
    if (choice === "MATCH_SYNC") {
      const { receipt } = readRehearsalReceipt(fs, this.matchId);
      const verified = receipt && rehearsal.inspectArchived(this.matchId).ok;
      if (receipt && !verified) return this.paintReceipt(receipt, warning, exit);
      return paintMatchSync(this.metrics, {
        message: t(verified ? "rehearsalSynchronized" : this.returnJob ? "rehearsalSending" : warning || "rehearsalComplete"),
        detail: t("rehearsalOnly"),
        action: t(verified ? "masterDone" : this.returnJob ? "rehearsalSending" : "masterSync"),
        invoke: this.returnJob ? null : () => {
          if (!active()) return;
          if (verified) { this.choice = null; this.paint(); }
          else this.syncFinished(false);
        },
        remove: verified && !this.returnJob ? () => {
          if (!active()) return;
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
    // One UTC sample drives the digits, phase and available commands.
    // Retry a missing sample without recording an emergency or a journal step.
    if (now == null && !current.finished && !choice) {
      stack(this.metrics, t("clockRetry"), [{ label: t("back"), action: exit }]);
      this.tick = setInterval(() => {
        if (!active()) return;
        const recovered = deviceNow();
        if (recovered == null) return;
        this.updatePeriodAlert(current, recovered, false);
        this.paint(warning, recovered);
      }, 500);
      return;
    }
    const actions = rehearsalActions(current, now, shown.seq);
    const halfTime = current.clock.phase === "HALF_TIME";
    const preGame = current.clock.phase === "READY" && !current.kickoffTeamId;
    const guarded = (act) => (...args) => { if (active()) act(...args); };
    const choose = (next) => { this.choice = next; this.paint(); };
    if (choice === "TOSS") {
      return paintCoinToss(this.metrics, header, [
        guarded(() => this.commit(shown, "SELECT_KICKOFF", header.homeTeamId)),
        guarded(() => this.commit(shown, "SELECT_KICKOFF", header.awayTeamId)),
      ]);
    }
    if (choice === "INCIDENTS") {
      return paintIncident(this.metrics);
    }
    if (choice === "WARMUP") {
      const m = this.metrics;
      const started = this.warmupStarted;
      const elapsed = () => this.warmupElapsed + (started == null ? 0 : Math.max(0, Date.now() - started));
      const node = paintWarmup(m, warmupFace(elapsed()), t(started == null ? "warmupStart" : "warmupStop"), guarded(() => {
        this.warmupElapsed = elapsed();
        this.warmupStarted = started == null ? Date.now() : null;
        this.paint();
      }));
      if (started != null) this.tick = setInterval(() => {
        if (active()) setWidgetText(node, warmupFace(elapsed()));
      }, 500);
      return;
    }
    if (choice === "TEAM_EVENT" && !this.event.sanction) {
      const { team } = this.event;
      const discipline = actions.includes("DISCIPLINE");
      return paintMatchSelector(this.metrics, [
        { name: "sub" },
        { name: "red", action: discipline ? guarded(() => this.teamEvent({ ...this.event, sanction: RED })) : null },
        { name: "yellow", action: discipline ? guarded(() => this.teamEvent({ ...this.event, sanction: YELLOW })) : null },
        { name: "goal", action: actions.includes("GOAL") ? guarded(() => this.commit(shown, "GOAL", team)) : null },
      ]);
    }
    if (choice === "TEAM_EVENT" && this.event.subject) {
      const m = this.metrics;
      const { team, sanction, subject, reason } = this.event;
      const codes = disciplineReasons(sanction, subject.kind);
      const person = teamParticipants(header, team).find(({ participantId }) => participantId === subject.participantId);
      const recipient = person ? participantLabel(person) : t(subject.kind === PARTICIPANT ? "unlistedPlayer" : "unnamedOfficial");
      const side = sides(header)[team === header.homeTeamId ? 0 : 1];
      return paintReason(m, side, recipient, sanction, codes.map(code => ({
        label: t(code), selected: code === reason, size: 34,
        action: guarded(() => this.teamEvent({ ...this.event, reason: code })),
      })), codes.includes(reason) ? guarded(() => this.commit(shown, "DISCIPLINE", team, {
        ...subject, sanction, code: reason, catalogueVersion: REHEARSAL_LAW12_VERSION,
      })) : null);
    }
    if (!choice && !this.listening && !this.voiceNote && !this.returnJob) {
      if (preGame) {
        return paintPreMatch(this.metrics, header, {
          incident: guarded(() => choose("INCIDENTS")),
          warmup: guarded(() => choose("WARMUP")),
          kickoff: guarded(() => choose("TOSS")),
        }, warning || "rehearsalOnly");
      }
      if (current.clock.phase === "READY") {
        this.carousel = true;
        if (this.sheet === 1) return paintStartMatch(this.metrics, header, current,
          actions.includes("START_GAME") ? guarded(() => choose("START_GAME")) : null, warning);
      }
      if (halfTime && this.sheet === 1) {
        this.carousel = true;
        const face = rehearsalBreakFace(current, now);
        const node = paintHalfTime(this.metrics, face || t("timeUnverified"), {
          start: actions.includes("START_SECOND_HALF") ? guarded(() => this.commit(shown, "START_SECOND_HALF")) : null,
          events: guarded(() => this.openMatchEvents()),
          summary: result(header, current),
          clock: t("breakMatchClock") + " · " + (rehearsalFace(current, current.at) || t("timeUnverified")),
          warning,
        });
        this.watchBreak(current, active, warning, node, face, value => value);
        return;
      }
      if (current.clock.phase === "FULL_TIME") {
        if (current.finished) {
          return paintFinalMatch(this.metrics, header, current, {
            events: guarded(() => this.openMatchEvents()), sync: guarded(() => choose("MATCH_SYNC")), warning,
          });
        }
        this.carousel = true;
        if (this.sheet === 1) return paintMatchDecision(this.metrics, header, current,
          actions.includes("FINISH") ? guarded(() => choose("FINISH")) : null, warning);
      }
      const stage = rehearsalClockStage(current, now);
      if (this.sheet === 2 && !current.finished && !halfTime && !["limit", "unverified"].includes(stage)) {
        this.carousel = true;
        const recent = current.lastDiscipline?.discipline;
        paintCautions(this.metrics, header, current, {
          select: actions.includes("DISCIPLINE") || actions.includes("GOAL") ?
            [header.homeTeamId, header.awayTeamId].map((team) => guarded(() => this.teamEvent({ team }))) : [],
          swipeTo: guarded((index) => this.showSheet(index)),
          recent: recent ? t("lastCard") + ": " + cardLabel(recent.sanction) + " · " + t(recent.code) : null,
        });
        this.watchActive(shown, active, warning, actions);
        return;
      }
      if (this.sheet === 1 && current.clock.phase !== "ABANDONED" && !preGame &&
          !["unverified", "limit"].includes(stage)) {
        this.carousel = true;
        const face = at => rehearsalFace(current, at) || t("timeUnverified");
        const canRecord = actions.includes("GOAL") || actions.includes("DISCIPLINE");
        const nodes = paintMatchRun(this.metrics, header, current, {
          phase: t(phases[current.clock.phase]), face: face(now), condition: conditionLine(), warning,
          select: canRecord ? [header.homeTeamId, header.awayTeamId].map((team) =>
            guarded(() => this.teamEvent({ team, page: 0 }))) : [],
          swipeTo: guarded((index) => this.showSheet(index)),
        });
        this.conditionNode = nodes.metrics;
        this.conditionText = conditionLine;
        this.startCondition();
        this.watchActive(shown, active, warning, actions, sample => {
          const next = liveDigits(face(sample));
          if (nodes.mark !== next.mark || !setWidgetText(nodes.clock, next.digits)) this.paint(warning, sample);
        });
        return;
      }
    }
    let title = t(preGame ? "preGame" : halfTime ? "halfTime" : "liveMatch");
    const teams = header.homeName + " – " + header.awayName;
    const button = (label, action, name, fill) => rows.push({
      label, name, fill, action: () => { if (active()) action(); },
    });
    let node = null;
    let breakNode = null;
    let previous = line(current, now);
    const breakLine = (face) => t("breakRemaining") + " · " + (face || t("timeUnverified"));
    const breakFace = halfTime ? rehearsalBreakFace(current, now) : null;
    const previousBreak = halfTime ? breakLine(breakFace) : null;
    if (this.listening) {
      title = t("voiceListening");
      rows.push({ label: t("voiceSpeak"), fitText: true });
    } else if (choice === "VOICE_CARD" && this.voiceDraft) {
      const draft = this.voiceDraft;
      title = t("voiceTitle");
      const teamName = draft.teamId === header.homeTeamId ? header.homeName : header.awayName;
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
        });
      }, "rehearsal-voice-confirm", "primary");
    } else if (this.voiceNote) {
      title = t("voiceTitle");
      rows.push({ label: t(this.voiceNote), color: TEXT_WARNING, fitText: true });
    } else if (preGame) {
      rows.push({ label: teams, fitText: true });
      rows.push({ label: t(warning || "rehearsalOnly"), color: TEXT_WARNING, fitText: true });
      button(t("warmup"), () => choose("WARMUP"), "rehearsal-warmup");
      button(t("preGameIncidents"), () => choose("INCIDENTS"), "rehearsal-incidents");
      button(t("kickOff"), () => choose("TOSS"), "rehearsal-toss");
    } else if (choice === "TEAM_EVENT") {
      title = this.paintTeamEvent(shown, rows, button);
    } else if (choice) {
      rows.push({ label: t(choice === "EMERGENCY_FINISH" ? "emergencyConfirm" : "confirmStep") +
        (choice === "EMERGENCY_FINISH" ? "" : " " + t(labels[choice])), fitText: true });
      button(t(labels[choice]), () => this.commit(shown, choice), "rehearsal-confirm-" + choice, "red");
    } else if (!current.finished) {
      this.carousel = true;
      title = this.paintCarousel(shown, rows, button, warning, previous, halfTime, actions, previousBreak);
    } else {
      rows.push({ label: header.homeName + " " + current.home + " – " + current.away + " " + header.awayName, fitText: true });
      rows.push({ label: previous, onText: (widget) => { node = widget; } });
      rows.push({ label: t(warning || "rehearsalOnly"), color: TEXT_WARNING, fitText: true });
      if (this.returnJob) rows.push({ label: t("rehearsalSending"), fitText: true });
      else button(t("rehearsalSync"), () => this.syncFinished(false), "rehearsal-sync", "primary");
    }
    button(choice && !["WARMUP", "INCIDENTS", "TEAM_EVENT"].includes(choice) ? cancelLabel() : t("back"), exit, "rehearsal-back");
    const heading = title;
    if (this.carousel && this.sheet === 0 && !halfTime) {
      const m = this.metrics;
      const showStatus = current.clock.phase.includes("PAUSED") || current.clock.phase.includes("SUSPENDED") ||
        rehearsalClockStage(current, now) === "unverified";
      const controls = rows.filter(row => row.action && row.name !== "rehearsal-back");
      paintControls(m, showStatus ? line(current, now) : null, controls);
      matchDots(this.metrics, 0, guarded((index) => this.showSheet(index)));
      this.watchActive(shown, active, warning, actions);
      return;
    }
    if (choice === "TEAM_EVENT" || (this.carousel && this.sheet === 2)) {
      this.attachCondition(rows, heading);
      if (choice === "TEAM_EVENT" && rows.some(row => row.name === "rehearsal-unlisted-player")) paintRoster(this.metrics, heading, rows);
      else scrollList(this.metrics, heading, rows, 1);
    } else stack(this.metrics, this.attachCondition(rows, heading), rows);
    if (this.carousel) {
      breakNode = this.breakNode;
      node = this.clockNode;
    }
    if (breakNode) {
      this.watchBreak(current, active, warning, breakNode, breakFace, breakLine);
    } else {
      this.watchActive(shown, active, warning, actions, sample => {
        if (choice || !node) return;
        const next = line(current, sample);
        if (next !== previous && setWidgetText(node, next)) previous = next;
      });
    }
    if (this.conditionNode) this.startCondition();
  },
});
