import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdtempSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import path from 'node:path'
import test from 'node:test'
import { fileURLToPath } from 'node:url'
import { encodeFrames } from './helpers.js'

test('the host inspector reports framing and refuses PCM', () => {
  const directory = mkdtempSync(path.join(tmpdir(), 'vce-poc-001-'))
  const file = path.join(directory, 'sample.opus')
  const bytes = encodeFrames([
    { packet: new Uint8Array([1, 2, 3, 4]), timestamp: 8 },
    { packet: new Uint8Array([5, 6, 7, 8]), timestamp: 9 },
  ])
  writeFileSync(file, bytes)
  const tool = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../tools/inspect-audio.js')
  const stdout = execFileSync(process.execPath, [tool, file], { encoding: 'utf8' })
  const report = JSON.parse(stdout)
  assert.equal(report.container, 'length-prefixed')
  assert.equal(report.packets, 2)
  assert.equal(report.pcm, 'not-decoded')
  assert.equal(report.pcmDecoded, false)
  assert.equal(report.size, bytes.length)
})
