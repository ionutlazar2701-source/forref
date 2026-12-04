import { readFileSync, writeFileSync } from "@zos/fs";
import { push, back } from "@zos/router";
import { openAssignedPreGame } from "../../../utils/assigned_pre_game";
import { assignmentFileName, fileAssignmentStore } from "../../../utils/assignment_store";
import { logDevice, bindBack, stack } from "../../../utils/chrome";
import { readDurableText } from "../../../utils/installation_continuity";
import { INSTALLATION_FILE } from "../../../utils/installation_id";
import { MATCH_REGISTRY_FILE, transferAdmissionName, transferRootName } from "../../../utils/match_registry";
import { inspectDeviceLifecycle, resumeDeviceLifecycle } from "../../../utils/match_lifecycle_device";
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
    registry: { read: () => readDurableText({ readFileSync: readFileSync }, MATCH_REGISTRY_FILE) },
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
      if (!read || read.status === "absent") return { status: "absent" };
      if (read.status !== "ok") return { status: "unreadable" };
      return { status: "present" };
    },
  };
}

Page({
  onInit(params) {
    const data = parse(params);
    this._matchId = typeof data.matchId === "string" ? data.matchId : "";
  },
  build() {
    const metrics = logDevice("hub");
    bindBack(false);
    const opened = this._matchId ? openAssignedPreGame(assignedDeps(this._matchId)) : resumeDeviceLifecycle();
    if (!opened.ok || !opened.view) {
      const evidence = inspectDeviceLifecycle(opened.matchId || "");
      const label = opened.uncertain ? t("lifecycleUncertain") : opened.reason === "lifecycle-held" ? t("lifecycleHeld") : t("noOpenMatch");
      const code = (opened.diagnostic || opened.reason || "hub-reopen") + " owner=" + evidence.owner + " record=" + evidence.record;
      stack(metrics, t("hub"), [
        { label: label, color: TEXT_WARNING },
        { label: code, color: TEXT_WARNING },
        { label: t("back"), action: () => back() },
      ]);
      return;
    }
    const view = opened.view;
    const span = minutes(view);
    const roster = view.participantsSupplied
      ? (view.participants && view.participants.length ? t("participantsSupplied") : t("participantsNone"))
      : t("participantsUnavailable");
    const rules = view.rulesSupplied ? t("rulesSupplied") : t("rulesUnavailable");
    stack(metrics, view.homeName, [
      { label: view.awayName },
      { label: span + " + " + span },
      { label: roster },
      { label: rules },
      { label: view.running ? t("clockPreview") : t("clockStopped"), color: TEXT_WARNING },
      { label: t("warmup"), name: "hub-warmup", action: () => push({ url: "page/gt/warmup/index.page" }) },
      { label: t("incident"), name: "hub-incident", action: () => push({ url: "page/gt/incident/index.page" }) },
      { label: t("kickOff"), name: "hub-kickoff", action: () => push({ url: "page/gt/toss/index.page" }) },
      { label: t("back"), action: () => back() },
    ]);
  },
});
