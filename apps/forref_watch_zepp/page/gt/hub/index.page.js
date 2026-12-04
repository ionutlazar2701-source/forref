import { readFileSync, writeFileSync } from "@zos/fs";
import { back } from "@zos/router";
import { openAssignedPreGame } from "../../../utils/assigned_pre_game";
import { assignmentFileName, fileAssignmentStore } from "../../../utils/assignment_store";
import { logDevice, bindBack, stack } from "../../../utils/chrome";
import { durablePath, readDurableText } from "../../../utils/installation_continuity";
import { INSTALLATION_FILE } from "../../../utils/installation_id";
import { transferAdmissionName, transferRootName } from "../../../utils/match_registry";
import { createFileProvisionStore } from "../../../utils/provision_transport";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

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
  const store = fileAssignmentStore({ readFileSync: readFileSync, writeFileSync: writeFileSync });
  return {
    matchId: matchId,
    installation: { read: () => readDurableText({ readFileSync: readFileSync }, INSTALLATION_FILE) },
    openProvision: (rootName, admissionName) => {
      if (rootName !== transferRootName(matchId) || admissionName !== transferAdmissionName(matchId)) return null;
      return createFileProvisionStore(
        { readFileSync: readFileSync, writeFileSync: writeFileSync },
        durablePath(rootName),
        durablePath(admissionName),
      );
    },
    readAssignment: (name) => {
      if (name !== assignmentFileName(matchId)) return { status: "absent", text: "" };
      return store.read(name);
    },
    probe: (name) => {
      const read = readDurableText({ readFileSync: readFileSync }, name);
      if (!read || read.status === "absent") return { status: "absent", text: "" };
      if (read.status !== "ok") return { status: "unreadable", text: "" };
      return { status: "present", text: String(read.text) };
    },
  };
}

function rosterLabel(view) {
  if (!view.participantsSupplied) return t("participantsUnavailable");
  if (!view.participants || !view.participants.length) return t("participantsNone");
  return t("participantFields");
}

Page({
  onInit(params) {
    const data = parse(params);
    this._matchId = typeof data.matchId === "string" ? data.matchId : "";
    this._notice = "";
  },
  holdSession() {
    this._notice = t("sessionLater");
    this.build();
  },
  build() {
    const metrics = logDevice("hub");
    bindBack(false);
    if (!this._matchId) {
      stack(metrics, t("hub"), [
        { label: t("noAssignedMatch"), color: TEXT_WARNING },
        { label: t("back"), action: () => back() },
      ]);
      return;
    }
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
      { label: span + " + " + span },
      { label: rosterLabel(view) },
      { label: view.rulesSupplied ? t("rulesSupplied") : t("rulesUnavailable") },
      { label: this._notice || t("clockStopped"), color: TEXT_WARNING },
      { label: t("warmup"), name: "hub-warmup", action: () => this.holdSession() },
      { label: t("incident"), name: "hub-incident", action: () => this.holdSession() },
      { label: t("kickOff"), name: "hub-kickoff", action: () => this.holdSession() },
      { label: t("back"), action: () => back() },
    ];
    stack(metrics, view.homeName, rows);
  },
});
