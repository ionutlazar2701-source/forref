import { readFileSync, writeFileSync } from 'node:fs'
import { assembleExportLog } from '../shared/export-log.js'

const source = process.argv[2]
const target = process.argv[3]
if (!source || !target) {
  console.error('usage: node tools/assemble-export-log.js <device-log> <output-file>')
  process.exit(2)
}

const assembled = assembleExportLog(readFileSync(source, 'utf8'))
if (!assembled.ok) {
  console.log(JSON.stringify({ ok: false, reason: assembled.reason }))
  process.exit(1)
}
writeFileSync(target, assembled.body)
console.log(JSON.stringify({
  ok: true,
  attempt: assembled.attempt,
  byteLength: assembled.byteLength,
  checksum: assembled.checksum,
  output: target,
}))
