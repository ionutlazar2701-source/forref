import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { back } from "@zos/router";
import { attachDeviceMessaging } from "../../../utils/device_messaging";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { t } from "../../../utils/text";
import { formatTrainingClock, projectTraining } from "../../../utils/training_session";
import { formatTrainingMeasure } from "../../../utils/training_metrics";
import { trainingExecution } from "../../../utils/training_store";
import { syncTraining } from "../../../utils/training_sync";
import { TEXT_WARNING } from "../../../utils/theme";

function readId(params) {
  let data = params;
  if (typeof params === "string") {
    try { data = JSON.parse(params); } catch (err) { data = {}; }
  }
  return data && typeof data.executionId === "string" ? data.executionId : "";
}

function ask(method, params) {
  const lookup = globalThis.getApp;
  const app = typeof lookup === "function" ? lookup() : null;
  const plugin = typeof appPlugin === "function" ? appPlugin : null;
  let messaging = null;
  try {
    messaging = app ? attachDeviceMessaging(app, plugin, 1) : null;
  } catch (err) {
    messaging = null;
  }
  if (!messaging || typeof messaging.request !== "function") return Promise.resolve(null);
  return messaging.request({ method: method, params: params }, { timeout: 8000 }).catch(() => null);
}

Page({
  onInit(params) {
    this._executionId = readId(params);
    this._notice = "";
    this._busy = false;
    this._saved = false;
    this._summary = null;
  },
  build() {
    this._metrics = logDevice("train-done");
    bindBack(false);
    this.paint();
  },
  paint() {
    clear();
    const session = trainingExecution(this._executionId);
    const view = session && session.end && projectTraining(session, session.end.atUtc);
    if (session && view && view.ok && session.end) {
      const status = session.end.reason === "completed" ? t("trainComplete") : t("trainEndedEarly");
      this._summary = {
        planName: session.planName,
        status: status,
        warning: session.end.reason !== "completed",
        recorded: t("trainRecorded") + " " + formatTrainingClock(view.activeMs),
        measure: formatTrainingMeasure(session.metrics, { hr: t("trainHr"), km: t("trainKm"), kmh: t("trainKmh") }, null),
        blocks: t("trainBlocks") + " " + view.completedSteps + "/" + view.totalSteps,
        reps: view.repeatSeen ? t("trainRep") + " " + view.repeatDone + "/" + view.repeatSeen : t("trainBody"),
      };
    }
    const summary = this._summary;
    if (!summary) {
      stack(this._metrics, t("trainDone"), [
        { label: t("trainUncertain"), color: TEXT_WARNING },
        { label: t("back"), action: () => back() },
      ]);
      return;
    }
    const rows = [
      { label: summary.status, color: summary.warning ? TEXT_WARNING : undefined },
      { label: summary.recorded },
      { label: summary.measure, fitText: true },
      { label: summary.blocks },
      { label: summary.reps },
    ];
    if (this._saved) {
      rows.push({ label: t("trainSavedPhone") });
      rows.push({ label: t("trainRemoved") });
    } else {
      rows.push({ label: this._notice || t("trainSync"), name: "train-sync", action: () => this.exchange() });
    }
    rows.push({ label: t("back"), name: "train-done-back", action: () => back() });
    stack(this._metrics, summary.planName, rows);
  },
  exchange() {
    if (this._busy || this._saved) return;
    this._busy = true;
    syncTraining(ask).then((result) => {
      const mine = result && Array.isArray(result.sessions)
        ? result.sessions.find((item) => item.executionId === this._executionId)
        : null;
      this._busy = false;
      if (mine && mine.removed) this._saved = true;
      else this._notice = t("trainSyncWait");
      this.paint();
    });
  },
});
