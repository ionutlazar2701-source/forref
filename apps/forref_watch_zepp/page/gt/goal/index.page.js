import { back } from "@zos/router";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import {
  beginDeviceGoal,
  bindDevicePage,
  confirmDeviceGoal,
  deviceControlledDesignation,
  readDeviceControlledScore,
  recoverDeviceEvent,
  resumeDeviceLifecycle,
} from "../../../utils/match_lifecycle_device";
import { t } from "../../../utils/text";
import { TEXT_PRIMARY, TEXT_WARNING } from "../../../utils/theme";

let teamId = "";
let draft = null;
let metrics = null;

function teamName(view) {
  if (teamId === view.homeTeamId) return view.homeName;
  if (teamId === view.awayTeamId) return view.awayName;
  return "";
}

function scoreText(matchId) {
  const read = readDeviceControlledScore(matchId);
  const line = read && read.score;
  if (line && line.kind === "KnownScore") return line.text;
  if (line && line.kind === "ScoreConflicted") return t("scoreConflict");
  return t("scoreUnavailable");
}

function show(current) {
  clear();
  if (!current || !current.ok || !current.view) {
    stack(metrics, t("goal"), [
      { label: t("lifecycleUncertain"), color: TEXT_WARNING },
      { label: t("back"), action: () => back() },
    ]);
    return;
  }
  const view = current.view;
  const marked = deviceControlledDesignation();
  const name = teamName(view);
  if (!marked || marked.matchId !== view.matchId || !name) {
    stack(metrics, t("goal"), [
      { label: t("lifecycleUncertain"), color: TEXT_WARNING },
      { label: t("back"), action: () => back() },
    ]);
    return;
  }
  const read = readDeviceControlledScore(view.matchId);
  const rows = [
    { label: name, color: TEXT_PRIMARY },
    { label: scoreText(view.matchId), color: read.score && read.score.kind === "KnownScore" ? TEXT_PRIMARY : TEXT_WARNING },
  ];
  if (read.pendingEvent) {
    rows.push({
      label: t("recoverEvent"),
      name: "goal-recover",
      action: () => {
        const bound = bindDevicePage(resumeDeviceLifecycle());
        recoverDeviceEvent(bound && bound.ticket);
        show(bound && bound.ok ? bound : current);
      },
    });
  } else if (!draft) {
    rows.push({
      label: t("goal"),
      name: "goal-create",
      action: () => {
        const bound = bindDevicePage(resumeDeviceLifecycle());
        const created = beginDeviceGoal(bound && bound.ticket, teamId);
        if (created && created.ok) draft = created.draft;
        show(bound && bound.ok ? bound : current);
      },
    });
  } else {
    rows.push({ label: t("goal"), color: TEXT_PRIMARY });
    rows.push({
      label: t("confirmGoal"),
      name: "goal-confirm",
      action: () => {
        const bound = bindDevicePage(resumeDeviceLifecycle());
        const saved = confirmDeviceGoal(bound && bound.ticket, draft);
        if (saved && (saved.status === "Confirmed" || saved.status === "ValidReplay")) draft = null;
        show(bound && bound.ok ? bound : current);
      },
    });
  }
  rows.push({ label: t("cardsUnavailable"), color: TEXT_WARNING });
  rows.push({ label: t("notOfficial"), color: TEXT_WARNING });
  rows.push({ label: t("back"), action: () => back() });
  stack(metrics, t("goal"), rows);
}

Page({
  onInit(params) {
    let data = params;
    if (typeof params === "string") {
      try {
        data = JSON.parse(params);
      } catch (err) {
        data = {};
      }
    }
    teamId = data && typeof data.teamId === "string" ? data.teamId : "";
    draft = null;
  },
  build() {
    metrics = logDevice("goal");
    bindBack(false);
    show(bindDevicePage(resumeDeviceLifecycle()));
  },
});
