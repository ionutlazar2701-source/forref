import assert from 'node:assert/strict'
import test from 'node:test'
import { classifyEncodedAudio, createFrameWalker } from '../shared/audio-probe.js'
import { encodeFrames } from './helpers.js'

const packet = new Uint8Array([0x11, 0x22, 0x33, 0x44])

test('ogg magic is identified and not treated as PCM', () => {
  const bytes = new Uint8Array([0x4f, 0x67, 0x67, 0x53, 0, 0, 0, 0])
  const result = classifyEncodedAudio(bytes)
  assert.equal(result.container, 'ogg')
  assert.equal(result.pcm, 'not-decoded')
  assert.equal(result.bytesAccepted, bytes.length)
})

test('opus head is identified without decoding samples', () => {
  const bytes = new Uint8Array([
    0x4f, 0x70, 0x75, 0x73, 0x48, 0x65, 0x61, 0x64, 1, 1,
  ])
  const result = classifyEncodedAudio(bytes)
  assert.equal(result.container, 'opus-head')
  assert.equal(result.pcm, 'not-decoded')
})

test('a complete official frame buffer is zepp-framed and not PCM', () => {
  const bytes = encodeFrames([
    { packet, timestamp: 10 },
    { packet, timestamp: 20 },
  ])
  const result = classifyEncodedAudio(bytes)
  assert.equal(result.container, 'zepp-framed')
  assert.equal(result.packets, 2)
  assert.equal(result.truncated, false)
  assert.equal(result.pcm, 'not-decoded')
  assert.equal(result.evidence, 'official-frame')
  assert.equal(result.spareOrder, 'non-decreasing')
})

test('a walker split inside a frame matches a single buffer', () => {
  const bytes = encodeFrames([
    { packet, timestamp: 10 },
    { packet, timestamp: 11 },
  ])
  const walker = createFrameWalker()
  walker.push(bytes.subarray(0, 3))
  walker.push(bytes.subarray(3, 10))
  walker.push(bytes.subarray(10))
  const result = walker.finish()
  assert.equal(result.container, 'zepp-framed')
  assert.equal(result.packets, 2)
  assert.equal(result.bytesAccepted, bytes.length)
})

test('an incomplete tail stays a prefix hypothesis', () => {
  const bytes = encodeFrames([{ packet, timestamp: 5 }])
  const result = classifyEncodedAudio(concat(bytes, new Uint8Array([0, 1])))
  assert.equal(result.container, 'zepp-framed-truncated')
  assert.equal(result.packets, 1)
  assert.equal(result.truncated, true)
})

test('the four spare bytes do not decide whether the frame is valid', () => {
  const bytes = encodeFrames([
    { packet, timestamp: 20 },
    { packet, timestamp: 10 },
  ])
  const result = classifyEncodedAudio(bytes)
  assert.equal(result.container, 'zepp-framed')
  assert.equal(result.spareOrder, 'decreasing')
  assert.equal(result.pcm, 'not-decoded')
})

test('an oversized size field is unknown', () => {
  const bytes = new Uint8Array(8)
  const view = new DataView(bytes.buffer)
  view.setUint32(0, 5000, false)
  const result = classifyEncodedAudio(bytes)
  assert.equal(result.container, 'unknown')
  assert.equal(result.packets, 0)
})

test('empty input is unknown and not decoded', () => {
  const result = classifyEncodedAudio(new Uint8Array(0))
  assert.equal(result.container, 'unknown')
  assert.equal(result.pcm, 'not-decoded')
})

function concat(left, right) {
  const merged = new Uint8Array(left.length + right.length)
  merged.set(left, 0)
  merged.set(right, left.length)
  return merged
}
