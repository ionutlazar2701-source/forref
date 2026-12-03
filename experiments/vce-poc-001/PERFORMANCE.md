# VCE-POC-002C performance isolation

Status: **HUMAN GATE PENDING**. Package 0.2.2 keeps the 0.1.2 capture path. Analyze no longer writes the export, and it no longer yields between reads.

## What 0.2.1 did on this Bip 6

Reported 3 December 2026, package 0.2.1, one Analyze press:

| Reading | Value |
| --- | --- |
| File | 30,992 bytes |
| Packets | 616 |
| Nominal header duration | 12,320 ms |
| wasm | no |
| eval | no |
| Function | yes |
| Analysis | 31,267 ms |
| REF | +1 |
| SIM | frozen |
| Export | written, checksum `6a2960` |
| System memory | 2,266,884 / 3,145,728 |

12,320 / 616 = 20. The nominal duration matches one 20 ms table-of-contents frame per packet. Payload bytes are 30,992 − (616 × 8) = 26,064, about 42 bytes each. That is the same shape as the 19,532-byte take from 30 November 2026.

Package 0.2.0 walked 19,532 bytes synchronously in 193 ms. Package 0.2.1 walked a similar file in 31,267 ms. The 0.2.1 press also yielded with `setTimeout(0)` after every 512-byte read and built the export hex by appending one byte at a time.

30,992 / 512 = 60 full chunks plus a 272-byte tail, so 61 reads. 31,267 / 61 = 513 ms per read. `REF +1` means the one-second callback was counted once while `Date.now` advanced 31 seconds. Those two figures belong to the same clogged callback queue. They do not show that packet parsing or the microphone became slower.

The hex append copies the growing string on every byte. That cost was inside the same press, so this table cannot yet say how many of the 31,267 ms were scheduling and how many were the export. Package 0.2.2 separates them.

## What 0.2.2 measures

Analyze, synchronous, file held until it returns:

- `read`: bounded `readSync` loop, chunk count, milliseconds
- `compare`: the existing whole-file compare, or `skipped-size` above 8,192 bytes
- `parse`: frame walk only
- `feat`: table-of-contents summary only
- memory snapshots named `before`, `read`, `parse`, and `feat`. These are `getPerformance` system used/total. A difference is a change in that snapshot, not a measured allocation.

Export, its own press, after the file is released:

- read again
- `append2048` and `join2048` on the first 2,048 bytes
- full hex with one join, then `writeFileSync` of `vce-export-<attempt>.txt`
- `console.log` lines `vce-x B`, `vce-x D`, and `vce-x E`
- memory after encode, write, and log

Bench, its own press:

- one synchronous read
- eight empty `setTimeout(0)` callbacks, with the delay from the ask to the callback
- one yielded read of the same file, with the same delay on every chunk
- whether the two reads returned the same byte count

`REF` on the clock is elapsed `Date.now` since the page opened. `d` is the latest one-second callback's lateness, and the analysis line `maxd` is the largest lateness seen. The recording `SIM` clock still counts callbacks only while a take is running.

Record, Play, Analyze, Export, and Bench refuse to start while one of those jobs holds the saved file. A refused Record does not increment the attempt and does not arm the recorder. The export path is `vce-export-<attempt>.txt`, not the `.opus` path.

## Function yes

Package 0.2.1 printed `fn yes` when `Function('return 1')()` returned 1. That is one call. It does not show that arbitrary source ran, and it does not show a wasm object or `eval`.

Package 0.2.2 builds four sources at runtime (`return 1`, `return 2`, `return 1+1`, `return this`) and prints each result. `body ran` requires the first three results to be `1`, `2`, and `2`. `return this` is the construction the JavaScript support page documents. A result of `1` for every source prints `body not-shown`.

## Retrieving the recording

The watch writes the export file and also prints the hex in the developer log. Capture still does not call the phone. When a log is available, from this directory:

```bash
node tools/assemble-export-log.js device-log.txt recording.opus
node tools/decode-reference.js recording.opus
```

The assembler checks the FNV-1a checksum. A desktop decode of that file is the first decode of this recording. Until that command is run, the desktop decoder has not seen it.

## Recommendation

Further on-device PCM decoder research is not justified on this firmware. wasm is absent, eval is absent, and the decoder files opened for 0.2.1 require a wasm object. `Function yes` is not a reason to resume that work.

Further Zepp work is justified only for the synchronous packet-header path and for one retrieved recording. The next watch pass should show whether synchronous Analyze is near the 193 ms result, and whether Bench's empty-callback delay and yielded-read delay account for the 31,267 ms. If they do, the regression is the per-chunk yield and the mixed export, and another decoder port still waits on wasm.
