import assert from 'node:assert/strict'
import test from 'node:test'
import { diagnosePcm16le } from '../shared/signal.js'

test('signed 16-bit diagnostics use the samples that are present', () => {
  const bytes = new Uint8Array([
    0x00, 0x00,
    0xff, 0x7f,
    0x00, 0x80,
  ])
  const result = diagnosePcm16le(bytes, 16000)
  assert.equal(result.available, true)
  assert.equal(result.samples, 3)
  assert.equal(result.peak, 32768)
  assert.equal(result.clippingRatio, 2 / 3)
  assert.equal(result.durationMs, 0)
  assert.ok(result.rms > 0)
})

test('missing PCM does not invent levels', () => {
  const result = diagnosePcm16le(new Uint8Array([1]), 16000)
  assert.equal(result.available, false)
  assert.equal(result.reason, 'pcm-missing')
  assert.equal(result.rms, undefined)
})
