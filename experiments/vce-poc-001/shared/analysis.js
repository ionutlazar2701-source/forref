export const WATCH_READ_FILE_LIMIT = 8192

export const PCM_BLOCK = Object.freeze({
  state: 'blocked',
  reason: 'no-device-decoder',
})

export function buildWatchAnalysis(input) {
  const classification = input.classification
  const packets = classification
    ? {
      container: classification.container,
      count: classification.packets,
      truncated: classification.truncated === true,
      spareOrder: classification.spareOrder || 'none',
      error: classification.error || '',
    }
    : null
  return {
    access: {
      bytesRead: Number(input.bytesRead) || 0,
      method: 'readSync',
      readFileSync: input.readFileSyncNote || 'not-run',
    },
    packets,
    pcm: PCM_BLOCK,
    signal: { state: 'unavailable', reason: 'pcm-blocked' },
    features: { state: 'blocked', reason: 'pcm-blocked' },
    performance: {
      parseMs: Number.isFinite(input.parseMs) ? input.parseMs : null,
      simBefore: input.simBefore,
      simAfter: input.simAfter,
      simUnchanged: input.simBefore === input.simAfter,
      memoryBefore: input.memoryBefore || { unavailable: 'not-run' },
      memoryAfter: input.memoryAfter || { unavailable: 'not-run' },
    },
  }
}

export function formatMemory(memory) {
  if (!memory || memory.unavailable) {
    return `mem ${memory && memory.unavailable ? memory.unavailable : 'unavailable'}`
  }
  const system = memory.system
  const used = system && typeof system.used === 'number' ? system.used : null
  const total = system && typeof system.total === 'number' ? system.total : null
  if (used === null || total === null) return 'mem unavailable'
  return `mem ${used}/${total}`
}
