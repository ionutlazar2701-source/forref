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

// Elapsed time comes from the caller's clock. Callback delay is the gap minus the
// interval the caller asked for. A late callback does not add a fixed 1000 ms.
export function createWallReference(now) {
  const origin = now()
  let previous = origin
  let lastDelay = 0
  let maxDelay = 0
  let callbacks = 0
  return {
    elapsed(at) {
      return at - origin
    },
    noteInterval(at, expectedMs) {
      callbacks += 1
      const gap = at - previous
      lastDelay = gap - expectedMs
      if (lastDelay > maxDelay) maxDelay = lastDelay
      previous = at
    },
    lastDelay() {
      return lastDelay
    },
    maxDelay() {
      return maxDelay
    },
    callbacks() {
      return callbacks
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
