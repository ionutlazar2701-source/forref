# HW-004-R1 · VPC-001 native finalization diagnostic

**LOCAL GATE REQUIRED. Diagnostic only; no corrective change.** On Bip 6 the Watch remains association-pending despite FMobile reporting a committed association. Verify connection shows **Pairing evidence kept**. The baseline is `64511855148b383ff97a8dba1064da9a0e619331`. The accepted independent audit reproduced this outcome with different failure injections; none identifies the actual Bip 6 boundary.

## One physical attempt

1. Update FMobile and FWatch **in place** with the matching builds. On Android verify the installed and candidate signing certificates match before `adb install -r`; if they differ, rebuild with the original keystore. Reopen Zepp to pick up the matching bundled Side Service. Do not clear storage, change installation IDs, unpair, re-pair, recover pairing, or repeat the comparison.
2. Leave the existing staged association untouched. On FWatch open **Settings → Provision → Phone Connection** and tap **Verify connection** exactly once. Allow that attempt to return. The existing Verify operation decides what can happen; when the previously approved stage is valid, it polls the original tuple and may replay the matching phone confirmation.
3. Open **VPC DIAGNOSTIC**. Record **Last pass**, **First failure**, the reason, **Bytes: requested / written**, and **Final pairing**. If the Watch reboots or the page closes before completion, record that fact; the diagnostic card is volatile by design and does not create a durable marker. If available, collect only `FORREF_VPC_DIAG` lines from the same attempt, especially phone D04. Do not include raw pairing codes, session/installation IDs, participant information, or file contents.
4. Stop. No second attempt or recovery action in this mission. Interpret the trace before authorizing a correction. If the phone is unreachable the Watch result is sufficient to identify the reply boundary; the Watch cannot see internal phone disk/read-back facts without the optional phone log.

## How to read the trace

The card records the last explicit pass before the first failure (or last pass if none failed). Native calls log a `begin` breadcrumb before invocation and bounded facts afterward. A missing return trace is incomplete evidence, not proof of a device crash cause. A dash means not reached or not available.

- **D01–D03:** installation and operation/page ownership; stage and receipt classification, generation, lengths and pending state; dispatch of the existing exact staged poll. Local raw identity is never logged.
- **D04–D07:** FMobile logs the committed tuple classification and existing read-back result without adding protocol fields. FWatch logs the poll disposition, mode/replay check, bound ACK dispatch/response and pre-append evidence consistency. This is a VPC association ACK, not a Match Document configuration ACK. Terminal refusal and ownership loss take the same paths as before.
- **D08–D11:** native open type and descriptor validity (not its value), requested and returned write counts, close result, and native read representation. Capture the append helper’s read separately from the later classified receipt read. If a non-string append read is incompatible with the existing suffix check, D11 reports that boundary; a stale string or failed equality reports D12.
- **D12–D14:** prefix preservation, expected length and exact receipt equality, parsed association, cleanup, and final UI state. Cleanup is observed independently of the parsed association; a failed stage removal does not change the original acceptance decision.

No new operation, wire field, store, cleanup, native write or automatic retry is introduced for diagnostics. The existing Verify transaction may still append the exact association receipt and perform its existing stage cleanup when allowed. No Match Document import, configuration ACK, sporting write, or activation is involved.

## Build identities

- Diagnostic source `4221009b258b2722947cb5269cae6b587875403d`; package source `948c3e7d0e159a0934c284de20de3dda9be21cd7`.
- FWatch and bundled Side Service: App ID `29566`, `1.0.110` (110), stamp `hw-004-r1-110`. The highest preceding code in the local and remote branch histories was 109. The Bip 6 installation QR expires **13 December 2026 at 11:49:02 EET (Europe/Bucharest)**. Scan in **Zepp → Profile → Amazfit Bip 6 → Developer Mode**. From the package revision, a logged-in Zepp environment can make a new QR with `npx --yes @zeppos/zeus-cli@1.10.3 preview -t "Amazfit Bip 6"` in `apps/forref_watch_zepp`.
- `29566-FORREF-1.0.110-20261206094858.zab` SHA-256: `c9dd3f5375cfc066905f0e5bd230d419b9d351cae9aa83639c658b89724fc06f`. Bundled `app-side.js` SHA-256: `c2bbde5cf233a7043b2d6ac5de4e222a9efb994b2a86dc2fe6cbb88260c70af0`.
- FMobile: debug `com.refapp.referee_phone`, `0.0.1` (110), ARM64. Compare the installed `base.apk` certificate (`adb shell pm path com.refapp.referee_phone`, `adb pull`, `apksigner verify --print-certs`) with the candidate. A matching version/signer can update with `adb install -r`; do not uninstall or clear storage if they differ.
- Cloud APK certificate SHA-256: `b7ffa1edbcf73c2ab6d159da519bf61c63a4ca09d5374547681a82b557166158` (unchanged from cloud build 109). Unpack the supplied archive with `gzip -dk FMobile-HW-004-R1-0.0.1-110-arm64-debug.apk.gz`. APK SHA-256: `2e7a77e00d0659f230c77fec2aaee8bc2c1c02cf99d4d536024c752d99a04b29`; compressed archive SHA-256: `884d09da415d782f1c58b3e149b683390c0cf962a3a9eabfc8bb246db4987e6a`.

For a local build with the same keystore as the installed app:

```bash
git fetch origin cursor/ssr-002a-match-document-4ae8
git worktree add --detach ../forref-hw004-r1 948c3e7d0e159a0934c284de20de3dda9be21cd7
cd ../forref-hw004-r1/apps/referee_phone
flutter pub get
flutter build apk --debug --target-platform android-arm64 --build-name=0.0.1 --build-number=110
# After independently checking the APK signing certificate:
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

If the installed version code is higher, use the installed version code or higher when building locally.

## Verification

- 31 focused Watch tests, including a 25-case staged Verify matrix. With and without tracing, each fixture produced the same ordered RPC and filesystem operations, return value, and final files. Covered exact replay, terminal refusal with and without a torn receipt, ownership/evidence changes, native exceptions and odd return types, short writes, stale reads, parser refusal, and cleanup. The provision page fixture verifies the compact card after one call and shows no pairing code.
- 28 focused Flutter tests. The D04 fixtures cover matching, mismatching and absent tuples, both existing read-back checks failing independently, and a throwing log sink. No extra reads, writes or protocol changes are needed.
- Watch `npm test`: 28 pretests and 486 regression tests passed. `./tool/verify_cloud.sh`: clean analysis, 441 Match Core + 130 persistence + 172 phone tests passed.
- Independent QR decoding and package manifest/stamp inspection passed. This is not a Watch hardware or installed Android signature check.
