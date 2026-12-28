import { createSysTimer, stopTimer } from "@zos/timer";
import { exit } from "@zos/app-service";
import { backgroundGps } from "../utils/training_gps";
import { readSchedule } from "../utils/training_cue_store";
import { trainingExecution } from "../utils/training_store";
import { getSettings } from "@zos/display";
import { Time, Geolocation, HeartRate } from "@zos/sensor";
import { createCueWorker } from "../utils/training_cue_worker";
import { clearSchedule } from "../utils/training_cue_store";
import { stopCountdown } from "../utils/training_haptic";

let time;
let worker, stopGps;
AppService({
  onInit(param) {
    stopGps = backgroundGps({ Geolocation, HeartRate, readSchedule, trainingExecution, getSettings });
    worker = createCueWorker({ createSysTimer, stopTimer, keepManual: true, exit: () => { stopGps(); exit(); } });
    try {
      time = new Time();
      time.onPhoneTimeSetting(() => {
        stopCountdown();
        clearSchedule();
        worker.finish();
      });
    } catch { /* The persisted clock gate still applies. */ }
    worker.start(param);
  },
  onDestroy() {
    // Zepp preview QJSC rejects adjacent optional calls in this cleanup.
    if (worker) worker.close();
    if (stopGps) stopGps();
    stopCountdown();
  },
});
