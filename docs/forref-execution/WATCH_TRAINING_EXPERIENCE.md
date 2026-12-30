# FORREF Watch Training Experience

## Live Training display in FWatch 1.0.156

Only the running Train page requests a longer screen timeout and suspends the wrist-down screen-off action. This includes timed recovery steps and manual blocks. Match warm-ups and Live Match keep their existing behavior. The page requests 60 seconds at a time and renews after 30 seconds from the existing refresh. Pause, completion, loss of timing evidence, hiding and leaving release the overrides. Resume and foreground return request them again. An unavailable display API cannot prevent session recording or control actions.

On the first one-second refresh after five seconds of inactivity, Train scales its widget RGB values and icon opacity to 20%. The watch keeps its brightness and auto-brightness settings. A wrist lift, touch or swipe restores the original colors immediately. The final three seconds of a timed phase, the first five seconds of each phase and the Stop review remain fully legible. The status bar and the layout stay unchanged.

The display policy is independent of the training clock, alarms, GPS filters, file format and synchronization. Zepp [excludes Geolocation from App Service](https://docs.zepp.com/docs/guides/framework/device/app-service/). If the OS still hides the page, the existing recovery path can use only captured fixes. The 4 m movement filter and 15 s gap rule still apply.

**LOCAL GATE REQUIRED** on Amazfit Bip 6. Compare the same 15-minute outdoor route with stable positioning at start, then a 30-minute interval session and a 90-minute endurance session. Record battery change, accepted fixes, covered time and individual gaps. Check that lowering the wrist keeps the page active beyond a minute, lifting restores full colors during running, the first swipe opens Controls, the countdown vibrates, and Pause and exit restore normal screen behavior. Software tests use simulated wrist and sensor events. They cannot establish firmware behavior or power consumption.

## Original v5 delivery

This report describes the original v5 delivery. The subsequent
[Training Correction Order 001](WATCH_TRAINING_CORRECTION_001.md) records the current timing policy and W04 layout.

**Status: LOCAL GATE REQUIRED.** The Watch implementation and software verification are available on `codex/mobile-design-complete` (PR #124). The device build, physical validation and full Flutter verification remain blocked.

## Implementation and design review

The reference is the supplied `FORREF-W04-Live-Training-Metrics-v5.html`. The 24-page visual comparison shows each of the five windows and both W04 pages at 390 × 450 and 480 × 480 in English and Romanian. It pairs Chromium captures of the supplied HTML with reconstructions from the actual Watch page widget calls. Device frame, status bar, text layout and scrolling still require verification on Zepp hardware.

| Window | Implementation and visual considerations |
| --- | --- |
| W01 Home | Four full-row touch targets, with Train and Officiate centered between the two Brand Dividers. The dividers are 134 × 3 px rectangular and 155 × 3 px round. The rectangular layout reserves the native status-bar area. Label baselines use the native button alignment. SYNC continues to open the existing unified exchange. |
| W02 Train | Local prepared plans and saved or interrupted executions. Plans open their preview and executions reopen their own Live or Sync screen. The native viewport scrolls long lists. Empty storage and unavailable storage have distinct states. |
| W03 Plan Preview | The duration and each block's duration use the existing plan expansion. Repeat totals appear in the summary, with the repeat children below in the same scroll view. Manual blocks leave their duration open. The native status-bar area and scroll extent can move some content below the first viewport. Start rechecks the visible plan revision and all unfinished executions. |
| W04 Live Training | Live opens as page 1. Swipe or touch the page dots to reach page 0. The main timer, next phase, repetition and secondary current heart rate and cumulative distance follow actual observed data and the saved plan. Missing values appear as `— bpm` and `— km`. Resume returns to Live. Stop asks for confirmation and retains the observed partial execution. Timed phases advance automatically. Plans with a manual block still require explicit Block Done. |
| W04A Sync Training | The Watch opens W04A after exact local read-back of a closed result. Sync uses the existing paired Training exchange for the selected execution. Missing or unmatched acknowledgement keeps the result and Delete stays disabled. A verified receipt enables deliberate Delete. Back and Done return to the prepared list. |

## Timing, storage and synchronization

- The Training projection continues to use the existing execution format, including its original plan revision, expanded steps, pauses, manual confirmations and end disposition.
- A running page samples the local wall clock. It counts continuous observations and bounds an unobserved callback gap at 3.5 seconds. A gap above that bound or a backwards clock reading holds the session at the last accepted observation. The next session action remains a referee choice.
- An active execution reopens from a verified checkpoint linked to its identity, plan, start, pauses and manual confirmations. Checkpoints are attempted every five seconds, at start and resume and after manual advance. Restart downtime does not enter active time. Missing or inconsistent timing evidence shows Time uncertain with no fabricated result. A verified open pause is already durable in the execution itself. Routine process recreation is covered in the software harness. Abrupt power loss and native file-write behavior still need physical testing.
- W04A sends the saved execution, including a verified track when present. Its phone acknowledgement is correlated to the request, execution ID and plan hash. The phone recognizes duplicate execution IDs with the same content. Uncertain replies can be checked by resending the same payload. The Watch stores local delivery evidence before displaying success or allowing deletion.
- W04A keeps a confirmed result until the referee confirms Delete. Home SYNC still uses its existing verified cleanup for results it sends, and leaves results already confirmed via W04A available for deliberate deletion. Interrupted approved deletion can be checked with the exact same execution and file fingerprints.

## Haptics

Zepp exposes the custom `Vibrator.start(Action[])` interface from API 3.6. On supported firmware the adapter requests these pulse lengths and uses a 120 ms gap between pulses. Tests exercise the requested pattern and the event that produces it.

| Event | Requested pattern |
| --- | --- |
| Start | 400 ms |
| Approaching transition | 100 ms at each of the final three seconds observed |
| Effort | 2 × 250 ms |
| Recovery | 500 ms |
| Cool-down | 2 × 150 ms |
| Pause | 150 ms |
| Resume | 2 × 150 ms |
| Natural completion | 3 × 300 ms |
| Deliberate Stop | 600 ms |
| Sync succeeded | 200 ms |
| Sync failed or unconfirmed | 2 × 400 ms |

If firmware refuses custom actions, the fallback uses three system presets. Start, Recovery and Stop share a longer preset. Countdown, Pause and Sync success share a short preset. Effort, Cool-down, Resume, natural completion and Sync failure share a notification preset. Cool-down and Resume also request the same custom pattern, as specified. Pausing suppresses scheduled phase cues, completion takes precedence, and reopening does not replay a missed cue. Physical duration, perceptibility and behavior while the display is inactive are unverified.

## Definition of Done

A software PASS refers to an executed automated check. The physical run is assessed separately.

| ID | Result | Evidence |
| --- | --- | --- |
| D01 | BLOCKED | All windows reconstructed and compared with v5. Native text, scrolling, touch and status-bar behavior remain unverified. |
| D02 | PASS | Real Watch page handlers and route calls for Home, Train, Preview, Live and the saved result. |
| D03 | PASS | Existing paired-plan exchange suites and offline reopening of the persisted plan in the page test. |
| D04 | PASS | Preview reads the selected plan and shows 27:00, the ordered blocks and the 12:00 repeat total. |
| D05 | PASS | Repeated Start and stale Start callbacks leave exactly one unfinished execution. |
| D06 | PASS | W04 opens on Live, page 1. |
| D07 | PASS | Both swipe directions and the dot targets select the corresponding page. |
| D08 | PASS | 27-minute software run completes with no sensor data. |
| D09 | PASS | Automatic phase transitions through Cool-down and natural completion. |
| D10 | PASS | All 12 Effort/Recovery pairs verified in order, 26 total phases. |
| D11 | BLOCKED | Custom pattern dispatch verified in the harness. Device support, perception and screen-off delivery remain open. |
| D12 | PASS | Pause and Resume in Effort and Recovery preserve remaining active time. |
| D13 | PASS | Stop requires a second action and stores the valid early result. |
| D14 | PASS | Missing heart rate and distance use a dash with its unit. |
| D15 | BLOCKED | Callback-gap hold verified in software. Display-inactive behavior must be observed on device. |
| D16 | BLOCKED | A simulated 27-minute session completed without any post-Start interaction, phone or sensor data. The physical offline run remains open. |
| D17 | PASS | The exact closed Watch record is readable before W04A opens. |
| D18 | PASS | Mock transport and filesystem verify Sync, receipt-gated Delete, Cancel and exact recovery of interrupted deletion. |
| D19 | PASS | Disconnection, conflict and unmatched acknowledgement leave the result intact. |
| D20 | PASS | Watch receipt checks reject unrelated acknowledgements. The FMobile store imports the Watch payload once, recognizes replay after reopening and refuses changed content with the same identity. The paired FMobile run remains open. |
| D21 | PASS | Distinct `completed` and `ended-early` dispositions. |
| D22 | PASS | Process recreation, missing checkpoint and callback gap never invent elapsed time or completion in software. Hardware restart remains open. |
| D23 | BLOCKED | Both widget geometries and locales checked in simulation. Nothing verifies Zepp rendering on physical devices yet. |
| D24 | PASS | Full Watch regression and isolated Dart package regressions. Match Core, Persistence and FMobile source are unchanged. |
| D25 | PASS | Results, visual differences, fallback behavior and physical gates recorded here. |

## Verification

- Watch `node --test test/*.test.js` — 580 tests passed, including the actual Watch page handlers with mock Zepp APIs.
- Isolated Dart runs against the repository packages — Match Core 441 and Match Persistence 130 tests passed. The isolated workspace excludes Flutter resolution. Both package analyzers passed under `verify_cloud.sh`.
- A separate Dart probe imported Watch-generated completed and stopped payloads through the existing FMobile `TrainingStore`. It verified exact replay, conflicting content, the 27-minute projection and the early-stop disposition.
- `./tool/verify_cloud.sh` failed at Flutter bootstrap and FMobile analyze/test. The Flutter engine download received HTTP 403. The normal workspace could not resolve `flutter_test` for the Dart package runs.
- `zeus build -t 'Amazfit Bip 6'` received HTTP 403 from the Zepp device catalogue. No installable package or QR was generated for this revision.
- `git diff --check` passed. Visual evidence is delivered as `FORREF-Watch-Training-v5-Visual-Evidence.pdf`.

## Physical acceptance

1. Build with working Zeus access and install on Bip 6. Check the five windows, W04 swipe and dots, and native Back in both languages. Repeat on a supported round device. Compare text wrapping, viewport scrolling, touch target size and positioning with the HTML.
2. Offer the reference plan in the existing FMobile Training flow. Open Home SYNC and verify the plan is stored. Disconnect the phone and run Warm-up 10:00, 12 × (Effort 00:30 + Recovery 00:30), Cool-down 05:00. Observe all 26 phases with no post-Start input.
3. Let the display go inactive before a phase change. Record what the timer callback and vibrator do while dark and what the app shows on wake. Repeat through natural completion. A firmware that suspends the callback beyond the bound cannot pass unattended timing. The app should show the hold instead of silently shifting phase.
4. Repeat with Pause and Resume in Effort and Recovery, Stop after review, sensor denial, app termination and watch restart. Verify the last persisted position and no haptic replay. Compare custom and fallback haptics.
5. Turn off the phone link at completion and interrupt a subsequent Sync. Verify the saved Watch result survives. Reconnect using the supported FMobile bridge, verify that the same execution appears once in Training History, then confirm explicit Delete and verify the phone result and Watch plan remain.

The remaining product decision is conditional on Step 3. If supported firmware suspends Training callbacks, unattended display-off execution requires a device-supported scheduling capability. The acceptance criteria cannot be closed on that firmware until that capability is verified.
