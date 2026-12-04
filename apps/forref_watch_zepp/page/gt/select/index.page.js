import { readFileSync, readdirSync, writeFileSync } from "@zos/fs";
import { back, push } from "@zos/router";
import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { readOperationalCatalogue } from "../../../utils/assignment_catalogue";
import { openAssignedPreGame } from "../../../utils/assigned_pre_game";
import { assignmentFileName, fileAssignmentStore } from "../../../utils/assignment_store";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { attachDeviceMessaging } from "../../../utils/device_messaging";
import { durablePath, readDurableText } from "../../../utils/installation_continuity";
import { INSTALLATION_FILE } from "../../../utils/installation_id";
import { MATCH_REGISTRY_FILE, transferAdmissionName, transferRootName } from "../../../utils/match_registry";
import { createFileProvisionStore } from "../../../utils/provision_transport";
import { CONTROLLED_ACTIVATION_FILE, readControlledActivation } from "../../../utils/selected_gate";
import { startControlledActivation } from "../../../utils/selected_entry";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

function installationStore() {
  return {
    read() {
      return readDurableText({ readFileSync: readFileSync }, INSTALLATION_FILE);
    },
  };
}

function gateOpen() {
  return readControlledActivation(() => readDurableText({ readFileSync: readFileSync }, CONTROLLED_ACTIVATION_FILE));
}

function openProvision(matchId) {
  return (rootName, admissionName) => {
    if (rootName !== transferRootName(matchId) || admissionName !== transferAdmissionName(matchId)) return null;
    return createFileProvisionStore({ readFileSync: readFileSync, writeFileSync: writeFileSync }, durablePath(rootName), durablePath(admissionName));
  };
}

function runningApp() {
  const lookup = globalThis.getApp;
  return typeof lookup === "function" ? lookup() : null;
}

function minutesOf(entry) {
  return Math.round((entry.halfDurationMs || 0) / 60000);
}

Page({
  onInit() {
    this._matchId = "";
    this._busy = false;
    this._notice = "";
    this._code = "";
  },
  build() {
    this._metrics = logDevice("select");
    bindBack(false);
    this.paint();
  },
  paint() {
    clear();
    const loaded = this.listed();
    const matches = loaded.ok ? loaded.matches : [];
    const selected = this._matchId ? this.assignment(this._matchId) : null;
    if (this._matchId) {
      const view = selected && selected.ok ? selected.view : null;
      const rows = [];
      if (view) {
        const minutes = minutesOf(view);
        rows.push({ label: view.awayName });
        rows.push({ label: minutes + " + " + minutes });
        rows.push({ label: t("configVerified"), color: TEXT_WARNING });
        rows.push({
          label: t("openMatch"),
          name: "open-match",
          action: () => this.enter(view.matchId),
        });
      } else {
        rows.push({ label: t("admissionUnread"), color: TEXT_WARNING });
      }
      if (this._notice) rows.push({ label: this._notice, color: TEXT_WARNING });
      if (this._code) rows.push({ label: this._code, color: TEXT_WARNING });
      rows.push({ label: t("matchList"), action: () => this.showList() });
      stack(this._metrics, view ? view.homeName : t("select"), rows);
      return;
    }
    const rows = [{ label: t("configVerified"), color: TEXT_WARNING }];
    if (!loaded.ok) rows.push({ label: t("matchesKept"), color: TEXT_WARNING });
    else if (!matches.length) rows.push({ label: t("noVerifiedMatch") });
    for (let i = 0; i < matches.length; i += 1) {
      const entry = matches[i];
      rows.push({
        label: entry.homeName + "  ·  " + entry.awayName,
        name: "select-match-" + i,
        action: () => this.openMatch(entry.matchId),
      });
    }
    rows.push({ label: t("back"), action: () => back() });
    stack(this._metrics, t("availableMatches"), rows);
  },
  openMatch(matchId) {
    this._matchId = matchId;
    this._notice = "";
    this._code = "";
    this.paint();
  },
  showList() {
    this._matchId = "";
    this._notice = "";
    this._code = "";
    this.paint();
  },
  showRefusal(result) {
    const code = (result && (result.diagnostic || result.reason)) || "";
    this._code = code;
    this._notice = t("admissionUnread");
    console.log("FORREF_LIFECYCLE screen=" + this._code);
    this.paint();
  },
  listed() {
    return readOperationalCatalogue({
      listNames: () => {
        try {
          const names = readdirSync({ path: "data://" });
          return Array.isArray(names) ? names : null;
        } catch (err) {
          return null;
        }
      },
      open: (matchId) => openAssignedPreGame(this.assignedDeps(matchId)),
    });
  },
  assignment(matchId) {
    return openAssignedPreGame(this.assignedDeps(matchId));
  },
  assignedDeps(matchId) {
    const store = fileAssignmentStore({ readFileSync: readFileSync, writeFileSync: writeFileSync });
    return {
      matchId: matchId,
      installation: installationStore(),
      openProvision: openProvision(matchId),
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
  },
  enter(matchId) {
    const assigned = openAssignedPreGame(this.assignedDeps(matchId));
    if (!assigned.ok) {
      this.showRefusal(assigned);
      return;
    }
    this._notice = "";
    this._code = "";
    push({ url: "page/gt/hub/index.page", params: JSON.stringify({ matchId: matchId }) });
  },
  activate(matchId) {
    if (this._busy || !gateOpen()) return;
    this._busy = true;
    const app = runningApp();
    const plugin = typeof appPlugin === "function" ? appPlugin : null;
    let messaging = null;
    try {
      messaging = app ? attachDeviceMessaging(app, plugin, 1) : null;
    } catch (err) {
      messaging = null;
    }
    const request = messaging && typeof messaging.request === "function"
      ? (message) => messaging.request(message, { timeout: 8000 })
      : null;
    startControlledActivation({
      controlled: true,
      matchId: matchId,
      registry: {
        read() {
          return readDurableText({ readFileSync: readFileSync }, MATCH_REGISTRY_FILE);
        },
      },
      installation: installationStore(),
      openProvision: openProvision(matchId),
      sideRequest: request,
    }).then(() => {
      this._busy = false;
      this.paint();
    }).catch(() => {
      this._busy = false;
      this.paint();
    });
  },
});
