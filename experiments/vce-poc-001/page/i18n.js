import { formatMemory } from '../shared/analysis.js'
import { formatDuration } from '../shared/labels.js'
import { usedNumber } from '../shared/stages.js'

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
    bench: 'Bench',
    analyzing: 'analyzing',
    exporting: 'exporting',
    benching: 'bench',
    fileHeld: 'file held',
    fileChanged: 'file changed',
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
    bench: 'Măsură',
    analyzing: 'analiză',
    exporting: 'export',
    benching: 'măsură',
    fileHeld: 'fișier ocupat',
    fileChanged: 'fișier schimbat',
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

export function renderClock(translate, simulatedMs, recordMs, wallMs, delayMs) {
  const wall = wallMs === undefined ? '' : `  ${translate('ref')} ${formatDuration(wallMs)}`
  const delay = delayMs === undefined ? '' : ` d${delayMs}`
  return `${translate('sim')} ${formatDuration(simulatedMs)}  ${translate('rec')} ${formatDuration(recordMs)}${wall}${delay}  ${translate('cap')}`
}

export function renderAnalysis(translate, report) {
  if (!report) return ''
  if (report.kind === 'export') return renderExportReport(translate, report)
  if (report.kind === 'bench') return renderBenchReport(report)
  const packetText = report.packets
    ? `${report.packets.count} ${report.packets.container} ${report.packets.spareOrder}${report.packets.error ? ` ${report.packets.error}` : ''}`
    : translate('none')
  const stages = report.stages || {}
  const simLine = report.clock && report.clock.simUnchanged ? translate('simFrozen') : translate('simMoved')
  const wall = report.clock && Number.isFinite(report.clock.wallMs) ? `${report.clock.wallMs} ms` : translate('none')
  const delay = report.clock && Number.isFinite(report.clock.intervalMaxDelayMs) ? report.clock.intervalMaxDelayMs : translate('none')
  return [
    `read ${ms(stages.readMs)} ${report.access.bytesRead} B n=${report.access.reads} ${report.access.compare} ${ms(stages.compareMs)}`,
    `parse ${ms(stages.parseMs)} ${packetText}`,
    `feat ${ms(stages.featureMs)} ${renderFeatures(translate, report.features).replace(`${translate('features')}: `, '')}`,
    `${translate('pcm')}: ${report.pcm.state} ${report.pcm.reason}`,
    `${translate('signal')}: ${report.signal.state} ${report.signal.reason}`,
    renderProbe(translate, report.probe),
    `${simLine} ${translate('ref')} ${wall} maxd ${delay}`,
    renderMemoryLine(report.memory),
  ].join('\n')
}

function renderExportReport(translate, report) {
  const stages = report.stages || {}
  const exported = report.exported || {}
  return [
    `${translate('export')}: ${exported.note || translate('none')} ${exported.path || ''} ${exported.checksum || ''}`,
    `read ${ms(stages.readMs)}`,
    `join ${ms(stages.encodeMs)} append${stages.sampleBytes} ${ms(stages.appendSampleMs)} join${stages.sampleBytes} ${ms(stages.joinSampleMs)}`,
    `write ${ms(stages.writeMs)} log ${ms(stages.logMs)} parts ${exported.parts || 0}`,
    renderMemoryLine(report.memory),
  ].join('\n')
}

function renderBenchReport(report) {
  const empty = report.empty && report.empty.summary ? report.empty.summary : { count: 0, mean: null, max: null }
  const yielded = report.yielded || { yieldMs: null, reads: 0, summary: { mean: null, max: null } }
  const summary = yielded.summary || { mean: null, max: null }
  return [
    `sync ${ms(report.syncReadMs)} ${report.syncBytes} B`,
    `empty n=${empty.count} avg ${ms(empty.mean)} max ${ms(empty.max)}`,
    `yield ${ms(yielded.yieldMs)} n=${yielded.reads || 0} avg ${ms(summary.mean)} max ${ms(summary.max)}`,
    `same ${report.sameBytes ? 'yes' : 'no'}`,
  ].join('\n')
}

function ms(value) {
  if (!Number.isFinite(value)) return 'na'
  return `${Math.round(value)} ms`
}

function renderMemoryLine(memory) {
  const names = ['before', 'read', 'parse', 'feat', 'encode', 'write', 'log']
  const parts = []
  let total = ''
  for (let index = 0; index < names.length; index += 1) {
    const name = names[index]
    const point = usedNumber(memory && memory[name])
    if (!point) continue
    parts.push(`${name} ${point.used}`)
    total = String(point.total)
  }
  if (parts.length === 0) return formatMemory(memory && (memory.after || memory.before))
  return `mem ${parts.join(' ')} / ${total}`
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
  const evalAllowed = probe.eval === true || probe.evalAllowed === true
  const trials = Array.isArray(probe.functionTrials) ? probe.functionTrials : []
  const trialText = trials.length
    ? trials.map((trial) => `${trial.id}=${trial.value}`).join(' ')
    : `fn ${flag(probe.functionConstructor)}`
  const body = probe.bodyExecuted === true ? 'body ran' : 'body not-shown'
  return `${translate('probe')}: wasm ${flag(probe.webAssembly)} eval ${flag(evalAllowed)} ${trialText} ${body}`
}

export function probeLabel(translate, mode) {
  if (mode === 'LONG_PRESS_TOGGLE') return translate('keysHold')
  if (mode === 'PRESS_RELEASE_ATTEMPT') return translate('keysPtt')
  return translate('keysLog')
}
