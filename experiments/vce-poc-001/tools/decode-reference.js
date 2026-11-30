import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { classifyEncodedAudio } from '../shared/audio-probe.js'
import { decodeExport } from '../shared/export-record.js'
import { DOCUMENTED_PCM, decodeOfficialPayloads } from '../shared/reference-decode.js'

const filePath = process.argv[2]
if (!filePath) {
  console.error('usage: node tools/decode-reference.js <file>')
  process.exit(2)
}

const loaded = loadRecording(readFileSync(filePath))
if (!loaded.ok) {
  console.log(JSON.stringify({ path: filePath, decoded: false, reason: loaded.reason, watchDecoder: 'blocked' }, null, 2))
  process.exit(1)
}
const bytes = loaded.bytes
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
  export: loaded.export,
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

function loadRecording(raw) {
  const view = new Uint8Array(raw)
  if (view.length >= 4 && view[0] === 0x56 && view[1] === 0x43 && view[2] === 0x45 && view[3] === 0x31) {
    const parsed = decodeExport(Buffer.from(view).toString('utf8'))
    if (!parsed.ok) return { ok: false, reason: `export-${parsed.reason}` }
    return {
      ok: true,
      bytes: parsed.body,
      export: { checksum: parsed.checksum.toString(16), byteLength: parsed.byteLength },
    }
  }
  return { ok: true, bytes: view, export: null }
}
