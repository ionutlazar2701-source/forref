import { getSettings } from "@zos/display";
import { trainingExecution } from "./training_store.js";
import { projectTraining } from "./training_session.js";
import { readCheckpoint } from "./training_checkpoint.js";
import { liveUtc, utcSegmentFault } from "./utc_segment.js";
import { cueAt, cueGeneration, nextCheck } from "./training_cues.js";
import { readSchedule, deliverCue } from "./training_cue_store.js";

// The service is a read-only observer of the workout and clock. Do not
// import the page, its sensor lifecycle, or the Match service here.
export function checkSleepingTraining(source, generation, previousUtc) {
  const plan = readSchedule();
  if (!plan || (generation && plan.generation !== generation)) return null;
  const item = trainingExecution(plan.id);
  if (!item || item.end || cueGeneration(item) !== plan.generation) return null;
  const checkpoint = readCheckpoint(item);
  if (!checkpoint || checkpoint.fault !== null) return null;
  const now = liveUtc();
  if (!now) return { retry: true };
  if (utcSegmentFault(checkpoint.at, Math.max(checkpoint.at, previousUtc || 0), now)) return null;
  const view = projectTraining(item, now);
  if (!view.ok || view.paused) return null;
  const event = cueAt(item, view, now);
  let emitted = false;
  // The page owns screen-on delivery. A native alarm only backs up
  // transitions, never countdown pulses or a manually advanced phase.
  if (event && (source !== "alarm" || (event.cue !== "approaching" &&
      plan.alarms.some(a => a.at === event.at)))) {
    let screen;
    try { screen = getSettings()?.screen?.status; } catch { /* No page state. */ }
    if (screen !== 1) emitted = deliverCue(item, event, now, source);
  }
  return { now, generation: plan.generation, next: nextCheck(view, now), emitted };
}

// System timers are available to AppService even when page JS is gone.
// Use one pending timer, including for very long warm-ups.
export function createCueWorker({ createSysTimer, stopTimer, exit }, check = checkSleepingTraining) {
  let timer, closed = false, previousUtc = null, generation, failures = 0;
  function close() {
    if (closed) return;
    closed = true;
    if (timer != null) {
      try { stopTimer(timer); } catch { /* A retired callback checks closed. */ }
    }
  }
  function finish() {
    if (closed) return;
    close();
    exit();
  }
  function schedule(delay, action) {
    try {
      timer = createSysTimer(false, Math.max(1, delay), () => {
        if (closed) return;
        timer = null;
        action();
      });
      if (Number.isInteger(timer) && timer >= 0) return;
    } catch { /* Keep native alarm coverage. */ }
    console.log("FORREF_TRAIN_ALERT timer=failed");
    finish();
  }
  function run() {
    if (closed) return;
    const result = check("service", generation, previousUtc);
    // A concurrent checkpoint write or an unavailable clock can be transient.
    if (!result || result.retry) {
      if (++failures <= 2) schedule(150, run);
      else finish();
      return;
    }
    failures = 0;
    generation = result.generation;
    previousUtc = result.now;
    if (result.next != null) schedule(result.next - (liveUtc() ?? result.now), run);
    else if (result.emitted) schedule(1400, finish); // let the last vibration finish
    else finish();
  }
  return { run, close, finish };
}
