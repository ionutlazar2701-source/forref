import { cancelTrainingPress } from "../../../utils/training_press";
import { takeTrainingOpen } from "../../../utils/training_open";
import { paintLoading, dismissLoading } from "../../../utils/navigation_loading";
import { screenMark } from "../../../utils/screen_trace";
import { GESTURE_LEFT, KEY_BACK, KEY_EVENT_CLICK, onGesture, onKey } from "@zos/interaction";
import { back } from "@zos/router";
import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { clear, logDevice } from "../../../utils/chrome";
import { nextLinkVisit, requestWithLinkRecovery, retireLinkVisit } from "../../../utils/device_messaging";
import { PROVISION_PAGE_TIMEOUT_MS } from "../../../utils/provision_request";
import { appGlobalData } from "../../../utils/state";
import { afterPaint } from "../../../utils/screen_yield";
import { t } from "../../../utils/text";
import { trainingPulse } from "../../../utils/training_haptic";
import {
  deleteDeliveredTraining, prepareTrainingResult, trainingResultSummary, retainedTrainingDeletion, retryDeliveredTrainingDeletion,
  trainingExecution, trainingLink,
} from "../../../utils/training_store";
import { syncTrainingResult } from "../../../utils/training_sync";
import { trainingLabel, trainingStatus } from "../../../utils/training_surface";
import { TEXT_SECONDARY } from "../../../utils/theme";

function readSelection(params) {
  try { return typeof params === "string" ? JSON.parse(params) : params; }
  catch { return null; }
}

function readResult(id) {
  const item = trainingExecution(id);
  return item?.end ? prepareTrainingResult(item) : null;
}

