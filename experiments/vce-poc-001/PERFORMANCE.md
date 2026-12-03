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

30,992 / 512 = 60 full chunks plus a 272-byte tail, so 61 reads. 31,267 / 61 = 513. That division is an average of the whole press, not a measured callback delay. `REF +1` means the one-second callback was counted once while `Date.now` advanced 31 seconds. Package 0.2.1 mixed the yielded reads and the hex export in that one press. The hex append copies the growing string on every byte. Package 0.2.2 separates the pieces. The bench below does not reproduce a 500 ms callback delay.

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

## What 0.2.2 showed on this Bip 6

Reported 3 December 2026, package 0.2.2, one saved take. Rows C01–C03 in [HARDWARE_TEST_MATRIX.md](HARDWARE_TEST_MATRIX.md).

| Reading | Value |
| --- | --- |
| File | 17,634 bytes |
| Packets | 332 |
| Nominal header duration | 6,640 ms |
| Read | 44 ms |
| Compare | 1 ms |
| Parse | 299 ms |
| Features | 1 ms |
| PCM | blocked |
| wasm | no |
| eval | no |
| Function trials | `1=1`, `2=2`, `add=2`, `this=object`, `body ran` |
| Bench sync | 42 ms |
| Bench yield | 151 ms |
| Empty callback avg / max | 5 ms / 28 ms |
| Yield callback avg / max | 3 ms / 26 ms |
| Same byte count | yes |
| Export full join | 2,037 ms |
| Export write | 19 ms |
| Export log | 85 ms |
| Export parts | 552 |
| Memory before Analyze | 2,250,876 |
| Memory after features | 2,275,444 |
| System total | 3,145,728 |

6,640 / 332 = 20. The nominal duration again matches one 20 ms table-of-contents frame per packet. 17,634 / 32 = 551.0625, so a 32-byte log line rounds up to 552 parts. The part count matches the file size. It is not a copy of the bytes.

System used moved from 2,250,876 to 2,275,444 between the before snapshot and the after-features snapshot, a change of 24,568 bytes. Both numbers are `getPerformance` system snapshots. The change is not a measured allocation of the parser.

`maxd`, the export checksum, and the 2,048-byte append and join samples were not copied. C04 and C05 were not run.

## Scheduling hypothesis

The 513 ms figure came from dividing the 0.2.1 wall time by the chunk count. This bench measured the callbacks. Empty `setTimeout(0)` delays were 5 ms on average and 28 ms at most. Yielded-read delays were 3 ms on average and 26 ms at most. The yielded read of this file took 151 ms, against 42 ms for the synchronous read. That gap fits a few milliseconds per chunk. It does not reproduce a 500 ms callback delay.

On this take the large costs are elsewhere. Parse took 299 ms. The full hex join took 2,037 ms. The file write took 19 ms and emitting the log took 85 ms. Read took 44 ms and the feature summary took 1 ms.

The 0.2.1 press of 31,267 ms still mixed yielded reads with a full-file hex append. This bench removes per-chunk scheduling as the explanation of that wall time. It does not assign the 31,267 ms to a single remaining line inside that older build.

## Function body execution

This firmware ran four sources built at runtime:

- `return 1` returned 1
- `return 2` returned 2
- `return 1+1` returned 2
- `return this` returned an object

`body ran` is that result. It shows the `Function` constructor executed those strings on this Bip 6. wasm is still no. eval is still no. The opened Opus decoder files still require a wasm object, and they are not loaded. Body execution of these four strings is not a compatible Opus decoder and is not speech recognition.

## Retrieving the recording

Capture does not call the phone. The export text is a developer log, collected afterwards. [Zepp App Developer Mode](https://docs.zepp.com/docs/guides/tools/zepp-app/) says the log screen is opened from the Mini Program icon, and the bottom-right button starts collection. Start collection before pressing Export, then run the saved mini app so the new lines are included.

1. Leave the saved take on the watch.
2. In the Zepp app, open Developer Mode, open the Mini Program log screen, and start collection.
3. On the watch, press Export. The page should show `join`, `write`, `log`, and a part count.
4. Copy the log text. The lines look like `vce-x B <attempt> <length> <checksum> <parts>`, then `vce-x D <index> <hex>`, then `vce-x E <checksum>`.
5. From `experiments/vce-poc-001`:

```bash
node tools/assemble-export-log.js device-log.txt recording.opus
node tools/decode-reference.js recording.opus
```

The assembler checks the FNV-1a checksum before it writes `recording.opus`. `decode-reference.js` is the desktop decoder. A `decoded: true` result from that command is the first desktop decode of a Bip 6 file. The 3 December 2026 report includes the part count and not the log text, so that command has not been run on this recording. C05 stays pending.

## Disposition

Zepp-specific decoder development is suspended unless a credible decoder candidate is identified that can run with wasm absent and eval absent. The four `Function` results above are not that candidate.

Packet-header features ran on the watch: 332 packets, nominal duration 6,640 ms, feature step 1 ms. PCM stays `blocked`. Speech recognition was not implemented. This result does not say that on-device speech recognition is impossible.

## Remaining limits

- C04, the file-held Record refusal, has not been pressed on the watch.
- C05, assembling a real log and decoding it, has not been run.
- The 0.2.1 wall time of 31,267 ms is no longer explained as a 500 ms callback. The full-file hex join is the largest cost measured on 0.2.2.
- No production integration and no Match Core change. A phone is used only when someone chooses to collect the developer log. There is no silent phone or cloud fallback.
