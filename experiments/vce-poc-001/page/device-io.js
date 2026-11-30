import { getPerformance } from '@zos/app'
import { codec, create, id } from '@zos/media'
import {
  O_RDONLY,
  closeSync,
  openSync,
  readFileSync,
  readSync,
  statSync,
  writeFileSync,
} from '@zos/fs'
import {
  KEY_BACK,
  KEY_DOWN,
  KEY_EVENT_CLICK,
  KEY_EVENT_DOUBLE_CLICK,
  KEY_EVENT_LONG_PRESS,
  KEY_EVENT_PRESS,
  KEY_EVENT_RELEASE,
  KEY_HOME,
  KEY_SELECT,
  KEY_SHORTCUT,
  KEY_UP,
  onKey,
} from '@zos/interaction'
import { setPageBrightTime } from '@zos/display'
import { getDeviceInfo } from '@zos/device'
import { WATCH_READ_FILE_LIMIT } from '../shared/analysis.js'
import { createFrameWalker } from '../shared/audio-probe.js'
import { probeHost } from '../shared/capability.js'
import { EXPORT_LIMIT, decodeExport, encodeExport } from '../shared/export-record.js'
import { toHex } from '../shared/labels.js'

export const STATUS_FILE = 'vce-status.json'
export const EXPORT_PATH = 'vce-export.txt'
export const READ_CHUNK = 512

export function probeRuntime() {
  return probeHost(typeof globalThis === 'undefined' ? {} : globalThis)
}

export const KEY_NAMES = {
  KEY_BACK,
  KEY_SELECT,
  KEY_HOME,
  KEY_UP,
  KEY_DOWN,
  KEY_SHORTCUT,
}

export const KEY_EVENTS = {
  KEY_EVENT_CLICK,
  KEY_EVENT_LONG_PRESS,
  KEY_EVENT_DOUBLE_CLICK,
  KEY_EVENT_PRESS,
  KEY_EVENT_RELEASE,
}

export function deviceNow() {
  if (typeof Date === 'undefined' || typeof Date.now !== 'function') {
    throw new Error('Date.now-missing')
  }
  return Date.now()
}

export function createPlatformRecorder(onStart, onStop) {
  const recorder = create(id.RECORDER)
  recorder.addEventListener(recorder.event.START, (result) => onStart(result))
  recorder.addEventListener(recorder.event.STOP, () => onStop())
  return {
    arm(path) {
      recorder.setFormat(codec.OPUS, { target_file: path })
      recorder.start()
    },
    stop() {
      recorder.stop()
    },
    statusName() {
      let status
      try {
        status = recorder.getStatus()
      } catch (err) {
        return `status-error:${messageOf(err)}`
      }
      const names = ['IDLE', 'PREPARING', 'STARTING', 'RECORDING']
      for (let index = 0; index < names.length; index += 1) {
        const name = names[index]
        if (recorder.state && recorder.state[name] === status) return name
      }
      return `unknown:${status}`
    },
  }
}

export function createPlatformPlayer() {
  const player = create(id.PLAYER)
  return {
    play(path) {
      const file = path.indexOf('data://') === 0 ? path : `data://${String(path).replace(/^\/+/, '')}`
      if (!player.source || player.source.FILE === undefined) {
        throw new Error('player-source-file-missing')
      }
      player.setSource(player.source.FILE, { file })
      player.prepare()
      player.start()
      return file
    },
    stop() {
      player.stop()
    },
  }
}

