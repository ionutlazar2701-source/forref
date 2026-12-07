# FES-001 · Association simplification audit and whole-file qualification

**FES-00 and FES-01 only. LOCAL GATE REQUIRED.** Baseline `98c371ec03e937b0832831323fa6b8f36669fb0d` is still the published PR head at the start of this mission, and that history contains no later conflicting commit. This delivery does not implement the association adapter, change pairing authorization, or alter Match Document transport.

The named association and transport files at that baseline are 4,005 lines. They remain the operational path. This mission adds one disposable Watch probe. It does not delete VPC-001 evidence or reduce that path.

## Current complexity

VPC-001 stores a replaceable connectivity preference with machinery shaped like sporting history.

On FWatch, `createVisualPairStore` keeps a current stage file (`forref_watch_pair_v1.visual-stage`) and an append-only receipt file (`forref_watch_pair_v1.visual-receipts`). Recovery uses further stage and receipt files under `forref_watch_pair_v2.visual-`. Receipt append goes through `createFileGoalStore`: `openSync` with `O_WRONLY | O_CREAT | O_APPEND`, an integer descriptor of at least zero, a full `writeSync`, and `closeSync === 0`, then a suffix read-back. The same helper is the sporting journal writer. `deviceSportingFs` uses the same flag combination. An association failure therefore sits on the primitive intended for Match Memory.

On FMobile, `VisualPairStore` keeps one current `forref_watch_visual_pair_v1.json`, a flushed `.pending` file, a `.pending.recovery` file, per-session history JSON, revoked history JSON, and raw recovery binaries for uncertain bytes. Approval, upgrade, replacement, revocation and recovery are distinct operations. A process-local five-character session is the only part that is already temporary.

`controlled_document_fetch.js` admits `configuration.list` and `configuration.fetch` only from the current visual-pairing projection: exact installation, paired rather than pending, revoked, absent, unreadable or conflicting. That admission rule is essential. The receipt ledger underneath it is not.

Physical Bip 6 evidence, App ID 29566:

- `1.0.110`: last pass D07, first failure D08, reason `descriptor-invalid`, no receipt write, final association pending.
- `1.0.111`: `openSync` returned an object where the writer requires a nonnegative integer. Observed device flags were `O_WRONLY = 1`, `O_CREAT = 64`, `O_APPEND = 1024`, combined `1089`. The meaning of the object is not established. Flags, path spelling and return representation are not a demonstrated cause.
- The six scratch open/append cases in `1.0.111` have no founder result. They do not qualify `writeFileSync` replacement, a shorter replacement, trailing bytes, restart retention, or missing versus malformed versus unreadable content.

## Simplification map

| Boundary | Decision |
| --- | --- |
| Installation identity and continuity | Keep. Pairing, unpairing and re-pairing must not regenerate it. |
| Five-character visual confirmation, 60-second window, one pending session | Keep. The code is not stored in the durable association. |
| Existing Zepp RPC, Side Service and transport gateway | Keep. Reuse `pair.visual.poll`, `pair.visual.ack` and the current reconcile operations where a later protocol can stay compatible. Mixed versions fail closed. |
| Exact installation binding, explicit confirmation, read-back before success, fail closed on unreadable evidence | Keep. These are the integrity properties the replacement must preserve. |
| Issued Match Documents, original bytes, Match Memory, sporting journals, writer assignment | Keep untouched. Re-pairing must not move an issued document to another watch. |
| `verified_file_evidence.js` | Keep for evidence classification. |
| HW-004-R1 and HW-004-R2 diagnostics | Keep. They are observations, not a second association implementation. |
| `createFileGoalStore` and `deviceSportingFs` | Keep unchanged. Do not retune the sporting writer to repair association. |
| Current VPC stage, receipt and recovery files on device | Leave in place. Do not delete them in this transition. After a later accepted association record, they must not authorize Match Document operations, and a missing new record must not fall back to them. |
| Append-only pairing receipts, recovery generations, phone history archives, and persistent approved-stage replay | Remove from the operational path only after FES-02 is physically accepted. They exist to preserve association history. |
| One current whole-file association record on each endpoint | Replace the operational association store later. Not in this delivery. |

No production writer is selected. `writeFileSync` is the candidate because the association record is one small replaceable document. Its truncation, restart retention and failure shape are still unqualified.

