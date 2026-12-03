import { LAW12_REPORT_CATALOGUE } from "./law12_report_catalogue.js";
import { presentationOrder } from "./capture_test_labels.js";
import {
  CAPTURE_FIXTURE_AWAY,
  CAPTURE_FIXTURE_HOME,
  CAPTURE_FIXTURE_SUBJECTS,
  openControlledCaptureHost,
} from "./controlled_capture_host.js";

const TIME = Object.freeze({ trust: "unavailable", refs: [] });

function reasonValue(code) {
  return code ? { code: code, catalogueVersion: LAW12_REPORT_CATALOGUE.version } : null;
}

function scoreOf(view) {
  const captures = view && view.confirmedCaptures ? view.confirmedCaptures : [];
  const started = captures.some((row) => row.commandType === "MATCH_STARTED") &&
    captures.some((row) => row.commandType === "PERIOD_STARTED");
  const kind = view && view.score ? view.score.kind : "ScoreUnavailable";
  if (!started || kind !== "KnownScore" || !view.score.goalsByTeam) return { kind: kind, text: null };
  const home = view.score.goalsByTeam[CAPTURE_FIXTURE_HOME];
  const away = view.score.goalsByTeam[CAPTURE_FIXTURE_AWAY];
  if (!Number.isInteger(home) || !Number.isInteger(away)) return { kind: kind, text: null };
  return { kind: "KnownScore", text: String(home) + "–" + String(away), home: home, away: away };
}

function secondCautionIds(view) {
  const ids = new Set();
  const sendOffs = view && view.discipline ? view.discipline.sendOffs : [];
  for (let i = 0; i < sendOffs.length; i += 1) {
    if (sendOffs[i].pathway === "SECOND_CAUTION") ids.add(sendOffs[i].recordId);
  }
  return ids;
}

function eligibleReasons(view) {
  const blocked = secondCautionIds(view);
  return (view && view.reasons ? view.reasons : []).filter((row) => row.status === "pending" && !blocked.has(row.recordId));
}

