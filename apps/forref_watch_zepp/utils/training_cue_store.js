import { readFileSync, writeFileSync, statSync, rmSync } from "@zos/fs";
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { trainingCountdown, trainingPulse } from "./training_haptic.js";
import { trainingHash } from "./training_session.js";
import { cueGeneration, phaseWindowMs } from "./training_cues.js";

const fs = { readFileSync, statSync, writeFileSync };
const schedule = "data://forref_train_alerts.json";
const scheduleLimit = 1536;
const last = "data://forref_train_last_cue.txt";
// The OS can deny a service write during a screen transition. In that case
// at least the same runtime must not interrupt its own pending sequence.
let unrecorded;

export function readSchedule() {
  try {
    const plan = JSON.parse(readExchangeFile(fs, schedule, scheduleLimit).text);
    if (typeof plan.id === "string" && typeof plan.generation === "string" &&
        Array.isArray(plan.alarms) && plan.alarms.length <= 16 &&
        plan.alarms.every(a => Number.isSafeInteger(a.id) && a.id > 0 && Number.isSafeInteger(a.at))) return plan;
  } catch { /* No active schedule. */ }
  return null;
}

export function saveSchedule(plan) {
  return writeExchangeFile(fs, schedule, JSON.stringify(plan), scheduleLimit);
}

export function clearSchedule() {
  unrecorded = undefined;
  for (const path of [schedule, last]) {
    try { rmSync({ path }); } catch { /* Each wake also checks the actual execution. */ }
  }
}

export function deliverCue(item, event, now, source) {
  if (!event || now < event.at || now - event.at >= (event.cue === "approaching" ? 1000 : phaseWindowMs)) return false;
  const countdown = event.cue === "approaching";
  const generation = cueGeneration(item);
  const key = trainingHash([generation, event.at, event.cue]);
  const batch = countdown && trainingHash([generation, event.end, "countdown"]);
  const previous = readExchangeFile(fs, last, 64).text;
  if (previous === key || unrecorded === key || (batch && (previous === batch || unrecorded === batch))) return false;
  const sent = countdown ? trainingCountdown(event.seconds, now - event.at) : trainingPulse(event.cue);
  if (!sent) return false;
  // A preset fallback only covers one tap. Let the next deadline retry.
  const marker = sent > 1 ? batch : key;
  const recorded = writeExchangeFile(fs, last, marker, 64);
  unrecorded = recorded ? undefined : marker;
  console.log("FORREF_TRAIN_ALERT source=" + source + " cue=" + event.cue +
    " sent=" + sent + " lateMs=" + (now - event.at) + " recorded=" + recorded);
  return true;
}
