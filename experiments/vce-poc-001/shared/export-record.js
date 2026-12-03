import { asBytes } from './labels.js'

export const EXPORT_LIMIT = 65536

export function fnv1a(bytes) {
  const view = asBytes(bytes)
  let hash = 0x811c9dc5
  for (let index = 0; index < view.length; index += 1) {
    hash ^= view[index]
    hash = Math.imul(hash, 0x01000193)
  }
  return hash >>> 0
}

export function hexJoin(bytes) {
  const view = asBytes(bytes)
  const parts = new Array(view.length)
  for (let index = 0; index < view.length; index += 1) {
    parts[index] = view[index].toString(16).padStart(2, '0')
  }
  return parts.join('')
}

export function hexAppend(bytes) {
  const view = asBytes(bytes)
  let hex = ''
  for (let index = 0; index < view.length; index += 1) {
    hex += view[index].toString(16).padStart(2, '0')
  }
  return hex
}

export function encodeExport(bytes) {
  const view = asBytes(bytes)
  const checksum = fnv1a(view)
  const hex = hexJoin(view)
  return {
    text: `VCE1\n${view.length}\n${checksum.toString(16)}\n${hex}\n`,
    checksum,
    byteLength: view.length,
  }
}

export function decodeExport(text) {
  const lines = String(text).trim().split('\n')
  if (lines.length < 4 || lines[0] !== 'VCE1') return { ok: false, reason: 'magic' }
  const byteLength = Number(lines[1])
  const checksum = Number.parseInt(lines[2], 16)
  const hex = lines[3]
  if (!Number.isInteger(byteLength) || byteLength < 0 || hex.length !== byteLength * 2) {
    return { ok: false, reason: 'length' }
  }
  const body = new Uint8Array(byteLength)
  for (let index = 0; index < byteLength; index += 1) {
    const value = Number.parseInt(hex.slice(index * 2, index * 2 + 2), 16)
    if (!Number.isInteger(value) || value < 0 || value > 255) return { ok: false, reason: 'hex' }
    body[index] = value
  }
  if (fnv1a(body) !== checksum) return { ok: false, reason: 'checksum' }
  return { ok: true, body, checksum, byteLength }
}
