import * as sensor from "@zos/sensor";

// These bounded scenes stop independently of page and JS timers.
const scenes = {
  recorded: sensor.VIBRATOR_SCENE_SHORT_STRONG,
  interval: sensor.VIBRATOR_SCENE_SHORT_STRONG,
  period: sensor.VIBRATOR_SCENE_NOTIFICATION,
  complete: sensor.VIBRATOR_SCENE_DURATION,
};

// Keep the native motor alive across the immediate transition back to play.
let motor;
export function activityPulse(cue) {
  const mode = scenes[cue];
  if (!Number.isInteger(mode)) return;
  try {
    motor = new sensor.Vibrator();
    try {
      motor.setMode(mode);
      if (motor.start() !== false) return;
    } catch { /* Some firmware only accepts start({ mode }). */ }
    if (motor.start({ mode }) === false) console.log("FORREF_HAPTIC rejected cue=" + cue);
  } catch {
    console.log("FORREF_HAPTIC unavailable cue=" + cue);
  }
}
