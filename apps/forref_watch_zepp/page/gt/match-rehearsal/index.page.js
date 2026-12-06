import { readFileSync, readdirSync, statSync, writeFileSync } from "@zos/fs";
import { onKey, KEY_BACK, KEY_EVENT_CLICK } from "@zos/interaction";
import { back } from "@zos/router";
import { clear, logDevice, setWidgetText, stack } from "../../../utils/chrome";
import { readDurableInstallation } from "../../../utils/installation_continuity";
import { createMatchRehearsal, rehearsalActions, rehearsalFace, rehearsalRunning } from "../../../utils/match_rehearsal";
import { createReceivedMatchDocuments } from "../../../utils/received_match_documents";
import { disciplineReasons, PARTICIPANT, RED, REHEARSAL_LAW12_VERSION, TEAM_OFFICIAL, teamParticipants, YELLOW } from "../../../utils/rehearsal_discipline";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

const fs = { readFileSync, readdirSync, statSync, writeFileSync };
const rehearsal = createMatchRehearsal({ fs, documents: createReceivedMatchDocuments(fs),
  installation: () => readDurableInstallation(fs) });
const labels = {
  START_GAME: "startGame", PAUSE: "pause", RESUME: "resume",
  END_FIRST_HALF: "endFirst", START_SECOND_HALF: "startSecond", FULL_TIME: "fullTime", FINISH: "finish",
};
const phases = {
  READY: "clockReady", FIRST_HALF_RUNNING: "period1", FIRST_HALF_PAUSED: "paused",
  HALF_TIME: "halfTime", SECOND_HALF_RUNNING: "period2", SECOND_HALF_PAUSED: "paused", FULL_TIME: "fullTimeState",
};

function line(current) {
  const phase = t(current.finished ? "rehearsalComplete" : phases[current.clock.phase]);
  return phase + " · " + (rehearsalFace(current, Date.now()) || t("timeUnverified"));
}

function warmupFace(ms) {
  const seconds = Math.floor(ms / 1000);
  return String(Math.floor(seconds / 60)).padStart(2, "0") + ":" + String(seconds % 60).padStart(2, "0");
}

function cardLabel(sanction) {
  return t(sanction === YELLOW ? "yellowCard" : "redCard");
}

function participantLabel(participant) {
  const shirt = participant.shirtNumber == null ? "" : "#" + participant.shirtNumber;
  return [shirt, participant.name].filter(Boolean).join(" ");
}

