import { align, createWidget, prop, text_style, widget } from '@zos/ui'
import { ProbeMode, interpretKey, labelConstant, nextProbeMode } from '../shared/button-probe.js'
import { buildWatchAnalysis } from '../shared/analysis.js'
import { createElapsedReference, createSimulatedClock, syncSimulatedClock } from '../shared/clock.js'
import { createCaptureSession } from '../shared/session.js'
import {
  KEY_EVENTS,
  KEY_NAMES,
  createPlatformPlayer,
  createPlatformRecorder,
  deviceNow,
  holdScreen,
  inspectRecording,
  listenKeys,
  loadStatus,
  probeRuntime,
  readDeviceFacts,
  readMemory,
  readRecordingChunked,
  statRecording,
  writeStatus,
} from './device-io.js'
import {
  createTranslator,
  nextLanguage,
  probeLabel,
  renderAnalysis,
  renderClock,
  renderDetail,
} from './i18n.js'

const WIDTH = 390
const PAD = 16
const INNER = WIDTH - (PAD * 2)

let activeSession = null
let playerRef = null
let tickId = null

Page({
  build() {
    let language = 'en'
    let translate = createTranslator(language)
    let probeMode = ProbeMode.LOG_ONLY
    let platformStatus = 'n/a'
    let deviceLine = ''
    let pageNote = ''
    let analysis = null
    let recorderRef = null
    const clock = createSimulatedClock()
    const reference = createElapsedReference()
    let analysisRunning = false
    let analysisToken = 0

    createWidget(widget.FILL_RECT, {
      x: 0,
      y: 0,
      w: WIDTH,
      h: 450,
      color: 0x000000,
    })

    const title = textWidget(PAD, 10, 270, 28, 20, translate('title'))
    const lang = buttonWidget(300, 8, 74, 28, translate('lang'), () => {
      language = nextLanguage(language)
      translate = createTranslator(language)
      paint()
    })
    const phase = textWidget(PAD, 40, INNER, 32, 26, 'IDLE')
    const detail = textWidget(PAD, 74, INNER, 72, 15, '')
    const clockText = textWidget(PAD, 148, INNER, 22, 15, '')
    const record = buttonWidget(PAD, 172, INNER, 56, translate('record'), () => {
      if (!activeSession) return
      const current = activeSession.snapshot().phase
      if (current === 'RECORDING' || current === 'ARMING') activeSession.requestStop('screen')
      else activeSession.requestStart()
    })
    const keys = buttonWidget(PAD, 234, 114, 40, translate('keysLog'), () => {
      probeMode = nextProbeMode(probeMode)
      pageNote = `probe ${probeMode}`
      paint()
    }, 14)
    const play = buttonWidget(PAD + 122, 234, 114, 40, translate('play'), () => {
      if (!activeSession || activeSession.snapshot().phase !== 'SAVED') {
        pageNote = translate('playBlocked')
        paint()
        return
      }
      try {
        if (!playerRef) playerRef = createPlatformPlayer()
        const played = playerRef.play(activeSession.snapshot().path)
        pageNote = `play ${played}`
      } catch (err) {
        pageNote = `play-failed ${messageOf(err)}`
      }
      paint()
    }, 14)
    const analyze = buttonWidget(PAD + 244, 234, 114, 40, translate('analyze'), () => {
      runAnalysis()
    }, 14)
    const log = textWidget(PAD, 278, INNER, 168, 12, '')

    function paint() {
      const snap = activeSession
        ? activeSession.snapshot()
        : { phase: 'FAILED', error: pageNote || 'session-missing', size: 0, logs: [], recordElapsedMs: 0 }
      phase.setProperty(prop.TEXT, snap.phase)
      detail.setProperty(prop.TEXT, renderDetail(translate, snap))
      clockText.setProperty(prop.TEXT, renderClock(translate, clock.elapsed(), snap.recordElapsedMs || 0, reference.elapsed()))
      const stopping = snap.phase === 'RECORDING' || snap.phase === 'ARMING'
      record.setProperty(prop.MORE, {
        text: stopping ? translate('stop') : translate('record'),
        normal_color: colorFor(snap.phase),
      })
      keys.setProperty(prop.MORE, { text: probeLabel(translate, probeMode) })
      play.setProperty(prop.MORE, { text: translate('play') })
      analyze.setProperty(prop.MORE, { text: translate('analyze') })
      lang.setProperty(prop.MORE, { text: translate('lang') })
      title.setProperty(prop.TEXT, translate('title'))
      const baseLog = [deviceLine, `platform ${platformStatus}`, pageNote].concat(snap.logs || []).join('\n')
      log.setProperty(prop.TEXT, analysis ? `${renderAnalysis(translate, analysis)}\n${deviceLine}` : baseLog)
    }

    function runAnalysis() {
      if (!activeSession || activeSession.snapshot().phase !== 'SAVED') {
        pageNote = translate('analyzeBlocked')
        paint()
        return
      }
      if (analysisRunning) return
      analysisRunning = true
      const token = analysisToken + 1
      analysisToken = token
      const snap = activeSession.snapshot()
      const simBefore = clock.elapsed()
      const memoryBefore = readMemory()
      const started = deviceNow()
      const refBefore = reference.elapsed()
      const refTicksBefore = reference.ticks()
      let probe
      try {
        probe = probeRuntime()
      } catch (err) {
        probe = { notes: [messageOf(err)] }
      }
      pageNote = translate('analyzing')
      paint()
      readRecordingChunked(
        snap.statPath || snap.path,
        snap.size,
        (fn) => setTimeout(fn, 0),
        (err, inspection) => {
          if (token !== analysisToken) return
          analysisRunning = false
          if (err || !inspection) {
            pageNote = `analyze-failed ${messageOf(err)}`
            analysis = null
            paint()
            return
          }
          analysis = buildWatchAnalysis({
            bytesRead: inspection.bytesRead,
            classification: inspection.classification,
            readFileSyncNote: inspection.readFileSyncNote,
            parseMs: deviceNow() - started,
            simBefore,
            simAfter: clock.elapsed(),
            refBefore,
            refAfter: reference.elapsed(),
            refTicksBefore,
            refTicksAfter: reference.ticks(),
            memoryBefore,
            memoryAfter: readMemory(),
            probe,
            exported: inspection.exported,
          })
          pageNote = ''
          paint()
        },
      )
    }

    refreshScreen((note) => {
      pageNote = note
    })
    try {
      const facts = readDeviceFacts()
      deviceLine = `keys=${facts.keyNumber} type=${facts.keyType} src=${facts.deviceSource} ${facts.width}x${facts.height}`
    } catch (err) {
      deviceLine = `${translate('deviceUnavailable')} ${messageOf(err)}`
    }

    function ensureRecorder() {
      if (recorderRef) return recorderRef
      recorderRef = createPlatformRecorder(
        (result) => {
          if (activeSession) activeSession.onPlatformStart(result)
        },
        () => {
          if (activeSession) activeSession.onPlatformStop()
        },
      )
      return recorderRef
    }

    try {
      activeSession = createCaptureSession({
        now: deviceNow,
        schedule(fn, ms) {
          return setTimeout(fn, ms)
        },
        cancel(id) {
          clearTimeout(id)
        },
        armRecorder(path) {
          ensureRecorder().arm(path)
        },
        stopRecorder() {
          if (recorderRef) recorderRef.stop()
        },
        statFile: statRecording,
        inspect: inspectRecording,
        persistStatus: writeStatus,
        loadStatus,
        stopPlayback() {
          if (playerRef) playerRef.stop()
        },
      })
      activeSession.subscribe((snap) => {
        if (snap.phase === 'ARMING') {
          analysis = null
          analysisToken += 1
          analysisRunning = false
        }
        syncSimulatedClock(clock, snap.phase)
        platformStatus = readStatus(recorderRef)
        paint()
        console.log(`vce ${snap.phase} saved=${snap.savedAcknowledged} size=${snap.size} err=${snap.error}`)
      })
      listenKeys((key, keyEvent) => {
        const decision = interpretKey(probeMode, keyEvent, KEY_EVENTS)
        const keyName = labelConstant(key, KEY_NAMES)
        pageNote = `${keyName} ${decision.eventName} ${decision.action}`
        console.log(`vce-key ${pageNote} prevent=${decision.preventDefault}`)
        applyKeyAction(activeSession, decision.action)
        paint()
        return decision.preventDefault
      })
    } catch (err) {
      pageNote = messageOf(err)
      phase.setProperty(prop.TEXT, 'FAILED')
      detail.setProperty(prop.TEXT, pageNote)
      console.log(`vce-init ${pageNote}`)
    }

    let ticks = 0
    tickId = setInterval(() => {
      clock.addTick(1000)
      reference.addTick(1000)
      ticks += 1
      if (ticks % 60 === 0) {
        refreshScreen((note) => {
          if (note) pageNote = note
        })
      }
      const phaseName = activeSession ? activeSession.snapshot().phase : ''
      if (phaseName === 'ARMING' || phaseName === 'RECORDING' || phaseName === 'STOPPING' || phaseName === 'VERIFYING') {
        platformStatus = readStatus(recorderRef)
      }
      paint()
    }, 1000)
  },

  onDestroy() {
    if (tickId != null) {
      clearInterval(tickId)
      tickId = null
    }
    if (playerRef) {
      try {
        playerRef.stop()
      } catch (err) {
        console.log(`vce-player-stop ${messageOf(err)}`)
      }
    }
    if (activeSession) activeSession.destroy()
  },
})

