import assert from 'node:assert/strict'
import { createRequire } from 'node:module'
import test from 'node:test'
import { DOCUMENTED_PCM, decodeOfficialPayloads } from '../shared/reference-decode.js'

test('the official frame loop decodes a desktop Opus packet into PCM diagnostics', () => {
  const require = createRequire(import.meta.url)
  const OpusScript = require('opusscript')
  const codec = new OpusScript(DOCUMENTED_PCM.sampleRate, DOCUMENTED_PCM.channels, OpusScript.Application.AUDIO)
  const samples = 320
  const pcm = new Uint8Array(samples * 2)
  for (let index = 0; index < samples; index += 1) {
    const value = index % 2 === 0 ? 1000 : -1000
    pcm[index * 2] = value & 0xff
    pcm[index * 2 + 1] = (value >> 8) & 0xff
  }
  const encoded = codec.encode(Buffer.from(pcm), samples)
  assert.ok(encoded.length > 0)
  assert.ok(encoded.length <= 1275)
  const framed = new Uint8Array(8 + encoded.length)
  const view = new DataView(framed.buffer)
  view.setUint32(0, encoded.length, false)
  view.setUint32(4, 20, false)
  framed.set(encoded, 8)

  const started = Date.now()
  const decoded = decodeOfficialPayloads(framed, (payload) => codec.decode(Buffer.from(payload)))
  const elapsedMs = Date.now() - started
  assert.equal(decoded.ok, true)
  assert.equal(decoded.frames, 1)
  assert.equal(decoded.signal.available, true)
  assert.equal(decoded.signal.sampleRate, 16000)
  assert.ok(decoded.signal.samples > 0)
  assert.ok(Number.isFinite(decoded.signal.rms))
  assert.ok(decoded.signal.peak > 0)
  assert.ok(elapsedMs >= 0)
})

test('a missing decoder does not invent PCM', () => {
  const framed = new Uint8Array(12)
  const view = new DataView(framed.buffer)
  view.setUint32(0, 4, false)
  const decoded = decodeOfficialPayloads(framed, null)
  assert.equal(decoded.ok, false)
  assert.equal(decoded.reason, 'decoder-missing')
  assert.equal(decoded.pcm, null)
  assert.equal(decoded.signal.available, false)
})
