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
    reset() {
      elapsed = 0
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

export function syncSimulatedClock(clock, phase) {
  const live = phase === 'ARMING' || phase === 'RECORDING'
  if (live) {
    if (!clock.isRunning()) {
      clock.reset()
      clock.start()
    }
    return
  }
  if (clock.isRunning()) clock.stop()
}
