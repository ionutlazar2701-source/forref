import { align, createWidget, prop, text_style, widget } from '@zos/ui'
import { ProbeMode, interpretKey, labelConstant, nextProbeMode } from '../shared/button-probe.js'
import { interpretProbe } from '../shared/capability.js'
import { createSimulatedClock, createWallReference, syncSimulatedClock } from '../shared/clock.js'
import { exportLogLines } from '../shared/export-log.js'
import { EXPORT_LIMIT, encodeExport, hexAppend, hexJoin } from '../shared/export-record.js'
import { buildAnalyzeReport, buildBenchReport, buildExportReport, HEX_SAMPLE_BYTES, parseBuffer } from '../shared/stages.js'
import { measureSchedule, summarizeDelays } from '../shared/timing.js'
import { createCaptureSession } from '../shared/session.js'
import {
  KEY_EVENTS,
  KEY_NAMES,
  createPlatformPlayer,
  createPlatformRecorder,
  deviceNow,
  holdScreen,
  compareRecording,
  emitExportLines,
  exportPathFor,
  inspectRecording,
  listenKeys,
  loadStatus,
  probeRuntime,
  readBounded,
  readDeviceFacts,
  readMemory,
  readYielded,
  statRecording,
  writeExportText,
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
    const reference = createWallReference(deviceNow)
    let job = null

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
    const detail = textWidget(PAD, 68, INNER, 44, 14, '')
    const clockText = textWidget(PAD, 114, INNER, 20, 14, '')
    const record = buttonWidget(PAD, 136, INNER, 44, translate('record'), () => {
      if (!activeSession) return
      const current = activeSession.snapshot().phase
      if (current === 'RECORDING' || current === 'ARMING') activeSession.requestStop('screen')
      else noteStart(activeSession.requestStart())
    }, 16)
    const keys = buttonWidget(PAD, 186, 175, 36, translate('keysLog'), () => {
      probeMode = nextProbeMode(probeMode)
      pageNote = `probe ${probeMode}`
      paint()
    }, 14)
    const play = buttonWidget(PAD + 183, 186, 175, 36, translate('play'), () => {
      if (job) {
        pageNote = translate('fileHeld')
        paint()
        return
      }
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
    const analyze = buttonWidget(PAD, 228, 114, 36, translate('analyze'), () => {
      runAnalyze()
    }, 13)
    const exportButton = buttonWidget(PAD + 122, 228, 114, 36, translate('export'), () => {
      runExport()
    }, 13)
    const bench = buttonWidget(PAD + 244, 228, 114, 36, translate('bench'), () => {
      runBench()
    }, 13)
    const log = textWidget(PAD, 268, INNER, 176, 12, '')

    function paint() {
      const snap = activeSession
        ? activeSession.snapshot()
        : { phase: 'FAILED', error: pageNote || 'session-missing', size: 0, logs: [], recordElapsedMs: 0 }
      phase.setProperty(prop.TEXT, snap.phase)
      detail.setProperty(prop.TEXT, renderDetail(translate, snap))
      const nowMs = deviceNow()
      clockText.setProperty(prop.TEXT, renderClock(
        translate,
        clock.elapsed(),
        snap.recordElapsedMs || 0,
        reference.elapsed(nowMs),
        reference.maxDelay(),
      ))
      const stopping = snap.phase === 'RECORDING' || snap.phase === 'ARMING'
      record.setProperty(prop.MORE, {
        text: stopping ? translate('stop') : translate('record'),
        normal_color: colorFor(snap.phase),
      })
      keys.setProperty(prop.MORE, { text: probeLabel(translate, probeMode) })
      play.setProperty(prop.MORE, { text: translate('play') })
      analyze.setProperty(prop.MORE, { text: translate('analyze') })
      exportButton.setProperty(prop.MORE, { text: translate('export') })
      bench.setProperty(prop.MORE, { text: translate('bench') })
      lang.setProperty(prop.MORE, { text: translate('lang') })
      title.setProperty(prop.TEXT, translate('title'))
      const baseLog = [deviceLine, `platform ${platformStatus}`, pageNote].concat(snap.logs || []).join('\n')
      const reportText = analysis ? renderAnalysis(translate, analysis) : ''
      log.setProperty(prop.TEXT, reportText ? `${pageNote ? `${pageNote}\n` : ''}${reportText}` : baseLog)
    }

    function noteStart(result) {
      if (result && result.accepted === false && result.reason === 'file-held') pageNote = translate('fileHeld')
      paint()
    }

    function savedFile() {
      if (!activeSession) return null
      const snap = activeSession.snapshot()
      if (snap.phase !== 'SAVED' || !(snap.size > 0)) return null
      return { path: snap.statPath || snap.path, size: snap.size, attempt: snap.attempt, sim: clock.elapsed() }
    }

    function beginJob(kind) {
      const file = savedFile()
      if (!file) {
        pageNote = translate('analyzeBlocked')
        paint()
        return null
      }
      if (job) {
        pageNote = translate('fileHeld')
        paint()
        return null
      }
      job = { kind, attempt: file.attempt, path: file.path }
      return file
    }

    function finishJob(file) {
      const snap = activeSession ? activeSession.snapshot() : null
      const same = snap && snap.attempt === file.attempt && (snap.statPath || snap.path) === file.path && snap.phase === 'SAVED'
      job = null
      return same
    }

    function runAnalyze() {
      const file = beginJob('analyze')
      if (!file) return
      pageNote = translate('analyzing')
      paint()
      try {
        const memory = { before: readMemory() }
        const simBefore = file.sim
        const read = readBounded(file.path, file.size)
        memory.read = readMemory()
        const compareStarted = deviceNow()
        const compared = compareRecording(file.path, read.bytesRead, read.bytes.subarray(0, 16))
        const compareMs = deviceNow() - compareStarted
        const parsed = parseBuffer(read.bytes, deviceNow, () => {
          memory.parse = readMemory()
        })
        memory.feat = readMemory()
        let probe = null
        try {
          probe = interpretProbe(probeRuntime())
        } catch (err) {
          probe = { notes: [messageOf(err)], functionTrials: [] }
        }
        if (!finishJob(file)) {
          pageNote = translate('fileChanged')
          analysis = null
          paint()
          return
        }
        analysis = buildAnalyzeReport({
          bytesRead: read.bytesRead,
          reads: read.reads,
          readMs: read.readMs,
          compare: compared,
          compareMs,
          classification: parsed.classification,
          features: parsed.features,
          parseMs: parsed.parseMs,
          featureMs: parsed.featureMs,
          probe,
          memory,
          clock: {
            simUnchanged: clock.elapsed() === simBefore,
            wallMs: reference.elapsed(deviceNow()),
            intervalMaxDelayMs: reference.maxDelay(),
          },
        })
        pageNote = ''
      } catch (err) {
        job = null
        pageNote = `analyze-failed ${messageOf(err)}`
        analysis = null
      }
      paint()
    }

    function runExport() {
      const file = beginJob('export')
      if (!file) return
      pageNote = translate('exporting')
      paint()
      try {
        const memory = { before: readMemory() }
        const read = readBounded(file.path, file.size)
        memory.read = readMemory()
        if (read.bytes.length > EXPORT_LIMIT) {
          if (!finishJob(file)) {
            pageNote = translate('fileChanged')
            paint()
            return
          }
          analysis = buildExportReport({
            readMs: read.readMs,
            memory,
            exported: { note: 'skipped-size', byteLength: read.bytes.length },
          })
          pageNote = ''
          paint()
          return
        }
        const sample = read.bytes.subarray(0, Math.min(HEX_SAMPLE_BYTES, read.bytes.length))
        const appendStarted = deviceNow()
        hexAppend(sample)
        const appendSampleMs = deviceNow() - appendStarted
        const joinStarted = deviceNow()
        hexJoin(sample)
        const joinSampleMs = deviceNow() - joinStarted
        const encodeStarted = deviceNow()
        const encoded = encodeExport(read.bytes)
        const encodeMs = deviceNow() - encodeStarted
        memory.encode = readMemory()
        const target = exportPathFor(file.attempt)
        const written = writeExportText(target, encoded.text)
        memory.write = readMemory()
        const framed = exportLogLines(read.bytes, { attempt: file.attempt, checksum: encoded.checksum.toString(16) })
        const logged = emitExportLines(framed.lines)
        memory.log = readMemory()
        if (!finishJob(file)) {
          pageNote = translate('fileChanged')
          paint()
          return
        }
        analysis = buildExportReport({
          readMs: read.readMs,
          appendSampleMs,
          joinSampleMs,
          sampleBytes: sample.length,
          encodeMs,
          writeMs: written.writeMs,
          logMs: logged.logMs,
          memory,
          exported: {
            note: written.note,
            path: target,
            checksum: encoded.checksum.toString(16),
            byteLength: encoded.byteLength,
            parts: framed.parts,
          },
        })
        pageNote = ''
      } catch (err) {
        job = null
        pageNote = `export-failed ${messageOf(err)}`
      }
      paint()
    }

    function runBench() {
      const file = beginJob('bench')
      if (!file) return
      pageNote = translate('benching')
      paint()
      let sync
      try {
        sync = readBounded(file.path, file.size)
      } catch (err) {
        job = null
        pageNote = `bench-failed ${messageOf(err)}`
        paint()
        return
      }
      measureSchedule((fn, ms) => setTimeout(fn, ms), deviceNow, 8, (empty) => {
        pageNote = `${translate('benching')} ${empty.summary.count}`
        paint()
        readYielded(file.path, file.size, (fn, ms) => setTimeout(fn, ms), (err, yielded) => {
          if (!finishJob(file)) {
            pageNote = translate('fileChanged')
            paint()
            return
          }
          if (err || !yielded) {
            pageNote = `bench-failed ${messageOf(err)}`
            paint()
            return
          }
          analysis = buildBenchReport({
            syncReadMs: sync.readMs,
            syncBytes: sync.bytesRead,
            empty,
            yielded: {
              yieldMs: yielded.yieldMs,
              reads: yielded.reads,
              summary: summarizeDelays(yielded.delays),
            },
            sameBytes: sync.bytesRead === yielded.bytesRead,
          })
          pageNote = ''
          paint()
        })
      })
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
        fileHeld() {
          return job !== null
        },
        persistStatus: writeStatus,
        loadStatus,
        stopPlayback() {
          if (playerRef) playerRef.stop()
        },
      })
      activeSession.subscribe((snap) => {
        if (snap.phase === 'ARMING') analysis = null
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
        const keyResult = applyKeyAction(activeSession, decision.action)
        if (keyResult && keyResult.reason === 'file-held') pageNote = translate('fileHeld')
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
      const at = deviceNow()
      clock.addTick(1000)
      reference.noteInterval(at, 1000)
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
  if (!session || action === 'none') return null
  const phase = session.snapshot().phase
  if (action === 'start') {
    if (phase === 'IDLE' || phase === 'SAVED' || phase === 'FAILED') return session.requestStart()
    return null
  }
  if (action === 'stop') {
    if (phase === 'RECORDING' || phase === 'ARMING') session.requestStop('button-release')
    return null
  }
  if (action === 'toggle') {
    if (phase === 'RECORDING' || phase === 'ARMING') session.requestStop('button-long-press')
    else if (phase === 'IDLE' || phase === 'SAVED' || phase === 'FAILED') return session.requestStart()
  }
  return null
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
