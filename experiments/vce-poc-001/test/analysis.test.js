import assert from 'node:assert/strict'
import test from 'node:test'
import { buildWatchAnalysis, formatMemory } from '../shared/analysis.js'
import { classifyEncodedAudio } from '../shared/audio-probe.js'
import { encodeFrames } from './helpers.js'

test('watch analysis keeps PCM, signal, and features blocked', () => {
  const bytes = encodeFrames([{ packet: new Uint8Array([1, 2, 3, 4]), timestamp: 1 }])
  const report = buildWatchAnalysis({
    bytesRead: bytes.length,
    classification: classifyEncodedAudio(bytes),
    readFileSyncNote: 'match',
    parseMs: 12,
    simBefore: 3000,
    simAfter: 3000,
    memoryBefore: { unavailable: 'not-run' },
    memoryAfter: { system: { used: 10, total: 20 } },
  })
  assert.equal(report.access.method, 'readSync')
  assert.equal(report.packets.container, 'zepp-framed')
  assert.equal(report.pcm.state, 'blocked')
  assert.equal(report.pcm.reason, 'no-device-decoder')
  assert.equal(report.signal.state, 'unavailable')
  assert.equal(report.features.state, 'blocked')
  assert.equal(report.performance.parseMs, 12)
  assert.equal(report.performance.simUnchanged, true)
  assert.equal(formatMemory(report.performance.memoryAfter), 'mem 10/20')
  assert.equal(formatMemory({ unavailable: 'empty' }), 'mem empty')
})

test('a missing memory profile is not rendered as a number', () => {
  assert.equal(formatMemory(null), 'mem unavailable')
  assert.equal(formatMemory({ system: {} }), 'mem unavailable')
})
