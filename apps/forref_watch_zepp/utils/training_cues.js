// The same absolute deadlines drive the foreground, the OS timer and the
// alarm fallback. These projections never advance or complete an execution.
export function phaseCue(role) {
  return ["work", "recovery", "cooldown", "warmup"].includes(role) ? role : "work";
}

export function cueGeneration(item) {
  return [item.executionId, item.startedAtUtc, item.pauses.length,
    item.pauses[item.pauses.length - 1]?.resumedAtUtc ?? 0, item.confirms.length].join("/");
}

// Alarms are rounded UP to whole UTC seconds. Allow a short dispatch
// margin for the service launch, but never play a chain of missed cues.
export const phaseWindowMs = 1750;

// Leave the first instant of a short step for the phase signal.
export function countdownLead(durationMs) {
  return Math.min(3, Math.ceil(durationMs / 1000) - 1);
}

export function cueAt(item, view, now) {
  if (!view.ok || view.paused || item.end) return null;
  if (view.finished) return { at: view.finishedAtUtc, cue: "complete" };
  const previous = item.steps[view.stepIndex - 1];
  // Resuming in the first second is not another change of stage.
  const resume = item.pauses[item.pauses.length - 1]?.resumedAtUtc;
  const at = now - view.elapsedMs;
  if (previous?.durationMs != null && view.elapsedMs < phaseWindowMs &&
      (view.elapsedMs < 1000 || view.remainingMs == null || view.remainingMs > 3000) && (resume == null || at > resume)) {
    return { at, cue: phaseCue(view.step.role) };
  }
  if (view.remainingMs == null) return null;
  const seconds = Math.ceil(view.remainingMs / 1000);
  if (seconds < 1 || seconds > countdownLead(view.step.durationMs)) return null;
  const warning = now + view.remainingMs - seconds * 1000;
  if (resume != null && warning <= resume) return null;
  return { at: warning, cue: "approaching", seconds, end: now + view.remainingMs };
}

export function nextCheck(view, now) {
  if (!view.ok || view.paused || view.finished || view.remainingMs == null) return null;
  const end = now + view.remainingMs;
  // Preflight five seconds before the change, then use absolute deadlines
  // so handler latency does not accumulate from one cue to the next.
  for (const lead of [5000, 3000, 2000, 1000, 0]) {
    if (end - lead > now) return end - lead;
  }
  return null;
}

// A small rolling reserve of native alarms covers a killed service or a
// missed system timer. Never predict a deadline beyond a manual step.
export function backupDeadlines(item, view, now) {
  const deadlines = [];
  if (!view.ok || view.finished || view.paused || view.remainingMs == null) return deadlines;
  const countdowns = [];
  let end = now + view.remainingMs;
  for (let i = view.stepIndex; i < item.steps.length && deadlines.length < 8; i++) {
    deadlines.push(end);
    const lead = countdownLead(item.steps[i].durationMs);
    if (lead > 0 && end - lead * 1000 > now) countdowns.push(end - lead * 1000);
    const duration = item.steps[i + 1]?.durationMs;
    if (duration == null) break;
    end += duration;
  }
  // Reserve boundaries first on devices with a small alarm quota.
  return deadlines.concat(countdowns);
}
