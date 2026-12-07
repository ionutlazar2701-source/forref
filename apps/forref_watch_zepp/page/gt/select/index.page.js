import { readFileSync, readdirSync, statSync, writeFileSync } from "@zos/fs";
import { back, push } from "@zos/router";
import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { readOperationalCatalogue } from "../../../utils/assignment_catalogue";
import { openAssignedPreGame } from "../../../utils/assigned_pre_game";
import { assignmentDigestName, assignmentFileName, fileAssignmentStore } from "../../../utils/assignment_store";
import { probeHistoricalFile } from "../../../utils/historical_evidence";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { recallMatchList, rememberMatchList } from "../../../utils/match_list_view";
import { afterPaint } from "../../../utils/screen_yield";
import { attachDeviceMessaging } from "../../../utils/device_messaging";
import { durablePath, readDurableInstallation, readDurableText } from "../../../utils/installation_continuity";
import { INSTALLATION_FILE } from "../../../utils/installation_id";
import { MATCH_REGISTRY_FILE, transferAdmissionName, transferRootName } from "../../../utils/match_registry";
import { createFileProvisionStore } from "../../../utils/provision_transport";
import { createReceivedMatchDocuments } from "../../../utils/received_match_documents";
import { readRehearsalReceipt } from "../../../utils/rehearsal_archive";
import { CONTROLLED_ACTIVATION_FILE, readControlledActivation } from "../../../utils/selected_gate";
import { startControlledActivation } from "../../../utils/selected_entry";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

const receivedFiles = { readFileSync, readdirSync, statSync };
const receivedDocuments = createReceivedMatchDocuments(receivedFiles);
const MATCHES_PER_PAGE = 3;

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
    this._listPage = 0;
    this._busy = false;
    this._notice = "";
    this._code = "";
  },
  build() {
    this._metrics = logDevice("select");
    bindBack(false);
    this._showReady = false;
    if (this._matchId) {
      this.paint();
      return;
    }
    this.paint();
    this.scheduleLoad();
  },
  onShow() {
    if (!this._metrics || this._matchId || this._busy) return;
    if (!this._showReady) {
      this._showReady = true;
      return;
    }
    this.scheduleLoad();
  },
  scheduleLoad() {
    if (this._loadQueued) return;
    this._loadQueued = true;
    const page = this;
    afterPaint(() => {
      page._loadQueued = false;
      if (page._matchId || page._busy) return;
      page.loadList();
    });
  },
  loadList() {
    const assigned = this.listed();
    const received = this.receivedMatches();
    rememberMatchList(assigned, received);
    if (this._matchId || this._busy) return;
    this.paint();
  },
  paint() {
    clear();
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
    const cached = recallMatchList();
    if (!cached) {
      stack(this._metrics, t("matchesList"), [
        { label: t("listLoading") },
        { label: t("back"), action: () => back() },
      ]);
      return;
    }
    const assigned = cached.assigned;
    const received = cached.received;
    const matches = (assigned.ok ? assigned.matches : []).map((entry) => ({ entry, received: false }));
    const assignedIds = new Set(matches.map(({ entry }) => entry.matchId));
    for (const entry of received.matches) {
      if (!assignedIds.has(entry.matchId)) matches.push({ entry, received: true });
    }
    this._listPage = Math.min(this._listPage, Math.max(0, Math.ceil(matches.length / MATCHES_PER_PAGE) - 1));
    const first = this._listPage * MATCHES_PER_PAGE;
    const rows = [];
    if (!assigned.ok || received.uncertain || this._notice) {
      rows.push({ label: this._notice || t("matchesKept"), color: TEXT_WARNING });
    } else if (!matches.length) rows.push({ label: t("noVerifiedMatch") });
    matches.slice(first, first + MATCHES_PER_PAGE).forEach(({ entry, received }, index) => {
      rows.push({
        label: entry.homeName + "  ·  " + entry.awayName +
          (received ? " · " + t(entry.synchronized ? "rehearsalSynchronized" : "practiceMatch") : ""),
        name: (received ? "select-received-" : "select-match-") + (first + index),
        action: () => received ? this.openReceived(entry.matchId) : this.openMatch(entry.matchId),
      });
    });
    if (first > 0) rows.push({ label: t("receivedPrevious"), action: () => this.turnList(-1) });
    if (first + MATCHES_PER_PAGE < matches.length) rows.push({ label: t("receivedNext"), action: () => this.turnList(1) });
    rows.push({ label: t("back"), action: () => back() });
    stack(this._metrics, t("matchesList"), rows);
  },
  turnList(delta) {
    this._listPage = Math.max(0, this._listPage + delta);
    this._notice = "";
    this.paint();
  },
  receivedMatches() {
    const ids = receivedDocuments.ids();
    if (!ids) return { matches: [], uncertain: true };
    if (!ids.length) return { matches: [], uncertain: false };
    const watch = readDurableInstallation(receivedFiles);
    if (!watch.ok) return { matches: [], uncertain: true };
    const matches = [];
    let uncertain = false;
    for (const id of ids) {
      const result = receivedDocuments.read(watch.id, id);
      if (result.status !== "read") { uncertain = true; continue; }
      const { receipt } = readRehearsalReceipt(receivedFiles, id);
      const synchronized = receipt?.documentHash === result.document.documentHash &&
        receipt.watchInstallationId === watch.id && receipt.phoneInstallationId === result.phoneInstallationId;
      matches.push({ ...result.header, synchronized });
    }
    return { matches, uncertain };
  },
  openReceived(matchId) {
    const watch = readDurableInstallation(receivedFiles);
    if (!watch.ok || receivedDocuments.read(watch.id, matchId).status !== "read") {
      this._notice = t("documentStorageUncertain");
      this.paint();
      return;
    }
    this._notice = "";
    push({ url: "page/gt/match-rehearsal/index.page", params: JSON.stringify({ matchId }) });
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
    this.scheduleLoad();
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
        if (name !== assignmentFileName(matchId) && name !== assignmentDigestName(matchId)) {
          return { status: "absent", text: "" };
        }
        return store.read(name);
      },
      probe: (name) => probeHistoricalFile({ readFileSync: readFileSync, statSync: statSync }, name),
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
