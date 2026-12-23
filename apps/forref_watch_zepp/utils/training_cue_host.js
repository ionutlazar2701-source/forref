import { queryPermission, requestPermission } from "@zos/app";
import { start, stop, getAllAppServices } from "@zos/app-service";
import { set, cancel } from "@zos/alarm";
import { backupDeadlines, cueGeneration } from "./training_cues.js";
import { saveSchedule, clearSchedule, readSchedule } from "./training_cue_store.js";

const service = "app-service/training_service";
const alarm = "app-service/training_alarm";
const permissions = ["device:os.bg_service"];

function cancelAlarms(alarms, cancel) {
  for (const entry of alarms) {
    try { cancel(entry.id); } catch { /* The worker also validates the current deadline. */ }
  }
}

export function createCueHost(sdk = { start, stop, queryPermission, requestPermission, getAllAppServices, set, cancel }) {
  let current, requested = false, pending = false, started = false, lastAttempt = -Infinity;

  function launch() {
    if (!current || readSchedule()?.generation !== current.generation) return;
    try {
      const running = sdk.getAllAppServices();
      if (running?.some(entry => (entry.file || entry) === service)) {
        started = true;
        return;
      }
      // Never displace the Match clock or another running service.
      started = false;
      if (running?.length) return;
      const active = current.generation;
      let replied = false;
      const code = sdk.start({
        file: service, param: String(current.end - 5000), reload: false,
        complete_func: result => {
          replied = true;
          if (current?.generation !== active) return;
          started = result?.result === true;
          console.log("FORREF_TRAIN_ALERT started=" + started);
        },
      });
      if (replied) return;
      if (code === 0 || code === true) started = true;
      else console.log("FORREF_TRAIN_ALERT startCode=" + code);
    } catch { console.log("FORREF_TRAIN_ALERT service=unavailable"); }
  }

  function ensureService(now) {
    if (pending || now - lastAttempt < (now >= current.end - 5000 ? 3000 : 15000)) return;
    lastAttempt = now;
    try {
      const grant = sdk.queryPermission({ permissions })?.[0];
      started = false;
      if (grant === 2) return launch();
      if (grant !== 0 || requested) return;
      requested = pending = true;
      const code = sdk.requestPermission({
        permissions,
        callback: result => {
          if (!pending) return;
          pending = false;
          if (result?.[0] === 2) launch();
          else console.log("FORREF_TRAIN_ALERT permission=denied");
        },
      });
      if (pending && code !== 0) {
        pending = false;
        if (code === 2) launch();
      }
    } catch { pending = false; }
  }

  function disarm(id) {
    const plan = current || readSchedule();
    if (!plan || plan.id !== id) return;
    if (current) {
      const active = readSchedule();
      if (active && active.generation !== current.generation) return;
    }
    current = null;
    lastAttempt = -Infinity;
    clearSchedule();
    cancelAlarms(plan.alarms, sdk.cancel);
    try {
      if (started || sdk.getAllAppServices()?.some(entry => (entry.file || entry) === service)) {
        sdk.stop({ file: service, complete_func: () => {} });
      }
    } catch { /* A stale callback also checks the saved execution. */ }
    started = false;
  }

  function arm(item, view, now) {
    if (view.paused || view.finished || view.remainingMs == null) {
      if (current !== null) disarm(item.executionId);
      current = null;
      return;
    }
    const generation = cueGeneration(item);
    const end = now + view.remainingMs;
    if (current?.generation === generation && current.end === end) {
      ensureService(now);
      return;
    }
    const old = current || readSchedule();
    const deadlines = backupDeadlines(item, view, now);
    const alarms = [];
    if (old) {
      for (const a of old.alarms) {
        if (old.generation === generation && deadlines.includes(a.at)) alarms.push(a);
        else if (a.at > now) cancelAlarms([a], sdk.cancel);
      }
    }
    for (const at of deadlines) {
      if (alarms.some(entry => entry.at === at)) continue;
      try {
        const id = sdk.set({ url: alarm, time: Math.ceil(at / 1000), store: false });
        if (!Number.isSafeInteger(id) || id <= 0) break;
        alarms.push({ id, at });
      } catch { break; }
    }
    current = { id: item.executionId, generation, end, alarms };
    if (!saveSchedule(current)) {
      cancelAlarms(alarms, sdk.cancel);
      current = undefined;
      return;
    }
    console.log("FORREF_TRAIN_ALERT reserve=" + alarms.length);
    ensureService(now);
  }
  function warning() {
    if (started || pending || current === null) return null;
    return current?.alarms.length ? "trainLimitedAlerts" : "trainScreenAlerts";
  }
  return { arm, disarm, warning };
}
