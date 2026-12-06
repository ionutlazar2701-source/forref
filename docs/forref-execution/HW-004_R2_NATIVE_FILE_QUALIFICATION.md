# HW-004-R2 · Bip 6 native file-open qualification

**LOCAL GATE REQUIRED — no persistence correction.** On physical Bip 6 `1.0.110`, the original staged association passed D07 and failed D08 with `descriptor-invalid`; D09 was not reached and the state remained pending. The [R1 build](HW-004_R1_VPC_NATIVE_FINALIZATION.md) did not show the native value category or negative result on the Watch screen. That trace proves the refusal was at the descriptor boundary, not whether the path, flags, target-file existence, resources, or return representation caused it.

## What is established

- Zepp's [file-system guide](https://docs.zepp.com/docs/guides/framework/device/fs/) describes a per-app writable `/data` sandbox, with relative paths rooted there and `data://` supported from Zepp OS 3.0. [`openSync`](https://docs.zepp.com/docs/reference/device-app-api/newAPI/fs/openSync/) (API_LEVEL 2.0) documents a numeric descriptor and `O_WRONLY`, `O_RDWR`, `O_CREAT` and `O_APPEND`; its example uses a relative path. The [`writeSync`](https://docs.zepp.com/docs/reference/device-app-api/newAPI/fs/writeSync/) example uses a relative path and `O_RDWR | O_CREAT`, without append. The API reference does not give numeric flag values, an errno mapping, or a Bip 6 compatibility table for the combined modes.
- [`writeSync`](https://docs.zepp.com/docs/reference/device-app-api/newAPI/fs/writeSync/) specifies an ArrayBuffer byte count and accepts `position: null`. [`closeSync`](https://docs.zepp.com/docs/reference/device-app-api/newAPI/fs/closeSync/) requires `0` for success. [`readFileSync`](https://docs.zepp.com/docs/reference/device-app-api/newAPI/fs/readFileSync/) with UTF-8 is documented to return a string on success. These are read-back criteria, not power-loss durability guarantees.
- The delivered R1 provision bytecode contains `@zos/fs`, `openSync`, `O_WRONLY`, `O_CREAT`, `O_APPEND` and `data://` references. That verifies packaging, not resolved numeric flag values or the physical return. [Older successful journal observations](evidence/zepp-capture-bridge-001/SIMULATOR_REPORT.md) used the QEMU Bip 6 guest and a different journal path. [Physical installation continuity history](evidence/com-001/TEST_RESULTS.md) is not evidence that native append succeeds on either spelling.
- The real Verify path retains `openSync({path, flag: O_WRONLY | O_CREAT | O_APPEND})`. It still refuses an invalid descriptor before a write; an admitted append still needs exact prefix/receipt equality and parsed association validation. No fallback or duplicate write path was added. The controlled sporting adapter also uses `data://` and these flags; a proven native incompatibility could affect it independently. Do not exercise sporting persistence for this diagnosis or infer a sporting durability result.

## Physical procedure

1. Update both apps **in place** with the matching builds. On Android compare the installed certificate before `adb install -r`; if it differs, use the original keystore. Reopen Zepp to load the bundled Side Service. Do not uninstall, reset pairing, recover, or edit stored files.
2. With the original staged association, go to **Settings → Provision → Phone Connection → Verify connection** and tap once. Open **VPC DIAGNOSTIC**. Record D08 type, negative code (a dash means none observed), effective mask plus W/C/A values, and the original stage/reason and final state. Do not interpret undocumented negative codes as POSIX `errno`. A nonnegative descriptor value itself is not collected.
3. If D08 still refuses, open **FS QUALIFICATION → RUN SCRATCH TESTS** from that screen. Use **NEXT CASE** to capture the six result screens; these do not retry pairing. Record the build and firmware/API level if available. Optionally collect the sanitized `FORREF_FS_PROBE` rows for the same run. Stop without re-pairing, recovering, changing installation IDs or attempting another Verify.
4. If the original Verify instead succeeds, capture D08 valid, D09 complete, D10 closed, D11–D12 exact and D13 paired. Restart both apps, verify the association remains, then list an explicit FMobile offer and fetch it on FWatch. Expect **Document verified · not imported**. Do not import or activate.

## How to read the scratch matrix

Cases 1–4 test the same append combination on a new file and a separately seeded existing file: data path/WRONLY, relative/WRONLY, data path/RDWR, relative/RDWR. Cases 5–6 test the same path spellings with `O_RDWR | O_CREAT` only; these are new-file controls, never append candidates. Compare within the same path, then across path spellings under the same mask. A usable append candidate must show `W 4/4`, `C 0`, `R string`, `P true` (prefix), and `E true` (complete exact equality) on **both** new and existing trials. If only scratch passes, the retained file boundary remains unexplained. A control pass alone does not justify removing `O_APPEND`.

The matrix runs only when manually started, at most once per Phone Connection visit. It never uses installation, pairing, sporting or Match Document paths. It uses at most ten short files in a reserved scratch namespace, checks absence first, and removes only its disposable paths after the checks. If scratch cleanup is uncertain, files may remain isolated under that namespace; no sweep or storage purge is performed. No scratch result alters Verify or association state.

## Coordinated diagnostic packages

- Diagnostic source `32dc231f1ac13aa2f0f5e3ebbecdfcebd3f38dc0`; package source `140d03f4cfa323572e31d3c689fccd9a5e1b1025`.
- FWatch and bundled Side Service: App ID `29566`, `1.0.111` (111), stamp `hw-004-r2-111`. Repository remote histories showed 110 as the highest previous operational code. The hosted Bip 6 QR expires **13 December 2026 at 12:04:57 EET (Europe/Bucharest)**. Scan in **Zepp → Profile → Amazfit Bip 6 → Developer Mode**. From the package revision, a logged-in Zepp environment can make a new QR with `npx --yes @zeppos/zeus-cli@1.10.3 preview -t "Amazfit Bip 6"` in `apps/forref_watch_zepp`.
- `29566-FORREF-1.0.111-20261206100453.zab` SHA-256: `18bfbc229c46373b6ed34862c91fc72ffa7d62f96289a1994dfb28154c610791`. Bundled `app-side.js` SHA-256: `6d53606d7eff73d6cdaace0c294263b5db7c25e6b635f38e3044f1b36465b0ab`.
- FMobile: debug `com.refapp.referee_phone`, `0.0.1` (111), ARM64. Phone source is unchanged from R1. Compare the installed `base.apk` certificate (`adb shell pm path com.refapp.referee_phone`, `adb pull`, `apksigner verify --print-certs`) with the candidate. A matching version/signer can update with `adb install -r`; do not uninstall or clear storage if they differ.
- Cloud Android signer SHA-256 `b7ffa1edbcf73c2ab6d159da519bf61c63a4ca09d5374547681a82b557166158` is unchanged from cloud build 110. Unpack with `gzip -dk FMobile-HW-004-R2-0.0.1-111-arm64-debug.apk.gz`. APK SHA-256 `29fce35254b33e9c6c1079af4c4981988d27994411d5797961775f5ad34c1231`; archive SHA-256 `dddf14c05fd4ce15fb1ef9c94cb813560be4757e6fc424671cdc02b63125a2a1`.

To rebuild locally with the original keystore:

```bash
git fetch origin cursor/ssr-002a-match-document-4ae8
git worktree add --detach ../forref-hw004-r2 140d03f4cfa323572e31d3c689fccd9a5e1b1025
cd ../forref-hw004-r2/apps/referee_phone
flutter pub get
flutter build apk --debug --target-platform android-arm64 --build-name=0.0.1 --build-number=111
# Only after checking the signing certificate:
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

Use the installed version code or higher if it already exceeds 111.

## Verification

35 focused Watch checks passed. The retained-stage page fixture injects a negative `openSync` result and shows D07/D08, numeric type, error, and mask while leaving the stage intact and the receipt unwritten. The scratch tests use an isolated host filesystem and cover exact append, short write, prefix loss, invalid descriptor, bad close and unknown target presence. Neither the probe nor its navigation sends transport requests.

`npm test` passed 32 pretests and 486 Watch regressions. `./tool/verify_cloud.sh` passed analysis and 441 core + 130 persistence + 172 phone tests. Both compiled Watch/Side Service stamps and the hosted QR were independently verified. These checks do not qualify physical append, the installed Android signer, or physical discovery/fetch.
