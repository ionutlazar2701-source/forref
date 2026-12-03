import { push, back } from "@zos/router";
import { logDevice, bindBack, clear, stack } from "../../../utils/chrome";
import { beginDeviceControlledStart, chooseDeviceKickoff, deviceControlledDesignation, deviceStartSample, resumeDeviceLifecycle, startDevicePreview } from "../../../utils/match_lifecycle_device";
import { deviceNow } from "../../../utils/clock_device";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

function show(metrics, opened, notice) {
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
  if (notice) rows.push({ label: notice, color: TEXT_WARNING });
  rows.push({
    label: t("back"),
    action: () => back(),
  });
  stack(metrics, t("kickoffAsk"), rows);
}

function choose(opened, teamId) {
  const saved = chooseDeviceKickoff(opened.view.matchId, teamId, opened.ticket);
  show(logDevice("toss"), saved.ok ? saved : opened);
}

function start(opened) {
  const current = resumeDeviceLifecycle();
  if (!current.ok) {
    show(logDevice("toss"), current);
    return;
  }
  const designated = deviceControlledDesignation();
  if (designated === false) {
    show(logDevice("toss"), current, t("lifecycleUncertain"));
    return;
  }
  if (designated && designated.matchId === current.view.matchId) {
    const started = beginDeviceControlledStart(current.ticket, deviceStartSample());
    if (!started.ok) {
      const notice = started.blocker === "zepp-monotonic-absent" ? t("timeUnassessed") : t("lifecycleUncertain");
      show(logDevice("toss"), current, notice);
      return;
    }
    push({ url: "page/gt/match-live/index.page" });
    return;
  }
  if (current.view.phase === "READY") {
    const started = startDevicePreview(current.view.matchId, deviceNow(), current.ticket);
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
