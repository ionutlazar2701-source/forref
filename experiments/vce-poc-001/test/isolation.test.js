import assert from 'node:assert/strict'
import { readdirSync, readFileSync, statSync } from 'node:fs'
import path from 'node:path'
import test from 'node:test'
import { fileURLToPath } from 'node:url'

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')
const repoRoot = path.resolve(root, '../..')

const forbidden = [
  'match_core',
  'forref_match',
  'firebase',
  'fetch(',
  'XMLHttpRequest',
  'WebSocket',
  'app-side',
  'bg_service',
  'MessageBuilder',
  'device:os.mic',
  'http://',
  'https://',
]

test('the experiment is outside the Dart workspace', () => {
  const pubspec = readFileSync(path.join(repoRoot, 'pubspec.yaml'), 'utf8')
  assert.equal(pubspec.includes('vce-poc-001'), false)
  assert.equal(pubspec.includes('experiments/'), false)
})

test('experiment JavaScript does not reach Match Core, network, or a side service', () => {
  const files = listJs(root).filter((file) => !file.includes(`${path.sep}test${path.sep}`))
  assert.ok(files.length > 0)
  for (const file of files) {
    const source = readFileSync(file, 'utf8')
    for (const token of forbidden) {
      assert.equal(source.includes(token), false, `${path.relative(root, file)} contains ${token}`)
    }
  }
})

test('the manifest declares the microphone permission the watch named', () => {
  const manifest = JSON.parse(readFileSync(path.join(root, 'app.json'), 'utf8'))
  assert.deepEqual(manifest.permissions, ['data:os.device.info', 'device:os.mic'])
})

test('watch sources do not import the desktop Opus decoder', () => {
  const files = listJs(root).filter((file) => !file.includes(`${path.sep}test${path.sep}`) && !file.includes(`${path.sep}tools${path.sep}`))
  for (const file of files) {
    const source = readFileSync(file, 'utf8')
    const capabilityProbe = file.endsWith(`${path.sep}shared${path.sep}capability.js`)
    assert.equal(source.includes('opusscript'), false, path.relative(root, file))
    if (!capabilityProbe) {
      assert.equal(source.includes('WebAssembly'), false, path.relative(root, file))
    }
    assert.equal(source.includes('node:fs'), false, path.relative(root, file))
    assert.equal(source.includes('WebAssembly.instantiate'), false, path.relative(root, file))
  }
})

test('device imports stay in the device modules', () => {
  const shared = listJs(path.join(root, 'shared'))
  for (const file of shared) {
    const source = readFileSync(file, 'utf8')
    assert.equal(source.includes('@zos/'), false, path.relative(root, file))
  }
})

function listJs(directory) {
  const found = []
  for (const entry of readdirSync(directory)) {
    const full = path.join(directory, entry)
    if (entry === 'node_modules' || entry === 'dist') continue
    const info = statSync(full)
    if (info.isDirectory()) found.push(...listJs(full))
    else if (entry.endsWith('.js')) found.push(full)
  }
  return found
}
