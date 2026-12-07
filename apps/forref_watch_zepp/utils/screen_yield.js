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
