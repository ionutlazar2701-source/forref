import { getDeviceInfo } from "@zos/device";
import { closeSync, openSync, O_APPEND, O_CREAT, O_RDWR, O_WRONLY, readFileSync, readdirSync, rmSync, statSync, writeFileSync, writeSync } from "@zos/fs";
import { back } from "@zos/router";
import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { bindBack, button, clear, logDevice, paintBase, stack, textAt } from "../../../utils/chrome";
import { createControlledDocumentFetch } from "../../../utils/controlled_document_fetch";
import { PROVISION_ADMISSION_FILE, PROVISION_ROOT_FILE } from "../../../utils/goal_admission";
import { readStoredText } from "../../../utils/goal_journal";
import { createFileProvisionStore } from "../../../utils/provision_transport";
import { createWatchProvisionAdmission } from "../../../utils/watch_provision";
import { attachDeviceMessaging, nextLinkVisit, retireLinkVisit } from "../../../utils/device_messaging";
import { deviceBuildLine } from "../../../utils/build_stamp";
import { MATCH_REGISTRY_FILE } from "../../../utils/match_registry";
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
import {
  createVisualPairStore, pollVisualPair, readVisualPairState, recoverVisualPair, revokeVisualPair, verifyVisualPair,
} from "../../../utils/visual_pairing";
import { createVpcDiagnostic, diagnosticPairState } from "../../../utils/vpc_diagnostic";
import { runVpcFsQualification } from "../../../utils/vpc_fs_qualification";
import { runFesFileCheck } from "../../../utils/fes_file_record";

const pairStore = createVisualPairStore({
  closeSync, openSync, O_APPEND, O_CREAT, O_WRONLY, readFileSync, rmSync, statSync, writeFileSync, writeSync,
});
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

