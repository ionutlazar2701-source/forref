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
  if (!opened || !opened.ok || !opened.ticket || !opened.view) {
    show(logDevice("toss"), opened || { ok: false });
    return;
  }
  const designated = deviceControlledDesignation();
  if (designated === false) {
    show(logDevice("toss"), opened, t("lifecycleUncertain"));
    return;
  }
  if (designated && designated.matchId === opened.view.matchId) {
    const started = beginDeviceControlledStart(opened.ticket, deviceStartSample());
    if (!started.ok) {
      const notice = started.blocker ? t("timeUnassessed") : t("lifecycleUncertain");
      console.log("FORREF_CONTROLLED start reason=" + started.reason + " blocker=" + (started.blocker || ""));
      show(logDevice("toss"), opened, notice);
      return;
    }
    push({ url: "page/gt/match-live/index.page" });
    return;
  }
  if (opened.view.phase === "READY") {
    const started = startDevicePreview(opened.view.matchId, deviceNow(), opened.ticket);
    if (!started.ok) {
      console.log("FORREF_CONTROLLED preview reason=" + started.reason);
      show(logDevice("toss"), opened, t("lifecycleUncertain"));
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
