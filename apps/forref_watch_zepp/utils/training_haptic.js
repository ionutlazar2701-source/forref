import * as sensor from "@zos/sensor";

const patterns = {
  start: [400],
  approaching: [100],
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
    device?.stop();
    device = new sensor.Vibrator();
    const type = device.getType?.();
    if (Number.isInteger(type?.CONTINUOUS) && Number.isInteger(type?.PAUSE)) {
      const sequence = [];
      for (const duration of patterns[cue]) {
        if (sequence.length) sequence.push({ type: type.PAUSE, duration: 120 });
        sequence.push({ type: type.CONTINUOUS, duration });
      }
      try {
        device.start(sequence);
        return;
      } catch {
        device.stop();
      }
    }
    const scene = patterns[cue].length > 1 ? sensor.VIBRATOR_SCENE_NOTIFICATION :
      patterns[cue][0] >= 400 ? sensor.VIBRATOR_SCENE_DURATION : sensor.VIBRATOR_SCENE_SHORT_LIGHT;
    if (Number.isInteger(scene)) {
      device.setMode(scene);
      device.start();
    }
  } catch {
    // Training timing and storage never depend on vibration.
  }
}
