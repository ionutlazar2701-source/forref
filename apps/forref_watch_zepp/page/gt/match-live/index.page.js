import { push, back } from "@zos/router";
import { logDevice, bindBack, button, clear, paintBase, setWidgetText, textAt } from "../../../utils/chrome";
import { layoutLive } from "../../../utils/geometry";
import { bindDevicePage, deviceControlledDesignation, readDeviceControlledScore, resumeDeviceLifecycle, sampleDeviceClock } from "../../../utils/match_lifecycle_device";
import { lifecycleStorageWrites } from "../../../utils/match_lifecycle";
import { CONTROLLED_UTC_SCORE_VERSION } from "../../../utils/controlled_watch_capture";
import { closePageSession, openPageSession, pageSessionCurrent } from "../../../utils/page_session";
import { deviceNow } from "../../../utils/clock_device";
import { t } from "../../../utils/text";
import { ACCENT, TEXT_PRIMARY, TEXT_WARNING } from "../../../utils/theme";

let timer = null;
let metrics = null;
let opened = null;
let shellKey = "";
let digitNode = null;
let sessionId = 0;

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
  if (view.phase === "ABANDONED") return t("abandoned");
  if (view.phase.indexOf("SUSPENDED") >= 0) return t("matchSuspended");
  const period = view.phase.indexOf("SECOND") === 0 ? t("period2") : t("period1");
  if (view.phase.indexOf("PAUSED") >= 0) return period + " · " + t("clockPaused");
  return period + " · " + t("running");
}

function faceOf(view) {
  return view.face || t("timeUnverified");
}

function shellOf(view) {
  return view.phase + "|" + view.unverified + "|" + view.added + "|" + view.mark + "|" + view.homeName + "|" + view.awayName;
}

function scoreLabel(line) {
  if (line && line.kind === "KnownScore") return line.text;
  if (line && line.kind === "ScoreConflicted") return t("scoreConflict");
  return t("scoreUnavailable");
}

function openGoal(session, ticket, teamId) {
  if (!pageSessionCurrent(session)) {
    console.log("FORREF_CONTROLLED callback reason=stale-page");
    return;
  }
  if (!ticket || ticket.matchId == null || !teamId) return;
  const owner = resumeDeviceLifecycle();
  if (!owner || !owner.ok || !owner.view || owner.view.matchId !== ticket.matchId) {
    console.log("FORREF_CONTROLLED goal reason=stale-callback");
    return;
  }
  push({
    url: "page/gt/goal/index.page",
    params: JSON.stringify({ teamId: teamId, ticket: ticket }),
  });
}

function showUncertain() {
  stopTimer();
  clear();
  paintBase(metrics);
  shellKey = "";
  digitNode = null;
  textAt(12, 80, metrics.width - 24, 32, t("lifecycleUncertain"), 18, TEXT_WARNING);
  button(
    12,
    metrics.height - 124,
    metrics.width - 24,
    44,
    t("matchControls"),
    () => push({ url: "page/gt/match-controls/index.page" }),
    "navigation",
    "match-live-controls",
    metrics
  );
  button(12, metrics.height - 70, metrics.width - 24, 44, t("back"), () => back(), "navigation", "match-live-back", metrics);
}

function paint(view, line, designated, session) {
  const scoreText = designated ? scoreLabel(line) : "";
  const banner = designated && view.phase !== "READY" ? t("notOfficial") + " · " + t("timeUnassessed") : t("notOfficial");
  const key = shellOf(view) + "|" + scoreText + "|" + banner;
  const face = faceOf(view);
  if (digitNode && shellKey === key && setWidgetText(digitNode, face)) return;
  clear();
  paintBase(metrics);
  const lay = layoutLive(metrics, "A");
  const timeColor = view.unverified ? TEXT_WARNING : ACCENT;
  textAt(12, lay.phaseY, metrics.width - 24, 28, phaseLabel(view), 20, timeColor);
  digitNode = textAt(12, lay.timeY, metrics.width - 24, 48, face, 40, view.unverified ? TEXT_WARNING : TEXT_PRIMARY, true);
  const ticket = opened && opened.ticket;
  if (designated && ticket && ticket.matchId === view.matchId) {
    textAt(12, lay.timeY + 48, metrics.width - 24, 28, scoreText, 22, line && line.kind === "KnownScore" ? TEXT_PRIMARY : TEXT_WARNING, true);
    button(lay.home.x, lay.home.y, lay.home.w, 36, view.homeName, () => openGoal(session, ticket, view.homeTeamId), "navigation", "match-live-home", metrics);
    button(lay.away.x, lay.away.y, lay.away.w, 36, view.awayName, () => openGoal(session, ticket, view.awayTeamId), "navigation", "match-live-away", metrics);
  } else {
    textAt(lay.home.x, lay.home.y, lay.home.w, 36, view.homeName, 18, TEXT_PRIMARY);
    textAt(lay.away.x, lay.away.y, lay.away.w, 36, view.awayName, 18, TEXT_PRIMARY);
  }
  textAt(12, lay.home.y + 44, metrics.width - 24, 28, banner, 16, TEXT_WARNING);
  button(
    lay.display.x,
    lay.display.y,
    lay.display.w,
    lay.display.h,
    t("matchControls"),
    () => push({ url: "page/gt/match-controls/index.page" }),
    "navigation",
    "match-live-controls",
    metrics
  );
  button(lay.back.x, lay.back.y, lay.back.w, lay.back.h, t("back"), () => back(), "navigation", "match-live-back", metrics);
  shellKey = key;
}

