import { GESTURE_LEFT, KEY_BACK, KEY_EVENT_CLICK, onGesture, onKey } from "@zos/interaction";
import { settingsWindow, SETTINGS_ORIGIN } from "../../../utils/settings_surface";
import { getDeviceInfo } from "@zos/device";
import { closeSync, openSync, O_APPEND, O_CREAT, O_RDWR, O_WRONLY, readFileSync, readdirSync, rmSync, statSync, writeFileSync, writeSync } from "@zos/fs";
import { back, push } from "@zos/router";
import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { bindBack, button, clear, logDevice, paintBase, scrollList, stack, textAt } from "../../../utils/chrome";
import { createControlledDocumentFetch } from "../../../utils/controlled_document_fetch";
import { checkDevice, connectDevice, createDeviceAssociation } from "../../../utils/device_association";
import { PROVISION_ADMISSION_FILE, PROVISION_ROOT_FILE } from "../../../utils/goal_admission";
import { readStoredText } from "../../../utils/goal_journal";
import { createFileProvisionStore } from "../../../utils/provision_transport";
import { createWatchProvisionAdmission } from "../../../utils/watch_provision";
import {
  attachDeviceMessaging, isTemporaryLinkFailure, nextLinkVisit, requestWithLinkRecovery, retireLinkVisit,
} from "../../../utils/device_messaging";
import { deviceBuildLine } from "../../../utils/build_stamp";
import { MATCH_REGISTRY_FILE } from "../../../utils/match_registry";
import { createReceivedMatchDocuments } from "../../../utils/received_match_documents";
import { ENROLL_ADMISSION_FILE, ENROLL_CORRELATION_FILE, ENROLL_ROOT_FILE, PROVISION_CORRELATION_FILE, PROVISION_PAGE_TIMEOUT_MS, TRANSFER_ADMISSION_FILE, TRANSFER_CORRELATION_FILE, TRANSFER_ROOT_FILE, readProvisionEvidence, receiveMatch, runPrepare } from "../../../utils/provision_bridge";
import {
  installationLineSize,
  resolveInstallationCard,
  splitInstallationId,
} from "../../../utils/installation_label";
import { witnessFromInfo } from "../../../utils/identity_witness";
import { durablePath, readDurableInstallation, readDurableText, resolveInstallation } from "../../../utils/installation_continuity";
import { place } from "../../../utils/geometry";
import { t } from "../../../utils/text";
import { ACCENT, TEXT_PRIMARY, TEXT_WARNING } from "../../../utils/theme";
import { runVpcFsQualification } from "../../../utils/vpc_fs_qualification";
import { runFesFileCheck } from "../../../utils/fes_file_record";

const exchangeFs = { readFileSync, readdirSync, statSync, writeFileSync };
const pairStore = createDeviceAssociation(exchangeFs);
const receivedDocuments = createReceivedMatchDocuments(exchangeFs);
const probeFs = { closeSync, openSync, O_APPEND, O_CREAT, O_RDWR, O_WRONLY, readFileSync, rmSync, statSync, writeFileSync, writeSync };
const PAIR_POLL_MS = 1000;

function fileStore(name) {
  const path = durablePath(name);
  return {
    read() {
      return readDurableText({ readFileSync: readFileSync }, name);
    },
    write(text) {
      try {
        writeFileSync({ path: path, data: text, options: { encoding: "utf8" } });
      } catch (err) {
        return { status: "unreadable" };
      }
      return readStoredText({ readFileSync: readFileSync }, path);
    },
  };
}

