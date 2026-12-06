# Bip 6 · Offline match rehearsal from a received configuration

**LOCAL GATE REQUIRED. This is a practice build, not an official officiating build.** It runs the whole basic flow locally from the exact phone-issued Match Document, but neither establishes sporting capture authority nor writes authoritative Match Records. Do not rely on it as the sole clock or record of an actual match. Match Memory return is outside this phase.

## What changed

The Watch **Officiate → Matches List** lists verified received configurations as **Practice**. Selecting one opens **Pre-Game** immediately. **Warm-up** has a separate disposable stopwatch; **Incidents** opens a screen that reports recording is unavailable. Neither changes the match clock or writes history. **Kick Off** opens **Coin Toss**, asking which team takes the first-half kick-off (not who won the toss). Choosing either team records the selection for that Match ID and opens **Live Match** at `0–0 · 00:00`. Only **Start Game** starts the rehearsal clock. Cancelling the toss writes nothing.

The flow uses the received document's teams, stable team IDs and configured half duration. It requires no pairing check, transport, or activation after the copy is received. Pause/resume, both halves, goals and score, Full Time, and explicit Finish are reachable. Reopening retains the chosen team if not yet started, and resumes the recorded phase and score if already started, including rehearsals made before the coin-toss step was added. A finished rehearsal offers no further actions. The original **Settings → Provision → Match Docs → Received Matches → Open Rehearsal** entry still opens the same rehearsal. The legacy assigned-match route and its gates are unchanged.

The rehearsal derives its clock from the existing non-official UTC segment engine; the display timer only redraws the projected time. Backward samples and overlong running segments stop the live rehearsal clock rather than fabricate elapsed time. Forward changes to the system clock inside the allowed window cannot reliably be distinguished from actual elapsed time.

Each action creates one bounded file in the separate `data://forref_rehearsal_v1.*` namespace. The files bind to the original document digest, Match ID and Watch ID. A reopen verifies and replays contiguous entries, and a stale action cannot overwrite an existing entry. Missing middle entries, altered bytes or a partial write fail closed. Loss of a suffix or all files is not distinguishable from an earlier rehearsal, and the adapter does not prove cross-runtime exclusion or power-loss durability. The rehearsal is capped at 256 actions per match. No legacy association, sporting journal, issued document, or installation identity is changed.

## Physical procedure

1. Install the Watch build **in place** with app ID `29566` in **Zepp → Profile → Amazfit Bip 6 → Developer Mode**. Reopen Zepp to load the updated Side Service. Keep Android `0.0.1` (115); the phone protocol and application are unchanged. See [connection recovery](ASSOCIATION_RECONNECT.md) for the Android build, signer and reboot procedure. Do not uninstall either app or clear data.
2. In **Settings → Provision → Phone Connection**, run the [File Record](FES-001_ASSOCIATION_SIMPLIFICATION.md#physical-procedure) probe first. Record the shorter replacement, app reopen, and Watch restart results. Separately run all six [FS Qualification](HW-004_R2_NATIVE_FILE_QUALIFICATION.md#how-to-read-the-scratch-matrix) cases and record the results without changing real files. Ordinary restart does not prove interrupted-write or power-loss behavior.
3. Transfer a fresh disposable C30 document with two distinct team names (ideally with Romanian diacritics). Disconnect the phone and internet. Open **Officiate → Matches List**, tap the match once and check for **Warm-up**, **Incidents**, and **Kick Off** in **Pre-Game**.
4. Open **Kick Off**, cancel **Coin Toss** once, then reopen it and select the first-half kicking team. Verify **Live Match** shows `0–0`, `00:00`, and **Start Game**. Wait, then close and reopen FORREF and the same match: time must still be `00:00`. Press **Start Game** and compare the display with an independent timer through screen-off. Pause and resume; record one goal. End the first half, close and reopen FORREF, and verify the recorded score before starting the second half. Record a goal for the other team.
5. Press **Full Time** and confirm. Check that the state is not completed yet. Press **Finish** and confirm. Restart the Watch, still offline, reopen the same rehearsal and check the same teams, `1–1`, **Completed**, and no Kick-off or Goal action. Re-offering the exact configuration must not erase the rehearsal; opening another received match must not show its score.

Report the firmware and the first unexpected operation/result, without including pairing codes or real participant details. If the scratch probe or configuration retention fails, stop and retain the original installation and evidence.

## What remains before official officiating

The rehearsal isolates UX and exchange verification from the sporting writer decision. Do not promote its files or flip controlled flags. The official path needs a qualified Watch-local D1 adapter and [independent continuity under AR-71](SSR-002_ARCHITECTURE.md#4-persistence-recovery-and-mm-03a), then activation-free admission of the original issued document to its single assigned writer. Kick-off, period transitions, goals and explicit Finish must commit lawful immutable Match Records before success, and the completed state must reopen from verified Match Memory. Official time needs separate device evidence through wrist-down, restart and time discontinuities. The existing on-Watch append probe is a way to narrow the storage choice; it is not acceptance of the journal.

## Verification

- The Watch regression drives the actual Matches List, Pre-Game, Coin Toss and Live Match callbacks. It checks cancel, stale taps, start gating, `0–0` at start, both halves, separate Finish, and recovery of the actual `1–1` score. Legacy rehearsal entries are replayed without rewriting their bytes.
- The Flutter/Watch interoperability test issues and transfers the real canonical bytes over the existing local gateway, closes the receiver, then completes and reopens a `1–1` rehearsal using those exact bytes.
