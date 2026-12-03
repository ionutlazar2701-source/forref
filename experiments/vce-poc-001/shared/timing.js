export function summarizeDelays(delays) {
  const values = Array.isArray(delays) ? delays : []
  if (values.length === 0) {
    return { count: 0, min: null, max: null, sum: 0, mean: null }
  }
  let min = values[0]
  let max = values[0]
  let sum = 0
  for (let index = 0; index < values.length; index += 1) {
    const value = values[index]
    sum += value
    if (value < min) min = value
    if (value > max) max = value
  }
  return { count: values.length, min, max, sum, mean: sum / values.length }
}

export function measureSchedule(schedule, now, count, done) {
  const delays = []
  const started = now()
  let seen = 0

  function step() {
    if (seen >= count) {
      done({
        elapsedMs: now() - started,
        delays,
        summary: summarizeDelays(delays),
      })
      return
    }
    seen += 1
    const asked = now()
    schedule(() => {
      delays.push(now() - asked)
      step()
    }, 0)
  }

  step()
}
