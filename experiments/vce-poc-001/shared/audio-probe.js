import { asBytes, toHex } from './labels.js'

// The Zepp conversion FAQ reads a big-endian uint32 length and takes the
// payload at offset 8. RFC 6716 limits one Opus packet to 1275 bytes. The
// FAQ does not state that cap. This parser uses it as a boundary check.
const FRAME_MS = [
  10, 20, 40, 60, 10, 20, 40, 60, 10, 20, 40, 60, 10, 20, 10, 20,
  2.5, 5, 10, 20, 2.5, 5, 10, 20, 2.5, 5, 10, 20, 2.5, 5, 10, 20,
]
const MAX_OPUS_PACKET = 1275
const FRAME_HEADER = 8
const OGG_MAGIC = [0x4f, 0x67, 0x67, 0x53]
const OPUS_HEAD = [0x4f, 0x70, 0x75, 0x73, 0x48, 0x65, 0x61, 0x64]

export function createFrameWalker() {
  let pending = new Uint8Array(0)
  let packets = 0
  let state = 'open'
  let bytesAccepted = 0
  let spareFirst = null
  let spareLast = null
  let spareOrder = 'none'
  let error = ''
  let sizeSum = 0
  let sizeMin = null
  let sizeMax = 0
  const configCounts = new Array(32).fill(0)
  const codeCounts = [0, 0, 0, 0]
  let monoPackets = 0
  let stereoPackets = 0
  let nominalMs = 0
  let nominalIncomplete = false

  function push(chunk) {
    const bytes = asBytes(chunk)
    if (bytes.length === 0 || state === 'ogg' || state === 'opus-head' || state === 'invalid') {
      bytesAccepted += bytes.length
      return
    }

    pending = concat(pending, bytes)
    bytesAccepted += bytes.length

    if (packets === 0 && startsWith(pending, OGG_MAGIC)) {
      state = 'ogg'
      pending = new Uint8Array(0)
      return
    }
    if (packets === 0 && startsWith(pending, OPUS_HEAD)) {
      state = 'opus-head'
      pending = new Uint8Array(0)
      return
    }

    while (state === 'open' && pending.length >= FRAME_HEADER) {
      const sizeField = readUint32BE(pending, 0)
      const spare = readUint32BE(pending, 4)
      if (sizeField < 1 || sizeField > MAX_OPUS_PACKET) {
        state = 'invalid'
        error = `length-out-of-range ${sizeField}`
        return
      }
      const frameLength = FRAME_HEADER + sizeField
      if (pending.length < frameLength) return
      noteSpare(spare)
      notePayload(sizeField, pending)
      packets += 1
      pending = new Uint8Array(pending.subarray(frameLength))
    }
  }

  function noteSpare(value) {
    if (spareFirst === null) {
      spareFirst = value
      spareLast = value
      spareOrder = 'single'
      return
    }
    if (spareOrder !== 'decreasing' && value < spareLast) spareOrder = 'decreasing'
    else if (spareOrder === 'single') spareOrder = 'non-decreasing'
    spareLast = value
  }

  function notePayload(sizeField, frame) {
    sizeSum += sizeField
    if (sizeMin === null || sizeField < sizeMin) sizeMin = sizeField
    if (sizeField > sizeMax) sizeMax = sizeField
    const toc = frame[FRAME_HEADER]
    const config = toc >> 3
    const stereo = (toc >> 2) & 1
    const code = toc & 3
    if (config >= 0 && config < 32) configCounts[config] += 1
    codeCounts[code] += 1
    if (stereo === 1) stereoPackets += 1
    else monoPackets += 1
    let frames = 1
    if (code === 1 || code === 2) frames = 2
    else if (code === 3) {
      if (sizeField < 2) nominalIncomplete = true
      else {
        frames = frame[FRAME_HEADER + 1] & 63
        if (frames < 1) nominalIncomplete = true
      }
    }
    if (!nominalIncomplete && config < 32) nominalMs += FRAME_MS[config] * frames
  }

  function finish() {
    const truncated = state === 'open' && pending.length > 0
    let container = 'unknown'
    if (state === 'ogg') container = 'ogg'
    else if (state === 'opus-head') container = 'opus-head'
    else if (state === 'invalid') container = packets > 0 ? 'zepp-framed-broken' : 'unknown'
    else if (packets > 0 && pending.length === 0) container = 'zepp-framed'
    else if (packets > 0 && truncated) container = 'zepp-framed-truncated'

    return {
      container,
      pcm: 'not-decoded',
      packets,
      truncated,
      bytesAccepted,
      spareOrder,
      spareFirst,
      spareLast,
      error,
      evidence: container.indexOf('zepp-framed') === 0 ? 'official-frame' : 'bytes',
      payload: {
        count: packets,
        sizeSum,
        sizeMin: sizeMin === null ? 0 : sizeMin,
        sizeMax,
        configCounts,
        codeCounts,
        monoPackets,
        stereoPackets,
        nominalMs: nominalIncomplete ? null : nominalMs,
        nominalState: nominalIncomplete ? 'incomplete' : 'toc-complete',
      },
    }
  }

  return { push, finish }
}

export function classifyEncodedAudio(bytes) {
  const view = asBytes(bytes)
  const walker = createFrameWalker()
  walker.push(view)
  return {
    ...walker.finish(),
    headerHex: toHex(view),
  }
}

export function readOfficialPayloads(bytes) {
  const view = asBytes(bytes)
  const frames = []
  let pos = 0
  if (startsWith(view, OGG_MAGIC)) return { ok: false, reason: 'ogg', frames }
  if (startsWith(view, OPUS_HEAD)) return { ok: false, reason: 'opus-head', frames }
  while (pos + FRAME_HEADER <= view.length) {
    const sizeField = readUint32BE(view, pos)
    if (sizeField < 1 || sizeField > MAX_OPUS_PACKET) {
      return { ok: false, reason: `length-out-of-range ${sizeField}`, frames, offset: pos }
    }
    const frameLength = FRAME_HEADER + sizeField
    if (pos + frameLength > view.length) {
      return { ok: false, reason: 'truncated', frames, offset: pos }
    }
    frames.push({
      length: sizeField,
      spare: readUint32BE(view, pos + 4),
      payload: view.subarray(pos + FRAME_HEADER, pos + frameLength),
    })
    pos += frameLength
  }
  if (pos !== view.length) return { ok: false, reason: 'truncated', frames, offset: pos }
  if (frames.length === 0) return { ok: false, reason: 'unknown', frames }
  return { ok: true, frames }
}

function concat(left, right) {
  const merged = new Uint8Array(left.length + right.length)
  merged.set(left, 0)
  merged.set(right, left.length)
  return merged
}

function startsWith(bytes, magic) {
  if (bytes.length < magic.length) return false
  for (let index = 0; index < magic.length; index += 1) {
    if (bytes[index] !== magic[index]) return false
  }
  return true
}

function readUint32BE(bytes, offset) {
  return (
    (bytes[offset] * 16777216) +
    (bytes[offset + 1] * 65536) +
    (bytes[offset + 2] * 256) +
    bytes[offset + 3]
  ) >>> 0
}
