# Bip 6 · Offline match rehearsal from a received configuration

**LOCAL GATE REQUIRED. This is a practice build, not an official officiating build.** It runs the rehearsal locally from the exact phone-issued Match Document, but neither establishes sporting capture authority nor writes authoritative Match Records. Do not rely on it as the sole clock or record of an actual match. Rehearsal sync and cleanup are documented below; official Match Memory return remains disabled.

## What changed

The Watch **Officiate → Matches List** lists verified received configurations as **Practice**. Selecting one opens **Pre-Game** immediately. **Warm-up** has a separate disposable stopwatch; **Incidents** opens a screen that reports recording is unavailable. Neither changes the match clock or writes history. **Kick Off** opens **Coin Toss**, asking which team takes the first-half kick-off (not who won the toss). Choosing either team records the selection for that Match ID and opens **Live Match** at `0–0 · 00:00`. Only **Start Game** starts the rehearsal clock. Cancelling the toss writes nothing.

After the coin toss the match is three pages and opens on the clock. Swipe left for the next page and swipe right for the previous page. On this live match only, swipe left does not leave the match; the Back button and the physical key still do. Other screens keep swipe left as Back. The pages are **Match controls** (pause, end the half, suspend, and the other clock actions), **Live match** (teams, score, clock, and the condition line), and **Sanctions** (cards in this rehearsal, newest first, plus the team buttons for a goal or a card). Suspend asks for confirmation. The break countdown stays visible on all three pages.

On the live match, a long-press of either physical button starts the Bip 6 microphone and saves one local recording. A second press ends it. The spoken words are matched to one practice card — for example “yellow card, home, number 16, unsporting behaviour” prepares a yellow card for that player — and the card is stored only after **Confirm card**. Cancel stores nothing. The watch has a microphone. The file it writes is 16 kHz mono Opus in Zepp's length-prefixed frames, and the app splits those frames. The watch can play that file through its speaker, and it does not hand the samples or the words back to the app. Zepp OS has no speech API, no WebAssembly, and it forbids `eval`, so a speech library cannot be loaded on the watch. Without a transcript the recording stays off the match and the screen says it could not be read. Pre-game and the finished match do not take the long-press.

The live match shows the existing referee condition line: approximate distance (`~ km`), heart rate, and GPS signal. It stays visible through pause, half-time, full time, card selection and the first-half review. It does not change the match clock, score or rehearsal records. Heart rate is sampled from kick-off until full time, including the break. GPS and distance advance only while a half is running. Before kick-off and at full time the line shows the sensors stopped. A reopened match can restore its saved distance checkpoint; this is the existing experimental checkpoint, not a match-report field and not a power-loss proof.

The flow uses the received document's teams, stable team IDs and configured half duration. It requires no pairing check, transport, or activation while officiating. Pause/resume, both halves, goals and score, Full Time, and explicit Finish are reachable. Reopening retains the chosen team if not yet started, and resumes the recorded phase and score if already started, including rehearsals made before the coin-toss step was added. A finished rehearsal offers no further match actions. The original **Settings → Provision → Match Docs → Received Matches → Open Rehearsal** entry still opens the same rehearsal. The legacy assigned-match route and its gates are unchanged.

### Finish, sync and remove from the Watch

1. After **Full Time**, confirm **Finish**. No phone connection is needed to finish. Reopen FMobile and Zepp when ready to sync; there is no new comparison code if the saved association still matches.
2. Tap **Sync Rehearsal**. FMobile shows **Rehearsal received from Watch** on the exact match page after it validates and saves the complete return. The Watch shows **Finished & synchronized** after reading back its matching receipt. A failed transfer keeps the Watch copy. If the phone saved the return but the reply was lost, retry the same action: the phone returns the same receipt without another copy.
3. Use **Remove from Watch**, then confirm. The original phone must be reachable to recheck its copy. The Watch removes the rehearsal files and its received configuration for that Match ID only; it retains a small receipt to prevent that ID reopening as a new rehearsal. If interrupted, reopen the same match and retry. The phone copy, other matches, installation identity, association and sporting files are untouched.

The return uses bounded batches over the existing local Zepp/Android transport. Partial uploads are temporary; restart from the Watch if an app or connection closes. FMobile checks the active association, the original phone issuer and assigned Watch, and the complete original rehearsal chain through `FINISH` before inserting a single SQLite replica. This replica does not feed the official timeline or report. Physical Bip 6 packet delivery, file removal and persistence through reboot require validation; ordinary restarts do not establish power-loss durability.

