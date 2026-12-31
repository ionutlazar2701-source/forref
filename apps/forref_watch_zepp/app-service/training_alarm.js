// Single execution. No page launch, display changes, or background loop.
import { checkSleepingTraining } from "../utils/training_cue_worker";

AppService({
  onInit() { checkSleepingTraining("alarm"); },
});
