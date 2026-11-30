import assert from 'node:assert/strict'
import test from 'node:test'
import {
  ProbeMode,
  interpretKey,
  nextProbeMode,
} from '../shared/button-probe.js'
import { createSimulatedClock, syncSimulatedClock } from '../shared/clock.js'

const events = {
  KEY_EVENT_CLICK: 1,
  KEY_EVENT_LONG_PRESS: 2,
  KEY_EVENT_PRESS: 3,
  KEY_EVENT_RELEASE: 4,
}

test('log-only mode records no recording action and does not swallow the key', () => {
  const decision = interpretKey(ProbeMode.LOG_ONLY, events.KEY_EVENT_PRESS, events)
  assert.equal(decision.action, 'none')
  assert.equal(decision.preventDefault, false)
})

test('long-press mode toggles only on the long-press constant', () => {
  const press = interpretKey(ProbeMode.LONG_PRESS_TOGGLE, events.KEY_EVENT_PRESS, events)
  const hold = interpretKey(ProbeMode.LONG_PRESS_TOGGLE, events.KEY_EVENT_LONG_PRESS, events)
  assert.equal(press.action, 'none')
  assert.equal(hold.action, 'toggle')
  assert.equal(hold.preventDefault, true)
})

test('press-release mode is an explicit unverified mapping', () => {
  const down = interpretKey(ProbeMode.PRESS_RELEASE_ATTEMPT, events.KEY_EVENT_PRESS, events)
  const up = interpretKey(ProbeMode.PRESS_RELEASE_ATTEMPT, events.KEY_EVENT_RELEASE, events)
  const click = interpretKey(ProbeMode.PRESS_RELEASE_ATTEMPT, events.KEY_EVENT_CLICK, events)
  assert.equal(down.action, 'start')
  assert.equal(up.action, 'stop')
  assert.equal(click.action, 'none')
  assert.equal(click.preventDefault, false)
})

test('probe modes cycle back to log-only', () => {
  let mode = ProbeMode.LOG_ONLY
  mode = nextProbeMode(mode)
  assert.equal(mode, ProbeMode.LONG_PRESS_TOGGLE)
  mode = nextProbeMode(mode)
  assert.equal(mode, ProbeMode.PRESS_RELEASE_ATTEMPT)
  mode = nextProbeMode(mode)
  assert.equal(mode, ProbeMode.LOG_ONLY)
})

test('record starts the simulated clock and stop freezes the value', () => {
  const clock = createSimulatedClock()
  syncSimulatedClock(clock, 'IDLE')
  clock.addTick(1000)
  assert.equal(clock.elapsed(), 0)
  syncSimulatedClock(clock, 'ARMING')
  clock.addTick(1000)
  syncSimulatedClock(clock, 'RECORDING')
  clock.addTick(1000)
  assert.equal(clock.elapsed(), 2000)
  syncSimulatedClock(clock, 'STOPPING')
  clock.addTick(5000)
  assert.equal(clock.elapsed(), 2000)
  assert.equal(clock.isRunning(), false)
  syncSimulatedClock(clock, 'ARMING')
  assert.equal(clock.elapsed(), 0)
  assert.equal(clock.isRunning(), true)
})

test('a failed phase does not start the simulated clock', () => {
  const clock = createSimulatedClock()
  syncSimulatedClock(clock, 'FAILED')
  clock.addTick(1000)
  assert.equal(clock.elapsed(), 0)
  assert.equal(clock.isRunning(), false)
})

test('the simulated clock advances only while it is running', () => {
  const clock = createSimulatedClock()
  clock.addTick(1000)
  assert.equal(clock.elapsed(), 0)
  clock.start()
  clock.addTick(1000)
  clock.addTick(1000)
  clock.stop()
  clock.addTick(5000)
  assert.equal(clock.elapsed(), 2000)
  assert.equal(clock.isRunning(), false)
})