Page({
  onInit() {
    this._view = { ok: false, id: "", reason: "", status: "" };
    this._busy = false;
    this._closed = false;
    this._comparison = null;
    this._pairPoll = null;
    this._pairExpiry = null;
    this._pairing = null;
    this._documents = null;
    this._documentClient = createControlledDocumentFetch({ fs: { readFileSync, statSync }, pairStore });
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
      bindBack(false);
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
    textAt(card.title.x, card.title.y, card.title.w, card.title.h, t("provision"), Math.round(m.width * 0.045), ACCENT);
    if (view.ok && view.status === "config-verified") {
      const minutes = view.minutes || 0;
      textAt(card.line.x, card.line.y, card.line.w, card.line.h, view.summaryHome || "", 22, TEXT_PRIMARY);
      textAt(card.line2.x, card.line2.y, card.line2.w, card.line2.h, view.summaryAway || "", 22, TEXT_PRIMARY);
      textAt(card.status.x, card.status.y, card.status.w, card.status.h, minutes + " + " + minutes + "  " + t("configVerified"), 18, TEXT_WARNING);
    } else if (view.diagnostic) {
      const { gate, reason } = view.diagnostic;
      textAt(card.line.x, card.line.y, card.line.w, card.line.h, statusLabel(view.status), 20, TEXT_WARNING);
      textAt(card.line2.x, card.line2.y, card.line2.w, card.line2.h, gate, 18, TEXT_PRIMARY);
      const code = gate === "memory" ? reason.replace(/^match-memory:/, "") : reason;
      textAt(card.status.x, card.status.y, card.status.w, card.status.h, code,
        Math.min(20, installationLineSize(card.status.w, card.status.h, code)), TEXT_WARNING);
    } else if (view.ok && view.id) {
      const lines = splitInstallationId(view.id);
      const size = installationLineSize(card.line.w, card.line.h, lines[0] || view.id);
      textAt(card.line.x, card.line.y, card.line.w, card.line.h, lines[0] || "", size, TEXT_PRIMARY);
      textAt(card.line2.x, card.line2.y, card.line2.w, card.line2.h, lines[1] || "", size, TEXT_PRIMARY);
      console.log("FORREF_PROVISION installation=" + view.id + " lines=" + lines.length + " size=" + size);
      textAt(card.status.x, card.status.y, card.status.w, card.status.h, statusLabel(view.status), 20, TEXT_WARNING);
    } else {
      textAt(card.line.x, card.line.y, card.line.w, card.line.h, t("installationUnavailable"), 22, TEXT_WARNING);
      textAt(card.line2.x, card.line2.y, card.line2.w, card.line2.h, view.reason || "exception", 20, TEXT_WARNING);
      console.log("FORREF_PROVISION tx=recover reason=" + (view.reason || "unavailable"));
      textAt(card.status.x, card.status.y, card.status.w, card.status.h, t("installationUnavailable"), 18, TEXT_WARNING);
    }
    button(card.action.x, card.action.y, card.action.w, card.action.h, t("provision"), () => this.start(), null, "provision-start", m);
    const gap = 6;
    const backWidth = Math.floor((card.back.w - gap) / 3);
    button(card.back.x, card.back.y, backWidth, card.back.h, t("back"), () => back(), null, "provision-back", m);
    button(card.back.x + backWidth + gap, card.back.y, card.back.w - backWidth - gap, card.back.h,
      t("matchDocuments"), () => this.openConfiguration(), null, "provision-documents", m);
    const confirm = place(m, card.back.y + card.back.h + 6, 40, card.back.w);
    if (confirm.ok) {
      button(confirm.x, confirm.y, confirm.w, confirm.h, t("phoneConnection"), () => this.openPhoneConnection(), null, "provision-phone", m);
      const receive = place(m, confirm.y + confirm.h + 6, 40, confirm.w);
      if (receive.ok) {
        button(receive.x, receive.y, receive.w, receive.h, t("receiveMatch"), () => this.receiveMatch(), null, "provision-receive", m);
      } else {
        console.log("FORREF_TRANSFER tx=layout reason=hidden");
      }
    } else {
      console.log("FORREF_PAIR tx=layout reason=hidden");
    }
  },
  paintFallback() {
    try {
      const m = logDevice("provision");
      clear();
      paintBase(m);
      textAt(16, 80, m.width - 32, 36, t("provision"), 24, ACCENT);
      textAt(16, 124, m.width - 32, 40, t("installationUnavailable"), 22, TEXT_WARNING);
      button(16, 220, m.width - 32, 48, t("back"), () => back(), null, "provision-back", m);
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
  paintConfiguration(m) {
    const at = this._documents;
    const rows = [{ label: t(at.status), color: TEXT_WARNING }];
    if (!this._busy) {
      rows.push({ label: t("listDocumentOffers"), action: () => this.requestConfiguration(at), name: "provision-documents-list" });
      if (at.managePairing) {
        rows.push({ label: t("phoneConnection"), action: () => {
          if (this._documents === at) this.openPhoneConnection();
        }, name: "provision-documents-phone" });
      }
      const { catalogue } = at;
      if (catalogue) {
        catalogue.matches.forEach((row, index) => {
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
    stack(m, t("matchDocuments"), rows);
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
      request: (message) => {
        const messaging = attachDeviceMessaging(app, appPlugin, this._visit);
        if (!messaging) throw new Error("transport");
        return messaging.request(message, { timeout: PROVISION_PAGE_TIMEOUT_MS });
      },
    };
    let result;
    try {
      result = matchId ? await this._documentClient.fetch({ ...options, matchId, offers: at.catalogue }) :
        await this._documentClient.list(options);
    } catch {
      result = { ok: false };
    }
    if (!isCurrent()) return;
    this._busy = false;
    if (result.ok && result.catalogue) {
      at.catalogue = result.catalogue;
      at.status = result.catalogue.matches.length ? "chooseDocumentOffer" : "noDocumentOffers";
    } else if (result.ok && result.verified) {
      at.status = "documentVerifiedOnly";
    } else if (Object.prototype.hasOwnProperty.call(documentAssociationStatus, result.reason)) {
      at.catalogue = null;
      at.status = documentAssociationStatus[result.reason];
      at.managePairing = true;
    } else if (result.reason === "selection") {
      at.catalogue = null;
      at.status = "documentListAgain";
    } else if (result.reason === "legacy-scope" || result.reason === "legacy-evidence") {
      at.status = "documentLegacyKept";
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
  ownsPairInstallation(at, trace) {
    if (this._closed || this._pairing !== at) {
      trace?.step("D01", "fail", "page-ownership");
      return false;
    }
    const current = readDurableInstallation({ readFileSync });
    const same = current.ok && current.id === at.watchId;
    trace?.step("D01", same ? "info" : "fail", same ? "installation-matched" :
      current.ok ? "installation-mismatch" : current.reason);
    return same;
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
    if (at.diagnosticOpen) {
      const { passed, failed, reason, requested, written, final, open } = at.diagnostic?.summary() ??
        { passed: "-", failed: "-", reason: "-", final: "-" };
      stack(m, t("pairDiagnostic"), [
        { label: t("pairDiagnosticPassed") + ": " + passed },
        { label: t("pairDiagnosticFailed") + ": " + failed, color: TEXT_WARNING },
        { label: reason, fitText: true },
        { label: t("pairDiagnosticBytes") + ": " + (requested ?? "-") + " / " + (written ?? "-") },
        { label: t("pairDiagnosticState") + ": " + final },
        ...(open ? [
          { label: "D08 " + open.type + " · err " + open.error },
          { label: "flag " + open.flag + " (W " + open.wr + " C " + open.create + " A " + open.append + ")", fitText: true },
        ] : []),
        { label: t("pairFsQualification"), action: () => {
          if (this._pairing !== at || !at.diagnosticOpen) return;
          at.fsQualification = true;
          this.paint();
        }, name: "provision-phone-fs-qualification" },
        { label: t("back"), action: () => { at.diagnosticOpen = false; this.paint(); }, name: "provision-phone-diagnostic-back" },
      ]);
      return;
    }
    const installed = this.ownsPairInstallation(at);
    const state = installed && readVisualPairState(pairStore, at.watchId);
    if (at.diagnosticFinal) {
      const kind = diagnosticPairState(state);
      if (at.status === "paired" && state?.stageStatus !== "absent") {
        at.diagnosticFinal.step("D14", "fail", "stage-retained");
      }
      at.diagnosticFinal.step("D14", at.diagnosticFinal.summary().failed === "-" ? "ok" : "info", "ui-final",
        { state: kind, stage: state?.stageStatus ?? "-", disposition: at.status });
      at.diagnosticFinal = null;
    }
    const stateLabel = !state ? "installationUnavailable" : !state.ok
      ? (state.evidence === "unreadable" ? "documentPairUnreadable" : "documentPairConflict")
      : state.pending ? "documentPairPending" : state.paired ? "paired" : state.revoked ? "pairUnpaired" : "documentPairAbsent";
    const rows = [{ label: t(stateLabel), color: TEXT_WARNING }];
    const action = (label, callback, name) => rows.push({ label: t(label), action: callback, name: "provision-phone-" + name });
    if (at.intent) {
      const intent = at.intent;
      const { kind } = intent;
      rows.push({ label: t(kind === "revoke" ? "pairUnpairPrompt" : "pairRecoverPrompt"), color: TEXT_WARNING });
      if (installed) action(kind === "revoke" ? "pairConfirmUnpair" : "pairConfirmRecover", () => this.completePairChange(at, intent), "confirm");
      action("back", () => {
        if (this._pairing !== at || at.intent !== intent) return;
        at.intent = null;
        this.paint();
      }, "cancel");
    } else {
      const comparison = this._comparison && Date.now() < this._comparison.deadline ? this._comparison : null;
      if (comparison) {
        rows.push({ label: comparison.code, fitText: true }, { label: t("pairCompare"), color: TEXT_WARNING });
      } else if (at.status && !(stateLabel === "paired" && at.status === "paired") &&
          !(stateLabel === "pairUnpaired" && at.status === "pair-unpaired")) {
        rows.push({ label: statusLabel(at.status), color: TEXT_WARNING });
      }
      if (!this._busy && state) {
        if (state.ok && !state.pending) action("pairPhone", () => this.confirmPairing(at), "pair");
        if (!comparison && state.ok && (state.paired || state.pending || state.revoked)) {
          action("pairVerifyConnection", () => this.confirmPairing(at, true), "verify");
        }
        if (!comparison && state.ok && state.paired && !state.pending) {
          action("pairUnpairPhone", () => this.beginPairChange(at, "revoke"), "unpair");
        }
        if (!state.ok || state.pending) action("pairRecoverPhone", () => this.beginPairChange(at, "recover"), "recover");
      }
      if (comparison) action("pairCancelComparison", () => {
        if (this._comparison === comparison) this.finishVisualPair(at, "pair-cancelled");
      }, "cancel-comparison");
      if (!this._busy && !comparison) action("fesFileRecord", () => {
        if (this._pairing !== at || this._busy) return;
        at.fileRecordOpen = true;
        this.paint();
      }, "file-record");
      if (!this._busy && !comparison) action("pairDiagnostic", () => {
        if (this._pairing !== at || this._busy) return;
        at.diagnosticOpen = true;
        this.paint();
      }, "diagnostic");
      action("back", () => this.closePhoneConnection(at), "back");
    }
    stack(m, t("phoneConnection"), rows);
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
    stack(m, t("fesFileRecord"), [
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
      stack(m, t("pairFsQualification"), [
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
    stack(m, t("pairFsQualification") + " " + row.id + "/" + report.length, [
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
  beginPairChange(at, kind) {
    if (this._busy || !this.ownsPairInstallation(at) || at.intent) return;
    const expected = readVisualPairState(pairStore, at.watchId);
    if (kind === "revoke" ? (!expected.ok || !expected.paired || expected.pending) : (expected.ok && !expected.pending)) return;
    const intent = { kind, expected };
    at.intent = intent;
    this.paint();
  },
  completePairChange(at, intent) {
    if (!intent || at.intent !== intent || !this.ownsPairInstallation(at)) return;
    at.intent = null;
    const options = { store: pairStore, watchId: at.watchId, expected: intent.expected };
    const state = intent.kind === "revoke" ? revokeVisualPair(options) : recoverVisualPair(options);
    this.finishVisualPair(at, state.result);
  },
  async confirmPairing(at, verify = false) {
    const trace = verify ? createVpcDiagnostic() : null;
    if (this._busy || !this.ownsPairInstallation(at, trace) || at.intent) {
      if (trace) {
        if (trace.summary().failed === "-") trace.step("D01", "fail", this._busy ? "busy" : "pair-intent");
        trace.step("D14", "info", "attempt-not-started");
        if (!this._busy && !this._closed && this._pairing === at) {
          at.diagnostic = trace;
          at.diagnosticFinal = trace;
          this.paint();
        }
      }
      return;
    }
    const app = runningApp();
    const operation = {};
    at.operation = operation;
    const isCurrent = () => {
      if (at.operation !== operation) {
        trace?.step("D01", "fail", "operation-ownership");
        return false;
      }
      if (!this.ownsPairInstallation(at, trace)) return false;
      const owns = runningApp() === app && app?.globalData?.linkVisit === this._visit;
      if (!owns) trace?.step("D01", "fail", "visit-ownership");
      return owns;
    };
    if (trace) {
      at.diagnostic = trace;
      trace.step("D01", "ok", "operation-started");
    }
    this._busy = true;
    const comparison = this._comparison;
    at.status = "pair-checking";
    this.paint();
    const options = {
      store: pairStore, watchId: at.watchId, isCurrent, trace,
      request: (message) => {
        const messaging = attachDeviceMessaging(app, appPlugin, this._visit);
        if (!messaging) throw new Error("transport");
        return messaging.request(message, { timeout: PROVISION_PAGE_TIMEOUT_MS });
      },
    };
    let view;
    try {
      view = await (verify ? verifyVisualPair(options) : pollVisualPair({ ...options, comparison }));
    } catch (err) {
      trace?.step("D14", "fail", "attempt-exception");
      view = { result: "pair-failed" };
    }
    if (this._closed || this._pairing !== at || at.operation !== operation) {
      trace?.step("D01", "fail", "completion-ownership");
      trace?.step("D14", "info", "ui-not-owned");
      return;
    }
    at.diagnosticFinal = trace;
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
