import { push, back } from "@zos/router";
import { logDevice, bindBack, clear, stack } from "../../../utils/chrome";
import { deviceLifecycleFs, resumeDeviceLifecycle } from "../../../utils/match_lifecycle_device";
import { chooseKickoffTeam, startControlledPreview } from "../../../utils/match_lifecycle";
import { deviceNow } from "../../../utils/clock_device";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

function show(metrics, opened) {
  clear();
  if (!opened.ok || !opened.view) {
    stack(metrics, t("kickoffAsk"), [
      { label: t("lifecycleUncertain"), color: TEXT_WARNING },
      { label: t("back"), action: () => back() },
    ]);
    return;
  }
  const view = opened.view;
  const rows = [
    {
      label: view.homeName,
      name: "kickoff-home",
      action: () => choose(opened, view.homeTeamId),
    },
    {
      label: view.awayName,
      name: "kickoff-away",
      action: () => choose(opened, view.awayTeamId),
    },
  ];
  if (view.kickoffTeamId === view.homeTeamId || view.kickoffTeamId === view.awayTeamId) {
    rows.push({
      label: view.phase === "READY" ? t("startGame") : t("clockPreview"),
      name: "start-game",
      action: () => start(opened),
    });
  }
  rows.push({
    label: t("back"),
    action: () => back(),
  });
  stack(metrics, t("kickoffAsk"), rows);
}

function choose(opened, teamId) {
  const saved = chooseKickoffTeam(deviceLifecycleFs(), opened.view.matchId, teamId, opened.ticket);
  show(logDevice("toss"), saved.ok ? saved : opened);
}

function start(opened) {
  const current = resumeDeviceLifecycle();
  if (!current.ok) {
    show(logDevice("toss"), current);
    return;
  }
  if (current.view.phase === "READY") {
    const started = startControlledPreview(deviceLifecycleFs(), current.view.matchId, deviceNow(), current.ticket);
    if (!started.ok) {
      show(logDevice("toss"), current);
      return;
    }
  }
  push({ url: "page/gt/match-live/index.page" });
}

Page({
  build() {
    bindBack(false);
    show(logDevice("toss"), resumeDeviceLifecycle());
  },
});