function provisionFiles() {
  return {
    readFileSync(request) {
      const name = String(request && request.path ? request.path : "").replace(/^data:\/\//, "");
      const read = readDurableText({ readFileSync: readFileSync }, name);
      if (!read || read.status === "absent") throw new Error("ENOENT: not found");
      if (read.status !== "ok") throw new Error("unreadable");
      return read.text;
    },
    writeFileSync(request) {
      const name = String(request && request.path ? request.path : "").replace(/^data:\/\//, "");
      writeFileSync({
        path: durablePath(name),
        data: request.data,
        options: request.options || { encoding: "utf8" },
      });
    },
  };
}

function detail(err) {
  const message = err && err.message ? String(err.message) : String(err || "exception");
  return message.slice(0, 120);
}

function runningApp() {
  const lookup = globalThis.getApp;
  return typeof lookup === "function" ? lookup() : null;
}

function statusLabel(status) {
  if (status === "identity") return t("installationReady");
  if (status === "prepared") return t("stagePrepared");
  if (status === "verified") return t("pairVerified");
  if (status === "config-verified") return t("configVerified");
  if (status === "storage") return t("matchesKept");
  if (status === "conflict") return t("configKept");
  if (status === "phone-unreachable") return t("pairUnreachable");
  if (status === "writer-kept") return t("pairWriterKept");
  if (status === "pair-checking") return t("pairChecking");
  if (status === "pair-retry") return t("pairRetry");
  if (status === "pair-failed") return t("pairFailed");
  if (status === "pair-expired") return t("pairExpired");
  if (status === "pair-kept") return t("pairKept");
  if (status === "pair-unpaired") return t("pairUnpaired");
  if (status === "pair-recovered") return t("pairRecovered");
  if (status === "pair-verified") return t("pairConnectionVerified");
  if (status === "pair-revocation-verified") return t("pairRevocationVerified");
  if (status === "pair-peer-revoked") return t("pairPeerRevoked");
  if (status === "pair-peer-evidence") return t("documentPairPhoneEvidence");
  if (status === "pair-new-code") return t("pairNewCode");
  if (status === "pair-cancelled") return t("pairComparisonClosed");
  if (status === "pair-mismatch") return t("pairMismatch");
  if (status === "paired") return t("paired");
  if (status === "locked") return t("stageLocked");
  if (status === "activated") return t("stageActivated");
  if (status === "recovery-required") return t("recoveryRequired");
  return String(status || "");
}

function currentWitness() {
  try {
    return witnessFromInfo(getDeviceInfo());
  } catch (err) {
    return witnessFromInfo(null);
  }
}

function historicalCorrelationSnapshot() {
  const read = readDurableText({ readFileSync: readFileSync }, PROVISION_CORRELATION_FILE);
  if (!read || read.status === "absent") return { status: "absent", text: "", bytes: 0 };
  if (read.status !== "ok") return { status: "unreadable", text: "", bytes: 0 };
  const text = String(read.text);
  return { status: "present", text: text, bytes: text.length };
}

function logEnrollmentCompare(beforeText) {
  const after = historicalCorrelationSnapshot();
  const same = after.text === String(beforeText || "");
  console.log("FORREF_ENROLL tx=compare historical-same=" + (same ? "1" : "0") + " bytes=" + after.bytes);
}

function outcomeStatus(view) {
  if (view && view.result) return view.result;
  if (view && view.reason === "recovery-required") return "recovery-required";
  if (!view) return "refused";
  if (view.ok && view.transport === "recorded") return "activated";
  if (view.stage === "report") return "activated";
  if (view.durable === true && view.transport === "locked") return "locked";
  if ((view.ok && view.transport === "prepared") || view.stage === "verified" || view.stage === "prepared") return "prepared";
  return view.reason || "refused";
}

function diagnosticCode(value, fallback) {
  return typeof value === "string" && /^[a-zA-Z0-9][a-zA-Z0-9:-]{0,55}$/.test(value)
    ? value
    : fallback;
}

function offerLabel(row, index) {
  const display = row.label.replace(/[\u0000-\u001f\u007f-\u009f\u2028\u2029]/g, " ");
  const characters = Array.from(display);
  const label = characters.length > 29
    ? characters.slice(0, 20).join("") + "…" + characters.slice(-8).join("")
    : display;
  return (index + 1) + ". " + label;
}

const documentAssociationStatus = {
  "association-installation": "documentPairInstallation",
  "association-absent": "documentPairAbsent",
  "association-unreadable": "documentPairUnreadable",
  "association-conflict": "documentPairConflict",
  "association-pending": "documentPairPending",
  "association-mismatch": "documentPairMismatch",
  "association-revoked": "documentPairRevoked",
  "association-phone-evidence": "documentPairPhoneEvidence",
};

function watchAssociation(watchId) {
  const installation = readDurableInstallation(exchangeFs);
  if (!installation.ok || installation.id !== watchId) return { reason: "association-installation" };
  const state = pairStore.read(watchId);
  if (state.status !== "paired") {
    return { reason: state.status === "uncertain" ? "association-unreadable" :
      state.status === "revoked" ? "association-revoked" : "association-absent" };
  }
  const { sessionId, phoneInstallationId, watchInstallationId } = state.tuple;
  return { peer: { associationId: sessionId, phoneInstallationId, watchInstallationId } };
}

Page({
  onInit(params) {
    this._settings = params === SETTINGS_ORIGIN;
    this._returnToParent = null;
    this._view = { ok: false, id: "", reason: "", status: "" };
    this._busy = false;
    this._closed = false;
    this._comparison = null;
    this._pairPoll = null;
    this._pairExpiry = null;
    this._pairing = null;
    this._documents = null;
    this._documentClient = createControlledDocumentFetch({ fs: exchangeFs, association: watchAssociation });
    this._visit = 0;
    try {
      this._visit = nextLinkVisit(runningApp());
    } catch (err) {
      console.log("FORREF_PROVISION tx=recover reason=visit detail=" + detail(err));
    }
    console.log("FORREF_PROVISION page=init visit=" + this._visit);
  },
  onDestroy() {
    this._closed = true;
    this._returnToParent = null;
    this._documentClient.invalidate();
    this._documents = null;
    this._pairing = null;
    this.clearPairComparison();
    console.log("FORREF_PROVISION page=destroy visit=" + this._visit);
    try {
      const retired = retireLinkVisit(runningApp(), this._visit);
      console.log("FORREF_PROVISION tx=retire visit=" + this._visit + " owner=" + (retired ? "cleared" : "kept"));
    } catch (err) {
      console.log("FORREF_PROVISION tx=recover reason=destroy detail=" + detail(err));
    }
  },
  build() {
    console.log("FORREF_PROVISION page=build");
    console.log(deviceBuildLine());
    try {
      console.log(currentWitness().line);
    } catch (err) {
      console.log("FORREF_WITNESS kind=absent class=unavailable len=0");
    }
    try {
      if (this._settings) {
        const leave = () => {
          if (this._closed || !this._returnToParent) return false;
          this._returnToParent();
          return true;
        };
        onKey({ callback: (key, event) => {
          if (key !== KEY_BACK || event !== KEY_EVENT_CLICK) return false;
          if (!leave()) back();
          return true;
        } });
        // On Bip 6 the native swipe-left goes back. At root let the OS pop.
        onGesture({ callback: event => event === GESTURE_LEFT && leave() });
      } else {
        bindBack(false);
      }
    } catch (err) {
      console.log("FORREF_PROVISION tx=recover reason=back detail=" + detail(err));
    }
    try {
      const identified = resolveInstallation({ readFileSync: readFileSync, writeFileSync: writeFileSync, readdirSync: readdirSync });
      console.log(identified.line);
      let status = identified.ok ? "identity" : "unavailable";
      if (identified.ok) {
        const evidence = readProvisionEvidence(
          identified,
          fileStore(PROVISION_CORRELATION_FILE),
          createWatchProvisionAdmission(
            createFileProvisionStore(provisionFiles(), PROVISION_ROOT_FILE, PROVISION_ADMISSION_FILE),
          ),
        );
        console.log(evidence.line);
        if (evidence.phase === "verified") status = "prepared";
        if (evidence.phase === "activated" || evidence.phase === "reported") status = "activated";
      }
      this._view = {
        ok: identified.ok,
        id: identified.id || "",
        reason: identified.reason || "",
        status: status,
      };
      console.log(
        "FORREF_PROVISION outcome=" +
          (identified.ok ? "WATCH_IDENTIFIED" : "RECOVERY_REQUIRED") +
          " reason=" +
          (identified.reason || "") +
          " created=" +
          (identified.created ? "1" : "0"),
      );
    } catch (err) {
      this._view = { ok: false, id: "", reason: "exception", status: "unavailable" };
      console.log("FORREF_PROVISION tx=recover reason=exception detail=" + detail(err));
    }
    try {
      this.paint();
    } catch (err) {
      console.log("FORREF_PROVISION tx=recover reason=paint detail=" + detail(err));
      this.paintFallback();
    }
  },
  paint() {
    const m = logDevice("provision");
    clear();
    this._returnToParent = null;
    if (this._documents) {
      this.paintConfiguration(m);
      return;
    }
    if (this._pairing) {
      this.paintPhoneConnection(m);
      return;
    }
    paintBase(m);
    const view = this._view || { ok: false, id: "", reason: "exception", status: "unavailable" };
    const card = resolveInstallationCard(m);
    console.log(
      "FORREF_PROVISION device width=" +
        m.width +
        " height=" +
        m.height +
        " round=" +
        (m.round ? "1" : "0") +
        " layout=" +
        (card.fallback ? "fallback" : "card") +
        " lineY=" +
        card.line.y +
        " lineH=" +
        card.line.h +
        " lineW=" +
        card.line.w,
    );
    // Keep a single source for the identity, diagnostics and available actions.
    // Sync still uses the installation card at its original positions.
    const rows = this._settings ? [] : null;
    const line = (box, label, size, color, kind) => {
      if (rows) rows.push({ label, kind });
      else textAt(box.x, box.y, box.w, box.h, label, size, color);
    };
    if (!rows) textAt(card.title.x, card.title.y, card.title.w, card.title.h, t("provision"), Math.round(m.width * 0.045), ACCENT);
    if (view.ok && view.status === "config-verified") {
      const minutes = view.minutes || 0;
      line(card.line, view.summaryHome || "", 22, TEXT_PRIMARY);
      line(card.line2, view.summaryAway || "", 22, TEXT_PRIMARY);
      line(card.status, minutes + " + " + minutes + "  " + t("configVerified"), 18, TEXT_WARNING);
    } else if (view.diagnostic) {
      const { gate, reason } = view.diagnostic;
      line(card.line, statusLabel(view.status), 20, TEXT_WARNING);
      line(card.line2, gate, 18, TEXT_PRIMARY, "note");
      const code = gate === "memory" ? reason.replace(/^match-memory:/, "") : reason;
      line(card.status, code,
        Math.min(20, installationLineSize(card.status.w, card.status.h, code)), TEXT_WARNING, "note");
    } else if (view.ok && view.id) {
      const lines = splitInstallationId(view.id);
      const size = installationLineSize(card.line.w, card.line.h, lines[0] || view.id);
      line(card.line, lines[0] || "", size, TEXT_PRIMARY, "id");
      line(card.line2, lines[1] || "", size, TEXT_PRIMARY, "id");
      console.log("FORREF_PROVISION installation=" + view.id + " lines=" + lines.length + " size=" + size);
      line(card.status, statusLabel(view.status), 20, TEXT_WARNING);
    } else {
      line(card.line, t("installationUnavailable"), 22, TEXT_WARNING);
      line(card.line2, view.reason || "exception", 20, TEXT_WARNING);
      console.log("FORREF_PROVISION tx=recover reason=" + (view.reason || "unavailable"));
      if (!rows) line(card.status, t("installationUnavailable"), 18, TEXT_WARNING);
    }
    const control = (box, label, action, name, kind) => {
      if (rows) rows.push({ label, action, name, kind });
      else button(box.x, box.y, box.w, box.h, label, action, null, name, m);
    };
    control(card.action, t("provision"), () => this.start(), "provision-start", "command");
    const gap = 6;
    const backWidth = Math.floor((card.back.w - gap) / 3);
    if (!rows) button(card.back.x, card.back.y, backWidth, card.back.h, t("back"), () => back(), null, "provision-back", m);
    control({ ...card.back, x: card.back.x + backWidth + gap, w: card.back.w - backWidth - gap },
      t("matchDocuments"), () => this.openConfiguration(), "provision-documents");
    const confirm = place(m, card.back.y + card.back.h + 6, 40, card.back.w);
    if (confirm.ok) {
      control(confirm, t("phoneConnection"), () => this.openPhoneConnection(), "provision-phone");
      const receive = place(m, confirm.y + confirm.h + 6, 40, confirm.w);
      if (receive.ok) {
        control(receive, t("receiveMatch"), () => this.receiveMatch(), "provision-receive", "command");
      } else {
        console.log("FORREF_TRANSFER tx=layout reason=hidden");
      }
    } else {
      console.log("FORREF_PAIR tx=layout reason=hidden");
    }
    if (rows) settingsWindow(m, t("settingsConnection"), rows);
  },
  paintFallback() {
    try {
      const m = logDevice("provision");
      clear();
      paintBase(m);
      textAt(16, 80, m.width - 32, 36, t("provision"), 24, ACCENT);
      textAt(16, 124, m.width - 32, 40, t("installationUnavailable"), 22, TEXT_WARNING);
      if (!this._settings) button(16, 220, m.width - 32, 48, t("back"), () => back(), null, "provision-back", m);
    } catch (err) {
      console.log("FORREF_PROVISION tx=recover reason=fallback detail=" + detail(err));
    }
  },
  start() {
    this.begin("historical");
  },
  openConfiguration() {
    if (this._closed || this._busy || this._pairing || this._documents) return;
    this._documents = { status: "documentTrial", catalogue: null };
    this.paint();
  },
  closeConfiguration() {
    if (this._closed || !this._documents) return;
    this._documentClient.invalidate();
    this._documents = null;
    this._busy = false;
    this.paint();
  },
  paintRows(m, title, rows, scroll = false) {
    if (!this._settings) {
      return scroll ? scrollList(m, title, rows, 1) : stack(m, title, rows);
    }
    // All the existing subviews supply their own return/cancel callback last.
    // Route that exact callback through native Back, including unpair cancel.
    this._returnToParent = rows[rows.length - 1].action;
    paintBase(m);
    const entries = rows.slice(0, -1).map((row, i) => {
      if (row.kind) return row;
      return { ...row, kind: row.action ? "command" : i === 0 ? "status" : "note" };
    });
    settingsWindow(m, title, entries);
  },
  paintConfiguration(m) {
    const at = this._documents;
    if (at.local) return this.paintReceivedDocuments(m, at);
    const rows = [{ label: t(at.status), color: TEXT_WARNING }];
    if (!this._busy) {
      rows.push({ label: t("listDocumentOffers"), action: () => this.requestConfiguration(at), name: "provision-documents-list" });
      rows.push({ label: t("receivedMatches"), action: () => {
        if (at !== this._documents || this._busy) return;
        at.local = { ids: receivedDocuments.ids(), offset: 0 };
        this.paint();
      }, kind: "option", name: "provision-documents-local" });
      if (at.managePairing) {
        rows.push({ label: t("phoneConnection"), action: () => {
          if (this._documents === at) this.openPhoneConnection();
        }, kind: "option", name: "provision-documents-phone" });
      }
      const { catalogue } = at;
      if (catalogue) {
        catalogue.matches.forEach((row, index) => {
          if (at.reported?.has(row.matchId)) return;
          rows.push({
            label: offerLabel(row, index),
            action: () => {
              if (catalogue === at.catalogue) return this.requestConfiguration(at, row.matchId);
            },
            name: "provision-document-offer-" + index,
          });
        });
      }
    }
    rows.push({ label: t("back"), action: () => this.closeConfiguration(), name: "provision-documents-back" });
    this.paintRows(m, t("matchDocuments"), rows);
  },
  paintReceivedDocuments(m, at) {
    const local = at.local;
    const backRow = {
      label: t("back"), name: "provision-document-local-back", action: () => {
        if (this._documents !== at || at.local !== local) return;
        if (local.matchId) local.matchId = null;
        else at.local = null;
        this.paint();
      },
    };
    const installation = readDurableInstallation(exchangeFs);
    if (!installation.ok || installation.id !== this._view.id || !local.ids) {
      return this.paintRows(m, t("receivedMatches"), [{ label: t("documentStorageUncertain") }, backRow]);
    }
    const read = (matchId) => receivedDocuments.read(installation.id, matchId).header;
    if (local.matchId) {
      const matchId = local.matchId;
      const header = read(matchId);
      return this.paintRows(m, t("receivedMatches"), header ? [
        { label: header.homeName, fitText: true }, { label: header.awayName, fitText: true },
        { label: (header.halfDurationMs / 60000) + " + " + (header.halfDurationMs / 60000) + "′" },
        { label: t("receivedReadOnly"), color: TEXT_WARNING, fitText: true },
        { label: t("rehearsalOpen"), name: "provision-open-rehearsal", action: () => {
          if (at !== this._documents || local !== at.local || matchId !== local.matchId) return;
          push({ url: "page/gt/match-rehearsal/index.page", params: JSON.stringify({ matchId }) });
        } }, backRow,
      ] : [{ label: t("documentStorageUncertain") }, backRow]);
    }
    const rows = local.ids.map((matchId, index) => {
      const header = read(matchId);
      const label = header ? header.homeName + " – " + header.awayName + " · " + (header.halfDurationMs / 60000) + "′"
        : t("documentStorageUncertain");
      return {
        label: offerLabel({ label }, index), kind: "option", name: "provision-local-match-" + index,
        action: () => {
          if (at !== this._documents || local !== at.local) return;
          local.matchId = matchId;
          this.paint();
        },
      };
    });
    if (!rows.length) rows.push({ label: t("noReceivedMatches") });
    this.paintRows(m, t("receivedMatches"), [...rows, backRow], true);
  },
  async requestConfiguration(at, matchId) {
    const app = runningApp();
    const isCurrent = () => !this._closed && this._documents === at && app === runningApp() &&
      !!app?.globalData && app.globalData.linkVisit === this._visit;
    if (this._busy || !isCurrent()) return;
    const watchId = this._view.id;
    this._busy = true;
    at.status = "checkingDocumentOffers";
    at.managePairing = false;
    if (!matchId) at.catalogue = null;
    this.paint();
    const options = {
      watchId,
      isCurrent,
      request: (message) => requestWithLinkRecovery({
        app, plugin: appPlugin, visit: this._visit, message, timeout: PROVISION_PAGE_TIMEOUT_MS,
        isCurrent: () => {
          if (!isCurrent()) return false;
          const current = watchAssociation(watchId).peer;
          return !!current && current.associationId === message.params.associationId &&
            current.phoneInstallationId === message.params.phoneInstallationId &&
            current.watchInstallationId === message.params.watchInstallationId;
        },
      }),
    };
    let result;
    try {
      result = matchId ? await this._documentClient.fetch({ ...options, matchId, offers: at.catalogue }) :
        await this._documentClient.list(options);
      if (result.verified) {
        result = await this._documentClient.retainAndReport(result, { ...options, documents: receivedDocuments });
      }
    } catch {
      result = { ok: false };
    }
    if (!isCurrent()) return;
    this._busy = false;
    if (result.ok && result.catalogue) {
      at.catalogue = result.catalogue;
      at.reported = new Set();
      at.status = result.catalogue.matches.length ? "chooseDocumentOffer" : "noDocumentOffers";
    } else if (result.stored !== undefined) {
      at.status = !result.stored ? "documentStorageUncertain" :
        result.reported ? "documentStoredOnWatch" : "documentReportPending";
      if (result.reported) at.reported.add(matchId);
    } else if (Object.prototype.hasOwnProperty.call(documentAssociationStatus, result.reason)) {
      at.catalogue = null;
      at.status = documentAssociationStatus[result.reason];
      at.managePairing = true;
    } else if (result.reason === "selection") {
      at.catalogue = null;
      at.status = "documentListAgain";
    } else if (result.reason === "legacy-scope" || result.reason === "legacy-evidence") {
      at.status = "documentLegacyKept";
    } else if (isTemporaryLinkFailure(result.reason)) {
      at.status = "documentLinkUnavailable";
    } else {
      at.status = "documentNotVerified";
    }
    this.paint();
  },
  openPhoneConnection() {
    if (this._closed || this._busy || this._pairing) return;
    this._documentClient.invalidate();
    this._pairing = { watchId: this._view.id, status: "", intent: null, documents: !!this._documents };
    this._documents = null;
    this.paint();
  },
  closePhoneConnection(at) {
    if (this._closed || this._pairing !== at) return;
    this._pairing = null;
    this._busy = false;
    this.clearPairComparison();
    if (at.documents) this.openConfiguration();
    else this.paint();
  },
  ownsPairInstallation(at) {
    if (this._closed || this._pairing !== at) return false;
    const current = readDurableInstallation(exchangeFs);
    return current.ok && current.id === at.watchId;
  },
  paintPhoneConnection(m) {
    const at = this._pairing;
    if (at.fileRecordOpen) {
      this.paintFileRecord(m, at);
      return;
    }
    if (at.fsQualification) {
      this.paintFsQualification(m, at);
      return;
    }
    const installed = this.ownsPairInstallation(at);
    const state = installed && pairStore.read(at.watchId);
    const stateLabel = !state ? "installationUnavailable" :
      state.status === "uncertain" ? "documentPairUnreadable" :
      state.status === "paired" ? "associationKept" : "documentPairAbsent";
    const rows = [{ label: t(stateLabel), color: TEXT_WARNING }];
    const action = (label, callback, name, kind) => rows.push({ kind, label: t(label), action: callback, name: "provision-phone-" + name });
    if (at.intent) {
      const intent = at.intent;
      rows.push({ label: t("pairUnpairPrompt"), color: TEXT_WARNING });
      if (installed) action("pairConfirmUnpair", () => this.completePairChange(at, intent), "confirm");
      action("back", () => {
        if (this._pairing !== at || at.intent !== intent) return;
        at.intent = null;
        this.paint();
      }, "cancel");
    } else {
      const comparison = this._comparison && Date.now() < this._comparison.deadline ? this._comparison : null;
      if (comparison) {
        if (comparison.approved) rows.push({ label: t("pairChecking") });
        else rows.push({ label: comparison.tuple.code, kind: "id", fitText: true }, { label: t("pairCompare"), color: TEXT_WARNING });
      } else if (at.status) {
        rows.push({ label: statusLabel(at.status), kind: "status", color: TEXT_WARNING });
      }
      if (!this._busy && state && !comparison) {
        action("pairPhone", () => this.confirmPairing(at), "pair");
        if (state.tuple) {
          action("pairVerifyConnection", () => this.confirmPairing(at, true), "verify");
        }
        if (state.status === "paired") {
          action("pairUnpairPhone", () => this.beginPairChange(at), "unpair");
        }
      }
      if (comparison && !comparison.approved) action("pairCancelComparison", () => {
        if (this._comparison === comparison) this.finishVisualPair(at, "pair-cancelled");
      }, "cancel-comparison");
      if (!this._busy && !comparison) action("fesFileRecord", () => {
        if (this._pairing !== at || this._busy) return;
        at.fileRecordOpen = true;
        this.paint();
      }, "file-record", "option");
      if (!this._busy && !comparison) action("pairFsQualification", () => {
        if (this._pairing !== at || this._busy) return;
        at.fsQualification = true;
        this.paint();
      }, "fs-qualification", "option");
      action("back", () => this.closePhoneConnection(at), "back");
    }
    this.paintRows(m, t("phoneConnection"), rows);
  },
  paintFileRecord(m, at) {
    const report = at.fileReport || { classification: "not-run", bytes: "-", stat: "-", trailing: "-", writeReturn: "-" };
    const run = (action) => {
      if (this._closed || this._busy || this._pairing !== at || !at.fileRecordOpen) return;
      at.fileReport = runFesFileCheck(probeFs, action);
      const shown = at.fileReport;
      console.log("FORREF_FES_FILE class=" + shown.classification + " bytes=" + shown.bytes + " stat=" + shown.stat +
        " tail=" + shown.trailing + " write=" + shown.writeReturn);
      this.paint();
    };
    this.paintRows(m, t("fesFileRecord"), [
      { label: report.classification, color: TEXT_WARNING },
      { label: report.bytes + "/" + report.stat + " · tail " + report.trailing + " · write " + report.writeReturn, fitText: true },
      { label: t("fesFileMissing"), action: () => run("missing"), name: "provision-file-missing" },
      { label: t("fesFileLong"), action: () => run("long"), name: "provision-file-long" },
      { label: t("fesFileShort"), action: () => run("short"), name: "provision-file-short" },
      { label: t("fesFileInvalid"), action: () => run("invalid"), name: "provision-file-invalid" },
      { label: t("fesFileRead"), action: () => run("read"), name: "provision-file-read" },
      { label: t("back"), action: () => { if (this._pairing === at) { at.fileRecordOpen = false; this.paint(); } }, name: "provision-file-back" },
    ]);
  },
  paintFsQualification(m, at) {
    const report = at.fsReport;
    const backRow = { label: t("back"), action: () => {
      if (this._pairing !== at) return;
      at.fsQualification = false;
      this.paint();
    }, name: "provision-phone-fs-back" };
    if (!report) {
      this.paintRows(m, t("pairFsQualification"), [
        { label: t("pairFsScratchOnly"), color: TEXT_WARNING },
        { label: t("pairFsRun"), action: () => {
          if (this._closed || this._busy || this._pairing !== at || !at.fsQualification || at.fsReport) return;
          at.fsReport = runVpcFsQualification(probeFs);
          at.fsIndex = 0;
          this.paint();
        }, name: "provision-phone-fs-run" },
        backRow,
      ]);
      return;
    }
    const row = report[at.fsIndex];
    const lines = (label, run) => run ? [
      { label: label + " · " + run.stage + " · " + run.openType + " / " + run.error, fitText: true },
      { label: "W " + run.requested + "/" + run.written + " · C " + run.close + " · R " + run.read +
        " · P " + run.prefix + " · E " + run.exact, fitText: true },
    ] : [];
    this.paintRows(m, t("pairFsQualification") + " " + row.id + "/" + report.length, [
      { label: row.pathKind + " · " + row.mode + " C" + (row.append ? " A" : "") },
      { label: "flag " + (row.flag ?? "-") + " (" + row.bits.join("/") + ")" },
      ...(row.flag === null ? [{ label: "flag-bindings-invalid", color: TEXT_WARNING }] : []),
      ...lines(t("pairFsNew"), row.create),
      ...lines(t("pairFsExisting"), row.existing),
      { label: t("pairFsNext"), action: () => {
        if (this._pairing !== at || !at.fsQualification) return;
        at.fsIndex = (at.fsIndex + 1) % report.length;
        this.paint();
      }, name: "provision-phone-fs-next" },
      backRow,
    ]);
  },
  beginPairChange(at) {
    if (this._busy || !this.ownsPairInstallation(at) || at.intent) return;
    const current = pairStore.read(at.watchId);
    if (current.status !== "paired") return;
    at.intent = current.tuple;
    this.paint();
  },
  completePairChange(at, intent) {
    if (!intent || at.intent !== intent || !this.ownsPairInstallation(at)) return;
    at.intent = null;
    const revoked = pairStore.revoke(at.watchId, intent);
    this.finishVisualPair(at, revoked ? "pair-unpaired" : "pair-failed");
  },
  async confirmPairing(at, verify = false) {
    if (this._busy || !this.ownsPairInstallation(at) || at.intent || at.fileRecordOpen || at.fsQualification) return;
    const app = runningApp();
    const operation = {};
    at.operation = operation;
    const isCurrent = () => at.operation === operation && this.ownsPairInstallation(at) &&
      runningApp() === app && app?.globalData?.linkVisit === this._visit;
    this._busy = true;
    const comparison = this._comparison;
    at.status = "pair-checking";
    this.paint();
    const options = {
      store: pairStore, watchId: at.watchId, isCurrent,
      request: (message) => {
        if (verify) return requestWithLinkRecovery({
          app, plugin: appPlugin, visit: this._visit, message, timeout: PROVISION_PAGE_TIMEOUT_MS,
          isCurrent: () => {
            if (!isCurrent()) return false;
            const current = pairStore.read(at.watchId);
            return current.tuple?.sessionId === message.params.sessionId &&
              current.tuple.phoneInstallationId === message.params.phoneInstallationId &&
              current.tuple.watchInstallationId === message.params.watchInstallationId &&
              (current.status === "revoked") === message.params.revoked;
          },
        });
        const messaging = attachDeviceMessaging(app, appPlugin, this._visit);
        if (!messaging) throw new Error("transport");
        return messaging.request(message, { timeout: PROVISION_PAGE_TIMEOUT_MS });
      },
    };
    let view;
    try {
      view = await (verify ? checkDevice(options) : connectDevice({ ...options, comparison }));
    } catch {
      view = { result: "pair-failed" };
    }
    if (this._closed || this._pairing !== at || at.operation !== operation) return;
    if (!isCurrent()) return this.finishVisualPair(at, "pair-kept");
    this.clearPairComparison();
    if (view.comparison && Date.now() < view.comparison.deadline) {
      this._comparison = view.comparison;
      const remaining = view.comparison.deadline - Date.now();
      this._pairExpiry = setTimeout(() => this.finishVisualPair(at, "pair-expired"), remaining);
      if (remaining > PAIR_POLL_MS) this._pairPoll = setTimeout(() => this.confirmPairing(at), PAIR_POLL_MS);
      this._busy = false;
      at.status = "";
      this.paint();
      return;
    }
    this.finishVisualPair(at, view.comparison ? "pair-expired" : view.result);
  },
  clearPairComparison() {
    if (this._pairPoll != null) clearTimeout(this._pairPoll);
    if (this._pairExpiry != null) clearTimeout(this._pairExpiry);
    this._pairPoll = null;
    this._pairExpiry = null;
    this._comparison = null;
  },
  finishVisualPair(at, status) {
    if (this._closed || this._pairing !== at) return;
    at.operation = null;
    this._busy = false;
    this.clearPairComparison();
    at.status = status;
    this.paint();
  },
  receiveMatch() {
    const before = historicalCorrelationSnapshot();
    this._historicalText = before.text;
    console.log("FORREF_TRANSFER tx=preflight historical=" + before.status + " bytes=" + before.bytes);
    this.begin("transfer");
  },
  enrollWitness() {
    const before = historicalCorrelationSnapshot();
    this._historicalText = before.text;
    console.log("FORREF_ENROLL tx=preflight historical=" + before.status + " bytes=" + before.bytes);
    this.begin("enroll");
  },
  begin(kind) {
    if (this._busy || this._closed || this._documents || this._pairing) return;
    this.clearPairComparison();
    this._busy = true;
    const kept = this._view && this._view.ok && this._view.id ? this._view.id : "";
    if (!kept) {
      this._busy = false;
      console.log("FORREF_PROVISION tx=recover reason=" + ((this._view && this._view.reason) || "recovery") + " installation=");
      return;
    }
    const enroll = kind === "enroll";
    const transfer = kind === "transfer";
    const isolated = enroll || transfer;
    const app = runningApp();
    if (!app || !app.globalData) {
      this.finishPrepare(kept, { ok: false, reason: "app" }, transfer);
      return;
    }
    let messaging = null;
    try {
      messaging = attachDeviceMessaging(app, appPlugin, this._visit);
    } catch (err) {
      console.log("FORREF_PROVISION tx=recover reason=init detail=" + detail(err) + " installation=" + kept);
    }
    if (!messaging) {
      this.finishPrepare(kept, { ok: false, reason: "device:messaging", hop: "device", category: "messaging" }, transfer);
      return;
    }
    const namespace = transfer ? "transfer" : enroll ? "enroll" : "historical";
    console.log("FORREF_PROVISION messaging=ready visit=" + this._visit + " installation=" + kept + " namespace=" + namespace);
    const requestStore = transfer
      ? fileStore(TRANSFER_CORRELATION_FILE)
      : enroll
        ? fileStore(ENROLL_CORRELATION_FILE)
        : fileStore(PROVISION_CORRELATION_FILE);
    const rootFile = transfer ? TRANSFER_ROOT_FILE : enroll ? ENROLL_ROOT_FILE : PROVISION_ROOT_FILE;
    const admissionFile = transfer ? TRANSFER_ADMISSION_FILE : enroll ? ENROLL_ADMISSION_FILE : PROVISION_ADMISSION_FILE;
    const deps = {
      loadInstallation: () => ({ ok: true, id: kept, reason: "" }),
      requestStore: requestStore,
      admission: createWatchProvisionAdmission(
        createFileProvisionStore(provisionFiles(), rootFile, admissionFile),
      ),
      request: (message) => messaging.request(message, { timeout: PROVISION_PAGE_TIMEOUT_MS }),
      assignmentFs: { readFileSync, statSync, writeFileSync },
      registry: fileStore(MATCH_REGISTRY_FILE),
      readWitness: () => {
        const read = currentWitness();
        console.log(read.line);
        return read.witness;
      },
      attempts: 3,
      wait: () => new Promise((resolve) => {
        if (typeof setTimeout === "function") setTimeout(resolve, 300);
        else resolve();
      }),
    };
    const pending = transfer ? receiveMatch(deps) : runPrepare({
      route: enroll ? "enrollment" : "diagnostic",
      loadInstallation: deps.loadInstallation,
      requestStore: deps.requestStore,
      admission: deps.admission,
      request: deps.request,
      readWitness: deps.readWitness,
    });
    pending.then((view) => {
      if (isolated) logEnrollmentCompare(this._historicalText);
      this.finishPrepare(kept, view, transfer);
    }).catch((err) => {
      const text = detail(err).toLowerCase();
      const category = text.indexOf("timeout") >= 0 || text.indexOf("timed out") >= 0
        ? "timeout"
        : text.indexOf("permission") >= 0 || text.indexOf("denied") >= 0
          ? "permission"
          : "transport";
      console.log("FORREF_PROVISION tx=recover hop=device category=" + category + " reason=" + category + " installation=" + kept);
      if (isolated) logEnrollmentCompare(this._historicalText);
      this.finishPrepare(kept, { ok: false, reason: "device:" + category, hop: "device", category: category }, transfer);
    });
  },
  finishPrepare(kept, view, transfer) {
    this._busy = false;
    const id = kept || (view && view.installationId) || "";
    const status = outcomeStatus(view);
    const named = status === "config-verified" || status === "prepared" || status === "locked" || status === "activated";
    if (this._closed) {
      console.log("FORREF_PROVISION tx=drop installation=" + id + " reason=" + (view && view.reason ? view.reason : ""));
      return;
    }
    this._view = {
      ok: !!id,
      id: id,
      reason: view && view.reason ? view.reason : "",
      status: status,
      diagnostic: transfer && (!view || !view.ok) ? {
        gate: diagnosticCode(view && (view.gate || view.stage), "transfer"),
        reason: diagnosticCode(view && view.reason, "unavailable"),
      } : null,
      summaryHome: view && view.summaryHome ? view.summaryHome : "",
      summaryAway: view && view.summaryAway ? view.summaryAway : "",
      minutes: view && view.minutes ? view.minutes : 0,
    };
    const outcome = status === "config-verified" ? "CONFIG_VERIFIED" : status === "prepared" ? "PREPARED" : status === "locked" ? "LOCKED" : status === "activated" ? "ACTIVATED" : "REFUSED";
    console.log(
      "FORREF_PROVISION outcome=" + outcome +
        " installation=" + id +
        " request=" + ((view && view.requestId) || "") +
        " match=" + ((view && view.matchId) || "") +
        " hash=" + ((view && view.contentHash) || "") +
        " generation=1" +
        " canonical=" + (named ? "accepted" : "rejected") +
        " hop=" + ((view && view.hop) || "") +
        " category=" + ((view && view.category) || "") +
        " gate=" + ((this._view.diagnostic && this._view.diagnostic.gate) || "") +
        " reason=" + ((view && view.reason) || "") +
        " detail=" + ((view && view.detail) || ""),
    );
    console.log("FORREF_D1 outcome=UNCERTIFIED reason=watch-storage-not-certified");
    try {
      this.paint();
    } catch (err) {
      console.log("FORREF_PROVISION tx=recover reason=paint detail=" + detail(err));
    }
  },
});
