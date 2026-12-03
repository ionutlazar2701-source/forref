import { back } from "@zos/router";
import { logDevice, bindBack, clear, stack } from "../../../utils/chrome";
import { bindDevicePage, commandDeviceLifecycle, resumeDeviceLifecycle } from "../../../utils/match_lifecycle_device";
import { createAbandonArm } from "../../../utils/abandon_arm";
import { deviceNow } from "../../../utils/clock_device";
import { displayText } from "../../../utils/match_clock";
import { t } from "../../../utils/text";
import { TEXT_PRIMARY, TEXT_WARNING } from "../../../utils/theme";

const CONFIRM = {
  END_FIRST_HALF: true,
  FULL_TIME: true,
  SUSPEND_GAME: true,
  ABANDON_GAME: true,
};

const ACTION_TEXT = {
  PAUSE: "pause",
  RESUME: "resume",
  END_FIRST_HALF: "endFirst",
  START_SECOND_HALF: "startSecond",
  FULL_TIME: "fullTime",
  SUSPEND_GAME: "suspendGame",
  RESUME_GAME: "resumeGame",
  ABANDON_GAME: "abandonGame",
  CONTINUE_FROM_LAST: "continueClock",
};

const arm = createAbandonArm();
let opened = null;
let metrics = null;

function fillFor(action) {
  if (action === "END_FIRST_HALF" || action === "FULL_TIME" || action === "ABANDON_GAME") return "red";
  if (action === "SUSPEND_GAME") return "caution";
  return "navigation";
}

function statusLine(view) {
  const digits = view.unverified || !view.face ? t("timeUnverified") : displayText(view) || view.face;
  let label = t("clockReady");
  if (view.unverified) label = t("timeUnverified");
  else if (view.phase === "HALF_TIME") label = t("halfTime");
  else if (view.phase === "FULL_TIME") label = t("fullTimeState");
  else if (view.phase === "ABANDONED") label = t("abandoned");
  else if (view.phase.indexOf("SUSPENDED") >= 0) label = t("matchSuspended");
  else if (view.phase !== "READY") {
    const period = view.phase.indexOf("SECOND") === 0 ? t("period2") : t("period1");
    const motion = view.phase.indexOf("PAUSED") >= 0 ? t("clockPaused") : t("running");
    label = period + " · " + motion;
  }
  return label + " · " + digits;
}

function paint(current) {
  clear();
  if (!current || !current.ok || !current.view) {
    stack(metrics, t("matchControls"), [
      { label: t("lifecycleUncertain"), color: TEXT_WARNING },
      { label: t("back"), action: () => back() },
    ]);
    return;
  }
  const view = current.view;
  const prefix = view.matchId + "|" + view.phase + "|" + view.seq + "|";
  if (arm.armed() && arm.context().indexOf(prefix) !== 0) arm.disarm("context");
  const rows = [{ label: statusLine(view), color: view.unverified ? TEXT_WARNING : TEXT_PRIMARY }];
  if (current.reason === "event-unresolved") rows.push({ label: t("eventUnresolved"), color: TEXT_WARNING });
  const actions = view.actions || [];
  for (let i = 0; i < actions.length; i += 1) {
    const action = actions[i];
    if (action === "KICK_OFF" || !ACTION_TEXT[action]) continue;
    const armed = arm.armed() && arm.context() === prefix + action;
    rows.push({
      label: armed ? t("confirmStep") + " " + t(ACTION_TEXT[action]) : t(ACTION_TEXT[action]),
      name: "match-ctrl-" + action,
      fill: fillFor(action),
      action: () => run(current, action),
    });
  }
  rows.push({ label: t("notOfficial"), color: TEXT_WARNING });
  rows.push({ label: t("back"), action: () => back() });
  stack(metrics, view.homeName, rows);
}

function run(current, action) {
  const key = current.view.matchId + "|" + current.view.phase + "|" + current.view.seq + "|" + action;
  const confirmed = CONFIRM[action] ? arm.confirmed(key) : true;
  const result = commandDeviceLifecycle(current.view.matchId, action, deviceNow(), current.ticket, confirmed);
  if (result.reason === "confirm-required") {
    arm.arm(key);
    paint(current);
    return;
  }
  arm.disarm("resolved");
  if (result.view) {
    opened = result.ok ? result : Object.assign({ ok: true }, result);
    paint(opened);
    return;
  }
  if (!result.ok) {
    opened = null;
    paint(result);
    return;
  }
  opened = result;
  paint(result);
}

function show() {
  opened = bindDevicePage(resumeDeviceLifecycle());
  paint(opened);
}

Page({
  build() {
    metrics = logDevice("match-controls");
    bindBack(false);
    show();
  },
  onShow() {
    if (metrics) show();
  },
});
