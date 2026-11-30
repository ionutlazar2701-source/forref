export const ProbeMode = Object.freeze({
  LOG_ONLY: 'LOG_ONLY',
  LONG_PRESS_TOGGLE: 'LONG_PRESS_TOGGLE',
  PRESS_RELEASE_ATTEMPT: 'PRESS_RELEASE_ATTEMPT',
})

export const PROBE_MODE_ORDER = Object.freeze([
  ProbeMode.LOG_ONLY,
  ProbeMode.LONG_PRESS_TOGGLE,
  ProbeMode.PRESS_RELEASE_ATTEMPT,
])

export function nextProbeMode(mode) {
  const index = PROBE_MODE_ORDER.indexOf(mode)
  const next = index < 0 ? 0 : (index + 1) % PROBE_MODE_ORDER.length
  return PROBE_MODE_ORDER[next]
}

export function labelConstant(value, table) {
  if (!table) return `unknown:${value}`
  const names = Object.keys(table)
  for (let index = 0; index < names.length; index += 1) {
    if (table[names[index]] === value) return names[index]
  }
  return `unknown:${value}`
}

export function interpretKey(mode, keyEvent, eventConstants) {
  const eventName = labelConstant(keyEvent, eventConstants)
  if (mode === ProbeMode.LONG_PRESS_TOGGLE && eventName === 'KEY_EVENT_LONG_PRESS') {
    return { action: 'toggle', preventDefault: true, eventName }
  }
  if (mode === ProbeMode.PRESS_RELEASE_ATTEMPT && eventName === 'KEY_EVENT_PRESS') {
    return { action: 'start', preventDefault: true, eventName }
  }
  if (mode === ProbeMode.PRESS_RELEASE_ATTEMPT && eventName === 'KEY_EVENT_RELEASE') {
    return { action: 'stop', preventDefault: true, eventName }
  }
  return { action: 'none', preventDefault: false, eventName }
}
