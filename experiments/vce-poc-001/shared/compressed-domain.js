// Bandwidth labels for Opus TOC config, RFC 6716 Table 2.
const BAND = [
  'NB', 'NB', 'NB', 'NB', 'MB', 'MB', 'MB', 'MB', 'WB', 'WB', 'WB', 'WB', 'SWB', 'SWB', 'FB', 'FB',
  'NB', 'NB', 'NB', 'NB', 'WB', 'WB', 'WB', 'WB', 'SWB', 'SWB', 'SWB', 'SWB', 'FB', 'FB', 'FB', 'FB',
]
const FRAME_MS = [
  10, 20, 40, 60, 10, 20, 40, 60, 10, 20, 40, 60, 10, 20, 10, 20,
  2.5, 5, 10, 20, 2.5, 5, 10, 20, 2.5, 5, 10, 20, 2.5, 5, 10, 20,
]

export function summarizeCompressedDomain(payload) {
  if (!payload || !payload.count) {
    return { available: false, reason: 'no-packets' }
  }
  let dominant = 0
  let dominantCount = 0
  let tie = false
  for (let config = 0; config < payload.configCounts.length; config += 1) {
    const count = payload.configCounts[config]
    if (count > dominantCount) {
      dominant = config
      dominantCount = count
      tie = false
    } else if (count === dominantCount && count > 0) {
      tie = true
    }
  }
  return {
    available: true,
    reason: '',
    source: 'opus-toc',
    packets: payload.count,
    sizeMin: payload.sizeMin,
    sizeMax: payload.sizeMax,
    sizeSum: payload.sizeSum,
    sizeMean: payload.sizeSum / payload.count,
    config: dominant,
    configTie: tie,
    band: BAND[dominant],
    frameMs: FRAME_MS[dominant],
    monoPackets: payload.monoPackets,
    stereoPackets: payload.stereoPackets,
    nominalMs: payload.nominalMs,
    nominalState: payload.nominalState,
  }
}
