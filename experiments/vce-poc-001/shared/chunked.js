// Yields between steps so an independent elapsed reference can tick.
export function runChunked(steps, schedule, hooks) {
  const wallStart = hooks.now()
  const refBefore = hooks.reference.elapsed()
  const ticksBefore = hooks.reference.ticks()
  let index = 0

  function finish(error) {
    hooks.done({
      error: error || null,
      wallMs: hooks.now() - wallStart,
      refBefore,
      refAfter: hooks.reference.elapsed(),
      ticksBefore,
      ticksAfter: hooks.reference.ticks(),
      refAdvanced: hooks.reference.ticks() > ticksBefore,
    })
  }

  function next() {
    if (index >= steps.length) {
      finish(null)
      return
    }
    try {
      steps[index]()
    } catch (err) {
      finish(err)
      return
    }
    index += 1
    schedule(next, 0)
  }

  next()
}
