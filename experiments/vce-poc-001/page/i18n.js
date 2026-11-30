import { formatDuration } from '../shared/labels.js'

const TABLES = {
  en: {
    title: 'VCE-POC-001',
    lang: 'EN',
    record: 'Record',
    stop: 'Stop',
    clockOn: 'Clock on',
    clockOff: 'Clock off',
    play: 'Play',
    keysLog: 'Keys log',
    keysHold: 'Keys hold',
    keysPtt: 'Keys PTT',
    file: 'File',
    none: 'none',
    container: 'Container',
    pcm: 'PCM',
    pcmUnavailable: 'not decoded',
    sim: 'SIM',
    rec: 'REC',
    cap: 'cap 60s',
    playBlocked: 'play blocked until SAVED',
    deviceUnavailable: 'device info unavailable',
  },
  ro: {
    title: 'VCE-POC-001',
    lang: 'RO',
    record: 'Rec',
    stop: 'Stop',
    clockOn: 'Ceas pornit',
    clockOff: 'Ceas oprit',
    play: 'Redă',
    keysLog: 'Taste log',
    keysHold: 'Taste lung',
    keysPtt: 'Taste PTT',
    file: 'Fișier',
    none: 'nimic',
    container: 'Container',
    pcm: 'PCM',
    pcmUnavailable: 'nedecodat',
    sim: 'SIM',
    rec: 'REC',
    cap: 'limită 60s',
    playBlocked: 'redare blocată până la SAVED',
    deviceUnavailable: 'info dispozitiv indisponibilă',
  },
}

export function createTranslator(language) {
  const selected = TABLES[language] ? language : 'en'
  return function translate(key) {
    if (TABLES[selected][key]) return TABLES[selected][key]
    if (TABLES.en[key]) return TABLES.en[key]
    return key
  }
}

export function nextLanguage(language) {
  return language === 'en' ? 'ro' : 'en'
}

export function renderDetail(translate, snapshot) {
  const size = snapshot.size > 0 ? `${snapshot.size} B` : translate('none')
  const container = snapshot.container && snapshot.container.container
    ? snapshot.container.container
    : translate('none')
  const hex = snapshot.headerHex || translate('none')
  const packets = snapshot.container && snapshot.container.packets
    ? ` p=${snapshot.container.packets}`
    : ''
  const error = snapshot.error ? `\n${snapshot.error}` : ''
  return `${translate('file')}: ${size}\n${translate('container')}: ${container}${packets}\n${translate('pcm')}: ${translate('pcmUnavailable')}\n${hex}${error}`
}

export function renderClock(translate, simulatedMs, recordMs) {
  return `${translate('sim')} ${formatDuration(simulatedMs)}  ${translate('rec')} ${formatDuration(recordMs)}  ${translate('cap')}`
}

export function probeLabel(translate, mode) {
  if (mode === 'LONG_PRESS_TOGGLE') return translate('keysHold')
  if (mode === 'PRESS_RELEASE_ATTEMPT') return translate('keysPtt')
  return translate('keysLog')
}
