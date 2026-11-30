import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { classifyEncodedAudio } from '../shared/audio-probe.js'
import { DOCUMENTED_PCM, decodeOfficialPayloads } from '../shared/reference-decode.js'

const filePath = process.argv[2]
if (!filePath) {
  console.error('usage: node tools/decode-reference.js <file>')
  process.exit(2)
}

const bytes = new Uint8Array(readFileSync(filePath))
const parsed = classifyEncodedAudio(bytes)
const started = Date.now()
let decoded
try {
  const require = createRequire(import.meta.url)
  const OpusScript = require('opusscript')
  const decoder = new OpusScript(DOCUMENTED_PCM.sampleRate, DOCUMENTED_PCM.channels, OpusScript.Application.AUDIO)
  decoded = decodeOfficialPayloads(bytes, (payload) => decoder.decode(Buffer.from(payload)))
} catch (err) {
  decoded = {
    ok: false,
    reason: `decoder-unavailable ${err && err.message ? err.message : err}`,
    frames: parsed.packets,
    pcm: null,
    signal: { available: false, reason: 'pcm-missing' },
  }
}
const elapsedMs = Date.now() - started

console.log(JSON.stringify({
  path: filePath,
  size: bytes.length,
  container: parsed.container,
  packets: parsed.packets,
  spareOrder: parsed.spareOrder,
  documentedPcm: DOCUMENTED_PCM,
  decoded: decoded.ok,
  reason: decoded.reason,
  signal: decoded.signal,
  elapsedMs,
  watchDecoder: 'blocked',
}, null, 2))
if (!decoded.ok) process.exitCode = 1
