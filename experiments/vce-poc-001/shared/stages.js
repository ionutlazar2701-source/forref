import { PCM_BLOCK } from './analysis.js'
import { summarizeCompressedDomain } from './compressed-domain.js'
import { classifyEncodedAudio } from './audio-probe.js'

export const HEX_SAMPLE_BYTES = 2048

export function parseBuffer(bytes, now, between) {
  const parseStarted = now()
  const classification = classifyEncodedAudio(bytes)
  const parseMs = now() - parseStarted
  if (typeof between === 'function') between()
  const featureStarted = now()
  const features = summarizeCompressedDomain(classification && classification.payload)
  const featureMs = now() - featureStarted
  return { classification, features, parseMs, featureMs }
}

export function buildAnalyzeReport(input) {
  const classification = input.classification
  return {
    kind: 'analyze',
    access: {
      bytesRead: Number(input.bytesRead) || 0,
      reads: Number(input.reads) || 0,
      method: 'readSync',
      compare: input.compare || 'not-run',
    },
    packets: classification
      ? {
        container: classification.container,
        count: classification.packets,
        spareOrder: classification.spareOrder || 'none',
        error: classification.error || '',
      }
      : null,
    pcm: PCM_BLOCK,
    signal: { state: 'unavailable', reason: 'pcm-blocked' },
    features: input.features || { available: false, reason: 'no-packets' },
    probe: input.probe || null,
    stages: {
      readMs: input.readMs,
      compareMs: input.compareMs,
      parseMs: input.parseMs,
      featureMs: input.featureMs,
    },
    memory: input.memory || {},
    clock: input.clock || {},
    exported: null,
  }
}

export function buildExportReport(input) {
  return {
    kind: 'export',
    stages: {
      readMs: input.readMs,
      appendSampleMs: input.appendSampleMs,
      joinSampleMs: input.joinSampleMs,
      sampleBytes: input.sampleBytes,
      encodeMs: input.encodeMs,
      writeMs: input.writeMs,
      logMs: input.logMs,
    },
    memory: input.memory || {},
    exported: input.exported || { note: 'not-run' },
  }
}

export function buildBenchReport(input) {
  return {
    kind: 'bench',
    syncReadMs: input.syncReadMs,
    syncBytes: input.syncBytes,
    empty: input.empty || null,
    yielded: input.yielded || null,
    sameBytes: input.sameBytes === true,
  }
}

export function usedNumber(memory) {
  const system = memory && memory.system
  if (!system || typeof system.used !== 'number' || typeof system.total !== 'number') return null
  return { used: system.used, total: system.total }
}
