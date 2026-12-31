import { pauseDropWristScreenOff, resetDropWristScreenOff, resetPageBrightTime, setPageBrightTime } from "@zos/display";
import { onWristMotion, WRIST_MOTION_LIFT } from "@zos/interaction";

// Bound both overrides even if the page dies without a teardown callback.
// Only the foreground Train refresh can renew them. Never change device brightness.
const HOLD_MS = 60000;
const IDLE_MS = 5000;

export function createTrainingDisplay() {
  let active = false;
  let pageHeld = false;
  let wristHeld = false;
  let renewedAt, lastActivity, phase, listener;
  let dimmed = false;
  let ink;

  function setDim(value) {
    if (dimmed === value) return;
    dimmed = value;
    if (ink) ink.tint(value);
  }

  function wake() {
    if (!active) return;
    lastActivity = Date.now();
    setDim(false);
  }

  function renew(now) {
    renewedAt = now;
    let page = false, wrist = false;
    try { page = setPageBrightTime({ brightTime: HOLD_MS }) === 0; } catch { /* OS timeout remains available. */ }
    try { wrist = pauseDropWristScreenOff({ duration: HOLD_MS }) === 0; } catch { /* Optional on older firmware. */ }
    if (!active || page !== pageHeld || wrist !== wristHeld) {
      console.log("FORREF_TRAIN display page=" + page + " wrist=" + wrist);
    }
    pageHeld = pageHeld || page;
    wristHeld = wristHeld || wrist;
  }

  function stop() {
    if (!active) return;
    active = false;
    setDim(false);
    if (wristHeld) {
      try { resetDropWristScreenOff(); } catch { /* Bounded by HOLD_MS. */ }
    }
    if (pageHeld) {
      try { resetPageBrightTime(); } catch { /* Also reset on page destruction. */ }
    }
    pageHeld = wristHeld = false;
  }

  function hide() {
    // Zepp exposes onWristMotion without a matching offWristMotion.
    listener = null;
    ink = null;
    stop();
  }

  function update(view, reviewing) {
    if (!view || view.status !== "running") return stop();
    const now = Date.now();
    if (!active || now < renewedAt || now - renewedAt >= HOLD_MS / 2) renew(now);
    if (!active || phase !== view.step.key || now < lastActivity || reviewing ||
        (view.remainingMs != null && view.remainingMs <= 3000)) lastActivity = now;
    phase = view.step.key;
    active = true;
    if (!listener) {
      const current = event => {
        if (listener === current && event?.type === 3 && event.motion === WRIST_MOTION_LIFT) wake();
      };
      listener = current;
      try { onWristMotion({ callback: current }); }
      catch { console.log("FORREF_TRAIN display lift=unavailable"); }
    }
    setDim(now - lastActivity >= IDLE_MS);
  }

  function bind(next) {
    ink = next;
    if (ink && dimmed) ink.tint(true);
  }

  return { update, wake, stop, hide, bind };
}
