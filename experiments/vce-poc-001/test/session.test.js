import assert from 'node:assert/strict'
import test from 'node:test'
import { classifyEncodedAudio } from '../shared/audio-probe.js'
import { Phase, createCaptureSession } from '../shared/session.js'
import { toHex } from '../shared/labels.js'
import { createScheduler, encodeFrames } from './helpers.js'

const packet = new Uint8Array([0xaa, 0xbb, 0xcc, 0xdd])

test('saved is acknowledged only after a non-empty readable file', () => {
  const harness = createHarness()
  harness.session.requestStart()
  assert.equal(harness.session.snapshot().phase, Phase.ARMING)
  assert.equal(harness.session.snapshot().savedAcknowledged, false)

  harness.session.onPlatformStart(true)
  assert.equal(harness.session.snapshot().phase, Phase.RECORDING)
  assert.equal(harness.session.snapshot().savedAcknowledged, false)

  harness.session.requestStop('screen')
  harness.file = encodeFrames([{ packet, timestamp: 1 }])
  harness.session.onPlatformStop()

  const snap = harness.session.snapshot()
  assert.equal(snap.phase, Phase.SAVED)
  assert.equal(snap.savedAcknowledged, true)
  assert.equal(snap.size, harness.file.length)
  assert.equal(snap.bytesRead, harness.file.length)
  assert.equal(snap.container.container, 'zepp-framed')
  assert.equal(snap.container.pcm, 'not-decoded')
  assert.equal(snap.headerHex, toHex(harness.file))
})

test('a stop callback does not acknowledge an empty file', () => {
  const harness = createHarness()
  harness.session.requestStart()
  harness.session.onPlatformStart(true)
  harness.session.requestStop('screen')
  harness.session.onPlatformStop()
  assert.equal(harness.scheduler.size, 1)
  harness.scheduler.flush()
  harness.scheduler.flush()
  const snap = harness.session.snapshot()
  assert.equal(snap.phase, Phase.FAILED)
  assert.equal(snap.savedAcknowledged, false)
  assert.equal(snap.error, 'file-missing-or-empty')
})

test('an unreadable file is not saved', () => {
  const harness = createHarness()
  harness.file = encodeFrames([{ packet, timestamp: 4 }])
  harness.readable = false
  harness.session.requestStart()
  harness.session.onPlatformStart(true)
  harness.session.requestStop('screen')
  harness.session.onPlatformStop()
  harness.scheduler.flush()
  harness.scheduler.flush()
  assert.equal(harness.session.snapshot().phase, Phase.FAILED)
  assert.equal(harness.session.snapshot().error, 'file-unreadable')
  assert.equal(harness.session.snapshot().savedAcknowledged, false)
})

test('a start result other than true is a failure and does not inspect the file', () => {
  let inspected = 0
  const harness = createHarness()
  harness.session = createCaptureSession({
    ...harness.options,
    inspect() {
      inspected += 1
      return { bytesRead: 0, headerHex: '', classification: null }
    },
  })
  harness.session.requestStart()
  harness.session.onPlatformStart(undefined)
  assert.equal(harness.session.snapshot().phase, Phase.FAILED)
  assert.equal(harness.session.snapshot().error, 'start-not-confirmed')
  assert.equal(harness.session.snapshot().savedAcknowledged, false)
  assert.equal(inspected, 0)
})

test('a missing start callback fails closed on the start timeout', () => {
  const harness = createHarness()
  harness.session.requestStart()
  harness.scheduler.flush(1)
  assert.equal(harness.session.snapshot().phase, Phase.FAILED)
  assert.equal(harness.session.snapshot().error, 'start-timeout')
  assert.equal(harness.session.snapshot().savedAcknowledged, false)
})

test('the duration cap requests stop and still waits for the file', () => {
  const harness = createHarness()
  harness.file = encodeFrames([{ packet, timestamp: 9 }])
  harness.session.requestStart()
  harness.session.onPlatformStart(true)
  harness.clock = 70000
  harness.scheduler.flush(1)
  assert.equal(harness.session.snapshot().phase, Phase.STOPPING)
  harness.session.onPlatformStop()
  assert.equal(harness.session.snapshot().phase, Phase.SAVED)
  assert.ok(harness.session.snapshot().recordElapsedMs >= 60000)
})

test('destroy does not acknowledge save; a later launch can', () => {
  let stored = null
  const harness = createHarness()
  harness.session = createCaptureSession({
    ...harness.options,
    persistStatus(snap) {
      stored = snap
    },
  })
  harness.session.requestStart()
  harness.session.onPlatformStart(true)
  harness.session.destroy()
  assert.equal(harness.session.snapshot().savedAcknowledged, false)
  assert.equal(harness.session.snapshot().error, 'page-destroyed')

  harness.file = encodeFrames([{ packet, timestamp: 3 }])
  const resumed = createCaptureSession({
    ...harness.options,
    loadStatus: () => stored,
  })
  assert.equal(resumed.snapshot().phase, Phase.SAVED)
  assert.equal(resumed.snapshot().savedAcknowledged, true)
  assert.equal(resumed.snapshot().container.pcm, 'not-decoded')
})

test('resume does not trust a saved flag when the file is gone', () => {
  const harness = createHarness()
  const resumed = createCaptureSession({
    ...harness.options,
    loadStatus: () => ({ path: 'data://vce-rec-1.opus', attempt: 1, phase: 'SAVED', size: 99 }),
  })
  harness.scheduler.flush()
  harness.scheduler.flush()
  assert.equal(resumed.snapshot().phase, Phase.FAILED)
  assert.equal(resumed.snapshot().savedAcknowledged, false)
})

test('a held file refuses a new recording and keeps the previous path', () => {
  const harness = createHarness()
  harness.session.requestStart()
  harness.session.onPlatformStart(true)
  harness.session.requestStop('screen')
  harness.file = encodeFrames([{ packet, timestamp: 1 }])
  harness.session.onPlatformStop()
  const saved = harness.session.snapshot()
  harness.options.fileHeld = () => true
  const refused = harness.session.requestStart()
  const after = harness.session.snapshot()
  assert.equal(refused.accepted, false)
  assert.equal(refused.reason, 'file-held')
  assert.equal(after.phase, Phase.SAVED)
  assert.equal(after.attempt, saved.attempt)
  assert.equal(after.path, saved.path)
  assert.equal(harness.armed.length, 1)
})

function createHarness() {
  const scheduler = createScheduler()
  const state = {
    scheduler,
    file: null,
    readable: true,
    clock: 1000,
    armed: [],
    stopped: 0,
  }
  state.options = {
    now: () => state.clock,
    schedule: scheduler.schedule,
    cancel: scheduler.cancel,
    armRecorder(path) {
      state.armed.push(path)
    },
    stopRecorder() {
      state.stopped += 1
    },
    statFile(path) {
      if (!state.file || state.file.length === 0) {
        return [
          { path, exists: false, size: 0 },
          { path: path.replace(/^data:\/\//, ''), exists: false, size: 0 },
        ]
      }
      return [
        { path, exists: false, size: 0 },
        { path: path.replace(/^data:\/\//, ''), exists: true, size: state.file.length },
      ]
    },
    inspect(_path, size) {
      if (!state.readable) return { bytesRead: 0, headerHex: '', classification: null }
      const bytes = state.file.subarray(0, size)
      return {
        bytesRead: bytes.length,
        headerHex: toHex(bytes),
        classification: classifyEncodedAudio(bytes),
      }
    },
  }
  state.session = createCaptureSession(state.options)
  return state
}
