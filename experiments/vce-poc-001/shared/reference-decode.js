import { readOfficialPayloads } from './audio-probe.js'
import { asBytes } from './labels.js'
import { diagnosePcm16le } from './signal.js'

export const DOCUMENTED_PCM = Object.freeze({
  sampleRate: 16000,
  channels: 1,
  encoding: 's16le',
  source: 'zepp-faq-opus-to-mp3',
})

// Desktop reference for the official Node conversion loop.
// The caller supplies the packet decoder. This module stays free of
// desktop packages so the watch bundle cannot pick one up.
export function decodeOfficialPayloads(bytes, decodePacket) {
  const extracted = readOfficialPayloads(bytes)
  if (!extracted.ok) {
    return {
      ok: false,
      reason: extracted.reason,
      frames: extracted.frames.length,
      pcm: null,
      signal: { available: false, reason: 'pcm-missing' },
    }
  }
  if (typeof decodePacket !== 'function') {
    return {
      ok: false,
      reason: 'decoder-missing',
      frames: extracted.frames.length,
      pcm: null,
      signal: { available: false, reason: 'pcm-missing' },
    }
  }
  const parts = []
  for (let index = 0; index < extracted.frames.length; index += 1) {
    const decoded = asBytes(decodePacket(extracted.frames[index].payload))
    if (decoded.length < 2 || decoded.length % 2 !== 0) {
      return {
        ok: false,
        reason: 'pcm-odd-length',
        frames: index,
        pcm: null,
        signal: { available: false, reason: 'pcm-odd-length' },
      }
    }
    parts.push(decoded)
  }
  const pcm = concat(parts)
  return {
    ok: true,
    reason: '',
    frames: extracted.frames.length,
    pcm,
    signal: diagnosePcm16le(pcm, DOCUMENTED_PCM.sampleRate),
  }
}

function concat(parts) {
  const total = parts.reduce((sum, part) => sum + part.length, 0)
  const merged = new Uint8Array(total)
  let offset = 0
  for (const part of parts) {
    merged.set(part, offset)
    offset += part.length
  }
  return merged
}
