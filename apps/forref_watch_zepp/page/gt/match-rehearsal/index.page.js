import { readFileSync, readdirSync, statSync, writeFileSync } from "@zos/fs";
import { back } from "@zos/router";
import { bindBack, clear, logDevice, setWidgetText, stack } from "../../../utils/chrome";
import { readDurableInstallation } from "../../../utils/installation_continuity";
import { createMatchRehearsal, rehearsalActions, rehearsalFace, rehearsalRunning } from "../../../utils/match_rehearsal";
import { createReceivedMatchDocuments } from "../../../utils/received_match_documents";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

const fs = { readFileSync, readdirSync, statSync, writeFileSync };
const rehearsal = createMatchRehearsal({ fs, documents: createReceivedMatchDocuments(fs),
  installation: () => readDurableInstallation(fs) });
const labels = {
  KICK_OFF: "kickOff", GOAL: "goal", PAUSE: "pause", RESUME: "resume",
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

Page({
  onInit(params) {
    try { this.matchId = JSON.parse(params)?.matchId; } catch { this.matchId = null; }
  },
  build() {
    this.metrics = logDevice("match-rehearsal");
    bindBack(false);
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
  },
  stopTick() {
    if (this.tick != null) clearInterval(this.tick);
    this.tick = null;
  },
  open() {
    this.choice = null;
    this.view = rehearsal.load(this.matchId);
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
    const title = t("rehearsalTitle");
    const shown = this.view;
    const choice = this.choice;
    const rows = [];
    const exit = () => {
      if (shown !== this.view || choice !== this.choice) return;
      if (choice) { this.choice = null; this.paint(); }
      else { this.release(); back(); }
    };
    if (!shown?.ok) {
      return stack(this.metrics, title, [
        { label: t("rehearsalUnavailable"), color: TEXT_WARNING, fitText: true },
        { label: t("back"), action: exit },
      ]);
    }

    const { header, current } = shown;
    const button = (label, action, name, fill) => rows.push({
      label, name, fill, action: () => {
        if (shown === this.view && choice === this.choice) action();
      },
    });
    let node = null;
    let previous = line(current);
    if (choice === "GOAL") {
      rows.push({ label: t("rehearsalGoalTeam"), fitText: true });
      button(header.homeName, () => this.commit(shown, "GOAL", header.homeTeamId), "rehearsal-goal-home");
      button(header.awayName, () => this.commit(shown, "GOAL", header.awayTeamId), "rehearsal-goal-away");
    } else if (choice) {
      rows.push({ label: t("confirmStep") + " " + t(labels[choice]), fitText: true });
      button(t(labels[choice]), () => this.commit(shown, choice), "rehearsal-confirm-" + choice, "red");
    } else {
      rows.push({ label: header.homeName + " " + current.home + " – " + current.away + " " + header.awayName, fitText: true });
      rows.push({ label: previous, onText: (widget) => { node = widget; } });
      if (warning) rows.push({ label: t(warning), color: TEXT_WARNING, fitText: true });
      else if (current.clock.phase === "READY") rows.push({ label: t("rehearsalOnly"), color: TEXT_WARNING, fitText: true });
      for (const action of rehearsalActions(current, Date.now())) {
        button(t(labels[action]), () => {
          if (["GOAL", "END_FIRST_HALF", "FULL_TIME", "FINISH"].includes(action)) {
            this.choice = action;
            this.paint();
          } else this.commit(shown, action);
        }, "rehearsal-" + action);
      }
    }
    button(t(choice ? "cancel" : "back"), exit, "rehearsal-back");
    stack(this.metrics, title, rows);
    if (node && rehearsalRunning(current)) {
      const actionable = rehearsalActions(current, Date.now()).length > 0;
      this.tick = setInterval(() => {
        if (shown !== this.view || choice !== this.choice) return;
        if (actionable !== (rehearsalActions(current, Date.now()).length > 0)) return this.paint(warning);
        const next = line(current);
        if (next !== previous && setWidgetText(node, next)) previous = next;
      }, 500);
    }
  },
});
