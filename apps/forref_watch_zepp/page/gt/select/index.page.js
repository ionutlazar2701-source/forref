import { screenMark } from "../../../utils/screen_trace";
import { readFileSync, readdirSync, statSync, writeFileSync } from "@zos/fs";
import { beginLoading, dismissLoading, freezeLoading, paintLoading } from "../../../utils/navigation_loading";
import { back, push, replace } from "@zos/router";
import { onGesture, GESTURE_RIGHT } from "@zos/interaction";
import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { readOperationalCatalogue } from "../../../utils/assignment_catalogue";
import { openAssignedPreGame } from "../../../utils/assigned_pre_game";
import { assignmentDigestName, assignmentFileName, fileAssignmentStore } from "../../../utils/assignment_store";
import { probeHistoricalFile } from "../../../utils/historical_evidence";
import { bindBack, clear, logDevice, ownsScreenWidget, paintBase, setWidgetText, stack } from "../../../utils/chrome";
import { matchListSurface } from "../../../utils/match_list_surface";
import { presentationName, readMatchPresentation } from "../../../utils/match_presentation";
import { releaseListRows, previewSelection, recallMatchList, rememberMatchList } from "../../../utils/match_list_view";
import { afterPaint, readInSlices } from "../../../utils/screen_yield";
import { attachDeviceMessaging } from "../../../utils/device_messaging";
import { durablePath, readDurableInstallation, readDurableText } from "../../../utils/installation_continuity";
import { INSTALLATION_FILE } from "../../../utils/installation_id";
import { MATCH_REGISTRY_FILE, transferAdmissionName, transferRootName } from "../../../utils/match_registry";
import { createFileProvisionStore } from "../../../utils/provision_transport";
import { createReceivedMatchDocuments } from "../../../utils/received_match_documents";
import { readRehearsalReceipt, receiptName, rehearsalStepName } from "../../../utils/rehearsal_archive";
import { CONTROLLED_ACTIVATION_FILE, readControlledActivation } from "../../../utils/selected_gate";
import { startControlledActivation } from "../../../utils/selected_entry";
import { t } from "../../../utils/entry_text";
import { TEXT_WARNING } from "../../../utils/theme";

