import * as sensor from "@zos/sensor";

const patterns = {
  start: [400],
  approaching: [100],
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
export function trainingPulse(cue) {
  if (!patterns[cue]) return;
  try {
    try { device?.stop(); } catch { /* A retired motor must not block the next cue. */ }
    device = new sensor.Vibrator();
    let type;
    try { type = device.getType?.(); } catch { /* Fall back to the built-in scene. */ }
    if (Number.isInteger(type?.CONTINUOUS) && Number.isInteger(type?.PAUSE)) {
      const sequence = [];
      for (const duration of patterns[cue]) {
        if (sequence.length) sequence.push({ type: type.PAUSE, duration: 120 });
        sequence.push({ type: type.CONTINUOUS, duration });
      }
      try {
        device.start(sequence);
        return true;
      } catch {
        try { device.stop(); } catch { /* Retry with the built-in scene. */ }
      }
    }
    const scene = patterns[cue].length > 1 ? sensor.VIBRATOR_SCENE_NOTIFICATION :
      patterns[cue][0] >= 400 ? sensor.VIBRATOR_SCENE_DURATION : sensor.VIBRATOR_SCENE_SHORT_LIGHT;
    if (Number.isInteger(scene)) {
      device.start({ mode: scene });
      return true;
    }
  } catch {
    // Training timing and storage never depend on vibration.
  }
  return false;
}
