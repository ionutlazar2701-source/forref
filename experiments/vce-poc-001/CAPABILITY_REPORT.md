# VCE-POC-001 platform capability report

Experimental technical research. Founder-authorized. Production integration is not authorized.

The phone remains the match product. This probe does not change that order, and it does not change Match Core or frozen domain semantics. The implementation lives only in `experiments/vce-poc-001/`.

Status: **HUMAN GATE PENDING**. Physical smartwatch behavior is **LOCAL GATE REQUIRED**.

## Evidence classes

| Class | Meaning in this report |
| --- | --- |
| Documented | Read from the official Zepp OS documentation pages cited below. |
| Logic | Executed in this workspace by `npm test`. No microphone and no watch. |
| Reference | Behavior described by `lefred/bip6-ideas`. Not treated as proof for this build. |
| Simulator | A Zepp Device Simulator session. None was run here. |
| Physical | Observed on an Amazfit Bip 6. None was observed here. |

## Repository boundary

Inspected for this task: the workspace layout, `pubspec.yaml`, `docs/platforms.md`, `docs/hardware-test-matrix.md`, and `docs/local-gates.md`.

The Dart workspace lists `packages/match_core`, `packages/forref_match_core`, `packages/forref_match_persistence`, `packages/forref_match_benchmark`, and `apps/referee_phone`. This experiment is not in that list. Its JavaScript does not import those packages, Firebase, HTTP, or a Side Service. `npm test` checks that boundary.

No match event is created. The simulated clock is a counter of timer callbacks on this page. It is not temporal authority and it is not written to Match Memory.

## Target hardware, documented

