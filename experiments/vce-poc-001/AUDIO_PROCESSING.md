# VCE-POC-002 audio processing

Status: **HUMAN GATE PENDING**. Package 0.2.0 keeps the 0.1.2 capture path. Record and Play stay on the page. Analyze is new. This file is the format, decoder, signal, and performance record. It does not certify the microphone.

## Format verification

Source: [Watch recorded opus audio file format conversion](https://docs.zepp.com/docs/guides/faq/opus-to-mp3/).

The official Node script reads a big-endian uint32 length, then takes the payload from 8 bytes after that length. The documented PCM parameters, once a payload is decoded, are 16000 Hz, one channel, signed 16-bit little endian. The script does not name the four bytes between the length and the payload. This probe stores them as spare bytes and reports whether they are a single value, non-decreasing, or decreasing. Spare order does not accept or reject a frame.

A frame is accepted only when the length is from 1 through 1275 and the payload fits in the bytes already read. 1275 is the Opus packet maximum in RFC 6716. The FAQ does not print that cap. A longer length stops the walk and is reported as `length-out-of-range`. An unfinished tail is `zepp-framed-truncated`. `OggS` and `OpusHead` stay their own tokens and are not fed to the length walk.

No recording file has been copied off the Bip 6. On 2026-11-30 the founder analyzed one saved take on package 0.2.0. The watch reported 19,532 bytes through `readSync`, 392 `zepp-framed` packets, spare order `decreasing`, PCM `blocked no-device-decoder`, signal `unavailable pcm-blocked`, parse 193 ms, `SIM held`, and system memory `1465020/3145728`. The features line and playback after Analyze were not copied. Those readings are in [HARDWARE_TEST_MATRIX.md](HARDWARE_TEST_MATRIX.md). They do not include a copied file, so the desktop decoder has not run on this recording.

`readSync` walks the file in 512-byte reads. That is the parse path. `readFileSync` is compared with that walk only when the file is at most 8192 bytes. A larger file is reported as `skipped-size` rather than loaded whole. The note on screen is the result: `match`, `skipped-size`, `returned-string`, `undefined`, `length-mismatch`, `prefix-mismatch`, `unexpected-type`, or `threw`.

## Decoder compatibility

On-device PCM decoding is blocked.

- `@zos/media` records and plays an OPUS file. Its pages do not return samples.
- The official converter is a Node.js `opusscript` script, or the native `opus_demo` tool plus ffmpeg. Neither is part of the device runtime.
- [JavaScript support](https://docs.zepp.com/docs/guides/framework/device/js-support/) disallows `eval` and `new Function`. The device guides do not document WebAssembly.
- The watch sources do not import `opusscript`, WebAssembly, or `node:fs`.

The page therefore sets PCM to `blocked no-device-decoder`. It does not synthesize samples.

The desktop command `node tools/decode-reference.js <file>` runs the official loop with `opusscript` and then computes signal diagnostics from the decoded bytes. That command is a research reference. A desktop PCM result is not an on-watch result. If `opusscript` is missing, the command exits with `decoder-unavailable` and does not print levels.

## Signal diagnostics

`diagnosePcm16le` counts samples, duration at the supplied rate, RMS, peak absolute amplitude, and the fraction of samples at 32767 or -32768. It runs only when it receives an even, non-empty signed-16-bit buffer. The watch analysis does not call it. Signal and feature lines stay `unavailable` and `blocked`, both with reason `pcm-blocked`.

Local feature extraction needs those samples. It is blocked by the same decoder limit. This build does not estimate pitch, energy bands, or speech.

## Performance

The Analyze press records:

- `Parse`: `Date.now` after the read and walk, minus `Date.now` before it. The value is missing only when the clock call itself fails.
- `SIM held` or `SIM moved`: the simulated clock before and after the read. Analysis does not start, stop, or reset that clock.
- `mem used/total`: `getPerformance('memory')` from `@zos/app`, API_LEVEL 4.0, using `memory.system.used` and `memory.system.total`. Any other shape prints `mem unavailable` or the thrown message. The page does not fill in a number.

These figures are watch measurements only after A04 is copied from the device. A desktop decode time is not a watch latency.

## What stays unchanged

Record still creates the recorder on the first press, starts the simulated clock, and reaches `SAVED` only after a non-empty readable file. Play still waits for `SAVED`. Keys log, hold, and PTT stay on the page. The microphone permission remains `device:os.mic`. Nothing in this path calls the network, creates a match event, or recognizes speech.

## Watch procedure

Install 0.2.0 from the preview QR. Record a short take and wait for `SAVED`. Press Play and confirm the 0.1.2 playback still works. Press Analyze and copy every diagnostic line into A01–A04. Press Play again for A05. Press Record for a second take and confirm the analysis text clears for A06.

A numeric RMS, peak, sample count, or clipping ratio on the watch is a failure of this build. Those values belong to the desktop reference after a file is copied off the watch by a later, separate step.

## Alternative paths

The blocked decoder is the stopping point. A later experiment can add a file export that stays off the capture path, then run `tools/decode-reference.js` on the copied file. Putting the decoder on the phone or in the cloud is not part of this package. A pure-JS Opus decoder would still need an explicit runtime review. This build does not include one.
