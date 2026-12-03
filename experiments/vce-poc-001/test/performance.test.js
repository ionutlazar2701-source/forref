import assert from 'node:assert/strict'
import test from 'node:test'
import { probeFunctionBodies, probeHost } from '../shared/capability.js'
import { createWallReference } from '../shared/clock.js'
import { assembleExportLog, exportLogLines } from '../shared/export-log.js'
import { hexAppend, hexJoin } from '../shared/export-record.js'
import { buildAnalyzeReport, parseBuffer } from '../shared/stages.js'
import { measureSchedule, summarizeDelays } from '../shared/timing.js'
import { encodeFrames } from './helpers.js'

test('the wall reference records callback delay instead of counting fixed seconds', () => {
  let now = 0
  const reference = createWallReference(() => now)
  now = 1000
  reference.noteInterval(now, 1000)
  now = 5000
  reference.noteInterval(now, 1000)
  assert.equal(reference.callbacks(), 2)
  assert.equal(reference.elapsed(now), 5000)
  assert.equal(reference.lastDelay(), 3000)
  assert.equal(reference.maxDelay(), 3000)
})

test('schedule delays are measured from ask to callback', () => {
  let now = 10
  const pending = []
  measureSchedule((fn) => {
    pending.push(fn)
  }, () => now, 2, (result) => {
    assert.equal(result.summary.count, 2)
    assert.equal(result.summary.max, 9)
    assert.equal(result.delays[0], 5)
    assert.equal(result.elapsedMs, 14)
  })
  now = 15
  pending.shift()()
  now = 24
  pending.shift()()
})

test('delay summary stays empty without samples', () => {
  assert.equal(summarizeDelays([]).count, 0)
  assert.equal(summarizeDelays([]).mean, null)
})

test('analyze timing does not include an export', () => {
  const bytes = encodeFrames([{ packet: new Uint8Array([0x48, 1, 2, 3]), timestamp: 1 }])
  let now = 0
  const parsed = parseBuffer(bytes, () => {
    const current = now
    now += 5
    return current
  })
  const report = buildAnalyzeReport({
    bytesRead: bytes.length,
    reads: 1,
    readMs: 11,
    classification: parsed.classification,
    features: parsed.features,
    parseMs: parsed.parseMs,
    featureMs: parsed.featureMs,
  })
  assert.equal(report.kind, 'analyze')
  assert.equal(report.exported, null)
  assert.equal(report.stages.readMs, 11)
  assert.ok(report.stages.parseMs >= 5)
  assert.equal(report.features.available, true)
  assert.equal(report.pcm.state, 'blocked')
})

test('a Function result of 1 for every body is not treated as executed source', () => {
  function FunctionCtor() {
    return function () { return 1 }
  }
  const probe = probeFunctionBodies(FunctionCtor)
  assert.equal(probe.trials.find((trial) => trial.id === '2').value, '1')
  assert.equal(probe.bodyExecuted, false)
  const host = probeHost({ Function: FunctionCtor, eval: null })
  assert.equal(host.bodyExecuted, false)
  assert.equal(host.functionConstructor, false)
})

test('distinct Function results show that the body ran', () => {
  function FunctionCtor(source) {
    return function () {
      if (source.indexOf('+') >= 0) return 2
      if (source.endsWith('2')) return 2
      if (source.endsWith('1')) return 1
      return { global: true }
    }
  }
  const probe = probeFunctionBodies(FunctionCtor)
  assert.equal(probe.bodyExecuted, true)
  assert.equal(probe.trials.find((trial) => trial.id === 'this').value, 'object')
})

test('export log lines reassemble to the same bytes and checksum', () => {
  const bytes = encodeFrames([{ packet: new Uint8Array([0x48, 9, 8, 7]), timestamp: 4 }])
  const framed = exportLogLines(bytes, { attempt: 3 })
  const noise = `other log line\n${framed.lines.join('\n')}\nmore`
  const assembled = assembleExportLog(noise)
  assert.equal(assembled.ok, true)
  assert.equal(assembled.attempt, 3)
  assert.equal(assembled.checksum, framed.checksum)
  assert.deepEqual(assembled.body, bytes)
  assert.equal(hexAppend(bytes), hexJoin(bytes))
})