function applyKeyAction(session, action) {
  if (!session || action === 'none') return
  const phase = session.snapshot().phase
  if (action === 'start') {
    if (phase === 'IDLE' || phase === 'SAVED' || phase === 'FAILED') session.requestStart()
    return
  }
  if (action === 'stop') {
    if (phase === 'RECORDING' || phase === 'ARMING') session.requestStop('button-release')
    return
  }
  if (action === 'toggle') {
    if (phase === 'RECORDING' || phase === 'ARMING') session.requestStop('button-long-press')
    else if (phase === 'IDLE' || phase === 'SAVED' || phase === 'FAILED') session.requestStart()
  }
}

function readStatus(recorder) {
  if (!recorder) return 'n/a'
  try {
    return recorder.statusName()
  } catch (err) {
    return messageOf(err)
  }
}

function refreshScreen(assign) {
  try {
    const code = holdScreen()
    if (code !== 0) assign(`bright ${code}`)
  } catch (err) {
    assign(`bright ${messageOf(err)}`)
  }
}

function colorFor(phase) {
  if (phase === 'RECORDING') return 0xb00020
  if (phase === 'SAVED') return 0x0d6b3a
  if (phase === 'FAILED') return 0x8a4b00
  if (phase === 'VERIFYING') return 0x154575
  return 0x1c1c1c
}

function textWidget(x, y, w, h, size, value) {
  return createWidget(widget.TEXT, {
    x,
    y,
    w,
    h,
    color: 0xffffff,
    text_size: size,
    align_h: align.LEFT,
    align_v: align.TOP,
    text_style: text_style.CHAR_WRAP,
    text: value,
  })
}

function buttonWidget(x, y, w, h, label, onClick, textSize = 18) {
  return createWidget(widget.BUTTON, {
    x,
    y,
    w,
    h,
    radius: 10,
    normal_color: 0x1c1c1c,
    press_color: 0x333333,
    color: 0xffffff,
    text_size: textSize,
    text: label,
    click_func: onClick,
  })
}

function messageOf(err) {
  if (err && err.message) return err.message
  return String(err)
}