### Half-time break and first-half events

Confirming **End 1st Half** opens **Half-Time** with the frozen **Match Clock** and a separate **Break Remaining** countdown from `15:00` to `00:00`. The countdown uses the same rehearsal time source but is calculated from the recorded first-half whistle. It runs through screen sleep, app reopen, and timeline browsing without writing any new records. At zero it stays there: only **Start 2nd Half** starts play, and the referee can tap it before or after expiry. As with the rehearsal clock, changes to device wall time cannot reliably be distinguished from actual elapsed time.

Open **First-Half Events** in Half-Time. The countdown stays visible while you review **Goals** and **Cards** for each team. Events show the recorded match time (including added time); cards also show the sanction, recipient and reason. Goals show the scoring team and time; the rehearsal does not capture an individual scorer. The list is rebuilt from the existing verified rehearsal entries, including entries from older builds. Cards entered during the break are not first-half events. This is a review aid; it does not produce or write an official match report.

### Yellow and red cards

After **Start Game**, swipe to **Sanctions**, tap a team, then **Yellow Card** or **Red Card**, then select a player or team official and choose the reason. The reason is the final tap; going back before it does not record a card. Practice allows card entry during play, while paused, at half-time and at full time before Finish. Goals use the same team menu. Cards do not change the score or pause the clock.

