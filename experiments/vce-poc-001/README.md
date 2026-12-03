# VCE-POC-001

Experimental offline audio capture for an Amazfit Bip 6 running Zepp OS.

This directory is a hardware feasibility probe for a future voice-control engine. It is not a match application. It does not import Match Core, it does not create match events, and it is not authorized for production integration or for merge into a production branch.

The git branch for this work is `cursor/vce-poc-001-audio-capture-535f`. The mission name `experiment/vce-poc-001` is the directory name.

Status: **HUMAN GATE PENDING**. Physical-device validation is **LOCAL GATE REQUIRED**. Cloud tests do not certify the microphone, the buttons, or the file that the watch firmware writes.

## What the page does

- The microphone controller is created only after a deliberate Record press.
- The screen shows `SAVED` only after `stat` reports a size above zero and a read returns bytes.
- Record starts the simulated clock. Stop freezes it. The clock counts one-second timer callbacks and is not match time.
- Physical keys are logged. They do not start a recording until the founder selects `Keys hold` or `Keys PTT` on screen.
- Encoded bytes are classified on the watch. PCM samples are not decoded.
- Nothing on the capture path calls the phone or the network.

## Logic checks

From this directory:

```bash
npm test
node tools/inspect-audio.js path/to/exported-file
```

`npm test` exercises the lifecycle, the persistence gate, the button mapping, the simulated clock, and the byte classifier. It does not open a microphone and it does not run the Zepp simulator.

## Device build

Installation and the physical test matrix are in [VALIDATION.md](VALIDATION.md) and [HARDWARE_TEST_MATRIX.md](HARDWARE_TEST_MATRIX.md). The evidence register is [CAPABILITY_REPORT.md](CAPABILITY_REPORT.md).

Package 0.1.2 recorded and replayed on the Bip 6. Package 0.2.0 parsed the official OPUS frame layout on the watch. Package 0.2.1 added packet-header features. Package 0.2.2 separates Analyze, Export, and Bench. The 3 December 2026 bench did not reproduce a 500 ms callback delay. Zepp-specific decoder development is suspended until a candidate can run with wasm and eval absent. The record is [PERFORMANCE.md](PERFORMANCE.md). PCM is still not decoded on the watch.