## Proposed association state machine

Not implemented. Communication state stays separate from association state.

1. **No current v2 record.** The endpoint is not authorized for Match Document operations under the new rule. Existing VPC files may still be present and are not silently promoted.
2. **Comparing.** One in-memory session holds a new association ID, both installation IDs, the five-character code and a bounded deadline. Nothing about that session is a durable authorization. Cancellation keeps the previous valid association. Expiry or an app restart that loses the session requires a new visual confirmation.
3. **Watch committed.** FWatch has replaced its one current record and read back the exact paired tuple for that association ID. Only then may it acknowledge. A locally saved record is not evidence that FMobile saved the same one.
4. **Phone committed.** FMobile accepts only the acknowledgement for the approved session, then replaces and reads back its own current record. An exact repeat of that acknowledgement is idempotent. A lost acknowledgement can be retried while the same session is still available.
5. **Paired.** Both endpoints hold the same association ID and the same installation bindings. The referee may still see connection unavailable. Unavailable communication does not revoke the association.
6. **Unpaired.** An explicit local confirmation disables that association ID, persists the unpaired state, and keeps only the minimal retired tuple needed to refuse it on reconnect. The peer learns at the next exchange. A new association uses a new association ID and a new visual confirmation, including when the peer installation is unchanged.
7. **Uncertain.** Missing, malformed, unreadable, trailing, or an interrupted replacement that does not read back exactly. Do not authorize communication and do not adopt the old VPC stage. Ask for an explicit visual confirmation.

There is no cross-device atomic commit and no recovery generation. The normal referee labels remain Not connected, Connecting, Connected and Connection unavailable. Diagnostic detail stays on the developer surface.

The logical record, once a qualified writer exists, is still:

```json
{
  "schema": "forref.device-association.v2",
  "associationId": "unique-association-id",
  "phoneInstallationId": "phone-id",
  "watchInstallationId": "watch-id",
  "state": "paired"
}
```

`state` also needs the explicit unpaired value. Uncertain is the absence of a valid read-back, not a third stored sporting history.

## Why 1.0.111 is not sufficient

`vpc_fs_qualification.js` opens disposable files and exercises append-oriented flag and path combinations. It removes those files at the end of the matrix. It never replaces a JSON document with a shorter document, compares `stat` size with the returned string, or asks the referee to leave and reopen the app. Append compatibility is not a prerequisite for a whole-file association record. A new diagnostic is required. It does not change the production open flags or call `openSync`.

## Diagnostic behavior

`runFesFileCheck` accepts only `missing`, `long`, `short`, `invalid` and `read`. Any other action is `refused`. The writable paths are fixed:

- `data://forref_fes001_record.json` for create, replace and read.
- `data://forref_fes001_absent.json` for the missing check. The check never creates it.

`missing` and `read` do not write. `long`, `short` and `invalid` call `writeFileSync` once, then `statSync` and `readFileSync`. The screen shows the classification, returned byte length, `stat` size, whether those sizes differ (`tail`), and the type of the `writeFileSync` return. The log line is `FORREF_FES_FILE` with those fields only. No descriptor, installation ID, comparison code or file body is logged.

Classifications:

| Shown | Meaning |
| --- | --- |
| `missing` | The absent probe is not present. |
| `exact-long` | The long JSON is the entire file. |
| `exact-short` | The short JSON replaced it and the file is no longer the long length. |
| `malformed` | The bytes are present and are not valid JSON. `{` is the intentional invalid body. |
| `mismatch` | Valid JSON that is not the expected body. |
| `trailing` | `stat` size and the returned text length disagree. |
| `unreadable` | Stat or read failed, or the read result was not a string. |
| `write-failed` | `writeFileSync` threw. No success is inferred. |
| `not-run` | The screen was opened and no check has been tapped. |

A documented void return is reported as `undefined`. That token is not durability. Success is only an exact classification after read-back.

On the host 390×450 layout, all six controls fit. If a physical control is clipped, record the visible labels and stop rather than binding another gesture.

## Physical procedure

Update FWatch in place. Keep the installed FMobile `0.0.1` (111) when its signer matches the candidate below. Do not uninstall either app, clear storage, unpair, recover, re-pair, or edit stored files. Reopen Zepp so the bundled Side Service matches the Watch package. The diagnostic itself makes no phone request.

