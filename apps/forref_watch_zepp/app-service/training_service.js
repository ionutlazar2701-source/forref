import { createSysTimer, stopTimer } from "@zos/timer";
import { exit } from "@zos/app-service";
import { Time } from "@zos/sensor";
import { createCueWorker } from "../utils/training_cue_worker";
import { clearSchedule } from "../utils/training_cue_store";

const time = new Time();
let worker;
AppService({
  onInit() {
    worker = createCueWorker({ createSysTimer, stopTimer, exit });
    try {
      time.onPhoneTimeSetting(() => {
        clearSchedule();
        worker.finish();
      });
    } catch { /* The persisted clock gate still applies. */ }
    worker.run();
  },
  onDestroy() { worker?.close(); },
});
