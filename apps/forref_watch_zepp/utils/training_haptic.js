import { Vibrator, VIBRATOR_SCENE_SHORT_LIGHT, VIBRATOR_SCENE_SHORT_STRONG } from "@zos/sensor";

export function trainingPulse(role) {
  try {
    const vibrator = new Vibrator();
    if (typeof vibrator.setMode === "function") {
      vibrator.setMode(role === "work" ? VIBRATOR_SCENE_SHORT_STRONG : VIBRATOR_SCENE_SHORT_LIGHT);
    }
    if (typeof vibrator.start === "function") vibrator.start();
  } catch (err) {
    console.log("FORREF_TRAIN haptic=unavailable");
  }
}