1. Settings → Provision → Phone Connection → **FILE RECORD**. The first line must be `not-run`.
2. **CHECK MISSING.** Expect `missing`, `0/0`, `tail -`.
3. **WRITE LONG.** Expect `exact-long`, equal byte and stat counts, `tail false`.
4. **REPLACE SHORT.** Expect `exact-short`, a smaller equal pair of counts, `tail false`.
5. Leave FORREF and open it again. Return to **FILE RECORD** → **READ RETAINED**. Expect `exact-short` with the same counts.
6. Restart the watch. Open FORREF and repeat **READ RETAINED**. Expect `exact-short` again.
7. Only after both retention reads, tap **WRITE INVALID**. Expect `malformed`, `1/1`, `tail false`.

Record the Watch firmware and API level if the device shows them, plus each sanitized `FORREF_FES_FILE` line. Do not run **WRITE INVALID** before the retention reads: it replaces the short record. Do not treat an app restart or a watch restart as a power-loss result.

## Acceptance

FES-02 may start only if the founder records all of the following from the same `1.0.112` installation:

- `missing` before any write, and no `forref_fes001_absent.json` created.
- `exact-long` with equal counts and `tail false`.
- `exact-short` after replacement, with equal counts smaller than the long record and `tail false`.
- `exact-short` after leaving and reopening the app.
- `exact-short` after restarting the watch.
- `malformed` for the one-byte `{` body, with equal counts of 1.
- Phone Connection status unchanged by these taps. The previous association, installation ID and any pending stage remain as they were.
- No sporting journal, Match Document or installation file was modified.

Any `write-failed`, `unreadable`, `trailing`, `mismatch`, app exit, or retained long payload after the short replacement stops the mission. Report the observed class. Do not choose another writer from theory.

## Packages

- Functional source `4966450ccb41658055423e5e9c54c1d970318d9c`. Package source `2f8295e4072255dab80fbf1c1d25b7bdbabacb41`.
- FWatch and bundled Side Service: App ID `29566`, `1.0.112` (112), stamp `fes-001-112`. Local history had no `1.0.112` before this stamp. Repository remote history through `1.0.111` was the previous operational code on this branch.
- FMobile is not rebuilt. Reuse debug `com.refapp.referee_phone` `0.0.1` (111), ARM64, from the HW-004-R2 package. Cloud Android signer SHA-256 `b7ffa1edbcf73c2ab6d159da519bf61c63a4ca09d5374547681a82b557166158`. Compare the installed `base.apk` certificate before `adb install -r`. Do not uninstall if it differs.
- `29566-FORREF-1.0.112-20261206102827.zab` SHA-256 `59f0e25d060cf11579898e878db16626786a972a26a04aaa7e3e9d7677008bad`. Bundled `app-side.js` SHA-256 `60f801cc73b310c5154ac6831cbe1cad4d08e55f786f518f26a862a16c617877`. The device manifest is App ID 29566, `1.0.112` (112). The provision page contains `FORREF_FES_FILE`, `writeFileSync` and the unchanged `openSync` / `O_WRONLY` / `O_CREAT` / `O_APPEND` writer.
- The hosted Bip 6 QR expires **13 December 2026 at 12:28:30 EET (Europe/Bucharest)**. The CLI QR and the rendered PNG decode to the same payload. Scan in **Zepp → Profile → Amazfit Bip 6 → Developer Mode**. From the package revision, a logged-in Zepp environment can make a new QR with `npx --yes @zeppos/zeus-cli@1.10.3 preview -t "Amazfit Bip 6"` in `apps/forref_watch_zepp`.

## Verification and limits

35 focused Watch checks passed, including the three new whole-file checks. `npm test` passed those 35 pretests and 486 Watch regressions on the stamped tree. `./tool/verify_cloud.sh` passed analysis and 441 core, 130 persistence and 172 phone tests. Phone source is unchanged, so that cloud run also covers this package.

These checks use a host filesystem. They do not qualify Bip 6 `writeFileSync`, truncation, restart retention, the installed Android signer, or power loss. The R2 scratch matrix remains unanswered. FES-02 and later missions stay blocked.
