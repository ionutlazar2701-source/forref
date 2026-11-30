// Interval-tick clock. It is not Match Core temporal authority.
export function createSimulatedClock() {
  let running = false
  let elapsed = 0

  return {
    start() {
      running = true
    },
    stop() {
      running = false
    },
    addTick(milliseconds) {
      if (!running) return
      const step = Number(milliseconds)
      if (step > 0) elapsed += step
    },
    elapsed() {
      return elapsed
    },
    isRunning() {
      return running
    },
  }
}
