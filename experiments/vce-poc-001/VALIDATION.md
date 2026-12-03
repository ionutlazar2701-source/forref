# Physical installation and validation

Status after the cloud build: **HUMAN GATE PENDING**.

Do not mark a row in [HARDWARE_TEST_MATRIX.md](HARDWARE_TEST_MATRIX.md) as passed from a simulator, a unit test, or another person's repository. Photograph the watch screen for every recording row. Keep the phone out of the capture itself; use it only to install, and only after the offline rows if you need a developer-mode screenshot.

## Safety

The official physical-button guide says a long hold can open power and reboot actions. During the button probe, use a short click and a hold of about one second. Do not hold a key, or both keys together, for five seconds or longer.

Stop a recording from the screen if a key probe does not stop it. The page also stops a recording at 60 seconds and then checks the file. That cap is a probe limit, not a match rule.

## What this environment already checked

From `experiments/vce-poc-001`:

```bash
npm test
```

That run is logic only. It is recorded in [CAPABILITY_REPORT.md](CAPABILITY_REPORT.md). It is not hardware validation.

The same workspace also ran `zeus build -t "Amazfit Bip 6"` and `zeus prune` with zeus 1.10.3. That produced a Bip 6 package. It did not open the simulator and it did not install a watch.

## Install on the founder machine

Requirements from the Zepp OS CLI guide: Node.js 14 or newer, and the Zepp app on the phone that is paired with the Amazfit Bip 6.

```bash
npm install -g @zeppos/zeus-cli
cd experiments/vce-poc-001
zeus --version
zeus build -t "Amazfit Bip 6"
zeus prune
zeus login
zeus preview
```

The icon file the current CLI reads is `assets/default/icon.png`. Keep it there.

A cloud run of that build command with zeus 1.10.3 and zpm 3.5.0 produced a `.zab` whose manifest lists only the three Bip 6 device sources above. The package is not in git. Build again on the test machine. `zeus preview` needs the founder's Zepp Open Platform login, which this workspace does not have.

`zeus login` and `zeus preview` need the founder's Zepp Open Platform account. This cloud workspace does not have that account. `zeus preview` is the real-device install path. `zeus dev` is the simulator path and needs the separate Zepp Device Simulator, which is not part of this workspace.

If `zeus build` fails while packaging icons after the Bip 6 `deviceSource` entries, record the full error. The third-party project `lefred/bip6-ideas` reported that failure on zeus 1.9.1. A fallback is a screen-only target (`st: "s"`, `dw: 390`) with the `deviceSource` lines removed. Do that only after the error is copied into the results, and do not treat a screen-only package as proof that it is limited to the Bip 6.

Official device targets in `app.json`:

| Variant | deviceSource |
| --- | --- |
| Amazfit Bip 6, Mainland China | 9765120 |
| Amazfit Bip 6 | 9765121 |
| Amazfit Bip 6 | 10158337 |

Source: [Device Basic Information](https://docs.zepp.com/docs/reference/related-resources/device-list/). `9765120` is the Mainland China id. The same page gives Bip 6 API_LEVEL 4.2, Zepp OS 5.0, a 390×450 square screen, and two physical keys.

## Developer mode

Official path, from [Zepp App Developer Mode](https://docs.zepp.com/docs/guides/tools/zepp-app/) and [Preview on a Watch](https://docs.zepp.com/docs/guides/quick-start/preview/):

1. Pair the Bip 6 in the Zepp app.
2. Open Profile, Settings, About. Tap the Zepp icon seven times until developer mode appears.
3. Open Profile, Bound Devices, scroll to Developer Mode.
4. Run `zeus preview`, choose the Bip 6 target, and scan the QR code with Developer Mode.
5. In Developer Mode, use Device information and write down the API_LEVEL shown for this watch.
6. Open `VCE POC 001` on the watch. The large phase line must read `IDLE` before any recording.

Developer Mode can also collect device logs and screenshots. Those actions use the phone. Use them after a capture when you want a copy of the evidence. Do not use them as a reason to keep the phone connected during the offline rows. To copy a recording, start log collection on the Mini Program log screen, press Export on the watch, then run `node tools/assemble-export-log.js` and `node tools/decode-reference.js` as written in [PERFORMANCE.md](PERFORMANCE.md).

The local app id `104206101` is only for this sideload. It is not a store id.

Package 0.1.0 reached `FAILED` on the first Record press with `arm-threw PERMISSION DENIED device os mic`. Package 0.1.1 declares `device:os.mic`. On that package the founder recorded and replayed audio, after pressing Clock on and then Record. Package 0.1.2 keeps the permission and performs both actions from Record. Scan the 0.1.2 preview QR. The installed package is the one that contains the permission and the combined control.

## How to read the page

The large word is the lifecycle phase: `IDLE`, `ARMING`, `RECORDING`, `STOPPING`, `VERIFYING`, `SAVED`, `FAILED`.

`SAVED` is the only success acknowledgement. It appears after the file size is greater than zero and the watch reads bytes back. `VERIFYING` is not success. A stop animation is not success.

`SIM` is the simulated clock. Record starts it and resets it. Stop freezes the number on screen. It moves only by the one-second callbacks that fire while a take is arming or recording. `REC` is the wall-clock span of the current recording, from `Date.now` on the watch. Neither number is match time.

`Keys log` is the default. Physical keys are printed in the lower log and do not start the microphone. `Keys hold` arms a long-press toggle. `Keys PTT` arms an unverified press-to-start and release-to-stop attempt. Change mode only from the on-screen key button.

`Play` runs only after `SAVED`. It asks the platform player to play the recorded file. A failure string stays on screen. Playback is not PCM decoding.

The `EN` / `RO` button changes the labels. Phase names stay in the state-machine tokens so the matrix can be compared.

The lower log includes `keys=`, `type=`, `src=`, and the screen size from `getDeviceInfo`, then the platform recorder state name when a recording is in progress. Copy that block into the matrix.

## Offline capture

Install first, while the phone is connected. Then, for the offline rows:

1. Leave the mini app open on `IDLE`.
2. Power the phone off, or move it out of Bluetooth range.
3. Record from the watch screen.
4. Read `SAVED` or `FAILED`, the byte size, and the header hex on the watch.
5. Turn the phone back on only after those values are written down.

If the watch will not stay inside the mini app, or will not record, without the phone, that result is a blocker. Write the exact phase and log line.

## After one saved file exists

This build does not copy the audio off the watch. Capture is not allowed to depend on the phone, and no export side service is included.

When a later, separate step copies a `vce-rec-N.opus` file onto a computer, run:

```bash
node tools/inspect-audio.js path/to/vce-rec-N.opus
```

The tool prints a container label. `pcmDecoded` stays false. `zepp-framed` means the official length-prefixed loop accepted the file. It does not produce PCM. Desktop PCM, when a file is copied off the watch, comes only from `node tools/decode-reference.js`. That command is a Node reference. It is not the watch decoder.

## What to send back

Fill the observation column in [HARDWARE_TEST_MATRIX.md](HARDWARE_TEST_MATRIX.md). Include the API_LEVEL from Developer Mode, the `src=` value, the phase, the size, the header hex, and the key names that actually arrived. Until those rows are filled from the Bip 6, the status remains **HUMAN GATE PENDING**.
