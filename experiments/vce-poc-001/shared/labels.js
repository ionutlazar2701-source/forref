export function toHex(bytes, max = 16) {
  const view = asBytes(bytes)
  const length = Math.min(view.length, max)
  let hex = ''
  for (let index = 0; index < length; index += 1) {
    hex += view[index].toString(16).padStart(2, '0')
  }
  return hex
}

export function formatDuration(milliseconds) {
  const totalSeconds = Math.max(0, Math.floor(Number(milliseconds) / 1000))
  const minutes = Math.floor(totalSeconds / 60)
  const seconds = totalSeconds % 60
  return `${String(minutes).padStart(2, '0')}:${String(seconds).padStart(2, '0')}`
}

export function asBytes(value) {
  if (value instanceof Uint8Array) return value
  if (value instanceof ArrayBuffer) return new Uint8Array(value)
  return new Uint8Array(0)
}
