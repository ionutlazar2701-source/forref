import { back } from "@zos/router";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import {
  beginDeviceGoal,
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
let admission = null;
let metrics = null;
let notice = "";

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
  if (!current || !current.ok || !current.view || !current.ticket) {
    stack(metrics, t("goal"), [
      { label: t("lifecycleUncertain"), color: TEXT_WARNING },
      { label: t("back"), action: () => back() },
    ]);
    return;
  }
  const view = current.view;
  const ticket = current.ticket;
  const marked = deviceControlledDesignation();
  const name = teamName(view);
  if (!marked || marked.matchId !== view.matchId || ticket.matchId !== view.matchId || !name) {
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
    const pendingId = read.pendingEvent.captureIntentId;
    rows.push({
      label: t("recoverEvent"),
      name: "goal-recover",
      action: () => {
        const saved = recoverDeviceEvent(ticket);
        if (!saved || !saved.ok) {
          notice = t("lifecycleUncertain");
          console.log("FORREF_CONTROLLED recover reason=" + (saved && saved.reason ? saved.reason : ""));
        } else if (!saved.captureIntentId || saved.captureIntentId === pendingId) {
          draft = null;
          notice = "";
        }
        show(current);
      },
    });
  } else if (!draft) {
    rows.push({
      label: t("goal"),
      name: "goal-create",
      action: () => {
        const created = beginDeviceGoal(ticket, teamId);
        if (created && created.draft && (created.ok || created.reason === "draft-unresolved" || created.reason === "pending-event")) {
          draft = created.draft;
          notice = created.ok ? "" : t("lifecycleUncertain");
        } else {
          notice = t("lifecycleUncertain");
          console.log("FORREF_CONTROLLED goal reason=" + (created && created.reason ? created.reason : ""));
        }
        show(current);
      },
    });
  } else {
    const held = draft;
    rows.push({ label: t("goal"), color: TEXT_PRIMARY });
    rows.push({
      label: t("confirmGoal"),
      name: "goal-confirm",
      action: () => {
        const saved = confirmDeviceGoal(ticket, held);
        if (!saved || !saved.ok) {
          notice = t("lifecycleUncertain");
          console.log("FORREF_CONTROLLED confirm status=" + (saved && saved.status ? saved.status : "") + " reason=" + (saved && saved.reason ? saved.reason : ""));
          show(current);
          return;
        }
        if (saved.status === "Confirmed" || saved.status === "ValidReplay") {
          draft = null;
          notice = "";
        }
        show(current);
      },
    });
  }
  rows.push({ label: notice || t("cardsUnavailable"), color: TEXT_WARNING });
  rows.push({ label: t("notOfficial"), color: TEXT_WARNING });
  rows.push({ label: t("back"), action: () => back() });
  stack(metrics, t("goal"), rows);
}

function parse(params) {
  let data = params;
  if (typeof params === "string") {
    try {
      data = JSON.parse(params);
    } catch (err) {
      data = {};
    }
  }
  return data && typeof data === "object" ? data : {};
}

Page({
  onInit(params) {
    const data = parse(params);
    teamId = typeof data.teamId === "string" ? data.teamId : "";
    admission = data.ticket && data.ticket.matchId ? data.ticket : null;
    draft = null;
    notice = "";
  },
  build() {
    metrics = logDevice("goal");
    bindBack(false);
    if (!admission) {
      show({ ok: false });
      return;
    }
    const resumed = resumeDeviceLifecycle();
    if (!resumed || !resumed.ok || !resumed.view || resumed.view.matchId !== admission.matchId) {
      show({ ok: false });
      return;
    }
    show(Object.assign({}, resumed, { ticket: admission }));
  },
});
