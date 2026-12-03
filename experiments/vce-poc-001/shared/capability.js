// Facts from decoder files opened on the desktop host during VCE-POC-002B.
// A probe result is a fact about the runtime that ran the probe.
// It does not prove that every future decoder is impossible.
export const DECODER_CANDIDATES = Object.freeze([
  {
    name: 'desktop-opus-0.1.1',
    opened: true,
    requiresWasmObject: true,
    requiresEval: false,
    requiresPromise: false,
    nativeExtension: false,
    note: 'Both opened builds abort or instantiate through a wasm object.',
  },
  {
    name: 'opus-encdec-libopus-decoder',
    opened: true,
    requiresWasmObject: true,
    requiresEval: false,
    requiresPromise: true,
    nativeExtension: false,
    bytes: 642382,
    note: 'Opened host file is published as plain script, still aborts when the wasm object is missing, and uses Promise then(). Not bundled.',
  },
])

const FUNCTION_SOURCES = Object.freeze({
  1: [114, 101, 116, 117, 114, 110, 32, 49],
  2: [114, 101, 116, 117, 114, 110, 32, 50],
  add: [114, 101, 116, 117, 114, 110, 32, 49, 43, 49],
  this: [114, 101, 116, 117, 114, 110, 32, 116, 104, 105, 115],
})

function sourceText(codes) {
  let text = ''
  for (let index = 0; index < codes.length; index += 1) text += String.fromCharCode(codes[index])
  return text
}

function trialValue(value) {
  if (typeof value === 'function') return 'function'
  if (value === null) return 'null'
  if (typeof value === 'object') return 'object'
  return String(value)
}

export function probeFunctionBodies(FunctionCtor) {
  const trials = []
  const ids = ['1', '2', 'add', 'this']
  if (typeof FunctionCtor !== 'function') {
    for (let index = 0; index < ids.length; index += 1) {
      trials.push({ id: ids[index], value: 'absent' })
    }
    return { trials, bodyExecuted: false }
  }
  for (let index = 0; index < ids.length; index += 1) {
    const id = ids[index]
    try {
      const constructed = FunctionCtor(sourceText(FUNCTION_SOURCES[id]))
      trials.push({ id, value: trialValue(constructed()) })
    } catch (err) {
      trials.push({ id, value: 'threw' })
    }
  }
  const byId = {}
  for (let index = 0; index < trials.length; index += 1) byId[trials[index].id] = trials[index].value
  const bodyExecuted = byId['1'] === '1' && byId['2'] === '2' && byId.add === '2'
  return { trials, bodyExecuted }
}

export function probeHost(scope) {
  const global = scope || globalThis
  const result = {
    webAssembly: false,
    evalAllowed: false,
    functionConstructor: false,
    bodyExecuted: false,
    functionTrials: [],
    promise: false,
    notes: [],
  }
  try {
    const wasm = global.WebAssembly
    result.webAssembly = typeof wasm === 'object' && wasm !== null
  } catch (err) {
    result.notes.push(`wasm ${messageOf(err)}`)
  }
  try {
    const evalFn = global['eval']
    if (typeof evalFn !== 'function') result.notes.push('eval absent')
    else result.evalAllowed = evalFn('1+1') === 2
  } catch (err) {
    result.notes.push(`eval ${messageOf(err)}`)
  }
  try {
    const bodies = probeFunctionBodies(global['Function'])
    result.functionTrials = bodies.trials
    result.bodyExecuted = bodies.bodyExecuted
    result.functionConstructor = bodies.bodyExecuted
    if (!bodies.trials.length || bodies.trials[0].value === 'absent') result.notes.push('function absent')
  } catch (err) {
    result.notes.push(`function ${messageOf(err)}`)
  }
  try {
    result.promise = typeof global.Promise === 'function'
  } catch (err) {
    result.notes.push(`promise ${messageOf(err)}`)
  }
  return result
}

export function interpretProbe(probe) {
  const source = probe || {}
  const webAssembly = source.webAssembly === true
  const evalAllowed = source.evalAllowed === true || source.eval === true
  const functionConstructor = source.bodyExecuted === true || source.functionConstructor === true
  const promise = source.promise === true
  const candidatesBlocked = DECODER_CANDIDATES
    .filter((candidate) => candidate.opened && (
      (candidate.requiresWasmObject && !webAssembly) ||
      (candidate.requiresEval && !evalAllowed) ||
      (candidate.requiresPromise && !promise) ||
      candidate.nativeExtension
    ))
    .map((candidate) => candidate.name)
  return {
    webAssembly,
    eval: evalAllowed,
    functionConstructor,
    bodyExecuted: source.bodyExecuted === true,
    functionTrials: Array.isArray(source.functionTrials) ? source.functionTrials : [],
    promise,
    mediaPcm: 'not-documented',
    candidatesBlocked,
    notes: source.notes || [],
  }
}

function messageOf(err) {
  if (err && err.message) return err.message
  return String(err)
}
