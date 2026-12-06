# SSR-003B · Device association lifecycle

**LOCAL GATE REQUIRED.** This mission extends VPC-001 for the controlled MVP and prepares matched developer builds. It does not declare the physical HW-004 transport incident resolved. Read the general [HW-004 transport procedure](HW-004_MATCH_DOCUMENT_TRANSPORT_QUALIFICATION.md) for roster, payload and replay fixtures; use the SSR-003B build identities and pairing controls for this run.

## What the pinned HW-004 source shows

At `ef0aa625742672de7cc86a4e46f17cf4d6c052ff`, a successful FMobile offer proved only that the phone could read its own association and open a temporary offer. The Watch independently checked its durable installation and visual pairing evidence before making `configuration.list`. The old **Check visual pairing, then list again** status covered local absence, unreadable/conflicting evidence, approved-but-unresolved staging, a local change while the RPC was outstanding, and some remote-binding failures. It did not identify one of them.

Controlled fixtures reproduced the Watch warning without any RPC when a durable installation was missing or conflicted, the approved stage was pending, or the pairing record was malformed. They also reproduced a warning after a real phone loopback `409` for the wrong association ID. A cancelled phone comparison kept the old committed tuple and the same offer still listed under it. A Watch page could retain an earlier **Pairing evidence kept** message after its underlying evidence changed. A bound torn Watch receipt can replay only with its original stage and the phone's exact committed confirmation; arbitrary fragments cannot become an association.

The physical incident has no supplied stage trace or retained-file snapshot, so none of these controlled cases proves its cause. In the new build collect the relevant `FORREF_HW004` stage/reason (`preflight-association`, `reply-association`, `phone-refusal`, etc.) before attempting recovery. Distinguish invalid installation, absence, unreadable/conflicting association, pending approval, revocation and mismatched identity/scope. Do not repair installation identity from the pairing screen.

## Lifecycle and boundaries

- **Pair / re-pair:** FMobile opens the existing 60-second comparison with a new five-character code and session. FWatch shows the code, FMobile explicitly approves, and the original write/read-back confirmation flow persists the new association. Re-pairing with a different installation requires explicitly retiring or recovering the old association on the endpoint that still holds it. An old association ID is never reused. A retained legacy pairing is not a Match Document credential.
- **Cancel:** End only the pending comparison. A previously confirmed pair remains active, and late responses cannot promote the cancelled tuple. The persistent association state is independent of the last attempt.
- **Unpair:** Confirm locally. FMobile atomically retains a revoked association after preserving its old record; FWatch appends and reads back an exact revocation in its existing VPC history. The initiating side refuses the old association without waiting for the peer. Pairing evidence and installation IDs are preserved.
- **Verify connection:** Use the existing gateway and Side Service. `pair.visual.reconcile` binds the exact session, phone and Watch installations, and an explicit revocation flag. A scoped durable revocation cannot be undone by replay. A retired tuple can report revocation but cannot replace or revoke the current pair. The Watch also retries the original approved stage when there is pending evidence.
- **Recover pairing:** This is a separate, explicitly authorized operation for uncertain pairing evidence. On the phone, recovery retains the previous bytes before a newly approved commit replaces the active pairing record. On the Watch, recovery opens a fresh pairing-only generation and retains prior bytes; it does not repair or adopt corrupt data. A fresh comparison is required. If the device cannot preserve evidence or verify storage, fail closed. No activation or match repair is available here.

During a partition the peer cannot know a revocation took place until the devices exchange evidence. The initiating endpoint stops participating immediately after read-back; reconcile on reconnect using **Verify connection** before retrying or pairing again. The receiver of a revoked tuple also refuses it. This is controlled local association, not cryptographic mutual authentication or protection against impersonation/relay. Use matched builds; a downgrade is not a recovery path.

Unpairing and re-pairing never change installation IDs, match IDs, issued bytes, Match Memory, historical sporting evidence, or an assigned writer. Re-pairing the same Watch can fetch a retained same-recipient seal after re-offering. Re-pairing a different Watch does not make previously issued documents transferable to it. Configuration discovery/fetch still has no Watch import, durable configuration ACK, sporting writes or activation.

## Coordinated builds

