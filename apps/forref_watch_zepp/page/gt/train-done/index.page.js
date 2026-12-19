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
import { afterPaint } from "../../../utils/screen_yield";
import { t } from "../../../utils/text";
import { trainingPulse } from "../../../utils/training_haptic";
import {
  deleteDeliveredTraining, prepareTrainingResult, retainedTrainingDelivery, retainedTrainingDeletion, retryDeliveredTrainingDeletion,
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
    if (this._initial) {
      const initial = this._initial;
      this._initial = null;
      this.paint(initial.result);
      screenMark("train-done.result");
      return;
    }
    this.scheduleResult();
  },
  scheduleResult() {
    this._hidden = false;
    const visit = this._loading = {};
    clear();
    paintLoading(this, this._metrics, true);
    afterPaint(() => {
      if (this._loading !== visit) return;
      this._loading = null;
      this.paint();
      screenMark("train-done.result");
    });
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
  paint(prepared) {
    dismissLoading(this);
    clear();
    const m = this._metrics;
    const title = t("trainSyncTitle");
    const result = prepared === undefined ? readResult(this._executionId) : prepared;
    const delivered = result && retainedTrainingDelivery(result);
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
      trainingStatus(m, title, t(this._notice || "trainUncertain"), t("trainRecoveryRequired"));
    } else {
      const confirmed = delivered === "verified";
      const outcome = result.payload.end.reason === "completed" ? "trainTrainingEnded" : "trainTrainingStopped";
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
  start(prepared) {
    const item = trainingExecution(this._executionId);
    if (!item?.end) return;
    const peer = trainingLink();
    const app = typeof getApp === "function" ? getApp() : null;
    if (!peer || !app) {
      this._notice = "trainPhoneDisconnected";
      trainingPulse("syncFailed");
      this.paint();
      return;
    }
    const job = this._job = { app, visit: nextLinkVisit(app) };
    this._notice = null;
    this.paint(prepared);
    afterPaint(async () => {
      const current = () => this._job === job && app.globalData?.linkVisit === job.visit;
      if (!current()) return;
      let outcome = "uncertain";
      try {
        outcome = await syncTrainingResult(item, (method, params) => requestWithLinkRecovery({
          app, plugin: appPlugin, visit: job.visit, message: { method, params },
          timeout: PROVISION_PAGE_TIMEOUT_MS, isCurrent: current,
        }), peer, current);
      } catch {
        // The local result and its exact retry identity remain available.
      }
      if (!current()) return;
      this.stop();
      this._notice = outcome === "confirmed" ? null : outcome === "refused" ? "trainTransferInterrupted" : "trainConfirmationPending";
      trainingPulse(outcome === "confirmed" ? "syncSucceeded" : "syncFailed");
      this.paint();
    });
  },
});
