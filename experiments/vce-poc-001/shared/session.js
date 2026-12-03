import { assessPersistence } from './persistence.js'

export const Phase = Object.freeze({
  IDLE: 'IDLE',
  ARMING: 'ARMING',
  RECORDING: 'RECORDING',
  STOPPING: 'STOPPING',
  VERIFYING: 'VERIFYING',
  SAVED: 'SAVED',
  FAILED: 'FAILED',
})

export const LIMITS = Object.freeze({
  startTimeoutMs: 5000,
  stopTimeoutMs: 5000,
  verifyRetryMs: 250,
  verifyAttempts: 3,
  maxRecordMs: 60000,
})

const BUSY = new Set([Phase.ARMING, Phase.RECORDING, Phase.STOPPING, Phase.VERIFYING])

export function createCaptureSession(options) {
  const now = options.now
  const schedule = options.schedule
  const cancel = options.cancel
  let phase = Phase.IDLE
  let error = ''
  let path = ''
  let statPath = ''
  let size = 0
  let bytesRead = 0
  let headerHex = ''
  let container = null
  let attempt = 0
  let logs = []
  let recordStartedAt = 0
  let recordElapsedMs = 0
  let savedAcknowledged = false
  let attemptsEvidence = []
  const timers = { start: null, stop: null, verify: null, cap: null }
  const listeners = new Set()

  function log(line) {
    logs.push(String(line))
    if (logs.length > 8) logs.shift()
  }

  function liveRecordElapsed() {
    if (phase === Phase.RECORDING && recordStartedAt) {
      return Math.max(0, now() - recordStartedAt)
    }
    return recordElapsedMs
  }

  function snapshot() {
    return {
      phase,
      error,
      path,
      statPath,
      size,
      bytesRead,
      headerHex,
      container,
      attempt,
      logs: logs.slice(),
      recordElapsedMs: liveRecordElapsed(),
      savedAcknowledged,
      attemptsEvidence,
    }
  }

  function emit() {
    const current = snapshot()
    if (typeof options.persistStatus === 'function' && current.path) {
      try {
        options.persistStatus(current)
      } catch (err) {
        logs.push(`status-write-failed ${messageOf(err)}`)
        if (logs.length > 8) logs.shift()
      }
    }
    for (const listener of listeners) listener(snapshot())
  }

  function setPhase(next, reason) {
    phase = next
    savedAcknowledged = next === Phase.SAVED
    error = reason || ''
    log(reason ? `${next} ${reason}` : next)
    emit()
  }

  function clearTimer(name) {
    if (timers[name] != null) {
      cancel(timers[name])
      timers[name] = null
    }
  }

  function clearAllTimers() {
    for (const name of Object.keys(timers)) clearTimer(name)
  }

  function freezeElapsed() {
    if (recordStartedAt) recordElapsedMs = Math.max(0, now() - recordStartedAt)
  }

  function requestStart() {
    if (BUSY.has(phase)) {
      return { accepted: false, reason: 'busy', snapshot: snapshot() }
    }
    if (typeof options.fileHeld === 'function' && options.fileHeld() === true) {
      return { accepted: false, reason: 'file-held', snapshot: snapshot() }
    }
    if (typeof options.stopPlayback === 'function') {
      try {
        options.stopPlayback()
      } catch (err) {
        log(`playback-stop-failed ${messageOf(err)}`)
      }
    }
    attempt += 1
    path = `data://vce-rec-${attempt}.opus`
    statPath = ''
    size = 0
    bytesRead = 0
    headerHex = ''
    container = null
    attemptsEvidence = []
    error = ''
    recordStartedAt = 0
    recordElapsedMs = 0
    savedAcknowledged = false
    clearAllTimers()
    phase = Phase.ARMING
    log(`ARMING ${path}`)
    try {
      options.armRecorder(path)
    } catch (err) {
      phase = Phase.FAILED
      error = `arm-threw ${messageOf(err)}`
      savedAcknowledged = false
      log(error)
      emit()
      return { accepted: false, reason: error, snapshot: snapshot() }
    }
    timers.start = schedule(() => {
      timers.start = null
      if (phase === Phase.ARMING) setPhase(Phase.FAILED, 'start-timeout')
    }, LIMITS.startTimeoutMs)
    emit()
    return { accepted: true, path, snapshot: snapshot() }
  }

  function onPlatformStart(result) {
    if (phase !== Phase.ARMING) {
      log(`ignored-start phase=${phase} result=${result}`)
      return
    }
    clearTimer('start')
    if (result === true) {
      recordStartedAt = now()
      phase = Phase.RECORDING
      error = ''
      savedAcknowledged = false
      log('RECORDING')
      timers.cap = schedule(() => {
        timers.cap = null
        if (phase === Phase.RECORDING) requestStop('max-duration')
      }, LIMITS.maxRecordMs)
      emit()
      return
    }
    setPhase(Phase.FAILED, 'start-not-confirmed')
  }

  function requestStop(reason) {
    if (phase !== Phase.RECORDING && phase !== Phase.ARMING) {
      return { accepted: false, reason: 'not-recording', snapshot: snapshot() }
    }
    clearTimer('cap')
    clearTimer('start')
    if (phase === Phase.RECORDING) freezeElapsed()
    phase = Phase.STOPPING
    savedAcknowledged = false
    log(reason ? `STOPPING ${reason}` : 'STOPPING')
    emit()
    try {
      options.stopRecorder()
    } catch (err) {
      clearTimer('stop')
      setPhase(Phase.FAILED, `stop-threw ${messageOf(err)}`)
      return { accepted: false, reason: error, snapshot: snapshot() }
    }
    timers.stop = schedule(() => {
      timers.stop = null
      if (phase !== Phase.STOPPING) return
      log('stop-timeout-verify')
      beginVerify(0)
    }, LIMITS.stopTimeoutMs)
    return { accepted: true, snapshot: snapshot() }
  }

  function onPlatformStop() {
    if (phase === Phase.ARMING) {
      clearTimer('start')
      setPhase(Phase.FAILED, 'stopped-before-start')
      return
    }
    if (phase !== Phase.STOPPING && phase !== Phase.RECORDING) {
      log(`ignored-stop phase=${phase}`)
      return
    }
    clearTimer('stop')
    clearTimer('cap')
    if (phase === Phase.RECORDING) freezeElapsed()
    beginVerify(0)
  }

  function beginVerify(tryIndex) {
    clearTimer('verify')
    phase = Phase.VERIFYING
    savedAcknowledged = false
    if (tryIndex === 0) log('VERIFYING')
    emit()

    let assessment
    try {
      const statAttempts = options.statFile(path)
      const hit = (statAttempts || []).find((item) => item && item.exists === true && item.size > 0)
      let inspection = null
      if (hit) inspection = options.inspect(hit.path, hit.size)
      assessment = assessPersistence(statAttempts, inspection)
    } catch (err) {
      assessment = { ok: false, reason: `verify-threw ${messageOf(err)}`, attempts: [] }
    }

    attemptsEvidence = assessment.attempts || []
    if (assessment.ok) {
      statPath = assessment.path
      size = assessment.size
      bytesRead = assessment.bytesRead
      headerHex = assessment.headerHex || ''
      container = assessment.classification || null
      clearAllTimers()
      setPhase(Phase.SAVED, '')
      return
    }
    if (tryIndex + 1 < LIMITS.verifyAttempts) {
      log(`verify-retry ${tryIndex + 1} ${assessment.reason}`)
      timers.verify = schedule(() => beginVerify(tryIndex + 1), LIMITS.verifyRetryMs)
      return
    }
    size = assessment.size || 0
    statPath = assessment.path || ''
    bytesRead = assessment.bytesRead || 0
    clearAllTimers()
    setPhase(Phase.FAILED, assessment.reason || 'file-missing-or-empty')
  }

  function resumeFromStorage() {
    if (typeof options.loadStatus !== 'function') return
    let prior = null
    try {
      prior = options.loadStatus()
    } catch (err) {
      log(`status-read-failed ${messageOf(err)}`)
      return
    }
    if (!prior || typeof prior.path !== 'string' || prior.path.length === 0) return
    path = prior.path
    attempt = Number(prior.attempt) || 0
    recordElapsedMs = Number(prior.recordElapsedMs) || 0
    log(`resume ${path}`)
    beginVerify(0)
  }

  function destroy() {
    clearAllTimers()
    if (phase === Phase.RECORDING || phase === Phase.ARMING || phase === Phase.STOPPING) {
      try {
        options.stopRecorder()
      } catch (err) {
        log(`destroy-stop-failed ${messageOf(err)}`)
      }
      phase = Phase.FAILED
      error = 'page-destroyed'
      savedAcknowledged = false
      log('FAILED page-destroyed')
      emit()
    }
  }

  resumeFromStorage()

  return {
    requestStart,
    requestStop,
    onPlatformStart,
    onPlatformStop,
    destroy,
    snapshot,
    subscribe(listener) {
      listeners.add(listener)
      listener(snapshot())
      return () => listeners.delete(listener)
    },
  }
}

function messageOf(err) {
  if (err && err.message) return err.message
  return String(err)
}
