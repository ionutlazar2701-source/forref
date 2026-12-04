import { readFileSync, writeFileSync } from "@zos/fs";
import { back, push } from "@zos/router";
import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { openAssignedPreGame } from "../../../utils/assigned_pre_game";
import { assignmentFileName, fileAssignmentStore } from "../../../utils/assignment_store";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { attachDeviceMessaging } from "../../../utils/device_messaging";
import { durablePath, readDurableText } from "../../../utils/installation_continuity";
import { INSTALLATION_FILE } from "../../../utils/installation_id";
import { MATCH_REGISTRY_FILE, readMatchRegistry, transferAdmissionName, transferRootName } from "../../../utils/match_registry";
import { createFileProvisionStore } from "../../../utils/provision_transport";
import { CONTROLLED_ACTIVATION_FILE, readControlledActivation } from "../../../utils/selected_gate";
import { designateDeviceMatch, inspectDeviceLifecycle, openDeviceLifecycle } from "../../../utils/match_lifecycle_device";
import { resolveSelectedMatch } from "../../../utils/selected_match";
import { startControlledActivation } from "../../../utils/selected_entry";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

function registryStore() {
  return {
    read() {
      return readDurableText({ readFileSync: readFileSync }, MATCH_REGISTRY_FILE);
    },
  };
}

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

function admissionOf(matchId) {
  try {
    return resolveSelectedMatch({
      matchId: matchId,
      registry: registryStore(),
      installation: installationStore(),
      openProvision: openProvision(matchId),
    });
  } catch (err) {
    return null;
  }
}

function admissionLabel(matchId) {
  const resolved = admissionOf(matchId);
  const state = resolved && resolved.ok ? resolved.context.admissionState : "";
  if (state === "WATCH_ACTIVATED") return t("admissionActivated");
  if (state === "WATCH_CONFIG_VERIFIED") return t("configVerified");
  return t("admissionUnread");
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
    const loaded = readMatchRegistry(registryStore());
    const matches = loaded.ok ? loaded.matches : [];
    const selected = this._matchId
      ? matches.filter((entry) => entry.matchId === this._matchId)[0]
      : null;
    if (selected) {
      const minutes = minutesOf(selected);
      const rows = [
        { label: selected.awayName },
        { label: minutes + " + " + minutes },
        { label: admissionLabel(selected.matchId), color: TEXT_WARNING },
      ];
      const resolved = admissionOf(selected.matchId);
      const state = resolved && resolved.ok ? resolved.context.admissionState : "";
      const eligible = state === "WATCH_CONFIG_VERIFIED" || state === "WATCH_ACTIVATED";
      if (eligible) {
        rows.push({
          label: t("openMatch"),
          name: "open-match",
          action: () => this.enter(selected.matchId),
        });
      }
      if (state === "WATCH_ACTIVATED") {
        rows.push({
          label: t("controlledTest"),
          name: "controlled-test",
          action: () => this.control(selected.matchId),
        });
      }
      if (this._notice) rows.push({ label: this._notice, color: TEXT_WARNING });
      if (this._code) rows.push({ label: this._code, color: TEXT_WARNING });
      rows.push({ label: t("matchList"), action: () => this.showList() });
      stack(this._metrics, selected.homeName, rows);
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
    const evidence = inspectDeviceLifecycle(this._matchId);
    const code = (result && (result.diagnostic || result.reason)) || "";
    this._code = code + " owner=" + evidence.owner + " record=" + evidence.record;
    if (result && result.reason === "lifecycle-held") this._notice = t("lifecycleHeld");
    else if (result && (result.uncertain || result.reason === "preview-not-promoted")) this._notice = t("lifecycleUncertain");
    else this._notice = t("admissionUnread");
    console.log("FORREF_LIFECYCLE screen=" + this._code);
    this.paint();
  },
  control(matchId) {
    const marked = designateDeviceMatch(matchId);
    if (!marked.ok) {
      this.showRefusal(marked);
      return;
    }
    this.enter(matchId);
  },
  assignedDeps(matchId) {
    const store = fileAssignmentStore({ readFileSync: readFileSync, writeFileSync: writeFileSync });
    return {
      matchId: matchId,
      registry: registryStore(),
      installation: installationStore(),
      openProvision: openProvision(matchId),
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
  },
  enter(matchId) {
    const assigned = openAssignedPreGame(this.assignedDeps(matchId));
    if (assigned.ok) {
      this._notice = "";
      this._code = "";
      push({ url: "page/gt/hub/index.page", params: JSON.stringify({ matchId: matchId }) });
      return;
    }
    if (assigned.reason === "incompatible-history" || assigned.reason === "recipient" || assigned.reason === "conflict" || assigned.reason === "assignment-corrupt") {
      this.showRefusal(assigned);
      return;
    }
    const opened = openDeviceLifecycle(matchId);
    if (!opened.ok) {
      this.showRefusal(opened);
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
      registry: registryStore(),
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
