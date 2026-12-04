# SSR-001B disposition

Implementation on `cursor/ssr-001b-zero-activation-4ae8`, branched from SSR-001A `26f554b20a1d533dac1377466cebb6dbb8ee917d`. The architecture remains PR #114. This slice moves the unique execution assignment into the transfer and opens a verified match in Pre-Game without an activation protocol.

Physical Bip 6 qualification is **LOCAL GATE REQUIRED**. Cloud execution does not certify a device.

## Component disposition

| Component | Disposition |
| --- | --- |
| `forref.watch-provision.v1` reader | **Kept.** Historical documents still parse. A v2 envelope is rejected by that reader. |
| `forref.assignment.v2` | **Added.** Teams, participants, half duration, and competition rules. Null is unavailable. An empty list is supplied empty information. |
| `VerifiedAssignmentStore` | **Added.** One file per matchId, written and read back before `listenForTransfer`. The same canonical replays. A different recipient or canonical is refused and does not replace the file. A corrupt file refuses only that match. |
| `sendMatchToWatch` | **Simplified.** It still does not call lock or activation. The assignment file is the unique execution record. |
| Phone sporting writers | **Unchanged refusal.** `captureAndCommit` still returns `sporting-authoring-refused` and does not reach the store. |
| `WATCH_ACTIVATED` readers and activation evidence | **Kept.** Original markers stay readable. They are not an entry prerequisite for a verified match. |
| Select ACTIVATE button | **Removed from the operational screen.** A verified or historically activated row offers Open Match. The unused activation method remains in the page so the historical side-service fence still sees the old symbol, and the new enter path does not call it. |
| `openAssignedPreGame` | **Added.** Explicit matchId. Reads that match's verified configuration and assignment file. Does not read the lifecycle owner, send a phone message, or write an activation marker. |
| Global lifecycle owner | **Not used to open a verified match.** The hub uses the route matchId. The owner file remains for a historical resume that has no matchId. |
| Clock, kick-off commit, sporting event types | **Not redesigned.** Warm-up, incident, and kick-off navigation stay as they were. SSR-001C owns the session and clock. |
| Experimental controlled histories | **Not promoted.** A present controlled sporting file refuses Pre-Game for that matchId and is left on disk. |
| Installation identity, v1 configs, activation markers, checkpoints | **Not rewritten and not deleted.** |

## Migration

No uninstall and no storage clear. The v1 provision root and admission marker stay the configuration read-back. The new assignment file is additive. A corrupt assignment file for match A refuses only A. Matches B and C keep their own files. An incompatible controlled history refuses that match and is not copied into the lifecycle record. There is no reassignment and no deletion API.

## Package

Watch stamp `ssr-001b`, version `1.0.44`, code `44`, app id `29566`. `BUILD_REV` is the functional commit `764f41cee30cdaa8fae1c4257a80ead02fe7612b`. Zeus CLI `1.10.3` built Amazfit Bip 6 sources `9765120`, `9765121`, `10158337` at 13:01 Europe/Bucharest on 4 Dec 2026. The package is `apps/forref_watch_zepp/dist/29566-FORREF-1.0.44-20261204110114.zab` (1022990 bytes, sha256 `9e4bb34bef6bb31847cdd10f39c667e7c859c430f54c3337769645bb79aa90da`). It is not committed. The device bundle contains `ssr-001b`, that revision, and `forref.assignment.v2`. Installing it on a watch is **LOCAL GATE REQUIRED**.
