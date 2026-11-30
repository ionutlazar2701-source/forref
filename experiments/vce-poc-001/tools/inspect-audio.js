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
  headerHex: result.headerHex,
  pcm: result.pcm,
  pcmDecoded: false,
  evidence: result.evidence,
}, null, 2))
