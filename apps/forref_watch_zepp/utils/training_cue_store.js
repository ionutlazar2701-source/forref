import { readFileSync, writeFileSync, statSync, rmSync } from "@zos/fs";
import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { trainingPulse } from "./training_haptic.js";
import { trainingHash } from "./training_session.js";
import { cueGeneration, phaseWindowMs } from "./training_cues.js";

const fs = { readFileSync, statSync, writeFileSync };
const schedule = "data://forref_train_alerts.json";
const last = "data://forref_train_last_cue.txt";

export function readSchedule() {
  try {
    const plan = JSON.parse(readExchangeFile(fs, schedule, 1024).text);
    if (typeof plan.id === "string" && typeof plan.generation === "string" &&
        Array.isArray(plan.alarms) && plan.alarms.length <= 8 &&
        plan.alarms.every(a => Number.isSafeInteger(a.id) && a.id > 0 && Number.isSafeInteger(a.at))) return plan;
  } catch { /* No active schedule. */ }
  return null;
}

export function saveSchedule(plan) {
  return writeExchangeFile(fs, schedule, JSON.stringify(plan), 1024);
}

export function clearSchedule() {
  for (const path of [schedule, last]) {
    try { rmSync({ path }); } catch { /* Each wake also checks the actual execution. */ }
  }
}

export function deliverCue(item, event, now, source) {
  if (!event || now < event.at || now - event.at >= (event.cue === "approaching" ? 1000 : phaseWindowMs)) return false;
  const key = trainingHash([cueGeneration(item), event.at, event.cue]);
  if (readExchangeFile(fs, last, 64).text === key) return false;
  if (!trainingPulse(event.cue)) return false;
  const recorded = writeExchangeFile(fs, last, key, 64);
  console.log("FORREF_TRAIN_ALERT source=" + source + " cue=" + event.cue +
    " lateMs=" + (now - event.at) + " recorded=" + recorded);
  return true;
}
