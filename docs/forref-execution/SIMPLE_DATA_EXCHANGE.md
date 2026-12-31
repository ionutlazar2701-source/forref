# FORREF · Simple data exchange

**Validation candidate on [draft PR #118](https://github.com/ionutlazar2701-source/forref/pull/118). LOCAL GATE REQUIRED. The full officiate-and-return workflow is not delivered.** The starting PR head was `089b5e2b0530ec4e0bc034db4291862a2728d25d`, the completed FES-01 diagnostic and audit on top of founder-verified revision `98c371ec03e937b0832831323fa6b8f36669fb0d`.

This report covers exchange build `1.0.113`. See the [offline match rehearsal](OFFLINE_MATCH_REHEARSAL.md) for Watch `1.0.114`, which adds a practice-only workflow on the same received bytes and does not change sporting admission.

## Current sync and recovery

Use paired debug builds. Keep FMobile and Zepp open on the Android phone and run **Sync** from Watch Home. The watch shows separate incoming and outgoing counts for matches and training. If the connection fails, reopen both phone apps, verify the existing pairing and retry.

- **Match configurations.** FMobile can offer three at a time. Each offer lasts up to five minutes and ends on phone app restart. Issuing the document locks editing. FWatch reports storage only after reading back the exact copy. FMobile checks the current pairing, fetch request, match ID and document hash before closing the offer. Match Details shows the report for that pairing while it remains in transfer history. It confirms the earlier read-back and cannot establish that the copy is still present.
- **Lost confirmation.** The watch keeps the configuration. Check Match Details on the phone. If storage is unconfirmed, retry Sync or offer the same match again if the offer has closed. An identical copy can be verified again without creating a second match. Older builds may leave storage unconfirmed.
- **Match returns.** Only finished rehearsals return over this connection. The phone keeps these separate from official Match Memory. Neither a configuration receipt nor a rehearsal grants permission to record an official match.
- **Training.** Plans travel in batches. The phone keeps each offered revision pending until the watch confirms it. Results can include up to 1,200 GPS fixes. The phone refuses receipt if advertised fixes are missing. To keep the result on the watch, sync from the training result screen. Home Sync removes results it sends after the phone confirms receipt.

In watch 1.0.159 the execution file can use the existing 64,000-byte
receiver allowance for runtime pauses, measurements and the end timestamp.
The 16,000-character plan admission limit and sensor file limits are unchanged.
The watch allows extra BLE time for large training results, up to 60 seconds
per attempt. The phone bridge deadline and one-retry policy are unchanged.

Sync looks up the current Zepp link visit in either supported app data location.
An unavailable attachment blocks submission. A missing or mismatched reply
keeps the result retryable. Only a matching received or duplicate receipt
enables local deletion from the result screen. Check status can reread a
temporarily unavailable result without discarding the local files.

**LOCAL GATE REQUIRED.** On paired Android and Bip 6 hardware, interrupt Bluetooth during transfer and again during confirmation. Reconnect and retry. Check for one configuration per match, one execution with the full track in Training History and no loss of unconfirmed results. Verify that pending plans resume and a configuration opens offline. The original build report follows.

## What this build does

- **Associate:** Compare five characters and approve on FMobile. FWatch reads back one current, installation-bound record before sending an ACK. FMobile persists its matching record before confirming. Repeated ACKs for the exact current association don't create another record. Verify checks the peer separately from local association. Explicit unpair needs no connection; the other endpoint learns about it on an exact reconnect.
- **Transfer:** FMobile offers a selected match using the existing Zepp RPC → Side Service → Android loopback route. FMobile seals one Match Document for the exact assigned Watch. FWatch explicitly selects the offer, checks its scope and digest, saves one copy keyed by the original Match ID, and verifies the copy byte for byte. It refuses to overwrite a conflicting or unreadable copy. Repeating an exact transfer does not create another match.
- **Open offline:** On FWatch, **Match Docs → Received Matches** lists the local copies. Select a match to see its teams and configured half duration without opening the connection. The match is a **read-only configuration**. It is not marked Ready, activated, or admitted for sporting capture. No phone-side durable import receipt is sent for this preview.

## Why this shape

The old Watch association store staged approval durably, used a sporting journal append helper for receipts, and maintained recovery generations. The old FMobile association store kept a history directory in addition to its current record. None of that history is needed to choose a current peer. Now each endpoint needs just one current association tuple, and a live comparison can be lost without losing sporting data. The five-character code and request ownership are temporary. Protocol v2 uses the existing operation names; mixed pairing versions refuse rather than interpret retired evidence as consent. Historical files and readers are retained for existing diagnostics; the current document route does not use them. Peer matching is human-confirmed association, not cryptographic mutual authentication.

The configuration copy uses an ASCII storage envelope containing the exact canonical document, hash and issuing phone ID. Escaping protects Unicode in transit to and from the native filesystem without altering the underlying document. A directory listing is a view of those per-match files; there is no second mutable index. Re-pairing doesn't change the document's writer assignment, import old pairing evidence, or remove or duplicate a local match. Neither an unpair nor a closed app deletes a match.

| Boundary | Replace | Keep |
| --- | --- | --- |
| Association storage | Durable approval stages, recovery generations and the operational receipt history → one current, versioned tuple per endpoint | Installation continuity, existing files and exact peer/association scope |
| Pairing and verification | Persisted request ownership → bounded comparison in memory, exact ACK and explicit unpair | Five-character visual confirmation and the existing transport gateway |
| Match transfer | Transient verified response → retained, read-only copy per Match ID | Exact canonical bytes, original writer, configuration freeze, explicit selection and size limits |
| Sporting persistence | Nothing | Existing journal, clock authority, evidence, and the requirement for D1 before sporting success |

Locally absent, explicitly unpaired, or unreadable records do not authorize a document operation. A new comparison can run while an existing tuple stays in place. Approval plus exact read-back commits a new local tuple; a matching ACK confirms the peer. Restarts drop unfinished comparisons. Unpair retires only the current tuple; either endpoint can perform it offline. A valid local tuple can be disconnected, and a connectivity failure does not revoke it.

This design uses documented Zepp `writeFileSync`, `statSync`, `readFileSync` and `readdirSync`. It does not depend on resolving the reported Bip 6 `openSync` object for association or configuration copies. At D08 the combined mask was 1089 (1/64/1024); the object is not proof of a fault in either the flags or the path. Exact read-back is tested; the replacement's atomicity, interrupted-write behavior, device retention, and physical payload limits are not established. An unreadable record is not an authorization. The retained FES scratch screen remains available so the primitive can be exercised before trying the candidate exchange.

## Sporting boundary and remaining work

The sporting path does not consume these configuration copies. `selected_match.js` resolves the earlier transfer registry and admission files. `match_lifecycle.js` gates the activated controlled lifecycle, and `controlled_watch_capture.js` explicitly withholds official temporal and sporting flags. Promoting those fixtures or synthesizing an activation record would not make official match time, exclusive writing, or D1 durability true. The Android gateway has no `memory.return` receiver; the shared record codec is not itself a replica transaction. A full-time UI state or a score cannot prove a complete terminal Match Memory.

To meet the full product definition, the same issued configuration must open a single qualified, Watch-local writer without a separate activation. That writer must resolve local continuity, commit lawful phase/time/event records before acknowledgement and seal a complete terminal frontier. Then the existing link can carry the immutable originals and their referenced evidence; FMobile must only publish its report and acknowledge after verifying and committing the exact replica. Neither endpoint should reconstruct or delete sporting history when a retry is ambiguous. No phase/clock semantics, installation IDs, issued bytes, signing identity, or historical sporting records are changed by this candidate.

| Referee workflow | Status |
| --- | --- |
| Connect, disconnect, re-pair | Implemented; physical link and retention not yet observed |
| Prepare, transfer, reopen the same configuration offline | Implemented as a read-only preview; actual Bip 6 persistence and payload capacity are unobserved |
| Retry a configuration transfer without another match | Exact replay covered in software; corrupt local evidence is retained and refused |
| Officiate independently on the new configuration | Not implemented; an activation-free official writer and qualified time/D1 are missing |
| Return Match Memory and build a report | [Software fixture round trip](MATCH_MEMORY_RETURN_FIXTURE.md) implemented; there is no official terminal exporter or live replica receiver |

## Physical validation

See [connection recovery](ASSOCIATION_RECONNECT.md) for the later no-repair restart procedure; the original validation packages below are historical.

1. Use the matched validation packages. Install both **in place**; do not uninstall, clear storage, or change the Watch App ID `29566`. Verify the installed Android signing certificate before `adb install -r`, and use the original signer if it differs. Reopen Zepp to load the updated Side Service. The transport is Android debug loopback, not a public release transport.
2. On FWatch, use **Settings → Provision → Phone Connection → File Record**. Follow the [FES whole-file sequence](FES-001_ASSOCIATION_SIMPLIFICATION.md#physical-procedure): absent → long → shorter exact replacement → app reopen → watch restart → intentional malformed fixture. Stop if exact read-back or retention fails. A prior run may already have left the scratch record in place; in that case, the long write tests replacement. The first transfer of a fresh Match ID tests creation. This is not a power-loss test.
3. On FMobile, open the Watch section in Settings and tap **Connect**. On FWatch, open **Phone Connection → Pair Phone**, compare the five characters, and confirm on FMobile. Check the same association after reopening both apps, with **Verify Connection**. Repeat once with an interrupted/lost response; a lost session requires a fresh comparison if the exact association can't be verified. Power off/disconnect the peer and explicitly unpair locally; after restoring the link the retired tuple must not admit a document operation. Confirm again to pair with a new association ID.
4. With internet disabled but the local Zepp connection available, offer three distinct matches on FMobile: A45, B35 and C30. Use Romanian diacritics and realistic rosters. On FWatch select each offer explicitly and confirm **Configuration stored on Watch**. Repeat a transfer, interrupt one response and retry, and reopen both apps. The same Watch must get the same issued bytes, and a different Watch must not inherit that assignment. Try a disposable offer near the 16 KiB canonical document ceiling separately; successful delivery of the other drafts does not establish the ceiling on Bip 6.
5. Disable the link and reopen FWatch. Select each copy in **Match Docs → Received Matches**. Check the same names and 45/35/30-minute durations and one entry per Match ID. No fixture should reach an official kickoff or a Memory-return screen. Confirm the pre-existing installation identity, association history and sporting evidence were retained. Report the first observed refusal and the Watch firmware if available; keep IDs, comparison codes and participant data out of shared diagnostics.

No actual Bluetooth, battery, hardware time, signing upgrade, writer exclusion, persistent storage, or power-loss result is claimed from cloud tests.

The candidate passes the physical gate only if the scratch content survives both restarts exactly, the two endpoints agree on the same pair after an app restart, the old ID is refused after offline unpair and reconnect, and all three drafts reopen offline with their original data and no duplicates. If the scratch test fails, stop before pairing or offering a match. If a transfer fails, keep the issued document and both installations in place; report the operation and observed status.

For the Android update, get the installed APK path with `adb shell pm path com.refapp.referee_phone`, pull its `base.apk`, and compare `apksigner verify --print-certs` on the installed and candidate APKs. Check `adb shell getprop ro.product.cpu.abilist` for ARM64 and `adb shell dumpsys package com.refapp.referee_phone` for the installed version code. Use `adb install -r` only with a matching signer and a candidate version code at least as high as the installed one. If the signer differs, build from the candidate revision with the original keystore; never uninstall to make the update succeed.

## Validation packages

- **Amazfit Bip 6:** App ID `29566`, version `1.0.113` (113), device and Side Service stamp `simple-exchange-113`, functional revision `b53eb5a7785314f5db524126ed7dd6661b17af8b`. [Watch ZAB](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2F29566-FORREF-1.0.113-20261206104735.zab) SHA-256 `9ce63d628e308a902feeb71d51f0f9fd7512eb31e0169f17a9adb20dcb229928`. `app-side.js` SHA-256 `e6504c4efc1d5ae95ba5c459605d32866975dd58bfc634cf83daffc41f17cbd8`.
- The original [QR](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2FFORREF-1.0.113-Simple-Exchange-Bip6-install.png) was valid through **13 December 2026 at 12:47:38 EET (Europe/Bucharest)**. To generate a fresh QR, preview package revision `c564135f8d7914c36de5944d7b6f1df60d647cc7` with `npx --yes @zeppos/zeus-cli@1.10.3 preview -t "Amazfit Bip 6"` from `apps/forref_watch_zepp`. Scan the fresh QR in **Zepp → Profile → Amazfit Bip 6 → Developer Mode**.
- **Android:** `com.refapp.referee_phone`, debug `0.0.1` (113), includes ARM64, source revision `4f4064837ff7eb3f51deb7d0c3d6202edb06a888`. [APK archive](https://cursor.com/agents/bc-1b409ef7-db6d-4734-859e-a7789d3a4ae8/artifacts?path=%2Fopt%2Fcursor%2Fartifacts%2FFMobile-Simple-Exchange-0.0.1-113-arm64-debug.apk.gz) SHA-256 `202670af84340606874455342a15c86be99de32191ec9570721e67b12615ef11`; unpacked APK SHA-256 `90d807eb86f9dcad24ca106588e54e98420190bd9a69396b2e8e34dec2be0cc4`. Signer SHA-256 `b7ffa1edbcf73c2ab6d159da519bf61c63a4ca09d5374547681a82b557166158`, identical to the earlier HW-004 cloud package; compare the installed signer independently. Unpack with `gzip -dk FMobile-Simple-Exchange-0.0.1-113-arm64-debug.apk.gz`, then apply `adb install -r FMobile-Simple-Exchange-0.0.1-113-arm64-debug.apk` after the certificate and version checks.

## Software verification

- `./tool/verify_cloud.sh` passed analysis and all 750 tests: 441 Match Core, 130 persistence and 179 phone.
- `npm test` in `apps/forref_watch_zepp` passed 39 pretests and 486 Watch regressions.
- `flutter test tool/exchange_smoke_test.dart` in `apps/referee_phone` started the Flutter loopback and connected the real Watch JavaScript through the Side Service packet adapter. It discarded a successful ACK, retried it, fetched the same Unicode document twice, verified that FMobile's sporting store stayed empty, reconciled revocation, then opened the exact saved document in a fresh Watch process with no live receiver.
- The focused phone regressions cover v1 refusal, a dropped or expired comparison, exact ACK replay after restart, local unpair taking precedence over a delayed ACK, stale or wrong peers, and a fresh comparison over corrupt association evidence. The identity guard refuses to allocate a replacement over surviving v2 evidence.
