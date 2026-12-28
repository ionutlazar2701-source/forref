import { readFileSync, statSync, writeFileSync } from "@zos/fs";
import { getDeviceInfo } from "@zos/device";
import { deviceLabel } from "./physical_series.js";
import { createMatchActivity } from "./match_activity.js";
import { Geolocation, HeartRate } from "@zos/sensor";
import { createTimer, stopTimer } from "@zos/timer";
import { createMatchTelemetry, installMatchTelemetry, releaseMatchTelemetry } from "./telemetry.js";
import { createTelemetryHost } from "./telemetry_host.js";
import { deviceTelemetryStore } from "./telemetry_store.js";

let origin = 0;

function elapsed() {
  if (!origin) {
    origin = Date.now();
  }
  return Date.now() - origin;
}

// createTimer is the scheduler that fired on the Bip 6 simulator.
// Delay 1 keeps SDK startup off the kick-off turn that paints the clock.
function deferOnce(fn) {
  const id = createTimer(1, 1000, function () {
    stopTimer(id);
    fn();
  });
  return id;
}

export function attachMatchTelemetry(epoch) {
  let model = "";
  try { model = deviceLabel(getDeviceInfo()); } catch { /* Optional metadata. */ }
  const engine = createMatchTelemetry({ epoch: epoch || "", store: deviceTelemetryStore(),
    activity: createMatchActivity({ readFileSync, statSync, writeFileSync }, Date.now, model, elapsedMs => origin + elapsedMs) });
  const host = createTelemetryHost(
    { Geolocation: Geolocation, HeartRate: HeartRate },
    engine,
    { elapsed: elapsed },
    {
      set: function (fn, ms) {
        const id = createTimer(ms, ms, function () {
          stopTimer(id);
          fn();
        });
        return id;
      },
      clear: function (id) {
        stopTimer(id);
      },
      defer: deferOnce,
    }
  );
  installMatchTelemetry(host);
  globalThis.__FORREF_TELEMETRY_RELEASE = releaseMatchTelemetry;
  console.log("FORREF_TEL attach=1 saved=0");
}

export { releaseMatchTelemetry };