Page({
  onInit(params) {
    screenMark("train-done.init");
    const selection = readSelection(params);
    this._executionId = selection?.executionId;
    this._initial = takeTrainingOpen("train-done", selection);
  },
  build() {
    screenMark("train-done.build");
    this._metrics = logDevice("train-done");
    onKey({ callback: (key, event) => key === KEY_BACK && event === KEY_EVENT_CLICK && this.leave() });
    onGesture({ callback: (gesture) => gesture === GESTURE_LEFT && this.leave() });
    const initial = this._initial?.summary;
    this._initial = null;
    if (initial && initial.delivered !== "uncertain") {
      this.paint(initial);
      screenMark("train-done.result");
      return;
    }
    this.scheduleResult();
  },
  scheduleResult() {
    this._hidden = false;
    this._ticket = null;
    const visit = this._loading = {};
    clear();
    paintLoading(this, this._metrics, true);
    const load = retry => {
      if (this._loading !== visit) return;
      const summary = trainingResultSummary(this._executionId);
      // The first read can race the native hand-off after completion. Allow
      // one more frame, never infer an end or receipt from a failed read.
      if (retry && (!summary || summary.delivered === "uncertain")) {
        afterPaint(() => load(false), 32);
        return;
      }
      this._loading = null;
      this.paint(summary);
      screenMark("train-done.result");
    };
    afterPaint(() => load(true));
  },
  leave() {
    if (this._job) return true;
    if (this._review) {
      this._review = false;
      this.paint();
    } else back();
    return true;
  },
  onShow() { if (this._metrics && this._hidden) this.scheduleResult(); },
  onHide() {
    cancelTrainingPress();
    dismissLoading(this);
    this._loading = null;
    this._hidden = true;
    this._ticket = null;
    if (this._job) this._notice = "trainTransferInterrupted";
    this.stop();
  },
  onDestroy() { this.onHide(); },
  stop() {
    if (!this._job) return;
    retireLinkVisit(this._job.app, this._job.visit);
    this._job = null;
  },
  paint(summary) {
    dismissLoading(this);
    clear();
    const m = this._metrics;
    const title = t("trainSyncTitle");
    const result = summary === undefined ? trainingResultSummary(this._executionId) : summary;
    const delivered = result?.delivered;
    const ticket = this._ticket = {};
    const guard = (act) => () => { if (this._ticket === ticket && !this._job) act(); };
    if (this._deleted) {
      trainingStatus(m, title, t("trainDeleted"), t("trainSavedPhone"), [
        { label: t("trainDoneAction"), action: guard(() => back()) },
      ]);
    } else if (retainedTrainingDeletion(this._executionId)) {
      trainingStatus(m, title, t("trainDeleteFailed"), t("trainSavedPhone"), [
        { label: t("trainCheckStatus"), action: guard(() => {
          this._deleted = retryDeliveredTrainingDeletion(this._executionId);
          this.paint();
        }) },
      ]);
    } else if (this._review && delivered === "verified") {
      trainingStatus(m, t("trainDelete").toUpperCase(), t("trainDeleteQuestion"), t("trainSavedPhone"), [
        { label: t("trainDelete"), action: guard(() => this.remove()) },
        { label: t("trainCancel"), action: guard(() => { this._review = false; this.paint(); }) },
      ]);
    } else if (!result || delivered === "uncertain") {
      trainingStatus(m, title, t("trainUncertain"), t("trainRecoveryRequired"), [
        { label: t("trainCheckStatus"), action: guard(() => this.scheduleResult()) },
      ]);
    } else {
      const confirmed = delivered === "verified";
      const outcome = result.reason === "completed" ? "trainTrainingEnded" : "trainTrainingStopped";
      const status = this._job ? "trainSyncing" : this._notice || (confirmed ? "trainSyncDone" : outcome);
      const syncAction = confirmed ? "trainSyncedAction" : this._notice === "trainConfirmationPending" ?
        "trainCheckStatus" : this._notice ? "trainRetrySync" : "trainSyncAction";
      trainingStatus(m, title, t(status), t(this._job ? "trainAwaitingPhone" : confirmed ? "trainSavedPhone" : "trainSavedWatch"), [
        { label: t(syncAction),
          action: confirmed || this._job ? null : guard(() => this.start(result)) },
        { label: t("trainDelete"), action: confirmed ? guard(() => { this._review = true; this.paint(result); }) : null },
      ]);
      if (!confirmed) trainingLabel(m, 400, 28, t("trainDeleteAfterSync"), 18, TEXT_SECONDARY);
    }
  },
  remove() {
    this._review = false;
    const result = readResult(this._executionId);
    this._deleted = !!result && deleteDeliveredTraining(result);
    this._notice = this._deleted ? null : "trainDeleteFailed";
    this.paint();
  },
  start(summary) {
    const item = trainingExecution(this._executionId);
    if (!item?.end || item.warmup) { this.paint(null); return; }
    const peer = trainingLink();
    const app = typeof getApp === "function" ? getApp() : null;
    if (!peer || !appGlobalData(app)) {
      this._notice = "trainPhoneDisconnected";
      trainingPulse("syncFailed");
      this.paint();
      return;
    }
    const job = this._job = { app, visit: nextLinkVisit(app) };
    this._notice = null;
    this.paint(summary);
    afterPaint(async () => {
      const current = () => this._job === job && appGlobalData(app)?.linkVisit === job.visit;
      const interrupted = () => {
        if (this._job !== job) return;
        this.stop();
        this._notice = "trainTransferInterrupted";
        this.paint();
      };
      if (!current()) return interrupted();
      let sent = false;
      let outcome = "uncertain";
      try {
        outcome = await syncTrainingResult(item, (method, params) => {
          sent = true;
          return requestWithLinkRecovery({
            app, plugin: appPlugin, visit: job.visit, message: { method, params },
            timeout: PROVISION_PAGE_TIMEOUT_MS, isCurrent: current,
          });
        }, peer, current);
      } catch {
        // The local result and its exact retry identity remain available.
      }
      if (!current()) return interrupted();
      this.stop();
      this._notice = outcome === "confirmed" ? null : !sent ? "trainStorageUnavailable" :
        outcome === "refused" ? "trainTransferInterrupted" : "trainConfirmationPending";
      trainingPulse(outcome === "confirmed" ? "syncSucceeded" : "syncFailed");
      this.paint();
    });
  },
});
