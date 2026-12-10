import * as sensor from "@zos/sensor";

// These bounded scenes stop independently of page and JS timers.
const scenes = {
  recorded: sensor.VIBRATOR_SCENE_SHORT_LIGHT,
  interval: sensor.VIBRATOR_SCENE_SHORT_STRONG,
  period: sensor.VIBRATOR_SCENE_NOTIFICATION,
  complete: sensor.VIBRATOR_SCENE_DURATION,
};

export function activityPulse(cue) {
  const mode = scenes[cue];
  if (!Number.isInteger(mode)) return;
  try {
    const vibrator = new sensor.Vibrator();
    vibrator.setMode(mode);
    vibrator.start();
  } catch {
    console.log("FORREF_HAPTIC unavailable cue=" + cue);
  }
}
