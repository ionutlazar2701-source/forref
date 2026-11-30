import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { existsSync, mkdtempSync, readFileSync, statSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { tmpdir } from 'node:os'
import path from 'node:path'
import test from 'node:test'
import { fileURLToPath } from 'node:url'
import { classifyEncodedAudio } from '../shared/audio-probe.js'
import { interpretProbe, probeHost } from '../shared/capability.js'
import { createElapsedReference, createSimulatedClock } from '../shared/clock.js'
import { runChunked } from '../shared/chunked.js'
import { decodeExport, encodeExport, fnv1a } from '../shared/export-record.js'
import { DOCUMENTED_PCM, decodeOfficialPayloads } from '../shared/reference-decode.js'
import { encodeFrames } from './helpers.js'

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')

test('yielded analysis advances an independent reference and leaves the recording clock stopped', () => {
  const clock = createSimulatedClock()
  const reference = createElapsedReference()
  clock.start()
  clock.addTick(1000)
  clock.stop()
  const frozen = clock.elapsed()
  let steps = 0
  let timing = null
  runChunked(
    [() => { steps += 1 }, () => { steps += 1 }],
    (next) => {
      reference.addTick(1000)
      next()
    },
    {
      now() { return steps * 5 },
      reference,
      done(result) { timing = result },
    },
  )
  assert.equal(steps, 2)
  assert.equal(clock.isRunning(), false)
  assert.equal(clock.elapsed(), frozen)
  assert.equal(timing.refAdvanced, true)
  assert.equal(timing.ticksAfter - timing.ticksBefore, 2)
  assert.equal(timing.error, null)
})

test('a code 3 packet without a count byte does not invent a duration', () => {
  const bytes = encodeFrames([{ packet: new Uint8Array([3]), timestamp: 1 }])
  const report = classifyEncodedAudio(bytes)
  assert.equal(report.container, 'zepp-framed')
  assert.equal(report.payload.nominalMs, null)
  assert.equal(report.payload.nominalState, 'incomplete')
})

test('export text round-trips into the desktop decoder', () => {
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
  const packet = new Uint8Array(codec.encode(Buffer.from(pcm), samples))
  const framed = encodeFrames([{ packet, timestamp: 20 }])
  const exported = encodeExport(framed)
  const restored = decodeExport(exported.text)
  assert.equal(restored.ok, true)
  assert.equal(restored.checksum, fnv1a(framed))
  const decoded = decodeOfficialPayloads(restored.body, (payload) => codec.decode(Buffer.from(payload)))
  assert.equal(decoded.ok, true)
  assert.equal(decoded.signal.samples, 320)

  const directory = mkdtempSync(path.join(tmpdir(), 'vce-export-'))
  const file = path.join(directory, 'vce-export.txt')
  writeFileSync(file, exported.text)
  const before = process.memoryUsage()
  const started = Date.now()
  const run = spawnSync(process.execPath, ['tools/decode-reference.js', file], {
    cwd: root,
    encoding: 'utf8',
  })
  const elapsedMs = Date.now() - started
  const after = process.memoryUsage()
  assert.equal(run.status, 0, run.stderr)
  const report = JSON.parse(run.stdout)
  assert.equal(report.decoded, true)
  assert.equal(report.export.byteLength, framed.length)
  assert.equal(report.signal.samples, 320)
  assert.ok(elapsedMs >= 0)
  assert.ok(after.heapUsed >= 0)
  assert.ok(before.rss > 0)

  const lines = exported.text.split('\n')
  lines[2] = '0'
  assert.equal(decodeExport(lines.join('\n')).reason, 'checksum')
})

test('a runtime without a wasm object blocks the opened decoder files', () => {
  const probe = probeHost({ eval: null, Function: null, Promise: undefined })
  assert.equal(probe.webAssembly, false)
  assert.equal(probe.evalAllowed, false)
  assert.equal(probe.functionConstructor, false)
  assert.equal(probe.promise, false)
  const verdict = interpretProbe(probe)
  assert.deepEqual(verdict.candidatesBlocked, ['desktop-opus-0.1.1', 'opus-encdec-libopus-decoder'])
  assert.equal(verdict.mediaPcm, 'not-documented')
})

test('opened host decoder files still name a wasm object', () => {
  const scriptBuild = path.join(root, 'node_modules/opusscript/build/opusscript_native_nasm.js')
  const wasmBuild = path.join(root, 'node_modules/opusscript/build/opusscript_native_wasm.js')
  const script = readFileSync(scriptBuild, 'utf8')
  const wasm = readFileSync(wasmBuild, 'utf8')
  assert.equal(script.includes('no native wasm support detected'), true)
  assert.equal(script.includes('WebAssembly'), true)
  assert.equal(wasm.includes('WebAssembly'), true)
  const sizes = {
    scriptBuild: statSync(scriptBuild).size,
    wasmBuild: statSync(wasmBuild).size,
    wasmBinary: statSync(path.join(root, 'node_modules/opusscript/build/opusscript_native_wasm.wasm')).size,
  }
  assert.ok(sizes.scriptBuild > 1000)
  assert.ok(sizes.wasmBinary > 1000)
  const plain = '/tmp/libopus-decoder.js'
  if (existsSync(plain)) {
    const text = readFileSync(plain, 'utf8')
    assert.equal(text.includes('no native wasm support detected'), true)
    assert.equal(text.includes('WebAssembly.instantiate'), true)
    assert.equal(text.includes('eval('), false)
    assert.equal(text.includes('new Function'), false)
    sizes.plainScript = statSync(plain).size
  }
  console.log(JSON.stringify({ decoderFootprintBytes: sizes }))
})
