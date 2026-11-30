import { asBytes } from './labels.js'

// Desktop reference only. The watch must not call this with invented samples.
export function diagnosePcm16le(bytes, sampleRate) {
  const view = asBytes(bytes)
  if (view.length < 2 || view.length % 2 !== 0) {
    return { available: false, reason: 'pcm-missing' }
  }
  if (!Number.isFinite(sampleRate) || sampleRate <= 0) {
    return { available: false, reason: 'sample-rate-missing' }
  }
  const samples = view.length / 2
  let sumSquares = 0
  let peak = 0
  let clips = 0
  for (let index = 0; index < view.length; index += 2) {
    let value = view[index] | (view[index + 1] << 8)
    if (value & 0x8000) value -= 0x10000
    const magnitude = value < 0 ? -value : value
    if (magnitude > peak) peak = magnitude
    if (value === 32767 || value === -32768) clips += 1
    sumSquares += value * value
  }
  return {
    available: true,
    samples,
    sampleRate,
    durationMs: Math.round((samples / sampleRate) * 1000),
    rms: Math.sqrt(sumSquares / samples),
    peak,
    clippingRatio: clips / samples,
  }
}
