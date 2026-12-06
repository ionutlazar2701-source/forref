# HW-004 · Bip 6 Match Document transport qualification

**LOCAL GATE REQUIRED.** SSR-002B.3 is accepted in software. This build is for physical qualification of transport and transient verification, not Watch import or acknowledgement. Reuse the VPC-001 association from HW-003; do not start a new pairing or replace either installation.

## Coordinated build

- Accepted functional revision: `b87b4c75ba3088836eb691c4c211bd5027bf7aea`. Package source revision: `435c6550b9b1b54b0a8400c96e270a536237af30`. The package adds version metadata, sanitized diagnostics and their tests. The routes, validation decisions, issuance transaction and storage behavior are unchanged.
- FWatch: operational **FORREF**, App ID `29566`, `1.0.108` (108), stamp `hw-004-108`. Before stamping, the highest version code in repository history for this app ID was 107; code 108 and name `1.0.108` were unused. The matching Zepp Side Service is bundled in the same Watch package.
- Hosted preview: `29566-FORREF-1.0.108-20261206001008.zab` (800,933 bytes), SHA-256 `c1d1d78afe02850565bebdcc8829da94acb5a7d613ae8c803bf9bbe8a783a71e`. Zeus `1.10.3`, Bip 6 at `390×450` (device sources `9765120`, `9765121`, `10158337`). The independently decoded QR expires **13 December 2026 at 02:10:11 EET (Europe/Bucharest)**.
- Both compiled modules have the matching stamp, functional revision and manifest version. Embedded `app-side.js` SHA-256: `2a3192d1a2b3928333c9fd857fdb252538ee975895549be06dc4d3d1239896e6`.
- FMobile: `com.refapp.referee_phone` debug `0.0.1` (108), ARM64 Flutter engine, Flutter `3.47.2`. Uncompressed APK SHA-256 `b6b211bca41803d65a04136450c21920b7e086b63abc957813ac82f9462e0854`. Signing certificate SHA-256 `b7ffa1edbcf73c2ab6d159da519bf61c63a4ca09d5374547681a82b557166158` matches the previous cloud HW-003 APK; compare separately against the installed physical APK. Archive: `FMobile-HW-004-0.0.1-108-arm64-debug.apk.gz`, SHA-256 `28c2168761a28f91159e6fe2340336d802f85f0245ebdd2df3071cb31ecaf6cf`.
- Cloud evidence: `./tool/verify_cloud.sh` passed analysis and 441 core, 130 persistence and 165 phone tests. Watch `npm test` passed 505 tests. Six focused phone tests passed, including a 16,247-byte canonical document, oversized refusal without a seal, and exact replay after the test disconnects.

### In-place installation

1. Record the current installation identities, associated peer and a read-only sample of historical match evidence. On a debuggable phone, `adb shell run-as com.refapp.referee_phone sha256sum files/forref_capture_identity.json files/forref_watch_visual_pair_v1.json` can record fingerprints if those files are present. Keep the results local. On the Watch, record the installation ID in **Settings → Provision**, and note an existing match's visible state without starting or changing it.
2. Scan the supplied hosted QR in **Zepp → Profile → Amazfit Bip 6 → Developer Mode → Scan**. It must offer operational **FORREF 1.0.108**, not Trust Lab. Update in place and reopen Zepp so it uses the Side Service from the same package. If the hosted QR expires, run `npx --yes @zeppos/zeus-cli@1.10.3 preview -t "Amazfit Bip 6"` in `apps/forref_watch_zepp` at the package revision in a logged-in Zepp environment; the new package/QR has its own identity and expiration.
3. Unpack the supplied Android APK with `gzip -dk FMobile-HW-004-0.0.1-108-arm64-debug.apk.gz`. Use it only on ARM64 (`adb shell getprop ro.product.cpu.abilist`) and only if `apksigner verify --print-certs` reports the same signer as the installed copy. Get the installed APK path with `adb shell pm path com.refapp.referee_phone` and pull the `base.apk` path to compare fingerprints. Check the installed version code (`adb shell dumpsys package com.refapp.referee_phone`); the update code must be at least that high. Then use `adb install -r FMobile-HW-004-0.0.1-108-arm64-debug.apk`. If the supplied signer differs, build locally with the same debug keystore used for the installed app. Do not uninstall, change application ID, reset pairing or clear storage to force an update.

