# Bip 6 · Offline match rehearsal from a received configuration

**LOCAL GATE REQUIRED. This is a practice build, not an official officiating build.** It runs the whole basic flow locally from the exact phone-issued Match Document, but neither establishes sporting capture authority nor writes authoritative Match Records. Do not rely on it as the sole clock or record of an actual match. Match Memory return is outside this phase.

## What changed

Watch `1.0.114` adds **Open Rehearsal** under each verified copy in **Match Docs → Received Matches**. It uses that document's teams, stable team IDs and configured half duration. It requires no pairing check, transport, or activation after the copy is received. Kick-off, pause/resume, both halves, goals and score, Full Time, and explicit Finish are reachable. A finished rehearsal reopens with its final score and offers no further actions.

The rehearsal derives its clock from the existing non-official UTC segment engine; the display timer only redraws the projected time. Backward samples and overlong running segments stop the live rehearsal clock rather than fabricate elapsed time. Forward changes to the system clock inside the allowed window cannot reliably be distinguished from actual elapsed time.

Each action creates one bounded file in the separate `data://forref_rehearsal_v1.*` namespace. The files bind to the original document digest, Match ID and Watch ID. A reopen verifies and replays contiguous entries, and a stale action cannot overwrite an existing entry. Missing middle entries, altered bytes or a partial write fail closed. Loss of a suffix or all files is not distinguishable from an earlier rehearsal, and the adapter does not prove cross-runtime exclusion or power-loss durability. The rehearsal is capped at 256 actions per match. No legacy association, sporting journal, issued document, or installation identity is changed.

## Physical procedure

For the newer in-place `115` packages and reboot checks, see [connection recovery](ASSOCIATION_RECONNECT.md). The rehearsal steps are the same.

- **Watch package:** [FORREF 1.0.114 for Bip 6](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2F29566-FORREF-1.0.114-20261206125031.zab), SHA-256 `bc38cfe0037566d664f352ee1861fd4979e73d4c5751e2a1236f1824b7c212b9`. Both modules: `match-rehearsal-114`; functional revision `b472b245e006c31f77648a8213d1421cbc3b2a7f`; package source `d73176cd4ca49dadac5f7a09bbd7d76bb286ae91`.
- Scan the [install QR](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2FFORREF-1.0.114-Bip6-install.png) under **Zepp → Profile → Amazfit Bip 6 → Developer Mode**. Hosted QR expires **13 December 2026 at 14:50:34 EET (Europe/Bucharest)**. To regenerate, run `npx --yes @zeppos/zeus-cli@1.10.3 preview -t "Amazfit Bip 6"` from `apps/forref_watch_zepp` at the package source revision.

1. Install the Watch build **in place** with app ID `29566`. Reopen Zepp to load the updated Side Service. Keep the existing Android exchange build `0.0.1` (113); the phone protocol and application are unchanged. Use the Android installation and signer comparisons in the [exchange report](SIMPLE_DATA_EXCHANGE.md#physical-validation) if Android is not already on that build.
2. In **Settings → Provision → Phone Connection**, run the [File Record](FES-001_ASSOCIATION_SIMPLIFICATION.md#physical-procedure) probe first. Record the shorter replacement, app reopen, and Watch restart results. Separately run all six [FS Qualification](HW-004_R2_NATIVE_FILE_QUALIFICATION.md#how-to-read-the-scratch-matrix) cases and record the results without changing real files. Ordinary restart does not prove interrupted-write or power-loss behavior.
3. Transfer a disposable received C30 document with two distinct team names (ideally with Romanian diacritics). With Bluetooth to the phone and internet unavailable, open **Settings → Provision → Match Docs → Received Matches → [match] → Open Rehearsal**.
4. Kick off. Compare the display with an independent timer through screen-off. Pause and resume; record a goal for one team. End the first half, close and reopen FORREF, then verify the score and start the second half. Record a goal for the other team.
5. Press **Full Time** and confirm. Check that the state is not completed yet. Press **Finish** and confirm. Restart the Watch, still offline, reopen the same rehearsal and check the same teams, `1–1`, **Completed**, and no Kick-off or Goal action. Re-offering the exact configuration must not erase the rehearsal; opening another received match must not show its score.

Report the firmware and the first unexpected operation/result, without including pairing codes or real participant details. If the scratch probe or configuration retention fails, stop and retain the original installation and evidence.

## What remains before official officiating

The rehearsal isolates UX and exchange verification from the sporting writer decision. Do not promote its files or flip controlled flags. The official path needs a qualified Watch-local D1 adapter and [independent continuity under AR-71](SSR-002_ARCHITECTURE.md#4-persistence-recovery-and-mm-03a), then activation-free admission of the original issued document to its single assigned writer. Kick-off, period transitions, goals and explicit Finish must commit lawful immutable Match Records before success, and the completed state must reopen from verified Match Memory. Official time needs separate device evidence through wrist-down, restart and time discontinuities. The existing on-Watch append probe is a way to narrow the storage choice; it is not acceptance of the journal.

## Verification

- 42 Watch pretests and 486 Watch regressions passed. The added coverage drives the actual page callbacks and tests stale actions, corrupt evidence, exact document binding, pause/resume, both halves, separate Finish, and reopen.
- The Flutter/Watch interoperability test issued and transferred the real canonical bytes over the existing local gateway, closed the receiver, then completed and reopened a `1–1` rehearsal using those exact bytes.
- `./tool/verify_cloud.sh` passed analysis and all 750 tests. The Zepp package includes the compiled rehearsal page and matching stamps; its install QR was independently decoded.
