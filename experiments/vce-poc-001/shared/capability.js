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

export function probeHost(scope) {
  const global = scope || globalThis
  const result = {
    webAssembly: false,
    evalAllowed: false,
    functionConstructor: false,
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
    const FunctionCtor = global['Function']
    if (typeof FunctionCtor !== 'function') result.notes.push('function absent')
    else {
      const constructed = FunctionCtor('return 1')
      result.functionConstructor = constructed() === 1
    }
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
  const functionConstructor = source.functionConstructor === true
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
