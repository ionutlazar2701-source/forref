import { formatMemory } from '../shared/analysis.js'
import { formatDuration } from '../shared/labels.js'

const TABLES = {
  en: {
    title: 'VCE-POC-001',
    lang: 'EN',
    record: 'Record',
    stop: 'Stop',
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
    analyze: 'Analyze',
    analyzeBlocked: 'analyze blocked until SAVED',
    access: 'Access',
    packets: 'Packets',
    signal: 'Signal',
    features: 'Features',
    parse: 'Parse',
    simHeld: 'SIM held',
    simMoved: 'SIM moved',
    simFrozen: 'SIM frozen',
    ref: 'REF',
    probe: 'Probe',
    export: 'Export',
    analyzing: 'analyzing',
    deviceUnavailable: 'device info unavailable',
  },
  ro: {
    title: 'VCE-POC-001',
    lang: 'RO',
    record: 'Rec',
    stop: 'Stop',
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
    analyze: 'Analiză',
    analyzeBlocked: 'analiză blocată până la SAVED',
    access: 'Acces',
    packets: 'Pachete',
    signal: 'Semnal',
    features: 'Caracteristici',
    parse: 'Parsare',
    simHeld: 'SIM fix',
    simMoved: 'SIM mutat',
    simFrozen: 'SIM înghețat',
    ref: 'REF',
    probe: 'Probă',
    export: 'Export',
    analyzing: 'analiză',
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

export function renderClock(translate, simulatedMs, recordMs, referenceMs) {
  const reference = referenceMs === undefined ? '' : `  ${translate('ref')} ${formatDuration(referenceMs)}`
  return `${translate('sim')} ${formatDuration(simulatedMs)}  ${translate('rec')} ${formatDuration(recordMs)}${reference}  ${translate('cap')}`
}

export function renderAnalysis(translate, report) {
  if (!report) return ''
  const packetText = report.packets
    ? `${report.packets.count} ${report.packets.container} ${report.packets.spareOrder}${report.packets.error ? ` ${report.packets.error}` : ''}`
    : translate('none')
  const parseMs = report.performance.parseMs === null ? translate('none') : `${report.performance.parseMs} ms`
  const refTicks = report.performance.refTicksAfter - report.performance.refTicksBefore
  const simLine = report.performance.simUnchanged ? translate('simFrozen') : translate('simMoved')
  return [
    `${translate('access')}: ${report.access.bytesRead} B ${report.access.method} ${report.access.readFileSync}`,
    `${translate('packets')}: ${packetText}`,
    `${translate('pcm')}: ${report.pcm.state} ${report.pcm.reason}`,
    `${translate('signal')}: ${report.signal.state} ${report.signal.reason}`,
    renderFeatures(translate, report.features),
    renderProbe(translate, report.probe),
    `${translate('parse')}: ${parseMs} ${translate('ref')} +${refTicks} ${simLine}`,
    renderExport(translate, report.exported),
    formatMemory(report.performance.memoryAfter),
  ].join('\n')
}

function renderFeatures(translate, features) {
  if (!features || features.available !== true) {
    const reason = features && features.reason ? features.reason : translate('none')
    return `${translate('features')}: ${reason}`
  }
  const mean = Number.isFinite(features.sizeMean) ? Math.round(features.sizeMean) : 0
  const nominal = features.nominalMs === null || features.nominalMs === undefined
    ? features.nominalState
    : `${features.nominalMs} ms`
  return `${translate('features')}: toc c${features.config} ${features.band} ${features.frameMs} mean ${mean} ${features.monoPackets}m/${features.stereoPackets}s ${nominal}`
}

function renderProbe(translate, probe) {
  if (!probe) return `${translate('probe')}: ${translate('none')}`
  const flag = (value) => (value ? 'yes' : 'no')
  return `${translate('probe')}: wasm ${flag(probe.webAssembly)} eval ${flag(probe.eval)} fn ${flag(probe.functionConstructor)}`
}

function renderExport(translate, exported) {
  if (!exported) return `${translate('export')}: ${translate('none')}`
  const checksum = exported.checksum ? ` ${exported.checksum}` : ''
  const length = exported.byteLength ? ` ${exported.byteLength}` : ''
  return `${translate('export')}: ${exported.note}${checksum}${length}`
}

export function probeLabel(translate, mode) {
  if (mode === 'LONG_PRESS_TOGGLE') return translate('keysHold')
  if (mode === 'PRESS_RELEASE_ATTEMPT') return translate('keysPtt')
  return translate('keysLog')
}