const receivedFiles = { readFileSync, readdirSync, statSync, writeFileSync };
const receivedDocuments = createReceivedMatchDocuments(receivedFiles);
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
    screenMark("select.build");
    this._metrics = logDevice("select");
    bindBack(false);
    onGesture({ callback: event => {
      if (event !== GESTURE_RIGHT || this._hidden || this._closed) return false;
      if (this._busy) return true;
      if (this._opening) {
        dismissLoading(this);
        this.showList();
      } else if (this._matchId) this.showList();
      else back();
      return true;
    } });
    this._showReady = false;
    if (this._matchId) {
      this.paint();
      return;
    }
    this.paint();
    this.scheduleLoad();
  },
  onHide() {
    this._hidden = true;
    if (this._replacing) freezeLoading(this);
    else dismissLoading(this);
    this._loadQueued = null;
  },
  onDestroy() {
    this.onHide();
    this._closed = true;
    if (this._replacing) releaseListRows();
  },
  onShow() {
    if (!this._metrics || this._closed) return;
    if (this._matchId || this._busy) { this._hidden = false; return; }
    if (this._hidden) {
      this._replacing = false;
      this._hidden = false;
      this._showReady = true;
      this.paint();
    }
    if (!this._showReady) {
      this._showReady = true;
      return;
    }
    this.scheduleLoad();
  },
  scheduleLoad() {
    if (this._loadQueued) return;
    const ticket = this._loadQueued = {};
    const current = () => this._loadQueued === ticket && !this._closed && !this._hidden &&
      !this._matchId && !this._busy && !this._opening;
    afterPaint(() => {
      if (!current()) return;
      let names = null;
      try { names = readdirSync({ path: "data://" }); } catch { /* Unavailable. */ }
      const files = new Set(Array.isArray(names) ? names.map(name => String(name).split("/").pop()) : []);
      const presentation = (id, hash) => files.has(presentationName(id))
        ? readMatchPresentation(receivedFiles, id, hash) : null;
      const assigned = this.listed(names);
      for (const entry of assigned.matches) entry.presentation = presentation(entry.matchId, entry.assignmentHash);
      const publish = (received) => {
        rememberMatchList(assigned, received);
        this.paint();
      };
      readInSlices(this.receivedMatches(names, files, publish, presentation), current, (received) => {
        publish(received);
        // Only warm the visible choices, after publishing. A tap or Back
        // retires the ticket before the next synchronous read can start.
        const warm = received.matches.slice(0, 2).filter(row => !receivedDocuments.hasRecent(row.matchId));
        const next = () => {
          if (!current()) return;
          if (!warm.length) { this._loadQueued = null; return; }
          afterPaint(() => {
            if (!current()) return;
            const row = warm.shift();
            receivedDocuments.read(row.watchId, row.matchId);
            next();
          });
        };
        next();
      });
    });
  },
  paint() {
    const selected = this._matchId ? this.assignment(this._matchId) : null;
    if (this._matchId) {
      clear();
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
    const show = (rows, state) => {
      // Preserve the viewport only while both the labels and destinations match.
      const key = JSON.stringify([t("officiateTitle"), state, rows.map(({ entry, status }) => [entry, status])]);
      if (this._listKey === key && ownsScreenWidget(this._heading) &&
          setWidgetText(this._heading, t("officiateTitle"))) return;
      clear();
      paintBase(this._metrics);
      this._listKey = key;
      this._heading = matchListSurface(this._metrics, t("officiateTitle"), rows, state);
    };
    const cached = recallMatchList();
    if (!cached) {
      clear();
      paintLoading(this, this._metrics, false);
      return;
    }
    dismissLoading(this);
    const assigned = cached.assigned;
    const received = cached.received;
    const matches = (assigned.ok ? assigned.matches : []).map((entry) => ({ entry, received: false }));
    const assignedIds = new Set(matches.map(({ entry }) => entry.matchId));
    for (const entry of received.matches) {
      if (!assignedIds.has(entry.matchId)) matches.push({ entry, received: true });
    }
    const rows = matches.map(({ entry, received }) => ({
      entry,
      status: received && entry.synchronized ? t("rehearsalSynchronized") : "",
      action: () => received ? this.openReceived(entry.matchId) : this.openMatch(entry.matchId),
    }));
    show(rows, !assigned.ok || received.uncertain ? "unavailable" : received.loading ? "loading" : "");
  },
  *receivedMatches(names, files, publish, presentation) {
    const ids = receivedDocuments.ids(names);
    if (!ids) return { matches: [], uncertain: true };
    if (!ids.length) return { matches: [], uncertain: false };
    const watch = readDurableInstallation(receivedFiles);
    if (!watch.ok) return { matches: [], uncertain: true };
    const matches = [];
    let uncertain = false;
    for (let i = 0; i < ids.length; i++) {
      if (i > 0) yield;
      const id = ids[i];
      const row = receivedDocuments.readForList(watch.id, id, matches.length, files);
      if (!row) { uncertain = true; continue; }
      const receipt = files.has(receiptName(id)) ? readRehearsalReceipt(receivedFiles, id).receipt : null;
      const synchronized = receipt?.documentHash === row.documentHash &&
        receipt.watchInstallationId === watch.id && receipt.phoneInstallationId === row.phoneInstallationId;
      matches.push({ ...row, synchronized,
        // Scheduling hint only. The detail page checks the full directory again.
        unstarted: !receipt && !files.has(rehearsalStepName(id, 1)),
        presentation: presentation(id, row.assignmentHash) });
      if (matches.length === 4 && i + 1 < ids.length && !recallMatchList()) {
        publish({ matches: matches.slice(), uncertain, loading: true });
      }
    }
    return { matches, uncertain };
  },
  openReceived(matchId) {
    this._notice = "";
    if (this._opening || this._hidden || this._closed) return;
    screenMark("officiate.tap");
    const entry = recallMatchList()?.received.matches.find((item) => item.matchId === matchId);
    this._loadQueued = null;
    // Native row buttons belong to the scroll container. Deleting their
    // parent inside click_func can destroy the event target mid-dispatch.
    const pending = this._opening = {};
    const failed = () => {
      this._replacing = false;
      previewSelection(null);
      dismissLoading(this);
      if (!this._hidden && !this._closed) this.showList();
    };
    afterPaint(() => {
      if (this._opening !== pending || this._hidden || this._closed) return;
      this._opening = this._heading = this._listKey = null;
      try {
        clear();
        beginLoading(this, this._metrics, false, () => {
          try {
            receivedDocuments.keepSelected(matchId);
            previewSelection(entry);
            screenMark("officiate.route");
            // Zepp can evaluate the incoming module before disposing of this
            // page. Replace through a small, independent loading route.
            this._replacing = true;
            replace({ url: "page/gt/match-entry/index.page",
              params: JSON.stringify({ matchId, fromList: true }) });
          } catch { failed(); }
        });
        screenMark("officiate.label");
      } catch { failed(); }
    });
  },
  openMatch(matchId) {
    if (this._opening || this._hidden || this._closed) return;
    this._loadQueued = null;
    beginLoading(this, this._metrics, false, () => {
      this._matchId = matchId;
      this._notice = "";
      this._code = "";
      dismissLoading(this);
      this.paint();
    });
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
  listed(names) {
    return readOperationalCatalogue({
      listNames: () => names,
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
