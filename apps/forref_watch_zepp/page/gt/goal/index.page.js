import { back } from "@zos/router";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import {
  beginDeviceGoal,
  cancelDeviceGoal,
  confirmDeviceGoal,
  deviceControlledDesignation,
  readDeviceControlledScore,
  recoverDeviceEvent,
  resumeDeviceLifecycle,
} from "../../../utils/match_lifecycle_device";
import { closePageSession, openPageSession, pageSessionCurrent } from "../../../utils/page_session";
import { t } from "../../../utils/text";
import { TEXT_PRIMARY, TEXT_WARNING } from "../../../utils/theme";

let teamId = "";
let draft = null;
let draftState = "";
let admission = null;
let metrics = null;
let notice = "";
let sessionId = 0;

function nameFor(view, id) {
  if (id === view.homeTeamId) return view.homeName;
  if (id === view.awayTeamId) return view.awayName;
  return "";
}

function scoreText(matchId) {
  const read = readDeviceControlledScore(matchId);
  const line = read && read.score;
  if (line && line.kind === "KnownScore") return line.text;
  if (line && line.kind === "ScoreConflicted") return t("scoreConflict");
  return t("scoreUnavailable");
}

function live(session, ticket) {
  if (!pageSessionCurrent(session)) {
    console.log("FORREF_CONTROLLED callback reason=stale-page");
    show({ ok: false });
    return false;
  }
  const owner = resumeDeviceLifecycle();
  if (!owner || !owner.ok || !owner.view || !ticket || owner.view.matchId !== ticket.matchId) {
    console.log("FORREF_CONTROLLED callback reason=stale-callback");
    show({ ok: false });
    return false;
  }
  return true;
}

function show(current) {
  clear();
  const session = sessionId;
  if (!current || !current.ok || !current.view || !current.ticket) {
    stack(metrics, t("goal"), [
      { label: t("lifecycleUncertain"), color: TEXT_WARNING },
      { label: t("back"), action: () => back() },
    ]);
    return;
  }
  const view = current.view;
  const ticket = current.ticket;
  const paintedTeam = teamId;
  const marked = deviceControlledDesignation();
  const operationTeam = draft && draft.command ? draft.command.teamId : paintedTeam;
  const name = nameFor(view, operationTeam);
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
  if (read.pendingEvent || draftState === "submitted") {
    const pendingId = read.pendingEvent ? read.pendingEvent.captureIntentId : draft && draft.captureIntentId;
    const painted = draft;
    rows.push({ label: t("draftSubmitted"), color: TEXT_WARNING });
    rows.push({
      label: t("recoverEvent"),
      name: "goal-recover",
      action: () => {
        if (!live(session, ticket)) return;
        const saved = recoverDeviceEvent(ticket, painted);
        if (!saved || !saved.ok) {
          notice = t("lifecycleUncertain");
          console.log("FORREF_CONTROLLED recover status=" + (saved && saved.status ? saved.status : "") + " reason=" + (saved && saved.reason ? saved.reason : ""));
        } else if (!pendingId || !saved.captureIntentId || saved.captureIntentId === pendingId) {
          draft = null;
          draftState = "";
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
        if (!live(session, ticket)) return;
        const created = beginDeviceGoal(ticket, paintedTeam);
        if (created && created.draft && (created.ok || created.reason === "draft-unresolved" || created.reason === "pending-event")) {
          draft = created.draft;
          draftState = created.admission || (created.ok ? "open" : "");
          notice = "";
        } else {
          notice = t("lifecycleUncertain");
          console.log("FORREF_CONTROLLED goal reason=" + (created && created.reason ? created.reason : ""));
        }
        show(current);
      },
    });
  } else {
    const held = draft;
    const state = draftState;
    rows.push({
      label: (state === "submitted" ? t("draftSubmitted") : t("draftOpen")) + " " + held.captureIntentId,
      color: TEXT_WARNING,
    });
    rows.push({
      label: t("confirmGoal"),
      name: "goal-confirm",
      action: () => {
        if (!live(session, ticket)) return;
        const saved = confirmDeviceGoal(ticket, held);
        if (!saved || !saved.ok) {
          notice = t("lifecycleUncertain");
          if (saved && saved.admission) draftState = saved.admission;
          console.log("FORREF_CONTROLLED confirm status=" + (saved && saved.status ? saved.status : "") + " reason=" + (saved && saved.reason ? saved.reason : ""));
          show(current);
          return;
        }
        if (saved.settlement === "settled" && (saved.status === "Confirmed" || saved.status === "ValidReplay")) {
          draft = null;
          draftState = "";
          notice = "";
        }
        show(current);
      },
    });
    if (state === "open") {
      rows.push({
        label: t("cancelGoal"),
        name: "goal-cancel",
        action: () => {
          if (!live(session, ticket)) return;
          const saved = cancelDeviceGoal(ticket, held);
          if (!saved || !saved.ok) {
            notice = t("lifecycleUncertain");
            console.log("FORREF_CONTROLLED cancel reason=" + (saved && saved.reason ? saved.reason : ""));
          } else {
            draft = null;
            draftState = "";
            notice = "";
          }
          show(current);
        },
      });
    }
  }
  if (!draft && !read.pendingEvent) rows.push({ label: notice || t("cardsUnavailable"), color: TEXT_WARNING });
  else if (notice) rows.push({ label: notice, color: TEXT_WARNING });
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
    draftState = "";
    notice = "";
  },
  build() {
    metrics = logDevice("goal");
    bindBack(false);
    sessionId = openPageSession();
    if (!admission) {
      show({ ok: false });
      return;
    }
    const resumed = resumeDeviceLifecycle();
    if (!resumed || !resumed.ok || !resumed.view || resumed.view.matchId !== admission.matchId) {
      show({ ok: false });
      return;
    }
    const retained = readDeviceControlledScore(admission.matchId);
    if (retained && retained.draft && retained.draft.command) {
      draft = retained.draft;
      draftState = retained.admission || "";
      teamId = retained.draft.command.teamId;
    }
    show(Object.assign({}, resumed, { ticket: admission }));
  },
  onDestroy() {
    closePageSession(sessionId);
    teamId = "";
    draft = null;
    draftState = "";
    admission = null;
    notice = "";
  },
});
