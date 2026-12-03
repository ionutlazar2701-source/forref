# VCE-POC-001 hardware test matrix

Target: Amazfit Bip 6, Zepp OS, API_LEVEL 4.2 on the current official device list.

Observer: founder. A filled result is a report from this Bip 6. Empty cells have not been run.

Evidence classes must stay separate. A unit-test pass does not fill a physical row. A simulator session does not fill a physical row. Another project's screenshots do not fill a physical row.

Do not hold a physical key for five seconds or longer. See [VALIDATION.md](VALIDATION.md).

| ID | Setup | Action | What to write down | Observation | Result |
| --- | --- | --- | --- | --- | --- |
| H01 | App just opened. Phone may still be nearby from install. | Do not press Record. Wait 10 seconds. | Phase, any new file size, any system recording indicator. | | PENDING |
| H02 | Developer Mode, Device information. | Read API_LEVEL. Read the on-watch `src=`, `keys=`, `type=`, and `WxH` line. | API_LEVEL, deviceSource, key count, key type, resolution. | | PENDING |
| H03 | `IDLE`, `Keys log`. | Press Record, speak for about 5 seconds, press Stop. | Each phase in order. Final phase. Size in bytes. Header hex. Container line. `REC` duration. | 2026-11-30, package 0.1.1. Founder: voice recording succeeded. Size, header hex, and the phase sequence were not copied. Record worked after Clock on, then Record. | PASS |
| H04 | Same session, after H03. | Press Record again and stop after about 2 seconds. | Second path or attempt, second size, confirmation the first size is not reused as this result. | | PENDING |
| H05 | `IDLE`. | Press Record and immediately press Stop. | Whether the result is `SAVED` with a small file or `FAILED`, and the error text. | | PENDING |
| H06 | `RECORDING`. | Leave the page with the physical key that exits an app, then open the app again. | Phase after return. Whether `SAVED` appears only when a size is shown. Error text if the page was destroyed. | | PENDING |
| H07 | Package 0.1.2. `IDLE`. | Press Record and speak for about 10 seconds. SIM starts with that press. Compare both numbers with a stopwatch. | Stopwatch seconds, `SIM` seconds, `REC` seconds. | On 0.1.1 the founder had to press Clock on, then Record. The separate clock button is removed in 0.1.2. | PENDING |
| H08 | Package 0.1.2. `IDLE`. Do not press Record. | Wait 30 seconds. | `SIM` stays at 0 and the phase stays `IDLE`. | The separate Clock on control from 0.1.1 is gone. This row checks that idle time does not move SIM. | PENDING |
| H09 | Phone powered off or out of Bluetooth range. App already installed. | Repeat a 5-second screen recording. | Phase, size, hex. Any message that asks for the phone. | | PENDING |
| H10 | Phone still away. | Turn on airplane mode on the watch if the watch has that control, then record. If the watch has no such control, write `not available`. | Phase and size, or `not available`. | | PENDING |
| H11 | `Keys log`. Page open. | Click each of the two physical keys once. | Key name and event name shown for each click. Whether the phase stayed `IDLE`. Whether the app exited. | | PENDING |
| H12 | `Keys log`. | Double-click each key if the log shows a distinct event. | Event name, or `no distinct event`. Phase stays `IDLE`. | | PENDING |
| H13 | `Keys hold`. | Hold one key for about one second, release, then hold it again. Do not continue to five seconds. | Whether recording starts and stops. Whether a system voice or power UI also opens. Phase and size. | | PENDING |
| H14 | `Keys PTT`. | Press and hold one key, speak, release, without reaching five seconds. | Whether `PRESS` and `RELEASE` appear. Whether `REC` follows the hold. Phase and size. If the app exits, write that and stop this row. | | PENDING |
| H15 | After a `SAVED` row. | Press Play. | Audible playback, silence, or the `play-failed` text. | 2026-11-30, package 0.1.1. Founder: the recording replayed. | PASS |
| H16 | After `SAVED`. | Read the container and `p=` packet count. | Exact container token and packet count. Do not convert that into a transcript or a sample rate. | | PENDING |
| H17 | `RECORDING` for a quiet room. | Stop after 5 seconds. | Size compared with H03. Header hex. | | PENDING |
| H18 | Let one recording reach the on-screen 60-second cap. | Wait for the page to stop itself. | Phase sequence, size, `REC` near 60 seconds, error text if it fails. | | PENDING |
| H19 | During `RECORDING`. | Cover the watch or switch away only if H06 was safe. Otherwise skip and write `skipped`. | Whether the file still reaches `SAVED` after a return. | | PENDING |
| H20 | Any `FAILED` row. | Copy the full error line. | Exact text, including a permission code if the firmware prints one. | 2026-11-30, package 0.1.0, Record press: `arm-threw PERMISSION DENIED device os mic`. That names `device:os.mic`. Package 0.1.1 declares it. Repeat the record rows after reinstall. | FAIL on 0.1.0; repeat on 0.1.1 |
| A01 | Package 0.2.0. After a `SAVED` take. | Press Analyze. | Access line, byte count, `readSync`, and the `readFileSync` note. | 2026-11-30, package 0.2.0. Founder: `19532 B readSync skipped-size`. | PASS |
| A02 | Same analysis. | Read the packet line. | Container token, packet count, spare order, and any error text. | 2026-11-30, package 0.2.0. Founder: `392 zepp-framed decreasing`. No length error was copied. | PASS |
| A03 | Same analysis. | Read the PCM, signal, and features lines. | They stay `blocked` / `unavailable`. Copy the reason. A number in those lines is a failure. | 2026-11-30, package 0.2.0. Founder: PCM `blocked no-device-decoder`. Signal `unavailable pcm-blocked`. The features line was not copied. | PASS for PCM and signal; features line not copied |
| A04 | Same analysis. | Read Parse, SIM, and mem. | Parse milliseconds. Whether SIM held. The mem line, including `unavailable` if that is what the watch prints. | 2026-11-30, package 0.2.0. Founder: parse `193 ms`, `SIM held`, mem `1465020/3145728`. | PASS |
| A05 | After Analyze. | Press Play. | Playback still works. | | PENDING |
| A06 | Start a new Record after Analyze. | Confirm the analysis text clears and a new take can reach `SAVED`. | Phase and whether the previous analysis disappeared. | | PENDING |
| B01 | Package 0.2.1. After `SAVED`. | Press Analyze. | Access and Packets lines. | Reported 3 December 2026, package 0.2.1. File 30,992 bytes. 616 packets. The container token was not copied. | PASS for size and packet count |
| B02 | Same analysis. | Read PCM and Signal. | PCM stays `blocked no-device-decoder`. Signal stays `unavailable pcm-blocked`. A sample count here is a failure. | Not copied on this pass. | PENDING |
| B03 | Same analysis. | Read Features. | The `toc` config, bandwidth, mean size, and either a nominal ms value or `incomplete`. | Reported 3 December 2026, package 0.2.1. Nominal duration 12,320 ms. Config, bandwidth, and mean size were not copied. | PASS for nominal duration |
| B04 | Same analysis. | Read Probe. | `wasm`, `eval`, and `fn` as `yes` or `no`, exactly as printed. | Reported 3 December 2026, package 0.2.1. wasm no, eval no, Function yes. | PASS |
| B05 | Same analysis. | Read Parse, REF, SIM, Export, and mem. | Parse ms, `REF +N`, `SIM frozen` or `SIM moved`, export note, checksum, length, and mem. | Reported 3 December 2026, package 0.2.1. Analysis 31,267 ms. REF +1. SIM frozen. Export written, checksum `6a2960`. Memory 2,266,884 / 3,145,728. | PASS |
| B06 | After B05, if a copy of `vce-export.txt` is available without adding a new phone service. | Run `node tools/decode-reference.js` on that file. | The command's `decoded` field and `reason`. If the file was not copied, write `not copied`. | The checksum was copied. The file bytes were not. | PENDING |
| C01 | Package 0.2.2. After `SAVED`. | Press Analyze. Do not press Export. | `read`, `parse`, `feat`, PCM, probe trials, `maxd`, and the mem snapshots. | Reported 3 December 2026, package 0.2.2. File 17,634 bytes, 332 packets, nominal 6,640 ms. Read 44 ms, compare 1 ms, parse 299 ms, features 1 ms. PCM blocked. wasm no, eval no, trials `1=1` `2=2` `add=2` `this=object`, `body ran`. Memory 2,250,876 before and 2,275,444 after features, total 3,145,728. `maxd` was not copied. | functional PASS |
| C02 | Same saved take. | Press Bench and wait until it finishes. | `sync` ms, `empty` avg/max, `yield` ms, yield avg/max, and `same`. | Reported 3 December 2026, package 0.2.2. Sync 42 ms. Yield 151 ms. Empty callback avg/max 5/28 ms. Yield callback avg/max 3/26 ms. Same byte count yes. | functional PASS |
| C03 | After Bench. | Press Export. | Checksum, `append` and `join` sample times, `write` ms, `log` ms, and part count. | Reported 3 December 2026, package 0.2.2. Full join 2,037 ms, write 19 ms, log 85 ms, 552 parts. Checksum and the 2,048-byte sample times were not copied. | functional PASS |
| C04 | During Analyze or Bench. | Press Record. | The page says `file held`. The attempt and path do not change. Phase stays `SAVED`. | | PENDING |
| C05 | After Export, when a developer log is available. | Run `node tools/assemble-export-log.js` on that log, then `node tools/decode-reference.js` on the assembled file. | Assembler checksum and the decoder `decoded` field. If the log was not collected, write `not copied`. | The part count was copied. The log text was not, so the desktop decoder has not seen this file. | PENDING |

## Result vocabulary

- `PASS` means the founder saw that behavior on this Bip 6.
- `FAIL` means the founder saw a different behavior. Include the phase and the log line.
- `BLOCKED` means the watch, the installer, or the account stopped the row before the action.
- `PENDING` means this row has not been run.

H03, H15, A01–A04, B01, B03, B04, B05, and C01–C03 contain founder readings from this Bip 6. B02, B06, C04, and C05 remain `PENDING`. The other rows remain `PENDING`.
