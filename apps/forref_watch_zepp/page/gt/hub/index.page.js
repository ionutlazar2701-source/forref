import { paintLoading, dismissLoading } from "../../../utils/navigation_loading";
import { readFileSync, statSync } from "@zos/fs";
import { back } from "@zos/router";
import { readAssignedMatchScore } from "../../../utils/assigned_match_score";
import { openAssignedPreGame } from "../../../utils/assigned_pre_game";
import { assignmentDigestName, assignmentFileName, fileAssignmentStore } from "../../../utils/assignment_store";
import { probeHistoricalFile } from "../../../utils/historical_evidence";
import { afterPaint } from "../../../utils/screen_yield";
import { clear, logDevice, bindBack, stack } from "../../../utils/chrome";
import { durablePath, readDurableText } from "../../../utils/installation_continuity";
import { INSTALLATION_FILE } from "../../../utils/installation_id";
import { transferAdmissionName, transferRootName } from "../../../utils/match_registry";
import { createFileProvisionStore } from "../../../utils/provision_transport";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

const fs = { readFileSync, statSync };

function minutes(view) {
  return Math.round(view.halfDurationMs / 60000);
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

function assignedDeps(matchId) {
  const store = fileAssignmentStore(fs);
  return {
    matchId: matchId,
    installation: { read: () => readDurableText(fs, INSTALLATION_FILE) },
    openProvision: (rootName, admissionName) => {
      if (rootName !== transferRootName(matchId) || admissionName !== transferAdmissionName(matchId)) return null;
      return createFileProvisionStore(
        fs,
        durablePath(rootName),
        durablePath(admissionName),
      );
    },
    readAssignment: (name) => {
      if (name !== assignmentFileName(matchId) && name !== assignmentDigestName(matchId)) {
        return { status: "absent", text: "" };
      }
      return store.read(name);
    },
    probe: (name) => probeHistoricalFile(fs, name),
  };
}

function rosterLabel(view) {
  if (!view.participantsSupplied) return t("participantsUnavailable");
  if (!view.participants || !view.participants.length) return t("participantsNone");
  return t("participantFields");
}

function scoreRow(view) {
  const score = readAssignedMatchScore({
    fs, matchId: view.matchId, assignmentHash: view.assignmentHash,
  });
  if (score.kind === "KnownScore") {
    const home = score.goalsByTeam[view.homeTeamId];
    const away = score.goalsByTeam[view.awayTeamId];
    if (Number.isInteger(home) && Number.isInteger(away)) {
      return { label: home + "–" + away };
    }
  }
  return {
    label: t(score.kind === "ScoreConflicted" ? "scoreConflict" : "scoreUnavailable"),
    color: TEXT_WARNING,
  };
}

Page({
  onInit(params) {
    const data = parse(params);
    this._matchId = typeof data.matchId === "string" ? data.matchId : "";
    this._notice = "";
  },
  holdSession(metrics) {
    this._notice = t("sessionLater");
    this.paintMatch(metrics);
  },
  build() {
    const metrics = logDevice("hub");
    bindBack(false);
    clear();
    if (!this._matchId) {
      stack(metrics, t("hub"), [
        { label: t("noAssignedMatch"), color: TEXT_WARNING },
        { label: t("back"), action: () => back() },
      ]);
      return;
    }
    paintLoading(this, metrics, false);
    const ticket = this._loading = {};
    afterPaint(() => { if (this._loading === ticket) this.paintMatch(metrics); });
  },
  onDestroy() { dismissLoading(this); this._loading = null; },
  paintMatch(metrics) {
    dismissLoading(this);
    clear();
    const opened = openAssignedPreGame(assignedDeps(this._matchId));
    if (!opened.ok || !opened.view) {
      stack(metrics, t("hub"), [
        { label: t("noOpenMatch"), color: TEXT_WARNING },
        { label: opened.reason || "hub-reopen", color: TEXT_WARNING },
        { label: t("back"), action: () => back() },
      ]);
      return;
    }
    const view = opened.view;
    const span = minutes(view);
    const rows = [
      { label: view.awayName },
      scoreRow(view),
      { label: rosterLabel(view) },
      { label: view.rulesSupplied ? t("rulesSupplied") : t("rulesUnavailable") },
      { label: span + " + " + span + " · " + (this._notice || t("clockStopped")), color: TEXT_WARNING, fitText: true },
      { label: t("warmup"), name: "hub-warmup", action: () => this.holdSession(metrics) },
      { label: t("incident"), name: "hub-incident", action: () => this.holdSession(metrics) },
      { label: t("kickOff"), name: "hub-kickoff", action: () => this.holdSession(metrics) },
      { label: t("back"), action: () => back() },
    ];
    stack(metrics, view.homeName, rows);
  },
});
