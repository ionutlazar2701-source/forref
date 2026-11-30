import { asBytes, toHex } from './labels.js'

// RFC 6716 limits one Opus packet to 1275 bytes. The cap is a sanity bound
// for the third-party framing hypothesis. It is not a Zepp OS sample rate.
const MAX_OPUS_PACKET = 1275
const FRAME_HEADER = 8
const OGG_MAGIC = [0x4f, 0x67, 0x67, 0x53]
const OPUS_HEAD = [0x4f, 0x70, 0x75, 0x73, 0x48, 0x65, 0x61, 0x64]

export function createFrameWalker() {
  let pending = new Uint8Array(0)
  let packets = 0
  let lastTimestamp = null
  let state = 'open'
  let bytesAccepted = 0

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
      const timestamp = readUint32BE(pending, 4)
      if (sizeField <= 0 || sizeField > MAX_OPUS_PACKET) {
        state = 'invalid'
        return
      }
      if (lastTimestamp !== null && timestamp < lastTimestamp) {
        state = 'invalid'
        return
      }
      const frameLength = FRAME_HEADER + sizeField
      if (pending.length < frameLength) return
      lastTimestamp = timestamp
      packets += 1
      pending = new Uint8Array(pending.subarray(frameLength))
    }
  }

  function finish() {
    const truncated = state === 'open' && pending.length > 0
    let container = 'unknown'
    if (state === 'ogg') container = 'ogg'
    else if (state === 'opus-head') container = 'opus-head'
    else if (state === 'invalid') container = packets > 0 ? 'length-prefixed-broken' : 'unknown'
    else if (packets > 0 && pending.length === 0) container = 'length-prefixed'
    else if (packets > 0 && truncated) container = 'length-prefixed-prefix'

    return {
      container,
      pcm: 'not-decoded',
      packets,
      truncated,
      bytesAccepted,
      evidence: container.indexOf('length-prefixed') === 0 ? 'framing-hypothesis' : 'bytes',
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
