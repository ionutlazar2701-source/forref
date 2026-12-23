// Starts the watch heart-rate and GPS sensors for one training session.
// Readings stay in memory until the training page stores them. Nothing here is logged.

export function createTrainingSensors(sdk) {
  let geo = null;
  let hr = null;
  let started = false;

  let callback;
  function start(onPulse) {
    if (started) return;
    started = true;
    try {
      const blocked = sdk && sdk.checkSensor && sdk.Geolocation && sdk.checkSensor(sdk.Geolocation) === false;
      if (!blocked && sdk && sdk.Geolocation) {
        const next = new sdk.Geolocation();
        if (!(next.getEnabled && next.getEnabled() === false)) {
          if (next.start) next.start();
          geo = next;
        }
      }
    } catch (err) {
      geo = null;
    }
    try {
      const blocked = sdk && sdk.checkSensor && sdk.HeartRate && sdk.checkSensor(sdk.HeartRate) === false;
      if (!blocked && sdk && sdk.HeartRate) {
        const next = new sdk.HeartRate();
        if (next.start) next.start();
        hr = next;
        if (onPulse && next.onCurrentChange && next.offCurrentChange) {
          callback = () => {
            if (hr !== next) return;
            try { onPulse(next.getCurrent()); } catch { /* Polling remains available. */ }
          };
          try { next.onCurrentChange(callback); } catch { callback = null; }
        }
      }
    } catch (err) {
      hr = null;
    }
  }

  function sample() {
    let bpm = null;
    let fix = null;
    try {
      if (hr && hr.getCurrent) bpm = hr.getCurrent();
    } catch (err) {
      bpm = null;
    }
    try {
      if (geo && geo.getStatus && geo.getStatus() === "A") {
        fix = { lat: geo.getLatitude(), lon: geo.getLongitude() };
      }
    } catch (err) {
      fix = null;
    }
    return { bpm: bpm, fix: fix };
  }

  function stop() {
    try { if (callback && hr) hr.offCurrentChange(callback); } catch { /* Retired sensor. */ }
    callback = null;
    try {
      if (geo && geo.stop) geo.stop();
    } catch (err) {
      geo = null;
    }
    try {
      if (hr && hr.stop) hr.stop();
    } catch (err) {
      hr = null;
    }
    geo = null;
    hr = null;
    started = false;
  }

  return { start: start, sample: sample, stop: stop };
}