```bash
git fetch origin cursor/ssr-002a-match-document-4ae8
git worktree add --detach ../forref-hw004 435c6550b9b1b54b0a8400c96e270a536237af30
cd ../forref-hw004/apps/referee_phone
flutter pub get
flutter build apk --debug --build-name=0.0.1 --build-number=108
# After comparing the signing certificates:
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

Use the installed version code or higher if it already exceeds 108. A locally rebuilt APK gets its own hash. Preserve the running app and device data if an update is refused.

## Diagnostics

Collect only lines prefixed `FORREF_HW004`. On Android: `adb logcat -v brief -s flutter | rg --line-buffered FORREF_HW004`. For Watch and Zepp Side Service, collect the same prefix if their Developer Mode log capture is available. These lines do not include participant data, team labels, canonical document text, pairing codes or peer installation IDs.

- Use `match` to isolate the selected match and `request` to join the same exchange across hops. A retry normally has a different `request`; for the same `match`, `hash` and `bytes` must remain identical.
- `hop=phone stage=prepared` is the canonical UTF-8 byte count and SHA-256 after the phone read-back. It does **not** show that the Watch received it. `hop=watch stage=verified` gives the independently verified bytes and digest. With no Watch logs, join the phone line and the Watch status by selecting a single match at a time; the status is only reachable after the Watch checks the phone's claimed digest against its received canonical bytes.
- `hop=watch stage=rpc` is the observed Watch request round trip in milliseconds. Phone `elapsed_ms` is handler work, Side Service `elapsed_ms` is its observed HTTP path, and Watch `verified` is the whole Watch attempt. These are elapsed measurements, not clock evidence.
- For refusal, record `hop`, `stage`, `reason`, and the selected match and request. `stage=issuance reason=document-size` on the phone is the 16,384-byte canonical software ceiling before first seal. `http-transport`, `http-body`, `http-envelope`, and Watch reply/codec/digest stages are distinct evidence; a timeout alone is not proof of a payload-size limit. If a hop cannot be observed, mark it unobserved, not successful.

## Physical acceptance

| Check | Action and expected result |
| --- | --- |
| HW-004.01 · Retained pair | Launch both updated apps after reopening Zepp. Check the same Watch installation and the retained verified association. Device and Side Service build logs, if available, should both report `hw-004-108`. Do not choose **Pair Watch** or start a new visual comparison. Stop if retained association is absent. |
| HW-004.02 · Test matches | Create three new saved setup drafts (do not kick off): A45 with 45-minute halves, B35 with 35, C30 with 30. Include names such as `A45 Știința` vs `A45 Târgu Mureș`, `B35 Unirea Iași` vs `B35 Crișul` and `C30 Câmpulung` vs `C30 Oțelul`. Note each match ID and duration. |
| HW-004.03 · Discover | In FMobile **Settings → Watch provision**, select each saved draft and choose **Offer Match Document**. Offers last five minutes and are volatile. In FWatch **Settings → Provision → MATCH DOCS → LIST PHONE OFFERS**, verify three distinguishable match rows. Discovery does not freeze the drafts. |
| HW-004.04 · Fetch | Choose each row independently. Expect **Document verified · not imported** (`Document verificat · neimportat`) for each. Check the selected match and digest in the trace and confirm no row was substituted. |
| HW-004.05 · Exact retry | Fetch each again while offered. Record the new request ID and identical match ID, canonical byte count and SHA-256. Confirm the already issued setup cannot be changed and that a replay does not reseal it. |
| HW-004.06 · Interrupt | Temporarily interrupt Bluetooth or the local link while a fetch is outstanding. Restore it and retry manually. If a phone `prepared` line was captured but the Watch did not verify, the subsequent Watch verification must match the original byte count and hash. An interruption before the phone sealed is useful evidence but does not pass the lost-reply case. Attempt again if the intended window was not observed. |
| HW-004.07 · Restart | Fully close and relaunch both apps. Re-offer the same issued match on the phone, discover and fetch it again. The original hash and bytes must match. Do not pair again. |
| HW-004.08 · Offline | Disable phone Wi-Fi and mobile data, keeping Bluetooth and local Zepp communication available. Repeat discovery and fetch without re-pairing. Check Watch verification against the retained digest. |
| HW-004.09 · Payloads | First use realistic rosters in a fresh draft, e.g. 18 synthetic named players per side with numbers. Then use a separate fresh draft with the near-ceiling fixture below. Record successful size range, `rpc` time, the first observed refusal or timeout, and the reported stage. Do not infer the physical cap from the software ceiling. |
| HW-004.10 · No import | The Watch never offers a new match to officiate or says the document was imported or saved. The retention checks from step 1 still match; no new sporting event, import, acknowledgement or activation occurred. Check the phone has no received/verified status for this path and that the historical match remains unchanged. |

### Near-ceiling fixture

Use 24 synthetic players per side in a fresh match. For each side, use shirt numbers 1–24, and names consisting of 78 copies of `Ș` followed by the two-digit shirt number (`01`–`24`), with no spaces. To generate the name for shirt 7 on a machine with Python: `python3 -c 'print("Ș"*78 + "07")'`. This yields 80-character names with long UTF-8 representation while staying within the header codec's name bound. The file-backed cloud fixture sealed a 16,247-byte document with those rosters; the exact size on a physical phone depends on team names, principal and other header fields. Keep team names short, use synthetic names only, and use the exact reported byte count. If the first seal refuses `document-size`, the draft remains unissued; remove one synthetic player and retry. A sealed document cannot be edited to tune its size; use another fresh draft. Wait out any existing five-minute offers if the three offer slots are occupied.

Record pass/fail/unobserved per check. Preserve all existing data and do not use **Receive**, Trust Lab, or any activation route. MDL-04 import and configuration ACK remain separate.