The English and Romanian reason lists reuse the report categories from [IFAB Law 12](https://www.theifab.com/laws/latest/fouls-and-misconduct/#disciplinary-action) and select by sanction and recipient type. “Second caution in same match” is an explicit red-card choice, not a card generated from two yellows. Optional competition protocols are not inferred from the received configuration. The referee selects the applicable reason; initial starter/substitute status is not treated as proof of the player's role at the time of the incident.

Players are selected from the chosen team's supplied roster by stable participant ID. Issued Match Documents do not contain a team-official roster: **Team Official · Not Listed** and **Unlisted Player** are explicitly unidentified in practice records. Neither invents a person, infers the senior coach, nor enables official capture. A committed card stores the team, subject type and available identity, selected reason/version, and practice timestamp in the existing isolated rehearsal chain.

The rehearsal derives its clock from the existing non-official UTC segment engine; the display timer only redraws the projected time. Backward samples and overlong running segments stop the live rehearsal clock rather than fabricate elapsed time. Forward changes to the system clock inside the allowed window cannot reliably be distinguished from actual elapsed time.

Each action creates one bounded file in the separate `data://forref_rehearsal_v1.*` namespace. The files bind to the original document digest, Match ID and Watch ID. A reopen verifies and replays contiguous entries, and a stale action cannot overwrite an existing entry. Missing middle entries, altered bytes or a partial write fail closed. Loss of a suffix or all files is not distinguishable from an earlier rehearsal, and the adapter does not prove cross-runtime exclusion or power-loss durability. The rehearsal is capped at 256 actions per match. No legacy association, sporting journal, issued document, or installation identity is changed.

## Build 122: spoken card confirmation

Install this Watch update **in place**. Keep Android `0.0.1` (119), the existing association and app data. Do not uninstall or clear storage. Reopen Zepp after the Watch install so the Side Service updates. The phone protocol is unchanged.

- **Amazfit Bip 6:** App ID `29566`, version `1.0.122` (122), Watch and Side Service stamp `voice-card-122`, functional revision `279928f998b0be0a9dd2cf22a43d12891199e331`, package source `914c81063579b1bf71729db3ae11eeb0c4ae2802`. [ZAB](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2F29566-FORREF-1.0.122-20261207063455.zab), SHA-256 `70bebba9c8518fd2f709e39827c929c0b0c9fbe2d04c031ad4796af17c977888`. Scan the [install QR](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2FFORREF-1.0.122-Bip6-install.png) in **Zepp → Profile → Amazfit Bip 6 → Developer Mode**. It expires **14 December 2026 at 08:35:00 EET (Europe/Bucharest)**.

On a disposable received match, with the phone disconnected:

1. After **Start Game**, long-press either physical button. The screen shows **Listening** and the microphone writes one local recording.
2. Say the card, then press the button again. This package has no speech engine, so the screen says **Could not read the recording** and the rehearsal stores nothing.
3. When a transcript is supplied, “yellow card, home, number 16, unsporting behaviour” opens **Confirm card** for that player. **Confirm card** stores one practice card. **Cancel** stores nothing. The physical watch cannot supply that transcript until an engine is attached.
4. Pre-game and the finished match ignore the long-press. A short press of Back still leaves the match when it is not listening.

Accept the microphone only after the physical Bip 6 shows **Listening**. A cloud package check does not certify the microphone or speech.

## Build 121: three-page live match

Install this Watch update **in place**. Keep Android `0.0.1` (119), the existing association and app data. Do not uninstall or clear storage. Reopen Zepp after the Watch install so the Side Service updates. The phone protocol is unchanged.

- **Amazfit Bip 6:** App ID `29566`, version `1.0.121` (121), Watch and Side Service stamp `rehearsal-carousel-121`, functional revision `ff3ac46bbac832b2880d082fc8af7f60c4a083c8`, package source `39db1f43e743503d4af10bb030d998e4d5461bc1`. [ZAB](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2F29566-FORREF-1.0.121-20261206231809.zab), SHA-256 `ad98bad48d9c9a6abbf205146fa6561518dd0590cb4f1fb8d32e8583c54b0094`. Scan the [install QR](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2FFORREF-1.0.121-Bip6-install.png) in **Zepp → Profile → Amazfit Bip 6 → Developer Mode**. It expires **14 December 2026 at 01:18:12 EET (Europe/Bucharest)**.

On a disposable received match, with the phone disconnected:

1. After the coin toss the match opens on the clock: teams, `0–0`, and the condition line.
2. Swipe right for **Match controls** (Start Game, then Pause, End 1st Half, and Suspend Game). Swipe left for **Sanctions**. On this screen, swipe left does not leave the match. The Back button and the physical key still do. Pre-Game, coin toss, card selection, and the finished screen keep swipe left as Back.
3. Confirm **Suspend Game**. The clock stays frozen, and a team can still be opened from **Sanctions**. **Resume Game** continues the half.
4. At half-time the break countdown stays visible on all three pages. **First-half events** stay on **Match controls**.

Accept the swipe only after using it on the physical Bip 6. A cloud package check does not certify the gesture, heart rate, GPS, or distance.

## Build 120: referee condition on the live match

Install this Watch update **in place**. Keep Android `0.0.1` (119), the existing association and app data. Do not uninstall or clear storage. Reopen Zepp after the Watch install so the Side Service updates. The phone protocol is unchanged.

- **Amazfit Bip 6:** App ID `29566`, version `1.0.120` (120), Watch and Side Service stamp `rehearsal-condition-120`, functional revision `d6b04ff17f5c0917f456ab1db77cc61cf280c02c`, package source `d1330979cf3fb4afaedf84311db27e044894ebb7`. [ZAB](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2F29566-FORREF-1.0.120-20261206222640.zab), SHA-256 `9f2d1522937da8a87903d14dfc5c7188379875d840a253ca76e9d0098be9c101`. Scan the [install QR](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2FFORREF-1.0.120-Bip6-install.png) in **Zepp → Profile → Amazfit Bip 6 → Developer Mode**. It expires **14 December 2026 at 00:26:45 EET (Europe/Bucharest)**.

On a disposable received match, with the phone disconnected:

1. Before **Start Game**, the condition line shows the sensors stopped (`— km`, HR off, GPS off).
2. After **Start Game**, the same line stays visible on the live match, team and card screens, pause, half-time review and full time. Heart rate can keep updating through the break. Distance and GPS advance only while a half is running. At full time the sensors stop.
3. The score, match clock and rehearsal files stay independent of the line. The distance figure is approximate (`~`) and is not part of the match report.

Accept the line only after reading it on the physical Bip 6 through those screens. A cloud package check does not certify heart rate, GPS or distance.

## Build 119: physical sync and cleanup validation

Use both build 119 updates **in place**. Keep the existing installations, association and app data. Do not uninstall or clear storage. This is the local Zepp/Android debug transport; open both FMobile and Zepp on the phone for transfer. Cellular data and internet are not required for the transfer once installed.

- **Amazfit Bip 6:** App ID `29566`, version `1.0.119` (119), Watch and Side Service stamp `rehearsal-sync-119`. [ZAB](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2F29566-FORREF-1.0.119-20261206214054.zab), SHA-256 `2da1d12a09bd42b0e632b3e12a72a48461215f97987524307150a101c6859f4e`. Scan the [install QR](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2FFORREF-1.0.119-Bip6-install.png) in **Zepp → Profile → Amazfit Bip 6 → Developer Mode**. It expires **13 December 2026 at 23:40:57 EET (Europe/Bucharest)**. To regenerate, run `npx --yes @zeppos/zeus-cli@1.10.3 preview -t "Amazfit Bip 6"` from `apps/forref_watch_zepp` at package source `17188c865ebb5e9cf375c1befddd2ebe648c9561`. Reopen Zepp to load the updated Side Service.
- **Android:** `com.refapp.referee_phone`, debug `0.0.1` (119), with ARM64 SQLite included. [APK archive](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2FFMobile-Rehearsal-Sync-0.0.1-119-debug.apk.gz); archive SHA-256 `3a3f324f42e99d0ad99433ce8dedebd93f655f80af6418b6aae70fd503fe387e`, unpacked SHA-256 `07790651799e6127e6dfabe7cf61e9315272c0c6978d6e81e485a6999ea0bb94`. Unpack with `gzip -dk FMobile-Rehearsal-Sync-0.0.1-119-debug.apk.gz`. Use the [Android signer and version check](SIMPLE_DATA_EXCHANGE.md#physical-validation) before `adb install -r FMobile-Rehearsal-Sync-0.0.1-119-debug.apk`. The candidate signer SHA-256 `b7ffa1edbcf73c2ab6d159da519bf61c63a4ca09d5374547681a82b557166158` matches build 115. If the signer differs on the installed APK, rebuild with the original keystore.

With two disposable received matches, keep the second as a control:

1. On the first match, record goals and cards through both halves with the phone disconnected. **Full Time** alone must not show **Sync Rehearsal**. Confirm **Finish** and restart the Watch. Reopen the rehearsal and check that its final state survives and the sync action is available.
2. With internet unavailable but Bluetooth and Zepp connected, open FMobile on the exact match, then sync from the Watch. Both confirmations must appear, only that match must show the phone notice, and reopening FMobile must retain it. Repeat with a disposable event-heavy rehearsal to exercise multiple batches. If the connection drops during sending, reconnect and retry without clearing data or re-pairing.
3. Before deleting, choose **Remove from Watch**, then cancel. Repeat while FMobile is unavailable; no files should be removed. Reopen FMobile and Zepp, confirm removal, and check **Removed from Watch** and that the entry disappears from **Matches List**. Reboot the Watch and re-offer that exact configuration; it must not reopen as new. Verify the second match is still usable and the phone still shows receipt for the first.

Accept storage cleanup only after observing both confirmations, offline refusal, scope isolation and reboot persistence on the Bip 6. Retain the Watch copy if any check fails. [Cloud verification evidence](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2Frehearsal-sync-verification.log) is not physical qualification.

## Build 118: original half-time and match-flow validation

- **Watch package:** [FORREF 1.0.118 for Bip 6](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2F29566-FORREF-1.0.118-20261206212140.zab), SHA-256 `c0fa0a1a67b254f76f38934e5e26d331ecadb82ed7f6003546f31799ec0d7aad`. Watch app and Side Service both carry `halftime-flow-118`, functional revision `b52aeade6463cfce00a2cf505f804ca8ad7c0b32`; package source `1d4c56398bf0ac3840af7ab2cfa088c9bb7b8d3a`.
- Scan the [install QR](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2FFORREF-1.0.118-Bip6-install.png). It expires **13 December 2026 at 23:21:43 EET (Europe/Bucharest)**. To regenerate, run `npx --yes @zeppos/zeus-cli@1.10.3 preview -t "Amazfit Bip 6"` from `apps/forref_watch_zepp` at the package source revision.

1. Install the Watch build **in place** with app ID `29566` in **Zepp → Profile → Amazfit Bip 6 → Developer Mode**. Reopen Zepp to load the updated Side Service. Keep Android `0.0.1` (115); the phone protocol and application are unchanged. See [connection recovery](ASSOCIATION_RECONNECT.md) for the Android build, signer and reboot procedure. Do not uninstall either app or clear data.
2. In **Settings → Provision → Phone Connection**, run the [File Record](FES-001_ASSOCIATION_SIMPLIFICATION.md#physical-procedure) probe first. Record the shorter replacement, app reopen, and Watch restart results. Separately run all six [FS Qualification](HW-004_R2_NATIVE_FILE_QUALIFICATION.md#how-to-read-the-scratch-matrix) cases and record the results without changing real files. Ordinary restart does not prove interrupted-write or power-loss behavior.
3. Transfer a fresh disposable C30 document with two distinct team names (ideally with Romanian diacritics). Disconnect the phone and internet. Open **Officiate → Matches List**, tap the match once and check for **Warm-up**, **Incidents**, and **Kick Off** in **Pre-Game**.
4. Open **Kick Off**, cancel **Coin Toss** once, then reopen it and select the first-half kicking team. Verify **Live Match** shows `0–0`, `00:00`, and **Start Game**. Wait, then close and reopen FORREF and the same match: time must still be `00:00`. Press **Start Game** and compare the display with an independent timer through screen-off. Pause and resume; record one goal. End the first half, close and reopen FORREF, and verify the recorded score before starting the second half. Record a goal for the other team.
5. Press **Full Time** and confirm. Check that the state is not completed yet. Press **Finish** and confirm. Restart the Watch, still offline, reopen the same rehearsal and check the same teams, `1–1`, **Completed**, and no Kick-off or Goal action. Re-offering the exact configuration must not erase the rehearsal; opening another received match must not show its score.
6. In a separate fresh rehearsal with players, while still offline, choose a team → **Yellow Card** → a listed player → **Dissent by word or action**. Start a red-card flow for the other team and select **Team Official · Not Listed**. Confirm that official red reasons are shown (for example **Physical or aggressive behaviour**, not **Serious foul play**). Back out once before the reason, then repeat and select a reason. Close and reopen FORREF; verify the last practice card, unchanged score and continuing clock. Check English and Romanian labels and pagination on the physical screen.
7. At half-time, check **Break Remaining** against an independent timer and browse **First-Half Events**. Verify that only first-half goals and cards appear under the correct teams and that the countdown keeps decreasing in the review. Reopen the watch app before expiry. At `00:00`, confirm the first-half clock remains frozen and the second half starts only after **Start 2nd Half**. In a separate rehearsal, check that starting the second half early also leaves the match clock unaffected by the break.
Report the firmware and the first unexpected operation/result, without including pairing codes or real participant details. If the scratch probe or configuration retention fails, stop and retain the original installation and evidence.

## What remains before official officiating

The rehearsal isolates UX and exchange verification from the sporting writer decision. Do not promote its files or flip controlled flags. The official path needs a qualified Watch-local D1 adapter and [independent continuity under AR-71](SSR-002_ARCHITECTURE.md#4-persistence-recovery-and-mm-03a), then activation-free admission of the original issued document to its single assigned writer. Kick-off, period transitions, goals and explicit Finish must commit lawful immutable Match Records before success, and the completed state must reopen from verified Match Memory. Official time needs separate device evidence through wrist-down, restart and time discontinuities. The existing on-Watch append probe is a way to narrow the storage choice; it is not acceptance of the journal.

## Verification

- The Watch regression drives the actual Matches List, Pre-Game, Coin Toss and Live Match callbacks. It checks cancel, stale taps, start gating, `0–0` at start, both halves, separate Finish, and recovery of the actual `1–1` score. Legacy rehearsal entries are replayed without rewriting their bytes.
- The disciplinary regression drives the team, sanction, recipient and reason callbacks in English and Romanian. It verifies filtering by team and sanction, rejection of wrong-scope reasons, no commit on Back, duplicate-tap protection, offline replay, score/clock isolation, and no automatic red.
- The half-time regression tests the display tick, match-clock freeze, both teams' grouped events, pagination, halftime/second-half exclusions, reopening, zero clamp and explicit second-half start.
- The live-match regression checks that the existing condition line stays visible on the match, team and card screens, and that the rehearsal phase is followed without changing the score.
- The Flutter/Watch interoperability test issues and transfers the real canonical bytes over the existing local gateway, closes the receiver, then completes and reopens a `1–1` rehearsal using those exact bytes.
- The return test uses the same gateway and a real file-backed SQLite replica. It covers partial upload, app restart, wrong association/scope, invalid or conflicting chains, a blocked phone write, a lost final response, exact retry, removal while disconnected, interrupted removal, refetch refusal and an invalid phone replica. The widget and Watch callback tests cover match-specific confirmation and explicit cleanup in the normal flow.
