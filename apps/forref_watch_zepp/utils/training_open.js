import { push } from "@zos/router";
import { beginLoading, dismissLoading } from "./navigation_loading.js";
import { readInSlices } from "./screen_yield.js";
import { appGlobalData } from "./state.js";
import { readWarmup } from "./match_warmup.js";
import { previewExecutions, trainingPlan } from "./training_store.js";

// One loading surface on the source page. Keep large payloads out of router
// params and consume the display snapshot once, on exactly the intended visit.
export function openTraining(page, metrics, route, params, reader) {
  const offset = route === "train" ? metrics.originY : (metrics.round ? 54 : metrics.originY) + 36;
  beginLoading(page, metrics, true, () => {
    const ticket = page._opening;
    const current = () => page._opening === ticket && !page._departing;
    const navigate = value => {
      if (!current()) return;
      const data = appGlobalData();
      const visit = data ? (data.trainVisit || 0) + 1 : 0;
      if (data) {
        data.trainVisit = visit;
        data.trainPending = value ? { visit, route, id: params.planId || params.executionId, value } : null;
      }
      page._departing = visit || -1;
      try {
        push({ url: "page/gt/" + route + "/index.page", params: JSON.stringify({ ...params, visit }) });
      } catch (error) {
        resetTrainingOpen(page);
        throw error;
      }
    };
    readInSlices(reader(), current, navigate);
  }, offset);
}

export function takeTrainingOpen(route, params) {
  let link = params;
  if (typeof link === "string") {
    try { link = JSON.parse(link); } catch { return null; }
  }
  const data = appGlobalData();
  const pending = data?.trainPending;
  if (!pending || pending.visit !== link?.visit || pending.route !== route ||
      pending.id !== (link.planId || link.executionId)) return null;
  data.trainPending = null;
  return pending.value;
}

export function resetTrainingOpen(page) {
  const data = appGlobalData();
  if (page._departing && data?.trainPending?.visit === page._departing) data.trainPending = null;
  page._departing = null;
  dismissLoading(page);
}

export function hideTrainingOpen(page) {
  // A committed push can hide the source before the destination is built.
  // Leave the last painted frame intact rather than exposing the old list.
  if (!page._departing) return dismissLoading(page);
  const panel = page._loadingPanel;
  if (panel) panel.stopped = true;
  if (panel?.timer != null && typeof clearTimeout === "function") {
    clearTimeout(panel.timer);
    panel.timer = null;
  }
}

export function previewPlan(planId, warmup) {
  if (!warmup) return trainingPlan(planId);
  const plan = readWarmup(warmup.matchId, warmup)?.plan;
  return plan?.planId === planId ? plan : null;
}

export function* trainingPreview(planId, warmup) {
  const plan = previewPlan(planId, warmup);
  if (!plan) return { plan: null };
  yield;
  const inventory = yield* previewExecutions();
  return { plan, inventory };
}
