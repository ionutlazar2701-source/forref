import { readFileSync, readdirSync, statSync, writeFileSync } from "@zos/fs";
import { onKey, KEY_BACK, KEY_EVENT_CLICK } from "@zos/interaction";
import { back } from "@zos/router";
import { clear, logDevice, setWidgetText, stack } from "../../../utils/chrome";
import { readDurableInstallation } from "../../../utils/installation_continuity";
import { createMatchRehearsal, rehearsalActions, rehearsalFace, rehearsalRunning } from "../../../utils/match_rehearsal";
import { createReceivedMatchDocuments } from "../../../utils/received_match_documents";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

const fs = { readFileSync, readdirSync, statSync, writeFileSync };
const rehearsal = createMatchRehearsal({ fs, documents: createReceivedMatchDocuments(fs),
  installation: () => readDurableInstallation(fs) });
const labels = {
  START_GAME: "startGame", GOAL: "goal", PAUSE: "pause", RESUME: "resume",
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
    this.view = rehearsal.load(this.matchId);
    this.warmupStarted = null;
    this.warmupElapsed = 0;
    this.paint();
  },
  commit(expected, action, team) {
    if (expected !== this.view) return;
    this.choice = null;
    const outcome = rehearsal.perform(this.matchId, expected, action, Date.now(), team);
    this.view = outcome.ok ? outcome : rehearsal.load(this.matchId);
    this.paint(outcome.ok ? null : "rehearsalNotRecorded");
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
    } else if (choice === "GOAL") {
      rows.push({ label: t("rehearsalGoalTeam"), fitText: true });
      button(header.homeName, () => this.commit(shown, "GOAL", header.homeTeamId), "rehearsal-goal-home");
      button(header.awayName, () => this.commit(shown, "GOAL", header.awayTeamId), "rehearsal-goal-away");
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
      for (const action of rehearsalActions(current, Date.now())) {
        button(t(labels[action]), () => {
          if (["GOAL", "END_FIRST_HALF", "FULL_TIME", "FINISH"].includes(action)) {
            this.choice = action;
            this.paint();
          } else this.commit(shown, action);
        }, "rehearsal-" + action, action === "START_GAME" ? "primary" : undefined);
      }
    }
    button(t(choice && choice !== "WARMUP" && choice !== "INCIDENTS" ? "cancel" : "back"), exit, "rehearsal-back");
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