function paintScore(view, line, session, state) {
  clear();
  paintBase(metrics);
  shellKey = "";
  digitNode = null;
  const lay = layoutLive(metrics, "A");
  const label = state === "terminal" ? t("scoreClosed") : t("scoreOpen");
  textAt(12, lay.phaseY, metrics.width - 24, 28, label, 20, TEXT_WARNING);
  textAt(12, lay.timeY, metrics.width - 24, 48, t("elapsedUnavailable"), 22, TEXT_WARNING, true);
  const ticket = opened && opened.ticket;
  textAt(12, lay.timeY + 48, metrics.width - 24, 28, scoreLabel(line), 22, line && line.kind === "KnownScore" ? TEXT_PRIMARY : TEXT_WARNING, true);
  if (state === "score-open" && ticket && ticket.matchId === view.matchId) {
    button(lay.home.x, lay.home.y, lay.home.w, 36, view.homeName, () => openGoal(session, ticket, view.homeTeamId), "navigation", "match-live-home", metrics);
    button(lay.away.x, lay.away.y, lay.away.w, 36, view.awayName, () => openGoal(session, ticket, view.awayTeamId), "navigation", "match-live-away", metrics);
  } else {
    textAt(lay.home.x, lay.home.y, lay.home.w, 36, view.homeName, 18, TEXT_PRIMARY);
    textAt(lay.away.x, lay.away.y, lay.away.w, 36, view.awayName, 18, TEXT_PRIMARY);
  }
  textAt(12, lay.home.y + 44, metrics.width - 24, 28, t("scoreNotOfficial"), 16, TEXT_WARNING);
  button(lay.display.x, lay.display.y, lay.display.w, lay.display.h, t("matchControls"), () => push({ url: "page/gt/match-controls/index.page" }), "navigation", "match-live-controls", metrics);
  button(lay.back.x, lay.back.y, lay.back.w, lay.back.h, t("back"), () => back(), "navigation", "match-live-back", metrics);
}

function show() {
  sessionId = openPageSession();
  const session = sessionId;
  const resumed = bindDevicePage(resumeDeviceLifecycle());
  if (!resumed || !resumed.ok || !resumed.view) {
    showUncertain();
    return;
  }
  opened = resumed;
  const marked = deviceControlledDesignation();
  const utcScore = !!(marked && marked.mode === CONTROLLED_UTC_SCORE_VERSION && marked.matchId === resumed.view.matchId);
  if (utcScore) {
    const read = readDeviceControlledScore(resumed.view.matchId);
    paintScore(resumed.view, read && read.score, session, marked.state);
    stopTimer();
    return;
  }
  const designated = !!(marked && marked.matchId === resumed.view.matchId);
  const line = designated ? readDeviceControlledScore(resumed.view.matchId).score : null;
  stopTimer();
  const ticket = resumed.ticket;
  const refresh = () => {
    if (!opened || !ticket || !pageSessionCurrent(session)) return;
    const before = lifecycleStorageWrites();
    const sampled = sampleDeviceClock(ticket.matchId, deviceNow(), ticket);
    if (!sampled.ok || sampled.reason === "stale-callback" || sampled.reason === "stale-page" || sampled.reason === "stale-phase" || sampled.reason === "stale-command") {
      return;
    }
    if (sampled.retryClock) {
      if (shellKey !== "retry") {
        clear();
        paintBase(metrics);
        shellKey = "retry";
        digitNode = null;
        textAt(12, 100, metrics.width - 24, 48, t("clockRetry"), 22, TEXT_WARNING);
        button(12, metrics.height - 70, metrics.width - 24, 44, t("back"), () => back(), "navigation", "match-live-back", metrics);
      }
      return;
    }
    if (sampled.uncertain || sampled.view.unverified) {
      showUncertain();
      return;
    }
    opened = Object.assign({}, sampled, { ticket: ticket });
    paint(sampled.view, line, designated, session);
    if (sampled.displayOnly && lifecycleStorageWrites() !== before) {
      console.log("FORREF_LIFECYCLE display-write=unexpected");
    }
  };
  timer = setInterval(refresh, 1000);
  // Project immediately after wake instead of painting the last saved instant.
  if (resumed.view.running) refresh();
  else paint(resumed.view, line, designated, session);
}

Page({
  build() {
    metrics = logDevice("match-live");
    bindBack(false);
    show();
  },
  onShow() {
    if (metrics) show();
  },
  onHide() { stopTimer(); closePageSession(sessionId); },
  onDestroy() {
    stopTimer();
    closePageSession(sessionId);
    opened = null;
    digitNode = null;
    shellKey = "";
  },
});