- Functional revision `19a80491dcea18c65f034aef7f2c5e89b0b8cbf4`; package revision `98840614dde7409256b6a3de027109e50b7e7103`.
- Operational FWatch App ID `29566`, version `1.0.109` (109), build and Side Service stamp `ssr-003b-109`. Version 108 was the highest earlier operational version code in repository history. Use the supplied QR under **Zepp → Profile → Amazfit Bip 6 → Developer Mode → Scan**. The hosted preview QR expires **13 December 2026 at 11:12:10 EET (Europe/Bucharest)**. If it expires, run `npx --yes @zeppos/zeus-cli@1.10.3 preview -t "Amazfit Bip 6"` from `apps/forref_watch_zepp` in a logged-in Zepp environment at the package revision; the new QR has its own identity and expiration.
- `29566-FORREF-1.0.109-20261206091206.zab` SHA-256: `09848648e81101a2b1418c7db8217f722eb4f51b2d6057620241c778217b13ce`. The bundled `app-side.js` SHA-256 is `a7f143b8fabcb6022b0841eaa6206fb21372782afe2c7a93fecf6423d098b06c`. Both bundled manifests and compiled build stamps were verified.
- FMobile `com.refapp.referee_phone`, debug `0.0.1` (109), ARM64. Compare the installed `base.apk` signature using `adb shell pm path com.refapp.referee_phone`, `adb pull`, and `apksigner verify --print-certs`. Only install supplied APKs over a compatible version signed by the same certificate. If the signer differs, build with the original keystore:

```bash
git fetch origin cursor/ssr-002a-match-document-4ae8
git worktree add --detach ../forref-ssr003b 98840614dde7409256b6a3de027109e50b7e7103
cd ../forref-ssr003b/apps/referee_phone
flutter pub get
flutter build apk --debug --build-name=0.0.1 --build-number=109
# Only after comparing the signing certificates:
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

Use the installed version code or higher if it already exceeds 109. Do not remove the installed app or clear data if Android refuses the update.

For the supplied `FMobile-SSR-003B-0.0.1-109-arm64-debug.apk.gz`, unpack with `gzip -dk FMobile-SSR-003B-0.0.1-109-arm64-debug.apk.gz` and verify the uncompressed APK SHA-256 `6b6a0aa78d6658104a5de520884d5a5e03f9a44fe47ca324a0f47291af4da4e8`. The cloud debug signing certificate SHA-256 is `b7ffa1edbcf73c2ab6d159da519bf61c63a4ca09d5374547681a82b557166158`. The archive SHA-256 is `a44bcb6c92366424e87da3aca1644acce7e81b682f93dd7ffcd0907829aaff21`.

## Software verification

- Focused Flutter lifecycle, gateway, Settings and Match Document tests: 34 passed. Includes the real loopback wrong-association refusal and exact offline revocation reconciliation; an old receipt cannot revoke a replacement association.
- Watch `npm test`: 27 pretests and 486 regression tests passed. The focused Watch run covers the HW-004 local refusals and pairing-only recovery through successful discovery and verified fetch with historical files unchanged.
- `./tool/verify_cloud.sh`: clean analysis; 441 Match Core, 130 persistence and 169 FMobile tests passed. These and the independently decoded QR verify software and package evidence only.

## Physical qualification

1. Update both FORREF builds **in place**; keep the installed Android signer and app data. Do not uninstall, reset pairing, clear storage, or launch Trust Lab. Reopen Zepp to load the matching Side Service.
2. Before trying to repair HW-004, note the persistent pairing state and last attempt on both endpoints. Record a scoped installation fingerprint and the visible evidence of one existing match. Reproduce **MATCH DOCS → LIST PHONE OFFERS** and record the precise `FORREF_HW004` stage/reason on the Phone/Watch/Side Service if possible. No RPC on a local preflight refusal is expected. With no trace, mark the root cause unobserved, not resolved.
3. Use **Settings → Provision → Phone Connection → Verify connection** on the Watch for a pending or mismatched attempt. Try only an exact staged replay. If an expired attempt is cleared and the original pair is valid, keep it and retry discovery. If evidence is irrecoverably inconsistent, explicitly use **Recover pairing** on the affected endpoint and the existing five-character comparison. On a peer still holding an old association, explicitly unpair when needed before starting the new comparison. Never clear storage to force success.
4. With an active pair, select **Connect Watch** on the phone and **Pair Phone** on the Watch, then cancel on the phone. Confirm the attempt reports cancellation separately from the active pair; stale confirmation must not change the association. **Verify connection** on its own must not open or replace a pairing session.
5. Test **Unpair Watch** and **Unpair Phone** independently. Reject the first confirmation to verify no change. Repeat with Bluetooth unavailable and explicitly confirm; restart that endpoint and confirm it remains unpaired. Reconnect and verify on the Watch so the exact old tuple is reconciled. The old tuple must fail discovery and fetch. Record any refusal stage, not just the UI message.
6. Re-pair the same Watch. Re-offer a document already issued to it; discovery should succeed and the verified digest must match the original. Pair a different installation with explicit approval and verify it cannot fetch the old writer's document. If an alternate installation is unavailable, mark that physical scenario unobserved.
7. Interrupt while association confirmation is outstanding (do not interrupt file writes by deleting files). Restart and try **Verify connection**; a committed exact confirmation can replay, and an abandoned uncommitted attempt cannot. Test once with internet disabled and local communication enabled.
8. Recheck stored installation identities, historical match evidence, original issued digest/writer, and the lack of new imported matches or sporting records. Document delivery remains **Document verified · not imported**. No merge or MDL-04 follows this mission.
