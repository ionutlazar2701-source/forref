import { createTimer, stopTimer } from "@zos/timer";

/**
 * Runs [work] after the current page build can paint.
 * Prefer the foreground timer and fall back to the page timeout API.
 */
export function afterPaint(work, delay = 1) {
  let finished = false;
  let id = 0;
  const run = () => {
    if (finished) return;
    finished = true;
    if (id) { try { stopTimer(id); } catch { /* Single-use guard above. */ } }
    work();
  };
  try {
    id = createTimer(delay, 1000, run);
  } catch (err) {
    if (finished) throw err;
  }
  if (id || finished) return;
  try {
    setTimeout(run, delay);
  } catch (err) {
    if (finished) throw err;
    run();
  }
}

// Yield between bounded groups of independent reads. Cancellation invalidates
// the whole view, never just the remaining steps. With no native timer, drain
// iteratively so a long journal cannot overflow the call stack.
export function readInSlices(iterator, current, publish, failed) {
  function run() {
    let resumed = true;
    while (current()) {
      const start = Date.now();
      let count = 0;
      do {
        let part;
        try { part = iterator.next(resumed); }
        catch (error) {
          if (!failed) throw error;
          if (current()) failed(error);
          return;
        }
        resumed = false;
        if (part.done) {
          if (current()) publish(part.value);
          return;
        }
      } while (++count < 8 && Date.now() - start < 8);
      let synchronous = true;
      let repeat = false;
      afterPaint(() => {
        if (synchronous) repeat = true;
        else run();
      });
      synchronous = false;
      if (!repeat) return;
    }
  }
  run();
}
