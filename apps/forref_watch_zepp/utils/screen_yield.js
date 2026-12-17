import { createTimer, stopTimer } from "@zos/timer";

/**
 * Runs [work] after the current page build can paint.
 * The device timer yields. A missing timer runs [work] on this turn.
 */
export function afterPaint(work) {
  let finished = false;
  let id = 0;
  const run = () => {
    if (finished) return;
    finished = true;
    if (id) stopTimer(id);
    work();
  };
  try {
    id = createTimer(1, 1000, run);
  } catch (err) {
    id = 0;
  }
  if (!id && !finished) work();
}

// Yield between bounded groups of independent reads. Cancellation invalidates
// the whole view, never just the remaining steps. With no native timer, drain
// iteratively so a long journal cannot overflow the call stack.
export function readInSlices(iterator, current, publish) {
  function run() {
    let resumed = true;
    while (current()) {
      const start = Date.now();
      let count = 0;
      do {
        const part = iterator.next(resumed);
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