export function statRecording(dataUrl) {
  const relative = String(dataUrl).replace(/^data:\/\//, '')
  const paths = relative === dataUrl ? [dataUrl] : [dataUrl, relative]
  const attempts = []
  for (let index = 0; index < paths.length; index += 1) {
    const path = paths[index]
    try {
      const result = statSync({ path })
      attempts.push({
        path,
        exists: !!result,
        size: result && typeof result.size === 'number' ? result.size : 0,
      })
    } catch (err) {
      attempts.push({
        path,
        exists: false,
        size: 0,
        error: messageOf(err),
      })
    }
  }
  return attempts
}

export function inspectRecording(path, size) {
  const total = Number(size) || 0
  if (total <= 0) {
    return { bytesRead: 0, headerHex: '', classification: null }
  }
  const fd = openSync({ path, flag: O_RDONLY })
  const walker = createFrameWalker()
  const header = new Uint8Array(16)
  let headerLength = 0
  let bytesRead = 0
  try {
    while (bytesRead < total) {
      const length = Math.min(READ_CHUNK, total - bytesRead)
      const buffer = new ArrayBuffer(length)
      const count = readSync({ fd, buffer, options: { length } })
      if (typeof count !== 'number' || count <= 0) break
      const chunk = new Uint8Array(buffer.slice(0, count))
      if (headerLength < header.length) {
        const copy = Math.min(header.length - headerLength, chunk.length)
        header.set(chunk.subarray(0, copy), headerLength)
        headerLength += copy
      }
      walker.push(chunk)
      bytesRead += count
    }
  } finally {
    try {
      closeSync({ fd })
    } catch (err) {
      console.log(`close-failed ${messageOf(err)}`)
    }
  }
  const headerBytes = header.subarray(0, headerLength)
  return {
    bytesRead,
    headerHex: toHex(headerBytes),
    classification: walker.finish(),
    readFileSyncNote: compareWholeFile(path, total, headerBytes),
  }
}

export function readRecordingChunked(path, size, schedule, done) {
  const total = Number(size) || 0
  if (total <= 0) {
    done(null, {
      bytesRead: 0,
      headerHex: '',
      classification: null,
      readFileSyncNote: 'not-run',
      exported: { note: 'empty', path: EXPORT_PATH },
    })
    return
  }
  let fd
  try {
    fd = openSync({ path, flag: O_RDONLY })
  } catch (err) {
    done(err, null)
    return
  }
  const walker = createFrameWalker()
  const header = new Uint8Array(16)
  const body = total <= EXPORT_LIMIT ? new Uint8Array(total) : null
  let headerLength = 0
  let bytesRead = 0

  function finish(err) {
    try {
      closeSync({ fd })
    } catch (closeErr) {
      console.log(`close-failed ${messageOf(closeErr)}`)
    }
    if (err) {
      done(err, null)
      return
    }
    const headerBytes = header.subarray(0, headerLength)
    let exported = { note: 'skipped-size', path: EXPORT_PATH, byteLength: total }
    if (body && bytesRead === total) {
      try {
        exported = writeExport(body)
      } catch (writeErr) {
        exported = { note: `threw ${messageOf(writeErr)}`, path: EXPORT_PATH }
      }
    } else if (body) {
      exported = { note: 'short-read', path: EXPORT_PATH, byteLength: bytesRead }
    }
    done(null, {
      bytesRead,
      headerHex: toHex(headerBytes),
      classification: walker.finish(),
      readFileSyncNote: compareWholeFile(path, total, headerBytes),
      exported,
    })
  }

  function step() {
    try {
      if (bytesRead >= total) {
        finish(null)
        return
      }
      const length = Math.min(READ_CHUNK, total - bytesRead)
      const buffer = new ArrayBuffer(length)
      const count = readSync({ fd, buffer, options: { length } })
      if (typeof count !== 'number' || count <= 0) {
        finish(null)
        return
      }
      const chunk = new Uint8Array(buffer.slice(0, count))
      if (headerLength < header.length) {
        const copy = Math.min(header.length - headerLength, chunk.length)
        header.set(chunk.subarray(0, copy), headerLength)
        headerLength += copy
      }
      if (body) body.set(chunk.subarray(0, Math.min(chunk.length, total - bytesRead)), bytesRead)
      walker.push(chunk)
      bytesRead += count
      schedule(step, 0)
    } catch (err) {
      finish(err)
    }
  }

  step()
}

function writeExport(body) {
  const encoded = encodeExport(body)
  const checked = decodeExport(encoded.text)
  if (!checked.ok) return { note: `local-check ${checked.reason}`, path: EXPORT_PATH }
  writeFileSync({
    path: EXPORT_PATH,
    data: encoded.text,
    options: { encoding: 'utf8' },
  })
  return {
    note: 'written',
    path: EXPORT_PATH,
    byteLength: encoded.byteLength,
    checksum: encoded.checksum.toString(16),
    textBytes: encoded.text.length,
  }
}

function compareWholeFile(path, size, header) {
  if (size > WATCH_READ_FILE_LIMIT) return 'skipped-size'
  let raw
  try {
    raw = readFileSync({ path })
  } catch (err) {
    return `threw ${messageOf(err)}`
  }
  if (raw === undefined || raw === null) return 'undefined'
  if (typeof raw === 'string') return 'returned-string'
  const bytes = raw instanceof ArrayBuffer
    ? new Uint8Array(raw)
    : (raw instanceof Uint8Array ? raw : null)
  if (!bytes) return 'unexpected-type'
  if (bytes.length !== size) return 'length-mismatch'
  const prefix = Math.min(header.length, bytes.length)
  for (let index = 0; index < prefix; index += 1) {
    if (bytes[index] !== header[index]) return 'prefix-mismatch'
  }
  return 'match'
}

export function readMemory() {
  try {
    const profile = getPerformance('memory')
    if (!profile || !profile.memory) return { unavailable: 'empty' }
    return profile.memory
  } catch (err) {
    return { unavailable: messageOf(err) }
  }
}

export function writeStatus(snapshot) {
  const payload = JSON.stringify({
    path: snapshot.path,
    attempt: snapshot.attempt,
    phase: snapshot.phase,
    recordElapsedMs: snapshot.recordElapsedMs,
    size: snapshot.size,
    error: snapshot.error,
  })
  writeFileSync({
    path: STATUS_FILE,
    data: payload,
    options: { encoding: 'utf8' },
  })
}

export function loadStatus() {
  const text = readFileSync({
    path: STATUS_FILE,
    options: { encoding: 'utf8' },
  })
  if (typeof text !== 'string' || text.length === 0) return null
  return JSON.parse(text)
}

export function listenKeys(handler) {
  onKey({
    callback: (key, keyEvent) => handler(key, keyEvent) === true,
  })
}

export function readDeviceFacts() {
  const info = getDeviceInfo()
  return {
    width: info && info.width,
    height: info && info.height,
    keyNumber: info && info.keyNumber,
    keyType: info && info.keyType,
    deviceSource: info && info.deviceSource,
    deviceName: info && info.deviceName,
  }
}

export function holdScreen() {
  return setPageBrightTime({ brightTime: 600000 })
}

function messageOf(err) {
  if (err && err.message) return err.message
  return String(err)
}