Page({
  onInit(params) {
    try { this.matchId = JSON.parse(params)?.matchId; } catch { this.matchId = null; }
  },
  build() {
    this.metrics = logDevice("match-rehearsal");
    onKey({ callback: (key, event) => {
      if (key !== KEY_BACK || event !== KEY_EVENT_CLICK || !this.exit) return false;
      this.exit();
      return true;
    } });
    this.open();
  },
  onShow() {
    if (this.metrics && !this.view) this.open();
  },
  onHide() { this.release(); },
  onDestroy() { this.release(); },
  release() {
    this.stopTick();
    this.view = null;
    this.choice = null;
    this.event = null;
    this.exit = null;
    this.warmupStarted = null;
    this.warmupElapsed = 0;
  },
  stopTick() {
    if (this.tick != null) clearInterval(this.tick);
    this.tick = null;
  },
  open() {
    this.choice = null;
    this.event = null;
    this.view = rehearsal.load(this.matchId);
    this.warmupStarted = null;
    this.warmupElapsed = 0;
    this.paint();
  },
  commit(expected, action, team, discipline) {
    if (expected !== this.view) return;
    this.choice = null;
    this.event = null;
    const outcome = rehearsal.perform(this.matchId, expected, action, Date.now(), team, discipline);
    this.view = outcome.ok ? outcome : rehearsal.load(this.matchId);
    this.paint(outcome.ok ? null : "rehearsalNotRecorded");
  },
  teamEvent(event) {
    this.event = event;
    this.choice = event ? "TEAM_EVENT" : null;
    this.paint();
  },
  paintTeamEvent(shown, rows, button) {
    const event = this.event;
    const { header, current } = shown;
    const teamName = event.team === header.homeTeamId ? header.homeName : header.awayName;
    rows.push({ label: event.sanction ? teamName + " · " + cardLabel(event.sanction) : teamName, fitText: true });
    const pageRows = (items, size, render) => {
      const start = event.page * size;
      items.slice(start, start + size).forEach(render);
      if (start > 0) button(t("receivedPrevious"), () => this.teamEvent({ ...event, page: event.page - 1 }));
      if (start + size < items.length) button(t("receivedNext"), () => this.teamEvent({ ...event, page: event.page + 1 }));
    };
    if (!event.sanction) {
      if (rehearsalActions(current, Date.now()).includes("GOAL")) {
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
      pageRows(roster, 3, (entry, i) => button(participantLabel(entry),
        () => select(PARTICIPANT, entry.participantId), "rehearsal-participant-" + i));
      button(t("unlistedPlayer"), () => select(PARTICIPANT), "rehearsal-unlisted-player");
      return t("cardRecipient");
    }
    const { kind, participantId } = event.subject;
    const selected = teamParticipants(header, event.team).find((entry) => entry.participantId === participantId);
    rows.push({ label: selected ? participantLabel(selected) : t(kind === TEAM_OFFICIAL ? "unnamedOfficial" : "unlistedPlayer"),
      fitText: true });
    pageRows(disciplineReasons(event.sanction, kind), 4, (code) => button(t(code),
      () => this.commit(shown, "DISCIPLINE", event.team, {
        ...event.subject, sanction: event.sanction, code, catalogueVersion: REHEARSAL_LAW12_VERSION,
      }), "rehearsal-reason-" + code));
    return t("cardReason");
  },
  paint(warning) {
    this.stopTick();
    clear();
    const shown = this.view;
    const choice = this.choice;
    const rows = [];
    const active = () => this.exit === exit;
    const exit = this.exit = () => {
      if (!active()) return;
      if (choice === "TEAM_EVENT") {
        const event = this.event;
        if (event.subject) this.teamEvent({ ...event, subject: null, page: event.recipientPage });
        else if (event.sanction) this.teamEvent({ team: event.team, page: 0 });
        else this.teamEvent(null);
        return;
      }
      if (choice) {
        this.choice = null;
        this.warmupStarted = null;
        this.warmupElapsed = 0;
        this.paint();
      }
      else { this.release(); back(); }
    };
    if (!shown?.ok) {
      return stack(this.metrics, t("rehearsalTitle"), [
        { label: t("rehearsalUnavailable"), color: TEXT_WARNING, fitText: true },
        { label: t("back"), action: exit },
      ]);
    }

    const { header, current } = shown;
    const preGame = current.clock.phase === "READY" && !current.kickoffTeamId;
    let title = t(preGame ? "preGame" : "liveMatch");
    const teams = header.homeName + " – " + header.awayName;
    const button = (label, action, name, fill) => rows.push({
      label, name, fill, action: () => { if (active()) action(); },
    });
    const choose = (next) => { this.choice = next; this.paint(); };
    let node = null;
    let previous = line(current);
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
    } else if (preGame) {
      rows.push({ label: teams, fitText: true });
      rows.push({ label: t(warning || "rehearsalOnly"), color: TEXT_WARNING, fitText: true });
      button(t("warmup"), () => choose("WARMUP"), "rehearsal-warmup");
      button(t("preGameIncidents"), () => choose("INCIDENTS"), "rehearsal-incidents");
      button(t("kickOff"), () => choose("TOSS"), "rehearsal-toss");
    } else if (choice === "TEAM_EVENT") {
      title = this.paintTeamEvent(shown, rows, button);
    } else if (choice) {
      rows.push({ label: t("confirmStep") + " " + t(labels[choice]), fitText: true });
      button(t(labels[choice]), () => this.commit(shown, choice), "rehearsal-confirm-" + choice, "red");
    } else {
      const ready = current.clock.phase === "READY";
      if (ready) rows.push({ label: teams, fitText: true });
      rows.push({ label: ready ? current.home + "–" + current.away
        : header.homeName + " " + current.home + " – " + current.away + " " + header.awayName, fitText: true });
      rows.push({ label: previous, onText: (widget) => { node = widget; } });
      rows.push({ label: t(warning || "rehearsalOnly"), color: TEXT_WARNING, fitText: true });
      const recent = current.lastDiscipline?.discipline;
      if (recent) rows.push({ label: t("lastCard") + ": " + cardLabel(recent.sanction) + " · " + t(recent.code), fitText: true });
      const actions = rehearsalActions(current, Date.now());
      if (actions.includes("DISCIPLINE")) {
        const sameName = header.homeName === header.awayName;
        const teamButton = (key, teamName, id) => button(sameName ? t(key) + " · " + teamName : teamName,
          () => this.teamEvent({ team: id, page: 0 }), "rehearsal-events-" + key);
        teamButton("home", header.homeName, header.homeTeamId);
        teamButton("away", header.awayName, header.awayTeamId);
      }
      for (const action of actions.filter((entry) => entry !== "DISCIPLINE" && entry !== "GOAL")) {
        button(t(labels[action]), () => {
          if (["END_FIRST_HALF", "FULL_TIME", "FINISH"].includes(action)) {
            this.choice = action;
            this.paint();
          } else this.commit(shown, action);
        }, "rehearsal-" + action, action === "START_GAME" ? "primary" : undefined);
      }
    }
    button(t(choice && !["WARMUP", "INCIDENTS", "TEAM_EVENT"].includes(choice) ? "cancel" : "back"), exit, "rehearsal-back");
    stack(this.metrics, title, rows);
    if (!choice && node && rehearsalRunning(current)) {
      const actionable = rehearsalActions(current, Date.now()).length > 0;
      this.tick = setInterval(() => {
        if (!active()) return;
        if (actionable !== (rehearsalActions(current, Date.now()).length > 0)) return this.paint(warning);
        const next = line(current);
        if (next !== previous && setWidgetText(node, next)) previous = next;
      }, 500);
    }
  },
});
