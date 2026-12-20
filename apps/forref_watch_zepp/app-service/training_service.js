import { createSysTimer, stopTimer } from "@zos/timer";
import { exit } from "@zos/app-service";
import { Time } from "@zos/sensor";
import { createCueWorker } from "../utils/training_cue_worker";
import { clearSchedule } from "../utils/training_cue_store";
import { stopCountdown } from "../utils/training_haptic";

let time;
let worker;
AppService({
  onInit(param) {
    worker = createCueWorker({ createSysTimer, stopTimer, exit });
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
  onDestroy() { worker?.close(); stopCountdown(); },
});
