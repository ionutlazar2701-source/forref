import { readFileSync } from 'node:fs'
import { classifyEncodedAudio } from '../shared/audio-probe.js'

const filePath = process.argv[2]
if (!filePath) {
  console.error('usage: node tools/inspect-audio.js <file>')
  process.exit(2)
}

const bytes = new Uint8Array(readFileSync(filePath))
const result = classifyEncodedAudio(bytes)
console.log(JSON.stringify({
  path: filePath,
  size: bytes.length,
  container: result.container,
  packets: result.packets,
  truncated: result.truncated,
  spareOrder: result.spareOrder,
  headerHex: result.headerHex,
  pcm: result.pcm,
  pcmDecoded: false,
  evidence: result.evidence,
  error: result.error,
}, null, 2))
