import { readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "@zos/fs";
import { onKey, onGesture, KEY_BACK, KEY_EVENT_CLICK, KEY_EVENT_LONG_PRESS, GESTURE_LEFT, GESTURE_RIGHT } from "@zos/interaction";
import { back } from "@zos/router";
import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { activityPulse } from "../../../utils/activity_haptic";
import { afterPaint } from "../../../utils/screen_yield";
import { clear, logDevice, scrollList, setWidgetText, stack } from "../../../utils/chrome";
import { createDeviceAssociation } from "../../../utils/device_association";
import { nextLinkVisit, requestWithLinkRecovery, retireLinkVisit } from "../../../utils/device_messaging";
import { readDurableInstallation } from "../../../utils/installation_continuity";
import { createMatchRehearsal, rehearsalActions, rehearsalBreakFace, rehearsalClockStage, rehearsalFace, rehearsalRunning } from "../../../utils/match_rehearsal";
import { formatTelemetryLine, gpsStatusKey, hrStatusKey, noteClockCommit, pulseTelemetry } from "../../../utils/telemetry";
import { newProvisionRequestId, PROVISION_PAGE_TIMEOUT_MS } from "../../../utils/provision_bridge";
import { createReceivedMatchDocuments } from "../../../utils/received_match_documents";
import { exchangeRehearsal, readRehearsalReceipt, removeRehearsalFromWatch } from "../../../utils/rehearsal_archive";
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

function line(current) {
  const now = Date.now();
  const stage = rehearsalClockStage(current, now);
  const phase = t(current.clock.phase === "ABANDONED" ? "emergencyEnded" : current.finished ? "rehearsalComplete" :
    stage === "limit" ? "addedTimeLimit" : phases[current.clock.phase]);
  return phase + " · " + (rehearsalFace(current, now) || t("timeUnverified"));
}

function warmupFace(ms) {
  const seconds = Math.floor(ms / 1000);
  return String(Math.floor(seconds / 60)).padStart(2, "0") + ":" + String(seconds % 60).padStart(2, "0");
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
    try { this.matchId = JSON.parse(params)?.matchId; } catch { this.matchId = null; }
    this.conditionBooted = false;
    this.timeAlerts = new Set();
    this.sheet = 1;
    this.carousel = false;
  },
  build() {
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
      if (!this.carousel) return false;
      if (event === GESTURE_LEFT) return this.moveSheet(1);
      if (event === GESTURE_RIGHT) return this.moveSheet(-1);
      return false;
    } });
    this.open();
  },
  onShow() {
    if (this.metrics && !this.opening && !this.view) this.open();
  },
  onHide() { this.release(); },
  onDestroy() { this.release(); },
  release() {
    this.opening = null;
    this.voiceWait = 0;
    this.voiceBusy = false;
    this.cancelVoice(false);
    if (this.returnJob) retireLinkVisit(this.returnJob.app, this.returnJob.visit);
    this.returnJob = null;
    this.stopTick();
    this.view = null;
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
  open() {
    this.choice = null;
    this.review = null;
    this.event = null;
    this.warmupStarted = null;
    this.warmupElapsed = 0;
    const opening = this.opening = {};
    clear();
    stack(this.metrics, t("rehearsalTitle"), [{ label: t("listLoading") }]);
    this.exit = () => { this.release(); back(); };
    afterPaint(() => {
      if (this.opening !== opening) return;
      this.opening = null;
      this.view = rehearsal.load(this.matchId);
      if (this.view.ok) this.updatePeriodAlert(this.view.current, Date.now(), false);
      this.paint();
    });
  },
  commit(expected, action, team, discipline) {
    if (expected !== this.view) return;
    this.choice = null;
    this.event = null;
    const outcome = rehearsal.perform(this.matchId, expected, action, Date.now(), team, discipline);
    this.view = outcome.ok ? outcome : rehearsal.load(this.matchId);
    if (outcome.ok) {
      this.updatePeriodAlert(outcome.current, Date.now(), false);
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
    this.choice = null;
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
      const archived = rehearsal.inspectArchived(receipt.matchId);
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
    rows.push({ label: t(this.choice === "REMOVE" ? "cancel" : "back"), action: exit });
    stack(this.metrics, this.attachCondition(rows, t("rehearsalTitle")), rows);
    if (this.conditionNode) this.startCondition();
  },
  teamEvent(event) {
    this.event = event;
    this.choice = event ? "TEAM_EVENT" : null;
    this.paint();
  },
  breakReview(review) {
    this.review = review;
    this.choice = review ? "BREAK_REVIEW" : null;
    this.paint();
  },
  paintBreakReview(shown, rows, button) {
    const { header, current } = shown;
    const { team, kind } = this.review;
    const typeLabel = (type) => t(type === "GOAL" ? "breakGoals" : "breakCards");
    const home = t("home") + " · " + header.homeName;
    const away = t("away") + " · " + header.awayName;
    if (!team) {
      for (const [id, label] of [[header.homeTeamId, home], [header.awayTeamId, away]]) {
        for (const type of ["GOAL", "CARD"]) {
          const count = current.firstHalfEvents.filter((event) => event.teamId === id && event.kind === type).length;
          button(typeLabel(type) + " (" + count + ") · " + label, () => this.breakReview({ team: id, kind: type, page: 0 }));
        }
      }
      return;
    }

    rows.push({ label: typeLabel(kind) + " · " + (team === header.homeTeamId ? home : away), fitText: true });
    const events = current.firstHalfEvents.filter((event) => event.teamId === team && event.kind === kind);
    if (!events.length) rows.push({ label: t("breakNoEvents") });
    const roster = kind === "CARD" ? teamParticipants(header, team) : [];
    for (const event of events) {
      const time = event.time || t("timeUnverified");
      if (!event.discipline) rows.push({ label: time + " · " + t("goal"), fitText: true });
      else {
        const { sanction, kind: subject, participantId, code } = event.discipline;
        const person = roster.find((entry) => entry.participantId === participantId);
        const recipient = person ? participantLabel(person) : t(subject === TEAM_OFFICIAL ? "unnamedOfficial" : "unlistedPlayer");
        rows.push({ label: time + " · " + cardLabel(sanction), fitText: true },
          { label: recipient, fitText: true }, { label: t(code), fitText: true });
      }
    }
  },
  paintTeamEvent(shown, rows, button) {
    const event = this.event;
    const { header, current } = shown;
    const teamName = event.team === header.homeTeamId ? header.homeName : header.awayName;
    rows.push({ label: event.sanction ? teamName + " · " + cardLabel(event.sanction) : teamName, fitText: true });
    const pageRows = (items, render) => {
      items.forEach(render);
    };
    if (!event.sanction) {
      if (rehearsalActions(current, Date.now(), shown.seq).includes("GOAL")) {
        button(t("goal"), () => this.commit(shown, "GOAL", event.team), "rehearsal-goal", "primary");
      }
      button(cardLabel(YELLOW), () => this.teamEvent({ ...event, sanction: YELLOW }), "rehearsal-yellow", "yellow");
      button(cardLabel(RED), () => this.teamEvent({ ...event, sanction: RED }), "rehearsal-red", "red");
      return t("teamEvents");
    }
    if (!event.subject) {
      const select = (kind, participantId = null) =>
        this.teamEvent({ ...event, recipientPage: event.page, page: 0, subject: { kind, participantId } });
      button(t("unnamedOfficial"), () => select(TEAM_OFFICIAL), "rehearsal-unnamed-official");
      const roster = teamParticipants(header, event.team).filter(participantLabel);
      pageRows(roster, (entry, i) => button(participantLabel(entry),
        () => select(PARTICIPANT, entry.participantId), "rehearsal-participant-" + i));
      button(t("unlistedPlayer"), () => select(PARTICIPANT), "rehearsal-unlisted-player");
      return t("cardRecipient");
    }
    const { kind, participantId } = event.subject;
    const selected = teamParticipants(header, event.team).find((entry) => entry.participantId === participantId);
    rows.push({ label: selected ? participantLabel(selected) : t(kind === TEAM_OFFICIAL ? "unnamedOfficial" : "unlistedPlayer"),
      fitText: true });
    pageRows(disciplineReasons(event.sanction, kind), (code) => button(t(code),
      () => this.commit(shown, "DISCIPLINE", event.team, {
        ...event.subject, sanction: event.sanction, code, catalogueVersion: REHEARSAL_LAW12_VERSION,
      }), "rehearsal-reason-" + code));
    return t("cardReason");
  },
  paintCarousel(shown, rows, button, warning, lineText, halfTime) {
    const { header, current } = shown;
    const actions = rehearsalActions(current, Date.now(), shown.seq);
    const sheet = this.sheet;
    if (halfTime) rows.push({ label: t("breakRemaining") + " · " + (rehearsalBreakFace(current, Date.now()) || t("timeUnverified")),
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
      if (halfTime) button(t("breakTimeline"), () => this.breakReview({}), "rehearsal-break-timeline");
      return t("matchControls");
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
      return t("sanctions");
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
  paint(warning) {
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
      if (choice === "BREAK_REVIEW") {
        this.breakReview(this.review.team ? {} : null);
        return;
      }
      if (choice === "TEAM_EVENT") {
        const event = this.event;
        if (event.subject) this.teamEvent({ ...event, subject: null, page: event.recipientPage });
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
    // The local receipt outlives removal, including a partially removed
    // rehearsal whose action chain can no longer be replayed.
    if (!shown?.ok || shown.current.finished) {
      const { receipt } = readRehearsalReceipt(fs, this.matchId);
      if (receipt) return this.paintReceipt(receipt, warning, exit);
    }
    if (!shown?.ok) {
      return stack(this.metrics, t("rehearsalTitle"), [
        { label: t("rehearsalUnavailable"), color: TEXT_WARNING, fitText: true },
        { label: t("back"), action: exit },
      ]);
    }

    const { header, current } = shown;
    const halfTime = current.clock.phase === "HALF_TIME";
    const preGame = current.clock.phase === "READY" && !current.kickoffTeamId;
    let title = t(preGame ? "preGame" : halfTime ? "halfTime" : "liveMatch");
    const teams = header.homeName + " – " + header.awayName;
    const button = (label, action, name, fill) => rows.push({
      label, name, fill, action: () => { if (active()) action(); },
    });
    const choose = (next) => { this.choice = next; this.paint(); };
    let node = null;
    let breakNode = null;
    let previous = line(current);
    const breakLine = (face) => t("breakRemaining") + " · " + (face || t("timeUnverified"));
    const breakFace = halfTime ? rehearsalBreakFace(current, Date.now()) : null;
    let previousBreak = halfTime ? breakLine(breakFace) : null;
    const showBreak = () => rows.push({ label: previousBreak, onText: (widget) => { breakNode = widget; this.breakNode = widget; } });
    if (choice === "TOSS") {
      title = t("coin");
      rows.push({ label: t("kickoffAsk"), fitText: true });
      button(header.homeName, () => this.commit(shown, "SELECT_KICKOFF", header.homeTeamId), "rehearsal-toss-home");
      button(header.awayName, () => this.commit(shown, "SELECT_KICKOFF", header.awayTeamId), "rehearsal-toss-away");
    } else if (choice === "WARMUP") {
      title = t("warmup");
      const start = this.warmupStarted;
      const elapsed = () => this.warmupElapsed + (start == null ? 0 : Math.max(0, Date.now() - start));
      previous = warmupFace(elapsed());
      rows.push({ label: t("warmupBody"), fitText: true });
      rows.push({ label: previous, onText: (widget) => { node = widget; } });
      button(t(start == null ? "warmupStart" : "warmupStop"), () => {
        this.warmupElapsed = elapsed();
        this.warmupStarted = start == null ? Date.now() : null;
        this.paint();
      }, "rehearsal-warmup-toggle");
      if (start != null) {
        this.tick = setInterval(() => {
          if (!active()) return;
          const next = warmupFace(elapsed());
          if (next !== previous && setWidgetText(node, next)) previous = next;
        }, 500);
      }
    } else if (choice === "INCIDENTS") {
      title = t("preGameIncidents");
      rows.push({ label: t("recordingUnavailable"), color: TEXT_WARNING, fitText: true });
    } else if (this.listening) {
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
    } else if (choice === "BREAK_REVIEW") {
      showBreak();
      this.paintBreakReview(shown, rows, button);
    } else if (choice) {
      rows.push({ label: t(choice === "EMERGENCY_FINISH" ? "emergencyConfirm" : "confirmStep") +
        (choice === "EMERGENCY_FINISH" ? "" : " " + t(labels[choice])), fitText: true });
      button(t(labels[choice]), () => this.commit(shown, choice), "rehearsal-confirm-" + choice, "red");
    } else if (!current.finished) {
      this.carousel = true;
      title = this.paintCarousel(shown, rows, button, warning, previous, halfTime);
    } else {
      rows.push({ label: header.homeName + " " + current.home + " – " + current.away + " " + header.awayName, fitText: true });
      rows.push({ label: previous, onText: (widget) => { node = widget; } });
      rows.push({ label: t(warning || "rehearsalOnly"), color: TEXT_WARNING, fitText: true });
      if (this.returnJob) rows.push({ label: t("rehearsalSending"), fitText: true });
      else button(t("rehearsalSync"), () => this.syncFinished(false), "rehearsal-sync", "primary");
    }
    button(t(choice && !["WARMUP", "INCIDENTS", "TEAM_EVENT", "BREAK_REVIEW"].includes(choice) ? "cancel" : "back"), exit, "rehearsal-back");
    followRehearsal(this, shown);
    const heading = title;
    if (choice === "TEAM_EVENT" || choice === "BREAK_REVIEW" || (this.carousel && this.sheet === 2)) {
      this.attachCondition(rows, heading);
      scrollList(this.metrics, heading, rows, 1);
    } else stack(this.metrics, this.attachCondition(rows, heading), rows);
    if (this.carousel) {
      breakNode = this.breakNode;
      node = this.clockNode;
    }
    if (breakNode && breakFace !== "00:00") {
      this.tick = setInterval(() => {
        if (!active()) return;
        const face = rehearsalBreakFace(current, Date.now());
        const next = breakLine(face);
        if (next !== previousBreak && setWidgetText(breakNode, next)) previousBreak = next;
        if (face === "00:00") {
          clearInterval(this.tick);
          this.tick = null;
        }
      }, 500);
    } else if (!current.finished && rehearsalRunning(current)) {
      const signature = rehearsalActions(current, Date.now(), shown.seq).join("|");
      this.tick = setInterval(() => {
        if (!active()) return;
        const now = Date.now();
        this.updatePeriodAlert(current, now, true);
        if (signature !== rehearsalActions(current, now, shown.seq).join("|")) return this.paint(warning);
        if (choice || !node) return;
        const next = line(current);
        if (next !== previous && setWidgetText(node, next)) previous = next;
      }, 500);
    }
    if (this.conditionNode) this.startCondition();
  },
});
