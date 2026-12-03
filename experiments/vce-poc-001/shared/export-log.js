import { asBytes } from './labels.js'
import { fnv1a, hexJoin } from './export-record.js'

export const LOG_HEX_WIDTH = 64

export function exportLogLines(bytes, meta) {
  const view = asBytes(bytes)
  const checksum = meta && meta.checksum ? meta.checksum : fnv1a(view).toString(16)
  const hex = hexJoin(view)
  const parts = []
  for (let index = 0; index < hex.length; index += LOG_HEX_WIDTH) {
    parts.push(hex.slice(index, index + LOG_HEX_WIDTH))
  }
  const attempt = meta && meta.attempt !== undefined ? meta.attempt : 0
  const lines = [`vce-x B ${attempt} ${view.length} ${checksum} ${parts.length}`]
  for (let index = 0; index < parts.length; index += 1) {
    lines.push(`vce-x D ${index} ${parts[index]}`)
  }
  lines.push(`vce-x E ${checksum}`)
  return { lines, checksum, parts: parts.length, byteLength: view.length }
}

export function assembleExportLog(text) {
  const lines = String(text).split(/\r?\n/)
  let attempt = 0
  let byteLength = 0
  let checksum = ''
  let expectedParts = 0
  const parts = []
  let ended = ''
  for (let index = 0; index < lines.length; index += 1) {
    const line = lines[index].trim()
    if (line.indexOf('vce-x ') !== 0) continue
    const fields = line.split(' ')
    if (fields[1] === 'B' && fields.length >= 6) {
      attempt = Number(fields[2])
      byteLength = Number(fields[3])
      checksum = fields[4]
      expectedParts = Number(fields[5])
    } else if (fields[1] === 'D' && fields.length >= 4) {
      parts[Number(fields[2])] = fields[3]
    } else if (fields[1] === 'E') {
      ended = fields[2] || ''
    }
  }
  if (!checksum || ended !== checksum) return { ok: false, reason: 'end' }
  if (parts.length !== expectedParts) return { ok: false, reason: 'parts' }
  let hex = ''
  for (let index = 0; index < expectedParts; index += 1) {
    if (typeof parts[index] !== 'string') return { ok: false, reason: 'gap' }
    hex += parts[index]
  }
  if (hex.length !== byteLength * 2) return { ok: false, reason: 'length' }
  const body = new Uint8Array(byteLength)
  for (let index = 0; index < byteLength; index += 1) {
    const value = Number.parseInt(hex.slice(index * 2, index * 2 + 2), 16)
    if (!Number.isInteger(value) || value < 0 || value > 255) return { ok: false, reason: 'hex' }
    body[index] = value
  }
  if (fnv1a(body).toString(16) !== checksum) return { ok: false, reason: 'checksum' }
  return { ok: true, body, checksum, attempt, byteLength }
}
