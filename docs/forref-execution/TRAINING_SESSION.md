# Training session

This report records the original 1.0.129 preview. For the current Watch controls,
timing evidence, and synchronization behavior, see [Watch Training Experience](WATCH_TRAINING_EXPERIENCE.md).

Mobile plans. The watch executes. Mobile analyzes. A training session is not a match, does not use the match clock, and does not write Match Memory.

The phone keeps plans and imported results in its own files under the app support directory. The watch keeps plans and executions in its own files. An execution stores the plan name, revision, hash, and expanded steps, so a later edit of the plan does not rewrite a finished session.

## What the referee does

On the phone, Training opens from Matches. A new plan or the **30-minute intervals** template accepts Warm-up, Work, Recovery, Cooldown, and one level of Repeat. The referee sets the activity name, the duration or manual advance, the repetitions, and an optional instruction, then reviews the planned time. Save stores it on the phone. Send to watch marks that revision offered. The phone says it is stored only after the watch has written the plan and returned the same hash.

On the watch, Train lists the plans already on the watch, with the planned duration. The preview shows that duration, the block order, and each repeat group. Start Training writes the execution before the live screen opens. No phone connection and no match activation are required to start.

The live screen shows the current activity, the remaining time of a timed block or the elapsed time of a manual block, the current heart rate, the accepted distance, the top accepted speed, the repetition when the block is inside a repeat, and the next block with its planned duration. A dash means that sample has not been measured. Timed blocks advance from the stored start and pause times. A manual block advances only after Block done. Pause and resume are one tap. End session asks for a second tap. Ending early is stored as ended early and is not described as a completed plan. The summary replaces the live screen. It shows the recorded active time, the completed and total blocks, the repetitions reached, and that status. Back leaves the summary. The file remains after the app is opened again.

The summary and the plan list both offer Synchronize on the existing phone link. The phone confirms the specific session by name, completion, and recorded time, and keeps that snapshot in Training History. Repeating that synchronization does not insert a second copy. A different body for the same execution id is refused and stays on the watch. After the phone confirms the same execution, the watch deletes that session and keeps the plan. While the session is running, the watch reads heart rate and GPS. A stored result keeps the measured maximum and average heart rate, accepted distance, top accepted speed, and the accepted path. A missing sample stays unavailable. The path is not drawn. See [TRAINING_TRACK.md](TRAINING_TRACK.md).

One session can be open. While it is open, the plan preview offers Resume instead of a second Start. After it ends, the same plan can be started again as a separate execution.

## Reference plan

Warm-up 10:00, then six repeats of Work 01:00 and Recovery 01:30, then Cooldown 05:00. The planned total is 30:00 and the expansion is 14 steps. The phone and the watch hash that normalized plan as `a5f6d7869dee2cfc42de40b41e402e3ae6d7154a800801a662d9d2d242c378b8`.

## Clock, sleep, and haptics

The session record is the start time, the pause intervals, the manual confirmations, and the end. The visible block is calculated from those times and the current time. The one-second display timer is only for the lit screen. Turning the screen off does not stop the session, and opening it again shows the block that the elapsed active time has reached. A saved session opened 10 minutes and 1 second after the start shows Work, repetition 1 of 6, with 00:59 remaining and Recovery 01:30 next.

A block change pulses the vibrator when the live screen observes it, including the first observation after the screen returns. Work uses the strong short pulse. The other roles use the light short pulse. A pulse is not claimed while the screen is black.

An uncertain or unreadable file is shown as uncertain. The screen does not substitute a duration.

## Software evidence

Watch tests, including the 30-minute projection, sleep advance, pause and resume, early end, two executions of one plan, a plan edit that leaves the stored execution unchanged, and the watch screens for list, preview, live, and summary: 65 pretest files' tests and 499 regression tests, 0 failures. The isolated preview tree that was packaged ran 59 pretest tests and 496 regression tests, 0 failures.

Phone tests cover the same 30-minute projection, the shared hash, offer and stored acknowledgement, a rejected hash, two executions, a repeated synchronization, a conflicting body, a plan edit that does not change history, and a corrupt plan file that does not invent a plan. `memory.return` on the shared gateway still refuses.

`./tool/verify_cloud.sh` passed: match core 441 tests, match persistence 130 tests, phone analyze clean, phone 192 tests. Opening a new plan passes the editor request through the router. A match id is still read only when the argument is a string.

The packaged watch does not contain `WATCH_TRANSPORT_VOICE_TRANSCRIBE_V1`. Its launcher icon is the official mark already checked by the preview theme test. The square icon was packed at its own 124 pixel size.

## Installable builds

These builds are for installation. They are not a physical-device certification.

FWatch preview `1.0.129`, code 129, app id 29566, stamp `bip6-train-129`, functional revision `757e65479141f0dad367b6cfb2a0b907fe39e7e0`. Package `29566-FORREF-1.0.129-20261208085957.zab`, 1,137,086 bytes, SHA-256 `60ae5d7246ff18f98e5d58c8018bc96a7c1943b24e0880af1105e0f4f69097ce`. Device sources 9765120, 9765121, and 10158337. Install in place over `1.0.128` from Zepp, Profile, Amazfit Bip 6, Developer Mode, using `FORREF-1.0.129-Bip6-install.png`. Do not uninstall or clear storage. The QR is `zpkd1://api-mifit-de2.zepp.com/custom/tools/app-dial/download/edZZWNwePgGaWqyzzjLaQPeuCcgrwdIl`. The upload was at 11:01 EET on 8 December 2026 and the preview window is 7 days, so it expires **15 December 2026 at 11:01 EET (Europe/Bucharest)**. After the phone confirms that session, the watch shows that it was saved on the phone and removed from the watch.

FMobile debug APK, because the existing watch link listens only inside a debug process. SHA-256 `a43db28b125f6fc73afb1ddc94662272b2c76f76ef966c86455104db593efeaa`, 162,047,098 bytes. The compressed copy is `FMobile-training-debug.apk.gz`. The phone app version in `pubspec.yaml` is unchanged.

Transfer still uses the existing debug bridge. The phone cannot push to the watch. The watch pulls while Train is open and the Zepp app can reach the phone. Keep the debug phone app and the Zepp app running, open Train, and wait until the phone says the plan is stored. Then the phone can be set aside.

## LOCAL GATE REQUIRED

On a physical Amazfit Bip 6 and the paired phone:

1. Create the 30-minute plan, or use the template, and confirm the review shows 30:00.
2. Send it and open Train while the phone is connected. Confirm the phone changes to stored on the watch.
3. Disconnect the phone. Open the plan and start it. Confirm the timed changes, repetition 1 through 6, pause and resume, and the haptic at a block change.
4. Turn the screen off during a block, wake it, and confirm the block and remaining time match the time that passed.
5. Complete one session. End a second session early and confirm the summary does not say the plan was completed.
6. Restart the watch app and confirm the saved result is still there.
7. Reconnect and synchronize. Confirm the phone names that session, says whether it was completed or ended early, and shows the recorded time. Confirm the watch then removes that session and keeps the plan. Synchronize again and confirm History still has one copy.
8. Edit the plan name, save it, and confirm the older history row keeps the previous name.
9. Run the same plan a second time and confirm History has two executions.
10. Confirm a measured heart rate, distance, and top speed appear when the watch stored them, and that a session without those samples still says unavailable. The path is stored as points and is not drawn.

Cloud execution does not certify those physical checks, screen-off vibration, Bluetooth loss, or a signed release.
