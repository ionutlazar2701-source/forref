import {
  Vibrator, VIBRATOR_SCENE_NOTIFICATION, VIBRATOR_SCENE_DURATION, VIBRATOR_SCENE_SHORT_STRONG,
} from "@zos/sensor";

const patterns = {
  start: [400],
  warmup: [250, 250],
  work: [250, 250],
  recovery: [500],
  cooldown: [150, 150],
  pause: [150],
  resume: [150, 150],
  complete: [300, 300, 300],
  stop: [600],
  syncSucceeded: [200],
  syncFailed: [400, 400],
};

let device;
let counting = false;

export function stopCountdown() {
  if (!counting) return;
  counting = false;
  try { device.stop(); } catch { /* The OS may already have retired it. */ }
}

// Native start() normally returns void. Some firmware explicitly refuses
// custom actions. In that case use one finite scene, never a looping alarm.
function play(durations, gaps, scene) {
  try {
    try { device?.stop(); } catch { /* A retired motor must not block the next cue. */ }
    counting = false;
    device = new Vibrator();
    try {
      const type = device.getType?.();
      if (Number.isInteger(type?.CONTINUOUS) && Number.isInteger(type?.PAUSE)) {
        const sequence = [];
        for (let i = 0; i < durations.length; i++) {
          if (i) sequence.push({ type: type.PAUSE, duration: gaps ? gaps[i - 1] : 120 });
          sequence.push({ type: type.CONTINUOUS, duration: durations[i] });
        }
        if (device.start(sequence) !== false) return durations.length;
      }
    } catch { /* Use the built-in motor mode below. */ }
    if (Number.isInteger(scene)) {
      try {
        // Same preset path used by Live Match.
        device.setMode(scene);
        if (device.start() !== false) return 1;
      } catch { /* Some builds only accept the options argument. */ }
      if (device.start({ mode: scene }) !== false) return 1;
    }
  } catch { /* Timing and recording are independent of motor availability. */ }
  console.log("FORREF_TRAIN_ALERT motor=unavailable");
  return 0;
}

// Send the remaining taps as ONE finite motor sequence. Correct for a late
// first callback without compressing two pulses into one or replaying old taps.
export function trainingCountdown(seconds, lateMs) {
  const pulses = [], gaps = [];
  let elapsed = 0;
  for (let i = 0; i < seconds; i++) {
    if (i) {
      const gap = Math.max(120, i * 1000 - lateMs - elapsed);
      gaps.push(gap);
      elapsed += gap;
    }
    pulses.push(250);
    elapsed += 250;
  }
  const sent = play(pulses, gaps, VIBRATOR_SCENE_DURATION);
  counting = sent > 1;
  return sent;
}

export function trainingPulse(cue) {
  const pattern = patterns[cue];
  if (!pattern) return false;
  const scene = pattern.length > 1 ? VIBRATOR_SCENE_NOTIFICATION :
    pattern[0] >= 400 ? VIBRATOR_SCENE_DURATION : VIBRATOR_SCENE_SHORT_STRONG;
  return play(pattern, null, scene) > 0;
}