[Device Basic Information](https://docs.zepp.com/docs/reference/related-resources/device-list/) lists Amazfit Bip 6 as:

- Latest API_LEVEL 4.2
- Latest Zepp OS 5.0
- deviceSource `9765120` (Mainland China), `9765121`, and `10158337`
- Square screen, radius 86, resolution 390 × 450
- 2 physical keys

`app.json` targets those three deviceSource values, `designWidth` 390, `minVersion` 4.2.0. The same official table lists Amazfit Active 2 (Square) at 390 × 450 with different deviceSource values. This package does not target that watch.

The page calls `getDeviceInfo` from `@zos/device`. The official page documents permission `data:os.device.info` and the fields `width`, `height`, `keyNumber`, `keyType`, and `deviceSource`. `app.json` declares that code, and, from the 0.1.0 watch result, `device:os.mic`. The on-screen line is what H02 must copy. The table above is not a substitute for that reading.

## Recorder, documented

[Recorder](https://docs.zepp.com/docs/reference/device-app-api/newAPI/media/Recorder/) and [create](https://docs.zepp.com/docs/reference/device-app-api/newAPI/media/create/), API_LEVEL 3.0:

- `create(id.RECORDER)` returns the controller.
- `setFormat(codec.OPUS, { target_file })` is the documented format. The page says `codec.OPUS` is currently supported.
- `target_file` is a mini-app `data` path, for example `data://record.opus`.
- `start()` and `stop()` take no arguments.
- Events are `START` and `STOP`. The start callback receives `boolean | undefined`.
- States are `IDLE`, `PREPARING`, `STARTING`, and `RECORDING`.
- `getStatus()` returns one of those state values. The documentation does not publish the numeric values, so this app compares `recorder.state` at runtime and prints `unknown:<number>` when the value matches none of them.

The Recorder page does not document a PCM buffer, a sample rate, a channel count, or a microphone permission code. [API Permission Control](https://docs.zepp.com/docs/guides/framework/device/permission/) says an API that needs authorization documents its permission code, and that a firmware rejection names the code to add to `permissions`. On 2026-11-30 the Bip 6 rejected `start()` with `arm-threw PERMISSION DENIED device os mic`. Package 0.1.1 therefore declares `device:os.mic` next to `data:os.device.info`. The permission string stays in `app.json`. The page does not call `queryPermission` or `requestPermission`: the same guide says the production firmware has no dynamic-privilege section, and that adding the code to `app.json` completes the request. If 0.1.1 repeats the same rejection, that is new evidence for a runtime request.

[Zepp OS 3.0 New Features](https://docs.zepp.com/docs/guides/version-info/new-features-30/) describes the multimedia interface as file-based audio in MP3. The Recorder reference instead says the supported recorder codec is OPUS. This probe follows the Recorder reference and does not call an undocumented MP3 recorder.

The official `create` example also constructs a player with `setSource(player.source.FILE, { file })` and `prepare()`. The Chinese media reference says file playback supports MP3 and OPUS recorded by the audio API: [media](https://docs.zepp.com/zh-cn/docs/reference/device-app-api/newAPI/media/). Play is a separate button, enabled in the UI only after `SAVED`. It is an encoded-file probe. It is not a PCM decoder. H15 is the audible result, and it has not been run.

## Lifecycle

The page states are `IDLE`, `ARMING`, `RECORDING`, `STOPPING`, `VERIFYING`, `SAVED`, and `FAILED`.

`create(id.RECORDER)` runs inside the first Record press, not while the page is idle. `start()` runs only from that press, from the armed long-press probe, or from the armed press-release probe. There is no background service and no widget that opens the microphone. Whether `create` itself powers the microphone is not stated in the Recorder page. H01 is the observation.

`SAVED` is set only when a stat result has `size > 0` and a read returns at least one byte. The stop callback, a status JSON phase, and a `true` start callback do not acknowledge success. The logic tests cover an empty file, an unreadable file, a start value other than `true`, a missing start callback, page destruction, and a resume that ignores a stored `SAVED` flag when the file is gone.

After `STOP`, the app checks the file immediately and then up to two more times, 250 ms apart. A missing start callback fails after 5 seconds. A missing stop callback still runs the file check once the 5-second stop wait ends. A recording that is still active at 60 seconds is stopped and then checked. Those limits are probe policy.

On page destruction the app calls `stop()` if a controller exists and moves to `FAILED` with `page-destroyed`. It does not acknowledge `SAVED` in that call. The next open reads `vce-status.json` only to learn the path, then stats and reads the audio again.

File tools used, all documented from API_LEVEL 2.0: [statSync](https://docs.zepp.com/docs/reference/device-app-api/newAPI/fs/statSync/), [readSync](https://docs.zepp.com/docs/reference/device-app-api/newAPI/fs/readSync/), [closeSync](https://docs.zepp.com/docs/reference/device-app-api/newAPI/fs/closeSync/), [writeFileSync](https://docs.zepp.com/docs/reference/device-app-api/newAPI/fs/writeFileSync/), and [readFileSync](https://docs.zepp.com/docs/reference/device-app-api/newAPI/fs/readFileSync/). The [file-system guide](https://docs.zepp.com/docs/guides/framework/device/fs/) says API 3.0 accepts a `data://` prefix. `statSync` examples use a path relative to `/data`. The probe tries the `data://` path and the relative path, and the successful path is the one that reported a size.

## Physical buttons, documented and unproven

[onKey](https://docs.zepp.com/docs/reference/device-app-api/newAPI/interaction/onKey/), API_LEVEL 2.0, registers one callback. Returning `true` asks the system to skip the default key behavior. Names include `KEY_BACK`, `KEY_SELECT`, `KEY_HOME`, `KEY_UP`, `KEY_DOWN`, and `KEY_SHORTCUT`. Events include click, long-press, double-click, press, and release. The documentation does not say which name the Bip 6 keys emit.

[Physical buttons](https://docs.zepp.com/docs/designs/interaction/physical-buttons/) says JS applications do not have permission to intercept a tap, and do have permission to intercept a long press of one second or of five seconds. A five-second hold is also described as a power or reboot action. The probe therefore defaults to log-only: keys are printed, `preventDefault` stays false, and the microphone stays off. `Keys hold` maps only `KEY_EVENT_LONG_PRESS` to a toggle and returns true for that event. `Keys PTT` maps `KEY_EVENT_PRESS` and `KEY_EVENT_RELEASE` and is labeled unverified because the design guide does not grant tap interception. H11–H14 are the physical results. None are known yet.

## Encoded audio and PCM

Documented access to encoded audio is the recorder file plus `readSync`. This app reads the file in 512-byte chunks, keeps a 16-byte header hex on screen, and walks the bytes.

Documented PCM access: none found on the Recorder or media create pages. The classifier returns `pcm: "not-decoded"` for every container. The host command `node tools/inspect-audio.js <file>` does the same and prints `pcmDecoded: false`. Package 0.2.0 follows the official conversion layout and records the decoder block in [AUDIO_PROCESSING.md](AUDIO_PROCESSING.md).

Container tokens this build can print:

| Token | Rule |
| --- | --- |
| `ogg` | First bytes are `OggS`. |
| `opus-head` | First bytes are `OpusHead`. |
| `zepp-framed` | The whole buffer splits into frames of a big-endian uint32 length, four spare bytes, then a payload of that length. The length must be 1–1275. The spare bytes are not a validity check. |
| `zepp-framed-truncated` | At least one such frame, with an incomplete tail. |
| `zepp-framed-broken` | One valid frame, then a length outside 1–1275. |
| `unknown` | None of the above. |

The frame layout is the loop in [Watch recorded opus audio file format conversion](https://docs.zepp.com/docs/guides/faq/opus-to-mp3/). That page skips the four spare bytes. An earlier probe treated those bytes as a timestamp and called the result a hypothesis. A matching walk is not PCM and is not a measured sample rate.

H16 records the token from a real file. A full-file host run waits until a file is copied off the watch. This build does not include that copy.

## Runtime diagnostics and the simulated clock

[setInterval](https://docs.zepp.com/docs/reference/device-app-api/newAPI/global/setInterval/) and [setTimeout](https://docs.zepp.com/docs/reference/device-app-api/newAPI/global/setTimeout/) are global and start at API_LEVEL 2.0. The page uses them for the file-check delays, the 60-second cap, and a one-second display tick.

The simulated clock adds 1000 only while a take is `ARMING` or `RECORDING` and a callback arrives. Record enters that phase and resets the clock. Stop, failure, and the 60-second cap leave the phase and freeze the displayed value. The clock does not read the recorder. `REC` uses `Date.now` around the recording interval. `Date.now` is not given a dedicated page in the recorder documents; if it is missing, session setup fails visibly with `Date.now-missing`. H07 compares both figures with a stopwatch.

[setPageBrightTime](https://docs.zepp.com/docs/reference/device-app-api/newAPI/display/setPageBrightTime/) keeps this page lit for 600000 ms so the founder can read the log. The official result `0` means the call was accepted. Any other result is printed. The setting ends when the page is destroyed. This is screen time, not a background microphone.

`console.log` lines are prefixed with `vce`. [Developer Mode](https://docs.zepp.com/docs/guides/tools/zepp-app/) can collect device logs through the phone. The on-screen log is the record that does not require the phone. `debug` in `app.json` is false.

## Reference project

[lefred/bip6-ideas](https://github.com/lefred/bip6-ideas) is a Zepp OS mini app that records on a Bip 6 and then uploads through a phone Side Service. Useful, and not copied as authority:

- Its recorder adapter calls the same documented `create` / `setFormat(codec.OPUS)` / `start` / `stop` sequence.
- Its README says the local CLI cache names the Bip 6 `pamir`, 390×450, max API 4.2, on zeus 1.9.1. `pamir` is not a name on the official device list page. The resolution and API_LEVEL match that list.
- It reports that adding Bip 6 `deviceSource` entries broke icon packaging on zeus 1.9.1. This package still uses the official ids, because the preview guide selects a target by device. The build log below records what this workspace's CLI did.
- It sends audio through the phone and a server. That path is excluded. Capture here has no Side Service, no `fetch`, and no upload.
- Its manifest lists permission strings that the Recorder page does not. This package now declares one of them, `device:os.mic`, because the Bip 6 named that code. The other strings from that manifest stay excluded.
- Its Opus-to-Ogg converter is the source of the framing hypothesis above. It is not run on the watch and it does not declare a recording successful.

## Logic executed in this workspace

Command: `npm test` in `experiments/vce-poc-001`.

Result: 36 tests passed, 0 failed. Covered areas: lifecycle acknowledgement, empty and unreadable files, start rejection, start timeout, the 60-second cap, destroy-without-save, resume re-check, the official frame walk, button modes, simulated-clock ticks, the record-started clock, watch analysis blocking, desktop PCM diagnostics, host inspector output, and the import boundary.

Not executed here:

- Zepp Device Simulator (`zeus dev` plus the simulator application).
- `zeus preview` on a watch.
- Any microphone, speaker, or physical key.

## Build executed in this workspace

Command, from `experiments/vce-poc-001`, with zeus 1.10.3 and zpm 3.5.0 on Node 22.23.4:

```bash
zeus build -t "Amazfit Bip 6"
zeus prune
```

Result: the packager selected device sources `9765120`, `9765121`, and `10158337`, bundled 2 JavaScript files, resized the icon to 124 pixels, and wrote a `.zab` under `dist/`. `zeus prune` removed the intermediate `.ip-package`. The remaining manifest lists only those three Bip 6 device sources.

The icon path the CLI checks for the `default` target is `assets/default/icon.png`. A first attempt with the icon under `assets/default.s/` failed with `The icon in app.json is empty or the image does not exist`.

The reference project's zeus 1.9.1 report, that Bip 6 `deviceSource` entries break icon packaging, did not reproduce on zeus 1.10.3 once the icon was in the path above.

The same CLI session listed Amazfit Active 2 (Square), Amazfit Active 2 NFC (Square), and Amazfit Bip Max in the device chooser before the target flag was set. They share a square width class in the current device index. They are not entries in the built manifest.

The `.zab` contains `device.zip` and `app-side.zip`. `app-side.zip` contains the manifest and no side-service program. Strings in the compiled device page include `data://vce-rec-`, `SAVED`, and `page-destroyed`. They do not include `http`, `fetch`, `match_core`, `firebase`, or `device:os.mic`. The microphone permission is declared in `app.json` and is not a string inside the page program.

zpm writes `packageInfo.expiredTime` as `172800` on this build path. This report does not treat that field as a proven install lifetime. `dist/` is not committed. The founder runs `zeus preview` on the test day, because preview also requires that person's Zepp Open Platform login. This workspace did not log in and did not generate a QR code.

This build is a package result. It is not a simulator session and it is not a watch session.

## Blockers

1. No Amazfit Bip 6 is attached to this workspace. Hardware rows H01–H20 are pending.
2. The Recorder API documents an OPUS file and no PCM samples. On-watch PCM decoding is not available from the pages reviewed.
3. Getting the encoded file onto a computer is a later step. It is omitted here so capture does not gain a phone dependency.
4. JS tap interception is documented as unavailable. Press-and-release push-to-talk is an explicit probe, not a supported claim.
5. Package 0.1.0 failed H20 with `device:os.mic`. Package 0.1.1 declares that code. H03 on 0.1.1 is still required.
6. `create(id.RECORDER)` may or may not touch the microphone before `start()`. H01 is required before any claim that idle is silent.
7. `Date.now`, `setInterval`, and file-flush timing are not certified by the documentation reviewed here.
8. Merge into a production branch, and any connection to Match Core, are out of scope.

## Next technical step

The founder installs this package on the Bip 6 and fills [HARDWARE_TEST_MATRIX.md](HARDWARE_TEST_MATRIX.md).

After those notes exist, the next build decision is one of these, and only from the notes:

- If H03 or H09 reaches `SAVED`, the next experiment is a separate file-export probe for one saved file, then `tools/inspect-audio.js` on that file.
- H20 on package 0.1.0 reported `device:os.mic`. That code is now in the manifest. Repeat H03 on package 0.1.1.
- If H14 does not receive `PRESS` and `RELEASE`, Zepp OS push-to-talk is not available to this JS app. The screen button remains the deliberate control.
- If H09 fails without the phone, on-watch capture is not yet an offline capability.

Do not open a Match Core change from this probe.
