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

// Page-lifetime reference. It is not stopped or reset by recording or analysis.
export function createElapsedReference() {
  let elapsed = 0
  let ticks = 0
  return {
    addTick(milliseconds) {
      const step = Number(milliseconds)
      if (!(step > 0)) return
      elapsed += step
      ticks += 1
    },
    elapsed() {
      return elapsed
    },
    ticks() {
      return ticks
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
