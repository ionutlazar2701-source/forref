# HW-003 · Bip 6 visual pairing qualification

**LOCAL GATE REQUIRED.** This is a coordinated developer build for VPC-001. Visual pairing confirms a logical device association; it is not cryptographic mutual authentication or protection against a malicious relay. No physical result is asserted here.

## Coordinated build

- Accepted functional source: `712aa7584a051402d8aa74bc07675188cda5a7e2`. Package source (version stamp and metadata checks only): `17bc03aa873574dd0f8867da29a90f1ee3ab3d8d`.
- **FWatch:** operational FORREF, app ID `29566`, version `1.0.107` (107), build stamp `hw-003-107`. The repository history for this app ID includes code 106 (`1.0.6-nfv5`); 107 is unused at the baseline and greater than all earlier observed codes.
- **Zepp Side Service:** included in the same Watch package, not a separate installation. The Device App and `app-side.js` both carry `hw-003-107` and the accepted functional revision. Embedded `app-side.js` SHA-256: `73f540676b8a6d905ec5720dc628f15328c79f6b23283d993994b852fcc2afeb`. After the in-place update, reopen Zepp before testing so it loads the bundled service; if logging is available, check `tx=device-build` and `tx=side-build` both name this stamp and revision.
- **Hosted Watch preview:** `29566-FORREF-1.0.107-20261205233755.zab`, 780,352 bytes, SHA-256 `9f6d55b26bc66f46a59801051da152f5880b56dfc6700fdb74d2557662c6c126`. Zeus `1.10.3`, Bip 6 sources `9765120`, `9765121`, `10158337`, screen `390×450`. The delivered QR independently decodes to the hosted Zepp preview and expires **13 December 2026 at 01:37:58 EET (Europe/Bucharest)**.
- **FMobile:** `com.refapp.referee_phone`, debug `0.0.1` (107), built from the same package source using Flutter `3.47.2`. The cloud debug certificate SHA-256 is `b7ffa1edbcf73c2ab6d159da519bf61c63a4ca09d5374547681a82b557166158`. Android only accepts an in-place update if the signing certificate matches the installed app and the build number is not lower. If the certificate differs, build locally with the same debug keystore used for the installed copy. Do not uninstall or clear data to work around an update refusal.
- **Optional FMobile artifact:** `FMobile-HW-003-0.0.1-107-arm64-debug.apk.gz`. Use only on ARM64 (`adb shell getprop ro.product.cpu.abilist`) and with a matching signer. Unpack with `gzip -dk FMobile-HW-003-0.0.1-107-arm64-debug.apk.gz`; the resulting APK SHA-256 is `940c2060abed0acf0aa3dbd4212fe0e1ef0e6967a7308ca8a74ff50d69b596e3`. Install with `adb install -r FMobile-HW-003-0.0.1-107-arm64-debug.apk`.
- **Cloud checks:** Watch `npm test` passed 499 tests. `./tool/verify_cloud.sh` passed analysis and all 441 core, 130 persistence and 159 phone tests. The hosted bundle, both compiled build stamps, the rendered installation QR and the Android APK signature were checked separately.

### In-place installation

1. Before updating, record both installation identities and note the existing test match and its read-only state on each device. FWatch shows its ID under **Settings → Provision**. On a debuggable phone build, an optional read-only check is `adb shell run-as com.refapp.referee_phone sha256sum files/forref_capture_identity.json`; compare the locally retained fingerprint before and after the test. Do not publish participant data or full device IDs with the result.
2. Scan the supplied QR from **Zepp → Profile → Amazfit Bip 6 → Developer Mode → Scan**. Verify that the offered app is **FORREF 1.0.107**, not Trust Lab. Update in place and reopen Zepp. If the hosted QR expires, run `npx --yes @zeppos/zeus-cli@1.10.3 preview -t "Amazfit Bip 6"` from `apps/forref_watch_zepp` at the package source above in a logged-in Zepp environment; the new package/QR has its own identity and expiration.
3. If building FMobile locally, use the machine/keystore that signed the installed app. Check the installed version code (`adb shell dumpsys package com.refapp.referee_phone`) before choosing the build number; use 107 or a higher number if necessary. To compare certificates, obtain the installed base path with `adb shell pm path com.refapp.referee_phone`, pull that APK with `adb pull`, and compare `apksigner verify --print-certs` on both APKs.

```bash
git fetch origin cursor/ssr-002a-match-document-4ae8
git worktree add --detach ../forref-hw003 17bc03aa873574dd0f8867da29a90f1ee3ab3d8d
cd ../forref-hw003/apps/referee_phone
flutter pub get
flutter build apk --debug --build-name=0.0.1 --build-number=107
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

### Physical acceptance on the existing pair

| Check | Action and expected result |
| --- | --- |
| HW-003.01 · Launch | Open both FORREF apps. Confirm both launch without resets. Confirm the FWatch/Side Service stamps if logs are available; keep Zepp active. |
| HW-003.02 · Existing peer | On FMobile open **Settings → Watch provision → Verify this watch visually**. On FWatch open **Settings → Provision → Pair Watch**. If the known peer is not recognized, record the mismatch and stop; do not start a replacement or reset pairing. |
| HW-003.03 · Compare | Compare all five displayed characters. On FMobile tap **Yes, connect.** only when they match. |
| HW-003.04 · Bilateral success | Expect **Visual pairing verified.** on FMobile and **Watch paired** on FWatch. A visible code or a waiting status is not success. |
| HW-003.05 · Persistence | Fully close and relaunch both FORREF apps. Verify retained success and the same installation identities without starting a new pairing. Check the existing match evidence. |
| HW-003.06 · Reject | Begin another comparison and choose **No, cancel.**. The attempt must not succeed or replace the previous association. |
| HW-003.07 · Expire | Begin a fresh comparison. Wait at least 60 seconds from opening the phone session. The old code must not be confirmable. Any new attempt requires a fresh session. |
| HW-003.08 · Interrupt and retry | Interrupt the local link after the code appears but before approval; restart before either side confirms. There must be no new success without fresh consent. Separately, after phone approval, briefly interrupt Bluetooth or close the Watch app while confirmation is outstanding. If the phone committed and Watch shows **Check pairing again**, restore the link and choose **Pair Watch** to retry the exact staged tuple; the Watch should reach success without a fresh phone comparison. If the interruption occurs before phone commit, no result may be inferred; retry the same unexpired session or restart with a fresh comparison. If the lost-reply window was not observed, record it as unobserved, not a pass. |
| HW-003.09 · Offline | After installation, disable phone Wi-Fi and mobile data, keep Bluetooth available, and leave the Zepp app available for the local link. Repeat successful visual confirmation. Recheck both identities and the same retained match evidence. |

Record pass/fail/unobserved for each row and note the step and both visible statuses for any failure. No uninstall, pairing reset, storage purge, Trust Lab operation, activation, match delivery, import or return is part of this procedure.
