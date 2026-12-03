import { back } from "@zos/router";
import { logDevice, bindBack, clear, stack } from "../../../utils/chrome";
import { beginDeviceWarmup, endDeviceWarmup, resumeDeviceLifecycle, sampleDeviceWarmup } from "../../../utils/match_lifecycle_device";
import { deviceNow } from "../../../utils/clock_device";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

let timer = null;

function stopTimer() {
  if (timer) {
    clearInterval(timer);
    timer = null;
  }
}

function show(metrics, opened) {
  clear();
  if (!opened.ok || !opened.view) {
    stack(metrics, t("warmup"), [
      { label: t("lifecycleUncertain"), color: TEXT_WARNING },
      { label: t("back"), action: () => leave() },
    ]);
    return;
  }
  const view = opened.view;
  stack(metrics, t("warmup"), [
    { label: view.homeName + "  ·  " + view.awayName },
    { label: t("warmupClock") + "  " + view.warmupDigits },
    { label: t("warmupBody"), color: TEXT_WARNING },
    {
      label: view.warmupRunning ? t("warmupStop") : t("warmupStart"),
      name: "warmup-toggle",
      action: () => toggle(opened),
    },
    { label: t("back"), action: () => leave(opened) },
  ]);
}

function toggle(opened) {
  const now = deviceNow();
  const next = opened.view.warmupRunning
    ? endDeviceWarmup(opened.view.matchId, now, opened.ticket)
    : beginDeviceWarmup(opened.view.matchId, now, opened.ticket);
  if (next.ok && next.view.warmupRunning) arm(next);
  else stopTimer();
  show(logDevice("warmup"), next.ok ? next : opened);
}

function arm(opened) {
  stopTimer();
  timer = setInterval(() => {
    const sampled = sampleDeviceWarmup(opened.view.matchId, deviceNow(), opened.ticket);
    if (!sampled.ok) {
      stopTimer();
      return;
    }
    show(logDevice("warmup"), sampled);
  }, 1000);
}

function leave(opened) {
  stopTimer();
  if (opened && opened.ok && opened.view && opened.view.warmupRunning) {
    endDeviceWarmup(opened.view.matchId, deviceNow(), opened.ticket);
  }
  back();
}

Page({
  build() {
    bindBack(false);
    const opened = resumeDeviceLifecycle();
    if (opened.ok && opened.view && opened.view.warmupRunning) arm(opened);
    show(logDevice("warmup"), opened);
  },
  onDestroy() {
    stopTimer();
  },
});
