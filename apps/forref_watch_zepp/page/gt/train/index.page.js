import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { back, push } from "@zos/router";
import { attachDeviceMessaging } from "../../../utils/device_messaging";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { afterPaint } from "../../../utils/screen_yield";
import { t } from "../../../utils/text";
import { formatTrainingClock, plannedDurationMs, projectTraining, trainingHash } from "../../../utils/training_session";
import {
  saveTrainingPlan,
  trainingExecutions,
  trainingLink,
  trainingPlans,
  trainingRequestId,
} from "../../../utils/training_store";
import { TRAINING_PULL, TRAINING_RESULT, TRAINING_STORED } from "../../../utils/training_wire";
import { TEXT_WARNING } from "../../../utils/theme";

const PER_PAGE = 2;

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
  onInit() {
    this._page = 0;
    this._notice = "";
    this._busy = false;
  },
  build() {
    this._metrics = logDevice("train");
    bindBack(false);
    this.paint();
    afterPaint(() => this.exchange());
  },
  paint() {
    clear();
    const plans = trainingPlans();
    const executions = trainingExecutions();
    const rows = [];
    if (!plans.ok || !executions.ok || plans.unreadable || executions.unreadable) {
      rows.push({ label: t("trainUnreadable"), color: TEXT_WARNING });
    }
    const open = (executions.items || []).filter((item) => !item.end && projectTraining(item, Date.now()).ok);
    if (open.length) {
      const latest = open.sort((left, right) => right.startedAtUtc - left.startedAtUtc)[0];
      rows.push({
        label: t("trainResume") + " · " + latest.planName,
        name: "train-resume",
        action: () => push({ url: "page/gt/train-live/index.page", params: JSON.stringify({ executionId: latest.executionId }) }),
      });
    }
    const items = plans.ok ? plans.items : [];
    const first = this._page * PER_PAGE;
    items.slice(first, first + PER_PAGE).forEach((plan, index) => {
      rows.push({
        label: plan.name + " · " + formatTrainingClock(plannedDurationMs(plan)),
        name: "train-plan-" + (first + index),
        action: () => push({ url: "page/gt/train-warm/index.page", params: JSON.stringify({ planId: plan.planId }) }),
      });
    });
    if (!items.length) rows.push({ label: t("trainEmpty") });
    if (first > 0) rows.push({ label: t("receivedPrevious"), action: () => this.turn(-1) });
    if (first + PER_PAGE < items.length) rows.push({ label: t("receivedNext"), action: () => this.turn(1) });
    rows.push({ label: this._notice || t("trainSync"), name: "train-sync", action: () => this.exchange() });
    rows.push({ label: t("back"), action: () => back() });
    stack(this._metrics, t("trainTitle"), rows);
  },
  turn(delta) {
    this._page = Math.max(0, this._page + delta);
    this.paint();
  },
  exchange() {
    if (this._busy) return;
    const link = trainingLink();
    if (!link) {
      this._notice = t("trainSyncWait");
      this.paint();
      return;
    }
    this._busy = true;
    const scope = () => ({
      requestId: trainingRequestId(),
      associationId: link.associationId,
      phoneInstallationId: link.phoneInstallationId,
      watchInstallationId: link.watchInstallationId,
    });
    ask(TRAINING_PULL, scope()).then((pulled) => {
      const accepted = !!(pulled && pulled.ok);
      const plans = accepted && Array.isArray(pulled.plans) ? pulled.plans : [];
      const hashes = pulled && Array.isArray(pulled.hashes) ? pulled.hashes : [];
      let stored = accepted && plans.length === hashes.length;
      let chain = Promise.resolve();
      plans.forEach((plan, index) => {
        chain = chain.then(() => {
          const saved = saveTrainingPlan(plan);
          if (!saved || trainingHash(saved) !== hashes[index]) {
            stored = false;
            return null;
          }
          return ask(TRAINING_STORED, {
            ...scope(),
            planId: saved.planId,
            revision: saved.revision,
            planHash: hashes[index],
          }).then((reply) => {
            if (!reply || reply.ok !== true) stored = false;
          });
        });
      });
      return chain.then(() => stored);
    }).then((plansStored) => {
      const finished = (trainingExecutions().items || []).filter((item) => item.end);
      let chain = Promise.resolve(true);
      finished.forEach((execution) => {
        chain = chain.then((ok) => ask(TRAINING_RESULT, { ...scope(), execution: execution }).then((reply) => ok && !!(reply && reply.ok)));
      });
      return chain.then((synced) => plansStored && synced);
    }).then((synced) => {
      this._busy = false;
      this._notice = synced ? t("trainSyncDone") : t("trainSyncWait");
      this.paint();
    }).catch(() => {
      this._busy = false;
      this._notice = t("trainSyncWait");
      this.paint();
    });
  },
});
