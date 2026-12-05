# HW-001 · Physical transfer diagnostic

The Bip 6 running `1.0.47` / `match-memory-047` reported `Meciul stocat a rămas` during A45 transfer while FMobile displayed `Se sincronizează`. This Watch label means `conflict`, not `storage`. It does not identify a specific refusal or prove that the Watch already stored the match.

## Compatibility and observed boundary

- **FMobile:** use SSR-001B-R2 source `0e98afd12cec4c8dc75cc93cc805a8d1f44144cb` or the PR #117 baseline `575ef4f33c62cd673f03c2cd0c96e4080925b1bc`. The phone transfer implementation is unchanged between these revisions, and the diagnostic does not change it. The physically installed phone revision was not supplied. The older `26f554b20a1d533dac1377466cebb6dbb8ee917d` bridge's v1-only prepared reply is not compatible with operational v2 transfer.
- **FWatch and Side Service:** `1.0.47` / `match-memory-047`, functional source `52478a4728066ac6584e886ee6739a88ecb456db`, implement the compatible path. Use the `1.0.48` / `hw-001-048` package for the on-screen diagnostic; it leaves the protocol and validation unchanged.
- FMobile's pending reply contains the v1 canonical, v2 assignment and its digest, principal and recipient. The Watch checks retained correlation and the v1/v2 bindings, verifies local assignment and Match Memory, then sends a receipt through the Zepp Side Service HTTP bridge. FMobile validates and echoes the receipt bindings; the Watch validates that reply before reporting success.

An isolated harness routed actual Watch page requests through `dispatchSideRequest` to the FMobile HTTP handler. Fresh A45 completed with HTTP 200 on `pending` and `verified`. Separate controls reproduced both reported statuses: a v1-only offer (`pending-v2` / `assignment-missing`) and a retained same-match digest mismatch (`retained` / `binding`). Neither sent the ACK. Removing a v2 field from the reply **after** the phone acknowledged it triggered `ack-v2` / `binding` with FMobile already verified. Changing the digest in the ACK was refused by FMobile (`409 assignment`). The physical refusal is **not yet identified**; these controls are neither observations from the Bip 6 nor a reason to modify integrity checks.

## Hardware checkpoint

1. Note the installed FMobile build source and the Watch version. Install `hw-001-048` over FORREF (app ID `29566`) from the Zepp app’s **Profile → Amazfit Bip 6 → Developer Mode → Scan**. Do not uninstall or clear storage. If the FMobile source cannot be established, use a build from one of the revisions above and update in place.
2. With the phone transfer listener open, try **Send to Watch** → **Receive Match** for the same A45 once. If refused, record the two codes under the localized headline. Keep A45 and any transfer evidence untouched. Use a separate new A45 to check first-time transfer if the original scope is already retained.
3. If logs are available, collect the Watch and Side Service build stamps, the Watch `FORREF_PROVISION outcome` (`gate`, `reason`, request ID), and the corresponding phone `pending` and `verified` results. The Watch reply log's four `v2` bits report key presence in order: assignment, digest, principal, recipient. A complete prepared reply has `1111`; a complete ACK reply has `0111`.

The diagnostic changes neither replay nor failure recovery. Successful first transfer should leave the phone verified and the Watch Pre-Game score at verified `0–0` when reopened offline. Existing assignments without verified initial Match Memory do not acquire a zero score by replay. Physical transfer and storage retention remain **LOCAL GATE REQUIRED**.
