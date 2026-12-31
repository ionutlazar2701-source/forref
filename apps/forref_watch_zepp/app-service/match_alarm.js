import { checkMatchAlerts } from "../utils/match_alerts";

AppService({
  onInit() { checkMatchAlerts(Date.now()); },
});
