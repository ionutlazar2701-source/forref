import { back } from "@zos/router";
import { logDevice, bindBack, button, clear, paintBase, textAt } from "../../../utils/chrome";
import { layoutLive } from "../../../utils/geometry";
import { resumeDeviceLifecycle, deviceLifecycleFs } from "../../../utils/match_lifecycle_device";
import { sampleControlledClock } from "../../../utils/match_lifecycle";
import { deviceNow } from "../../../utils/clock_device";
import { t } from "../../../utils/text";
import { ACCENT, TEXT_PRIMARY, TEXT_WARNING } from "../../../utils/theme";

let timer = null;
let metrics = null;
let ticket = null;

function stopTimer() {
  if (timer) {
    clearInterval(timer);
    timer = null;
  }
}

function phaseLabel(view) {
  if (view.unverified) return t("timeUnverified");
  if (view.phase === "READY") return t("clockReady");
  if (view.phase === "HALF_TIME") return t("halfTime");
  if (view.phase === "FULL_TIME") return t("fullTimeState");
  const period = view.phase.indexOf("SECOND") === 0 ? t("period2") : t("period1");
  if (view.phase.indexOf("PAUSED") >= 0) return period + " · " + t("clockPaused");
  return period + " · " + t("running");
}

function paint(view) {
  clear();
  paintBase(metrics);
  const lay = layoutLive(metrics, "A");
  const timeColor = view.unverified ? TEXT_WARNING : ACCENT;
  textAt(12, lay.phaseY, metrics.width - 24, 28, phaseLabel(view), 20, timeColor);
  textAt(12, lay.timeY, metrics.width - 24, 48, view.digits || t("timeUnverified"), 40, view.unverified ? TEXT_WARNING : TEXT_PRIMARY);
  textAt(lay.home.x, lay.home.y, lay.home.w, 36, view.homeName, 18, TEXT_PRIMARY);
  textAt(lay.away.x, lay.away.y, lay.away.w, 36, view.awayName, 18, TEXT_PRIMARY);
  textAt(12, lay.home.y + 44, metrics.width - 24, 28, t("notOfficial"), 16, TEXT_WARNING);
  button(lay.back.x, lay.back.y, lay.back.w, lay.back.h, t("back"), () => back(), "navigation", "match-live-back", metrics);
}

Page({
  build() {
    metrics = logDevice("match-live");
    bindBack(false);
    const opened = resumeDeviceLifecycle();
    if (!opened.ok || !opened.view) {
      clear();
      paintBase(metrics);
      textAt(12, 80, metrics.width - 24, 32, t("lifecycleUncertain"), 18, TEXT_WARNING);
      button(12, metrics.height - 70, metrics.width - 24, 44, t("back"), () => back(), "navigation", "match-live-back", metrics);
      return;
    }
    ticket = opened.ticket;
    paint(opened.view);
    stopTimer();
    timer = setInterval(() => {
      if (!ticket) return;
      const sampled = sampleControlledClock(deviceLifecycleFs(), ticket.matchId, deviceNow(), ticket);
      if (!sampled.ok || sampled.reason === "stale-callback") return;
      paint(sampled.view);
    }, 1000);
  },
  onDestroy() {
    stopTimer();
    ticket = null;
  },
});