export function createCaptureTestSession() {
  let host = null;
  let view = null;
  let screen = "closed";
  let team = "home";
  let sanction = "";
  let kind = "PARTICIPANT";
  let subject = null;
  let outgoing = null;
  let incoming = null;
  let shirtSide = "";
  let reasonPage = 0;
  let detail = false;
  let draft = null;
  let draftOp = "";
  let observationId = null;
  let annotateTarget = null;
  let reconcileTarget = null;
  let reconcileSide = "";
  let last = null;
  let diagPage = 0;

  function teamId() {
    return team === "away" ? CAPTURE_FIXTURE_AWAY : CAPTURE_FIXTURE_HOME;
  }

  function refresh() {
    if (host && host.ok) view = host.read();
  }

  function finish(result) {
    last = result;
    if (host && host.ok && result && result.status === "OutcomeUnknown") {
      host.remember({ op: draftOp || "submit", draft: draft, observationId: observationId, annotate: annotateTarget });
    } else if (host && host.ok && result && result.status) {
      host.forget();
    }
    refresh();
    screen = "result";
  }

  function submitCommand(command, op) {
    if (!draft) {
      const created = host.createDraft(command);
      if (created.status) {
        finish(created);
        return;
      }
      draft = created;
      draftOp = op;
    }
    const result = op === "observe"
      ? host.observe(draft)
      : op === "reconcile"
        ? host.reconcile(observationId, draft)
        : host.submit(draft);
    finish(result);
  }

  function clearDraft() {
    draft = null;
    draftOp = "";
    observationId = null;
  }

  function kindFor(recordId) {
    const standing = view && view.discipline ? view.discipline.standingCautions : [];
    for (let i = 0; i < standing.length; i += 1) {
      const ids = standing[i].standingCautionRecordIds || [];
      if (ids.indexOf(recordId) >= 0) return standing[i].subject.kind;
    }
    const sendOffs = view && view.discipline ? view.discipline.sendOffs : [];
    for (let i = 0; i < sendOffs.length; i += 1) {
      if (sendOffs[i].recordId === recordId) return sendOffs[i].subject.kind;
    }
    return "PARTICIPANT";
  }

  function players(subjectKind) {
    return CAPTURE_FIXTURE_SUBJECTS.filter((row) => row.teamId === teamId() && row.kind === subjectKind);
  }

  function reasonRows() {
    const order = presentationOrder(sanction === "RED" ? "SEND_OFF" : "YELLOW_CARD", kind);
    const codes = detail ? order.detail : order.codes;
    const start = reasonPage * 3;
    const slice = codes.slice(start, start + 3);
    const rows = [];
    if (screen !== "complete" && !detail && reasonPage === 0) rows.push({ id: "reason-later", key: "reasonLater" });
    for (let i = 0; i < slice.length; i += 1) rows.push({ id: "reason:" + slice[i], code: slice[i] });
    const more = start + 3 < codes.length;
    if (more) rows.push({ id: "reason-more", key: "reasonMore" });
    if (!more && !detail && order.detail.length) rows.push({ id: "reason-detail", key: "unsportingDetail" });
    rows.push({ id: "back", key: "back" });
    return rows;
  }

  function diagnosticLines() {
    const score = scoreOf(view);
    const lines = [
      "fixture " + (view ? view.matchId : ""),
      "confirmed " + (view && view.confirmedCaptures ? view.confirmedCaptures.length : 0),
      "score " + score.kind + (score.text ? " " + score.text : " none"),
      "latency " + (host && host.ok ? host.latencyMs : 0),
      "pending " + (view && view.pending ? view.pending.captureIntentId : "none"),
      "recovery " + (view ? view.recovery : ""),
    ];
    const captures = view && view.confirmedCaptures ? view.confirmedCaptures : [];
    for (let i = 0; i < captures.length; i += 1) {
      lines.push(captures[i].commandType + " " + captures[i].captureIntentId + " " + captures[i].recordId);
    }
    const standing = view && view.discipline ? view.discipline.standingCautions : [];
    for (let i = 0; i < standing.length; i += 1) {
      lines.push("caution " + standing[i].subject.id + " " + standing[i].standingCautionRecordIds.join(","));
    }
    const sendOffs = view && view.discipline ? view.discipline.sendOffs : [];
    for (let i = 0; i < sendOffs.length; i += 1) lines.push("sendoff " + sendOffs[i].pathway + " " + sendOffs[i].recordId);
    const reasons = view && view.reasons ? view.reasons : [];
    for (let i = 0; i < reasons.length; i += 1) lines.push("reason " + reasons[i].status + " " + reasons[i].recordId);
    const observations = view && view.observations ? view.observations : [];
    for (let i = 0; i < observations.length; i += 1) {
      lines.push("observation " + observations[i].reconciliation.status + " " + observations[i].observationId);
    }
    lines.push("certified " + (view ? view.captureStorageCertified : ""));
    lines.push("admitted " + (view ? view.authoritativeCaptureAdmitted : ""));
    return lines;
  }

  function rowsFor() {
    if (screen === "closed") return [{ key: "captureTestOff" }];
    if (screen === "live") {
      const score = scoreOf(view);
      const homeText = score.text ? String(score.home) : "";
      const awayText = score.text ? String(score.away) : "";
      const alerts = (view && view.discipline ? view.discipline.standingCautions : []).some((row) => row.pendingSendOff) ||
        eligibleReasons(view).length > 0 ||
        (view && view.observations ? view.observations : []).some((row) => row.reconciliation.status !== "reconciled");
      return [
        { key: "captureExperimental" },
        { key: "captureClock" },
        score.text ? { text: score.text } : { key: score.kind === "ScoreConflicted" ? "scoreConflict" : "scoreUncertain" },
        { id: "team-home", key: "captureHome", text: homeText },
        { id: "team-away", key: "captureAway", text: awayText },
        alerts ? { id: "alerts", key: "captureAlerts" } : { id: "diagnostics", key: "captureDiagnostics" },
      ];
    }
    if (screen === "event") {
      return [
        { id: "goal", key: "captureGoal" },
        { id: "yellow", key: "captureYellow" },
        { id: "red", key: "captureRed" },
        { id: "sub", key: "captureSub" },
        { id: "back", key: "back" },
      ];
    }
    if (screen === "players" || screen === "out" || screen === "in") {
      const list = players("PARTICIPANT").filter((row) => screen !== "in" || !outgoing || outgoing.id !== row.id);
      const rows = list.map((row) => ({ id: "player:" + row.id, key: row.key }));
      if (screen === "players") rows.push({ id: "officials", key: "teamOfficials" });
      rows.push({ id: "unlisted", key: "numberNotListed" });
      rows.push({ id: "back", key: "back" });
      return rows;
    }
    if (screen === "officials") {
      const rows = players("TEAM_OFFICIAL").map((row) => ({ id: "player:" + row.id, key: row.key }));
      rows.push({ id: "unlisted", key: "numberNotListed" });
      rows.push({ id: "back", key: "back" });
      return rows;
    }
    if (screen === "shirts") {
      return [
        { id: "shirt:7", key: "captureShirt7" },
        { id: "shirt:9", key: "captureShirt9" },
        { id: "shirt:10", key: "captureShirt10" },
        { id: "back", key: "back" },
      ];
    }
    if (screen === "reasons" || screen === "complete") return reasonRows();
    if (screen === "confirm") return [{ id: "confirm", key: sanction === "GOAL" ? "goalConfirm" : "confirmSendOff" }, { id: "back", key: "back" }];
    if (screen === "alerts") {
      const rows = [];
      const standing = view && view.discipline ? view.discipline.standingCautions : [];
      for (let i = 0; i < standing.length; i += 1) {
        if (!standing[i].pendingSendOff) continue;
        const ids = standing[i].standingCautionRecordIds || [];
        rows.push({ id: "sendoff:" + standing[i].subject.id, key: "confirmSendOff", text: ids[0] + " " + ids[1] });
      }
      const pending = eligibleReasons(view);
      for (let i = 0; i < pending.length; i += 1) rows.push({ id: "complete:" + pending[i].recordId, key: "reasonPending", text: pending[i].recordId });
      const observations = view && view.observations ? view.observations : [];
      for (let i = 0; i < observations.length; i += 1) {
        if (observations[i].reconciliation.status === "reconciled") continue;
        rows.push({ id: "reconcile:" + observations[i].observationId, key: "reconciliationPending", text: observations[i].observationId });
      }
      rows.push({ id: "diagnostics", key: "captureDiagnostics" });
      rows.push({ id: "back", key: "back" });
      return rows;
    }
    if (screen === "reconcile") {
      const rows = players(reconcileTarget && reconcileTarget.subjectKind === "TEAM_OFFICIAL" ? "TEAM_OFFICIAL" : "PARTICIPANT")
        .map((row) => ({ id: "pick:" + row.id, key: row.key }));
      rows.push({ id: "back", key: "back" });
      return rows;
    }
    if (screen === "result" || screen === "recovery") {
      const score = scoreOf(view);
      const rows = [
        score.text ? { text: score.text } : { key: score.kind === "ScoreConflicted" ? "scoreConflict" : "scoreUncertain" },
      ];
      if (last && last.status === "OutcomeUnknown" || screen === "recovery") rows.push({ id: "retry", key: "captureRetry" });
      rows.push({ id: "diagnostics", key: "captureDiagnostics" });
      rows.push({ id: "back", key: "back" });
      return rows;
    }
    if (screen === "diagnostics") {
      const lines = diagnosticLines();
      const slice = lines.slice(diagPage * 4, diagPage * 4 + 4);
      const rows = slice.map((line) => ({ text: line }));
      if ((diagPage + 1) * 4 < lines.length) rows.push({ id: "diag-more", key: "reasonMore" });
      rows.push({ id: "back", key: "back" });
      return rows;
    }
    return [{ id: "back", key: "back" }];
  }

  function bannerKey() {
    if (!last || !last.status) return "";
    if (last.status === "OutcomeUnknown") return "outcomeUnknown";
    if (last.status === "Refused") return "captureRefused";
    if (draftOp === "observe" && (last.status === "Confirmed" || last.status === "ValidReplay")) return "observationRetained";
    if (last.status === "Confirmed" || last.status === "ValidReplay") return "controlledRecord";
    return "";
  }

  function model() {
    const score = scoreOf(view);
    return {
      screen: screen,
      titleKey: screen === "closed" ? "captureTestOff" : "controlledPreview",
      rows: rowsFor(),
      scoreKind: score.kind,
      scoreText: score.text,
      bannerKey: bannerKey(),
      bannerReason: last && last.reason ? last.reason : "",
      lastStatus: last && last.status ? last.status : "",
      draftId: draft ? draft.captureIntentId : "",
      admission: {
        captureStorageCertified: !!(view && view.captureStorageCertified),
        authoritativeCaptureAdmitted: !!(view && view.authoritativeCaptureAdmitted),
      },
      diagnostics: {
        fixtureId: view ? view.matchId : "",
        confirmedCount: view && view.confirmedCaptures ? view.confirmedCaptures.length : 0,
        scoreKind: score.kind,
        scoreText: score.text,
        records: view && view.confirmedCaptures ? view.confirmedCaptures : [],
        standing: view && view.discipline ? view.discipline.standingCautions : [],
        sendOffs: view && view.discipline ? view.discipline.sendOffs : [],
        pendingReasons: eligibleReasons(view),
        observations: view && view.observations ? view.observations : [],
        pending: view ? view.pending : null,
        latencyMs: host && host.ok ? host.latencyMs : 0,
        recovery: view ? view.recovery : "",
        captureStorageCertified: !!(view && view.captureStorageCertified),
        authoritativeCaptureAdmitted: !!(view && view.authoritativeCaptureAdmitted),
      },
    };
  }

  function chooseShirt(number) {
    const picked = { label: "shirt #" + number };
    if (sanction === "SUB") {
      if (shirtSide === "out") outgoing = picked;
      else incoming = picked;
      if (outgoing && incoming) finishSub();
      else screen = shirtSide === "out" ? "in" : "out";
      return;
    }
    const observation = {
      type: sanction === "RED" ? "SEND_OFF" : "YELLOW_CARD",
      teamId: teamId(),
      subjectKind: kind,
      labels: { subject: picked.label },
      temporalEvidence: TIME,
      reason: null,
    };
    if (sanction === "RED") observation.pathway = "unresolved";
    clearDraft();
    submitCommand(observation, "observe");
  }

  function finishSub() {
    const outId = outgoing && outgoing.id ? outgoing.id : null;
    const inId = incoming && incoming.id ? incoming.id : null;
    clearDraft();
    if (outId && inId) {
      submitCommand({ type: "SUBSTITUTION", teamId: teamId(), outgoingId: outId, incomingId: inId }, "submit");
      return;
    }
    const observation = {
      type: "SUBSTITUTION",
      teamId: teamId(),
      subjectKind: "PARTICIPANT",
      labels: { outgoing: outgoing.label || "listed", incoming: incoming.label || "listed" },
      temporalEvidence: TIME,
      reason: null,
      completion: "unresolved",
    };
    if (outId || inId) observation.knownParticipants = { outgoingId: outId, incomingId: inId };
    submitCommand(observation, "observe");
  }

  function choosePlayer(id) {
    const row = CAPTURE_FIXTURE_SUBJECTS.find((item) => item.id === id);
    if (!row) return;
    if (sanction === "SUB") {
      const picked = { id: row.id };
      if (screen === "out" || shirtSide === "out" && !outgoing) {
        outgoing = picked;
        screen = "in";
        return;
      }
      incoming = picked;
      finishSub();
      return;
    }
    const resolved = host.resolveSubject({ kind: row.kind, id: row.id });
    if (!resolved || resolved.status !== "bound" || resolved.teamId !== teamId()) return;
    subject = row;
    kind = row.kind;
    reasonPage = 0;
    detail = false;
    screen = "reasons";
  }

  function chooseReason(code) {
    if (screen === "complete" && annotateTarget) {
      const recordId = annotateTarget.recordId;
      const allowed = eligibleReasons(view).some((row) => row.recordId === recordId);
      if (!allowed) {
        finish({ status: "Refused", reason: "reason-incompatible", captureStorageCertified: false, authoritativeCaptureAdmitted: false });
        return;
      }
      const reason = reasonValue(code);
      clearDraft();
      draftOp = "annotate";
      annotateTarget = { recordId: recordId, reason: reason };
      finish(host.annotate(recordId, reason));
      return;
    }
    clearDraft();
    const command = {
      type: sanction === "RED" ? "SEND_OFF" : "YELLOW_CARD",
      subject: { kind: kind, id: subject.id },
      reason: reasonValue(code),
    };
    if (sanction === "RED") command.pathway = "DIRECT";
    submitCommand(command, "submit");
  }

  function confirmSendOff(id) {
    const standing = view && view.discipline ? view.discipline.standingCautions : [];
    const row = standing.find((item) => item.pendingSendOff && item.subject.id === id);
    if (!row) return;
    const ordered = row.standingCautionRecordIds || [];
    if (ordered.length !== 2 || ordered[0] !== row.firstCautionRecordId || ordered[1] !== row.secondCautionRecordId) {
      finish({ status: "Refused", reason: "caution-order", captureStorageCertified: false, authoritativeCaptureAdmitted: false });
      return;
    }
    clearDraft();
    submitCommand({
      type: "SEND_OFF",
      subject: { kind: row.subject.kind, id: row.subject.id },
      reason: null,
      pathway: "SECOND_CAUTION",
      firstCautionRecordId: ordered[0],
      secondCautionRecordId: ordered[1],
    }, "submit");
  }

  function openReconcile(id) {
    const observations = view && view.observations ? view.observations : [];
    reconcileTarget = observations.find((row) => row.observationId === id) || null;
    if (!reconcileTarget) return;
    observationId = id;
    if (reconcileTarget.type === "SUBSTITUTION") {
      const known = reconcileTarget.knownParticipants || { outgoingId: null, incomingId: null };
      reconcileSide = known.outgoingId ? "incoming" : "outgoing";
    } else {
      reconcileSide = "subject";
    }
    screen = "reconcile";
  }

  function pickReconcile(id) {
    if (!reconcileTarget) return;
    if (reconcileTarget.knownSubject && reconcileTarget.knownSubject.id && reconcileTarget.knownSubject.id !== id) {
      finish({ status: "Refused", reason: "observation-subject-conflict", captureStorageCertified: false, authoritativeCaptureAdmitted: false });
      return;
    }
    if (reconcileTarget.type === "SUBSTITUTION") {
      const known = reconcileTarget.knownParticipants || { outgoingId: null, incomingId: null };
      if (known.outgoingId && known.outgoingId !== id && reconcileSide === "outgoing") {
        finish({ status: "Refused", reason: "observation-participant-conflict", captureStorageCertified: false, authoritativeCaptureAdmitted: false });
        return;
      }
      if (known.incomingId && known.incomingId !== id && reconcileSide === "incoming") {
        finish({ status: "Refused", reason: "observation-participant-conflict", captureStorageCertified: false, authoritativeCaptureAdmitted: false });
        return;
      }
      const outgoingId = known.outgoingId || (reconcileSide === "outgoing" ? id : null);
      const incomingId = known.incomingId || (reconcileSide === "incoming" ? id : null);
      if (!outgoingId || !incomingId) {
        reconcileTarget = { ...reconcileTarget, knownParticipants: { outgoingId: outgoingId, incomingId: incomingId } };
        reconcileSide = outgoingId ? "incoming" : "outgoing";
        return;
      }
      if (known.outgoingId && outgoingId !== known.outgoingId || known.incomingId && incomingId !== known.incomingId) {
        finish({ status: "Refused", reason: "observation-participant-conflict", captureStorageCertified: false, authoritativeCaptureAdmitted: false });
        return;
      }
      clearDraft();
      observationId = reconcileTarget.observationId;
      submitCommand({ type: "SUBSTITUTION", teamId: reconcileTarget.teamId, outgoingId: outgoingId, incomingId: incomingId }, "reconcile");
      return;
    }
    const subjectId = reconcileTarget.knownSubject ? reconcileTarget.knownSubject.id : id;
    const command = {
      type: reconcileTarget.type,
      subject: { kind: reconcileTarget.subjectKind, id: subjectId },
      reason: reconcileTarget.reason,
    };
    if (reconcileTarget.type === "SEND_OFF") {
      command.pathway = reconcileTarget.pathway === "unresolved" ? "DIRECT" : reconcileTarget.pathway;
    }
    clearDraft();
    observationId = reconcileTarget.observationId;
    submitCommand(command, "reconcile");
  }

  function retry() {
    if (!host || !host.ok) return;
    refresh();
    if (view && view.pending) {
      finish(host.recover());
      return;
    }
    const saved = host.recall();
    if (saved && saved.op === "annotate" && saved.annotate) {
      draftOp = "annotate";
      finish(host.annotate(saved.annotate.recordId, saved.annotate.reason));
      return;
    }
    if (saved && saved.draft) {
      draft = saved.draft;
      draftOp = saved.op;
      observationId = saved.observationId || null;
    }
    if (!draft) {
      finish({ status: "OutcomeUnknown", reason: "draft-missing", captureStorageCertified: false, authoritativeCaptureAdmitted: false });
      return;
    }
    if (draftOp === "observe") finish(host.observe(draft));
    else if (draftOp === "reconcile") finish(host.reconcile(observationId, draft));
    else finish(host.submit(draft));
  }

  function goBack() {
    if (screen === "result" && last && last.status === "OutcomeUnknown") {
      screen = "recovery";
      return;
    }
    if (screen === "result" || screen === "recovery") {
      if (!last || last.status !== "OutcomeUnknown") {
        clearDraft();
        annotateTarget = null;
      }
      screen = "live";
      return;
    }
    if (screen === "diagnostics") {
      screen = "live";
      return;
    }
    if (detail) {
      detail = false;
      reasonPage = 0;
      return;
    }
    if (screen === "reasons" && reasonPage > 0) {
      reasonPage -= 1;
      return;
    }
    if (screen === "officials") {
      screen = "players";
      return;
    }
    if (screen === "shirts") {
      screen = sanction === "SUB" ? (shirtSide === "in" ? "in" : "out") : "players";
      return;
    }
    if (screen === "in") {
      screen = "out";
      return;
    }
    if (screen === "reasons" || screen === "complete" || screen === "confirm" || screen === "players" || screen === "out" || screen === "reconcile" || screen === "alerts") {
      screen = screen === "alerts" || screen === "complete" || screen === "reconcile" ? "live" : "event";
      if (screen === "event" && (sanction === "YELLOW" || sanction === "RED" || sanction === "SUB")) screen = "live";
      return;
    }
    screen = "live";
  }

  return {
    open(fs) {
      host = openControlledCaptureHost(fs);
      if (!host.ok) {
        screen = "closed";
        last = host;
        view = null;
        return model();
      }
      view = host.ensureStart();
      const saved = host.recall();
      if (saved && saved.draft) {
        draft = saved.draft;
        draftOp = saved.op || "submit";
        observationId = saved.observationId || null;
      }
      if (saved && saved.annotate) annotateTarget = saved.annotate;
      screen = view && (view.recovery === "outcome-unknown" || view.recovery === "closed") ? "recovery" : "live";
      return model();
    },
    click(id) {
      if (screen === "closed") return model();
      if (id === "back") {
        goBack();
        return model();
      }
      if (id === "diagnostics") {
        diagPage = 0;
        screen = "diagnostics";
        return model();
      }
      if (id === "diag-more") {
        diagPage += 1;
        return model();
      }
      if (id === "retry") {
        retry();
        return model();
      }
      if (id === "team-home" || id === "team-away") {
        team = id === "team-away" ? "away" : "home";
        screen = "event";
        return model();
      }
      if (id === "goal" || id === "yellow" || id === "red" || id === "sub") {
        sanction = id === "goal" ? "GOAL" : id === "yellow" ? "YELLOW" : id === "red" ? "RED" : "SUB";
        kind = "PARTICIPANT";
        outgoing = null;
        incoming = null;
        if (sanction === "GOAL") screen = "confirm";
        else if (sanction === "SUB") screen = "out";
        else screen = "players";
        return model();
      }
      if (id === "confirm" && sanction === "GOAL") {
        if (!draft || draftOp !== "submit" || !draft.command || draft.command.type !== "GOAL") clearDraft();
        submitCommand({ type: "GOAL", teamId: teamId() }, "submit");
        return model();
      }
      if (id === "officials") {
        kind = "TEAM_OFFICIAL";
        screen = "officials";
        return model();
      }
      if (id === "unlisted") {
        shirtSide = screen === "in" ? "in" : screen === "out" ? "out" : "subject";
        screen = "shirts";
        return model();
      }
      if (id.indexOf("player:") === 0) {
        choosePlayer(id.slice(7));
        return model();
      }
      if (id.indexOf("shirt:") === 0) {
        chooseShirt(id.slice(6));
        return model();
      }
      if (id === "reason-more") {
        reasonPage += 1;
        return model();
      }
      if (id === "reason-detail") {
        detail = true;
        reasonPage = 0;
        return model();
      }
      if (id === "reason-later" || id.indexOf("reason:") === 0) {
        chooseReason(id === "reason-later" ? "" : id.slice(7));
        return model();
      }
      if (id === "alerts") {
        screen = "alerts";
        return model();
      }
      if (id.indexOf("sendoff:") === 0) {
        confirmSendOff(id.slice(8));
        return model();
      }
      if (id.indexOf("complete:") === 0) {
        const recordId = id.slice(9);
        if (!eligibleReasons(view).some((row) => row.recordId === recordId)) {
          finish({ status: "Refused", reason: "reason-incompatible", captureStorageCertified: false, authoritativeCaptureAdmitted: false });
          return model();
        }
        annotateTarget = { recordId: recordId };
        reasonPage = 0;
        detail = false;
        const capture = (view.confirmedCaptures || []).find((row) => row.recordId === recordId);
        kind = kindFor(recordId);
        sanction = capture && capture.commandType === "SEND_OFF" ? "RED" : "YELLOW";
        screen = "complete";
        return model();
      }
      if (id.indexOf("reconcile:") === 0) {
        openReconcile(id.slice(10));
        return model();
      }
      if (id.indexOf("pick:") === 0) {
        pickReconcile(id.slice(5));
        return model();
      }
      return model();
    },
    view() {
      return model();
    },
  };
}
