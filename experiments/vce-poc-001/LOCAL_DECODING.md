# VCE-POC-002B local decoding feasibility

Status: **HUMAN GATE PENDING**. Package 0.2.2 kept this frame walk. The 3 December 2026 bench ran the four `Function` bodies and did not reproduce a 500 ms callback delay. Zepp-specific decoder development is suspended until a candidate can run with wasm and eval absent. Packet-header features remain the local path. The record is [PERFORMANCE.md](PERFORMANCE.md).

Verdict: **ALTERNATIVE LOCAL PROCESSING FEASIBLE**

On-device PCM decoding is not shown. Two opened decoder files are incompatible with a runtime that has no wasm object. That is a limit of those files. It is not a proof that every local approach is impossible. Packet-header features can be computed from the same bytes the watch already read.

## What was opened

| Candidate | Where it was opened | What the file does | Loaded on the watch |
| --- | --- | --- | --- |
| `opusscript` 0.1.1 script build | `node_modules/opusscript/build/opusscript_native_nasm.js` | Aborts with `no native wasm support detected` unless a wasm object exists. | No |
| `opusscript` 0.1.1 wasm build | `opusscript_native_wasm.js` plus `opusscript_native_wasm.wasm` | Instantiates a wasm object. | No |
| `opus-encdec` `libopus-decoder.js` | Host file, 642,382 bytes, not vendored | Published as plain script. The opened file still aborts when the wasm object is missing, calls `WebAssembly.instantiate`, and uses `Promise` `then()`. `eval(` and `new Function` were not in the file. | No |

The watch bundle does not import these files. Host file sizes from the opened copies are 593,293 bytes for the script build, 24,826 plus 317,635 bytes for the wasm build, and 642,382 bytes for the plain-script file. A watch decoder footprint for them is `not-loaded`. The compiled page in package 0.2.1 is `page/index.bin`, 35,332 bytes, and that file contains the probe name `WebAssembly` without an instantiate call and without the desktop package name.

## Documented limits, separate from the files

- The Recorder and Player references expose a file, start, stop, and events. They do not document a call that returns PCM samples. The page keeps PCM at `blocked no-device-decoder` and does not invent samples.
- The [JavaScript support](https://docs.zepp.com/docs/guides/framework/device/js-support/) page disallows `eval` and `new Function`, with the stated exception `new Function('return this')`. That page does not document a wasm object. This is a documented limit. Package 0.2.0 did not measure it on this Bip 6.
- The conversion FAQ's PCM rate, channel count, and sample type apply after a payload is decoded. They are not measurements of the watch file.

## What this package measures

Analyze still walks the file with `readSync` in 512-byte chunks. It now yields with `setTimeout` between chunks. The recording clock stays frozen after Stop. A separate `REF` counter advances on every one-second page tick, including while Analyze is in progress. `SIM frozen` means the recording clock did not move. It is not evidence that work and time overlapped. `REF +N` is that evidence. `N` can be 0 when the walk does not cross a one-second tick. The page prints the number it observed.

The first payload byte is read as an Opus table-of-contents byte (RFC 6716). The features line reports the dominant config, bandwidth label, frame length, mean payload size, mono and stereo packet counts, and a nominal duration. Nominal duration is a header sum. It is not a PCM duration. A code-3 packet without a usable frame count sets the duration to `incomplete` and does not print a number.

`Probe` calls the host objects for wasm, `eval`, and `Function`, and records a throw or an absent object as `no`. The result is a fact about the runtime that executed the probe. A desktop run of the same function sees the desktop objects. The Bip 6 result is the line copied from the watch.

`Export` writes `vce-export.txt` with `writeFileSync` when the file is at most 65,536 bytes. The text is `VCE1`, the byte length, an FNV-1a checksum, and hex. The page checks the text locally before writing. `node tools/decode-reference.js <file>` accepts that text or a raw framed file, checks the checksum, and decodes with the desktop reference. A passing desktop decode of a synthetic frame does not decode the watch recording. The real Bip 6 file has not been copied off the device.

`mem used/total` remains `getPerformance('memory')`. The page does not invent a delta. Peak watch memory during Analyze is the pair of readings the founder copies. System used/total is the whole runtime, not the parser alone.

## What remains on the watch

Install 0.2.1. Record, wait for `SAVED`, and press Analyze. Copy Access, Packets, PCM, Signal, Features, Probe, Parse, Export, and mem. Press Play for the playback check. Copy `vce-export.txt` off the watch only by a transfer you already have; this package does not add a phone or cloud path. Then run `node tools/decode-reference.js` on that file. Until that file is decoded, the desktop tool has not seen this recording.

Rows B01–B06 in [HARDWARE_TEST_MATRIX.md](HARDWARE_TEST_MATRIX.md) are the new readings. A01–A04 stay the 0.2.0 readings. On 0.2.0, `SIM held` was printed after Stop, so it did not show that the clock survived the parse.
