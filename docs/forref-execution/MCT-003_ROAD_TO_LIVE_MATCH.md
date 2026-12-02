# MCT-003.0 — Road to Live Match

**Status:** discovery accepted. MCT-003.1, MCT-003.2A, and MCT-003.2B are software closed. MCT-003.2C is conditionally accepted and closed for software by MCT-003.2C-R. MCT-003.3 is not authorized. Official match start stays blocked. Hardware certification of the activation flow remains a local human gate.
**Pinned baseline:** PR #91, `cursor/mct-002-multi-match-4ae8`, `fe40ed571a6739c2f247c8951b600792599277f3`.
**Discovery commit:** `fe8dfff67be849811db85361825c1d98fb9f31d5` (PR #96).
**Governing plan:** [FORREF — MCT-003 | Road to Live Match — Research & Cursor Execution Plan](https://docs.google.com/document/d/1RPUpMI25nM6O3nfbqMs3r2mzRYOPtrujeWBva9GjyZY/edit), Revision 1, 2 December 2026. This report follows that plan and records where the pinned source contradicts it.
**Target:** Amazfit Bip 6. Watch-first. Offline-first after readiness.
**Classification of statements:** **Fact** is what the pinned tree does. **Proposal** is an engineering recommendation, not a frozen Domain decision. **Assumption** is unresolved and blocks the slice that names it.

This file does not certify a Bip 6, a D1 commit on the watch, or an official match start.

## Architecture review amendments

Founder accepted the discovery subject to these requirements. AR-01 and AR-02 are recorded here and are outside MCT-003.1.

**AR-01 — Configuration integrity. Software closed in MCT-003.2A.** The Drift match row and the Match Memory authority root stay separate stores. MCT-003.2A puts both the configuration write and the authority lock on the Match Memory immediate transaction. The lock reads the live Drift match and the rules file before it inserts the generation-1 root and a configuration binding in that same transaction. A configuration write takes the same transaction, compares the proposed hash and rules fingerprint with the binding or the prepared stage, and writes the other store only when they agree. A throw before `COMMIT` rolls the authority rows back. A committed root is not deleted. MCT-003.2B and MCT-003.2C do not reopen this boundary.

**AR-02 — Official match start. Future certification slice.** Official START GAME waits for a dedicated slice, MCT-003.8, that implements and certifies the watch-local `MATCH_STARTED` / `PERIOD_STARTED` contract and a watch-local D1 port. A clock checkpoint stays a projection. An experimental record stays outside Match Memory. MCT-003.1 does not start a clock and does not write either record.

**AR-03 — Standardized fixtures.** Automated and physical checks in MCT-003 use the same three configurations: Match A has 45-minute halves, Match B has 35-minute halves, and Match C has 30-minute halves. A later slice that names a different assignment has to say why. The resolver tests in MCT-003.1 use these three durations.

**AR-04 — Installation read failure. Closed in MCT-003.1.** `resolveSelectedMatch` catches a throw from the installation storage adapter. A thrown read, a non-object read, or a non-string payload returns `installation-unreadable` and a null context. The resolver does not mint an installation id and does not repair the file. `readInstallationId` keeps its existing contract.

**AR-05 — Resolver continuity after activation. Closed in MCT-003.2C.** Canonical match identity and authority-state admission stay separate. `resolveSelectedMatch` accepts `WATCH_CONFIG_VERIFIED` and `WATCH_ACTIVATED` through the same comparisons: match id, canonical content hash, writer installation, principal, generation, team ids, names, half length, the per-match root, and the per-match admission. An activated marker whose hash does not match the canonical document is refused. The admission state is reported on the context. It is not a second match identity.

**AR-06 — Dependency order.** The authorized operational sequence is:

1. MCT-003.1 — Canonical Match Resolver.
2. MCT-003.2 — Authority Lock and Activation, in three slices: 003.2A Configuration Integrity, then 003.2B Selected-Match Authority Lock, then 003.2C Watch Activation and Recovery.
3. MCT-003.3 — Match-Bound Clock.
4. MCT-003.4 — Match Ready and Pre-Match Hub.
5. MCT-003.5 — Coin Toss.
6. MCT-003.8 — Watch-local MatchStarted and D1.
7. MCT-003.6 — Live Match Cutover.
8. MCT-003.7 — Integrated Hardware Validation.

Identifiers stay as assigned. MCT-003.8 is a mandatory dependency of official Live Match entry. A component may take its own hardware check earlier. Integrated official-start certification is MCT-003.7 and follows admission of the D1 contract. Experimental clock behavior stays isolated from this sequence and is not official match execution.

**AR-07 — Configuration permit leakage. Closed in MCT-003.2A-R.** A match write and a rules write each receive a one-shot persist closure for that call's value. The closure expires when it is used, when it fails, and when the gate returns. Another match's write does not receive it. An unbound database or rules store refuses the write. There is no instance-wide permit counter. The Match Memory queue is a list of the caller's own closures. It does not wake the next caller through a future created in another zone.

**AR-08 — Competition rules evidence. Software closed in MCT-003.2A-R2.** AR-07 and AR-10 stay as closed. AR-09 stays a documented future capability.

**AR-08.1.** A stored rules entry accepts an omitted optional field and a legacy document that contains only `rulesetId`. A present `penaltyShootOutAfterMatchEnd` must be a boolean. A present `additionalPlayingPhase` must be a supported wire value. `rulesetId` must be a non-empty identifier token. A string, a number, a null, an unknown disposition, or a malformed identifier makes the whole file uncertain. The store does not rewrite that file into a default.

**AR-08.2.** `watch_configuration_bindings.rules_explicit` is an additive column, `INTEGER NOT NULL DEFAULT 0`. Existing rows stay 0 and keep the previous inferred-absence behavior. A new lock sets 1 only when the fingerprint was read from a stored entry. A later observation that is not explicit, while that flag is 1, returns `rules-uncertain`. The root and the binding stay. A rules rewrite is refused when any explicit binding's entry is missing or its fingerprint differs, including when the stored value was the unresolved default. A confirmed absence before any explicit binding still resolves to that default for a display read. `loadForMatch` remains that display read. Authority uses `readEvidence` together with the flag.

**Durability, as established.** Atomic replacement is a flushed temporary file in the same directory followed by `rename`. A process interruption before `rename` leaves the previous primary file. A leftover temporary file is not adopted. After `rename`, the primary file is read back and compared. A failed primary read-back returns `primary-read-back` and the configuration change is refused. The primary file is not rolled back by that refusal, and a later process reads the primary file. Power-loss durability is not claimed: the temporary file is flushed, and the parent directory is not fsynced.

**AR-09 — Pre-authority configuration revision. Recorded, not implemented.** After `CONFIG_PREPARED` and before a generation-1 root, a different teams or half-length write stays refused. The product still needs a controlled revision before authority assignment. That protocol is a separate decision. It is not built here, and the current refusal stays in force.

A future revision needs its own identity, distinct from a silent overwrite of the prepared stage. The previous prepared stage and registry row stay as superseded evidence. They are not deleted. The phone transfers the new canonical document. The watch's verified copy is stale when its hash is not the revision hash. An offline watch keeps the old verified document, does not start, and does not invent the new one. `lockPreparedWatchAuthority` refuses a hash that is not the current prepared stage, so a superseded revision cannot acquire a root. If the new stage never commits, the previous stage remains. If the new stage commits and the watch acknowledgement does not, recovery is a transfer retry. No root is deleted, because none exists yet. Once a root exists, revision stays refused.

Unresolved, and blocking that future slice: who may start a revision, whether the watch must acknowledge the old hash as stale before the phone replaces the stage, and which screen presents it.

**AR-10 — Rollback. Closed in MCT-003.2A-R.**

- Before any generation-1 root exists, this slice has no binding to preserve. A configuration edit is an ordinary write. Reverting the code is possible only while no root has been committed.
- After a root and a `watch_configuration_bindings` row exist, do not deploy a build that writes Drift or the rules file without reading that row. Keeping the SQLite rows does not enforce them if the writer ignores the table. The forward correction is to keep this boundary. Disable the operational entry point rather than removing the check.
- After an ambiguous lock attempt, the committed root and binding stay. A failed retry does not delete them, and it does not unlock configuration writes.
- The rules file keeps the same JSON object. The temporary file is not authority. A restart does not promote it. The bindings table is additive. No historical Match Record is rewritten.

An unbound database in this build throws `boundary-unavailable` and writes nothing. That is the enforceable condition. It is not a promise about an older binary.

**AR-11 — Recovery admission bypass. Closed in MCT-003.2B-R.** Durable authority, current admission, and recovery of an uncertain commit are separate. A generation-1 root that is already stored does not turn a later integrity refusal into a lock receipt. The phone admission classifies the transaction result as a first commit, an idempotent replay, a definitive refusal, or an unconfirmed commit. Only an unconfirmed commit, raised after `COMMIT` has returned, enters recovery. Recovery runs the same selected-match transaction again. It does not read the stage, the root, and the binding as three later operations and decide from their existence. A definitive refusal, including an exception before `COMMIT`, stays a refusal and carries no usable receipt. The stored root is not deleted.

**AR-12 — Inconsistent authority state. Closed in MCT-003.2B-R.** Inside the selected-match transaction, `CONFIG_PREPARED` with no root and no binding is the only shape that may insert authority. `PHONE_AUTHORITY_LOCKED` with both the root and the binding present is the only replay. Every other combination of those two stages is `authority-inconsistent` and is not repaired. A later stage, including `WATCH_ACTIVATED`, is refused as `stage` and is not moved backward. Replay validates writer, principal, canonical hash, and rules evidence. It does not insert a root or a binding.

**AR-13 — Ambiguous transfer evidence. Closed in MCT-003.2B-R.** Selected-match admission reads one registry snapshot and requires exactly one row for the requested match id. A duplicate row is `transfer-ambiguous`, including two identical rows and rows that disagree on hash, installation, or request id. The snapshot is not deduplicated or rewritten. An unreadable registry is `registry-unreadable`. Neither result starts the authority transaction. `find` remains the first-match read used by transfer bookkeeping. Admission does not call it.

## 1. Executive technical assessment

**Fact.** A saved phone match can be transferred to the watch, read back, and listed in Officiate as CONFIG VERIFIED. Selecting a row paints teams and half length on that page and stops. The pre-match hub is not opened. The watch clock is one global session with no match id. A missing half limit becomes 45 minutes. Lock and activation code exists and is refused by the side service before any fetch. Official `MATCH_STARTED` exists only as a phone Match Memory commit. The watch has no port to it, and watch storage is labeled D1-uncertified.

**Proposal.** The authorized path is the AR-06 order: MCT-003.1, MCT-003.2, MCT-003.3, MCT-003.4, MCT-003.5, MCT-003.8, MCT-003.6, then MCT-003.7. The first slice is the read-only resolver. It does not lock, activate, start a clock, or open Live.

**Fact.** Official START GAME on the watch is blocked. The phone contract commits `MATCH_STARTED` and then `PERIOD_STARTED` as two durable records in `SqliteDurableMatchStore`. Watch checkpoints are a separate projection. A clock checkpoint is not Match Memory. Experimental clock behavior stays outside the operational sequence.

**SOFTWARE PASS** for this document means the source inventory below matches `fe40ed5`. It is not a pass for activation or live entry. **HARDWARE PASS: none.** **HUMAN GATE PENDING** for the decisions in section 9, and still pending for the open 1.0.36 multi-match checklist on PR #91.

## 2. Current implementation inventory

Line numbers are from `fe40ed571a6739c2f247c8951b600792599277f3`.

### 2.1 Registry and canonical configuration

**Fact.** `apps/forref_watch_zepp/utils/match_registry.js` stores an index in `forref_watch_match_registry_v1.txt`. `entryFrom` (lines 7–40) requires a match id, distinct team ids, both names, a positive integer `halfDurationMs`, a 64-hex content hash, a writer, `generation === 1`, and `status === "verified"`. A bad entry fails the whole file closed. `commitVerified` refuses a different hash or writer for the same match id and does not rewrite an equal row. `transferRootName` / `transferAdmissionName` (end of the file) name `forref_watch_transfer_v1.<matchId>.root` and `.admission` when the id matches `^[A-Za-z0-9-]{8,80}$`.

**Fact.** The canonical bytes are the per-match root, written by `createWatchProvisionAdmission.receive` in `apps/forref_watch_zepp/utils/watch_provision.js` (lines 221–289). The admission marker for that receive is `WATCH_CONFIG_VERIFIED`. The registry is not the document and not permission.

**Fact.** `apps/forref_watch_zepp/page/gt/select/index.page.js` (lines 22–66) reads the registry. `openMatch` sets page-local `_matchId` and repaints home name, away name, rounded minutes, and `configVerified`. It does not store a selection, pass a route parameter, or push the hub.

**Reuse.** `readMatchRegistry`, `parseWatchProvisionV1`, `transferRootName`, `transferAdmissionName`, `loadDurable`.
**Adapt.** A new resolver must compare the root's canonical hash, writer, generation, principal, team ids, names, and `halfDurationMs` with the registry row. The select page may call it later. MCT-003.1 does not need to navigate.
**Missing.** Any durable selected-match record. Any check that the admission marker and the canonical hash describe the same match the referee tapped.

### 2.2 Authority lock, activation, recovery

**Fact.** `apps/forref_watch_zepp/utils/provision_bridge.js` lines 35–38: `blockedDuringPrepare` refuses `SUBMIT_WATCH_LOCK_V1` and `REPORT_WATCH_ACTIVATED_V1` before fetch. `runTransfer` (lines 656–725) stops after `ACK_WATCH_CONFIG_VERIFIED_V1` and `commitVerified`. It returns `config-verified`. `runHandshakeBody` (lines 873–949) still calls lock, then `applyActivation`, then the activation report. The provision page calls `receiveMatch` and `confirmPairing`, not `runHandshake`.

**Fact.** `createWatchProvisionAdmission.activate` (`watch_provision.js` lines 290–336) moves `WATCH_CONFIG_VERIFIED` to `WATCH_ACTIVATED` only when the lock receipt is durable, generation 1, and the hash and writer match. A conflicting activation is `AUTHORITY_CONFLICT` and does not roll the marker backward. A failed admission write leaves `WATCH_CONFIG_VERIFIED`. Line 133 sets `authorityActivated` only for `WATCH_ACTIVATED`. Lines 6–7 label both lock and activation displays `D1 UNCERTIFIED`.

**Fact.** Phone `lockWatchAuthority` (`apps/referee_phone/lib/match_application/match_application_boundary.dart` lines 789–822) calls `decidePhoneAuthorityLock`, then `SqliteDurableMatchStore.lockPreparedWatchAuthority`. The SQL (`sqlite_durable_match_store.dart` lines 1631–1693) is one `BEGIN IMMEDIATE` transaction. It refuses a stage whose hash, writer, or principal differs, a different generation-1 root, and any committed Match Memory rows. It then inserts the root if absent and sets `watch_provision_stages.stage` to `PHONE_AUTHORITY_LOCKED`. It does not require the current stage value to be `CONFIG_PREPARED`. It does not read or write the Drift match row.

**Fact.** The debug bridge dispatches `operation == 'lock'` to `_lock` (lines 612–616 and 908–947) and `operation == 'activation'` to `_rememberActivation` (lines 618–622 and 950–980). `_rememberActivation` records only when the phone stage is already `PHONE_AUTHORITY_LOCKED`. The listener's `_matchId` is the active transfer. `releaseForNextMatch` archives the previous match into the phone transfer registry and deletes the active correlation file. It does not delete the SQLite stage. After Match C is sent, the in-memory listener is C. A lock request on that listener would target C, not a match the referee tapped in Officiate.

**Fact.** `packages/forref_match_core/lib/provision/watch_provision_v1.dart` line 92: `d1Certified` is constantly false. A successful phone root insert is a durable SQLite transaction on the phone. It is not a watch D1 certificate and not sporting-event Saved.

**Reuse.** `decidePhoneAuthorityLock`, `lockPreparedWatchAuthority`, `acceptLock`, `applyActivation`, per-match admission files, the phone registry as an index of verified hashes.
**Adapt.** MCT-003.2B must resolve the stage by the selected match id, not by the listener's current `_matchId`. The SQL transaction must also require `stage == CONFIG_PREPARED` or an already identical lock. The side-service block stays until that lookup exists. Report-before-readiness is not defined by the current transfer path, because the report is never sent. **AR-01** is the MCT-003.2A boundary: the lock and the configuration writers share the Match Memory immediate transaction, and the committed binding is the configuration that later writes must match.
**Missing.** A watch-side recovery that re-reads the per-match admission after a lost report and does not start a clock. That recovery is MCT-003.2C. The phone write guard from section 2.8 is MCT-003.2A.

### 2.3 Clock ownership, persistence, and half duration

**Fact.** `apps/forref_watch_zepp/utils/match_clock.js` line 5: `REGULATION_HALF_MS = 45 * 60 * 1000`. `freshSession` (line 47) has phase, trust, and period fields and no match id. `regulation` (lines 646–648) uses `halfLimitMs` when it is a positive number and otherwise `REGULATION_HALF_MS`. `commitSession` is covered as `READBACK_ONLY_NOT_D1` (`test/match_clock.test.js`).

**Fact.** `utils/clock_segment.js` `openUtcSession(epoch, halfLimitMs)` (lines 18–26) stores `positiveLimit(halfLimitMs)`. `positiveLimit` substitutes `REGULATION_HALF_MS` when the value is missing or not a positive finite number. The v2 segment body includes `halfLimitMs` (line 49). `decodeSegment` (line 99) runs `positiveLimit` again, so a missing field on reload becomes 45 minutes. `loadLiveClock` (line 221) calls `openUtcSession(epoch)` with no duration when there is no prior segment.

**Fact.** `utils/clock_store_paths.js` names one set of files: `forref_clock001c_state.json`, its mirror, LocalStorage key `forref_clock001c_state`, `forref_clock001c_witness.json`, `forref_clock004_a.json`, `forref_clock004_b.json`, and `forref_clock004_engine.txt`. None includes a match id.

**Fact.** Foreground ownership is `utils/live_session.js`. `bootLive` caches `globalData.clockLive` by `clockEpoch` only. `performIntent` calls `applyIntent`, then `commitSegment` for a utc segment. `armClockService` (line 106) returns immediately when `session.engine === "utc_segment"`, so the background service is not started for the current foreground clock.

**Fact.** Background ownership is `app-service/clock_service.js`. Its header states that `createSysTimer` is a scheduler, `Time.getTime()` is UTC, a callback is not match time, and `reload` stays false so a reboot does not resume the sampler across the gap. `utils/clock_service_store.js` lines 1–7 and 56–60 read and write `CLOCK_FILE` and `CLOCK_MIRROR`, not the segment pair. The service and the utc segment do not share a file.

**Fact.** `utils/state.js` keeps one `globalData` bag: display, team, event, player, toss, capture flags, `clockEpoch`, and `clockLive`. `page/gt/live/index.page.js` line 132 calls `openLocalGoal(goalFs(), "")`.

**Reuse.** `openUtcSession` when the caller passes the canonical positive `halfDurationMs`. The elapsed formula, UTC trust labels, and the dual-slot read-back. The decision to keep the sampler from resuming across reboot.
**Adapt.** The operational loader must refuse a missing, non-positive, or non-canonical limit before `positiveLimit` runs. Segment identity must gain match id and content hash, or the operational path must use new files and leave the current files for the prototype. `bootLive` must key its cache by that identity, not by epoch alone.
**Missing.** A match-scoped segment. A rule that a corrupt or absent checkpoint for a known started match stays `RECOVERY REQUIRED` instead of `openUtcSession(epoch)`. Binding of the background service to that scope. That binding is not required to prove the foreground segment, and doing it in the same change risks the CLOCK-007 sampler.

### 2.4 Navigation: hub, toss, live

**Fact.** `app.json` lists 25 device pages, not 23. Home (`page/gt/home/index.page.js` line 24) pushes `page/gt/select/index.page`. Nothing pushes `page/gt/hub/index.page`. The hub offers coin, warmup, incident, and prepare. Prepare pushes Ready. Ready's primary button pushes Live (`page/gt/ready/index.page.js` line 13). That is the only production navigation into Live.

**Fact.** `page/gt/toss/index.page.js` uses a module-level `step` and `state().tossWinner` / `tossChoice`. `onInit` clears both and sets `step` to 1. Step 1 asks HOME or AWAY as generic labels. Step 2 asks kick or attack. Step 3 shows the allocation and `notRecorded`. The kick button sets `tossChoice = "KICK"`. It does not call `performIntent`.

**Fact.** Live and Controls map the label kick-off to the clock intent `KICK_OFF` (`match_clock.js` lines 312, 390, and 549). That intent changes the singleton session phase. It does not write `MATCH_STARTED`.

**Fact.** Warm-up and incident pages are placeholders. The incident page writes no record. The event page stores team and event in `globalData` and shows `notRecorded`.

**Reuse.** The existing routes and geometry. Warm-up may stay an independent screen with no clock effect.
**Adapt.** After readiness, select must open the hub for the resolved match, and every operational route must refuse a direct open that has no bound match. The hub control that leads to the toss must not call the existing `KICK_OFF` intent.
**Missing.** A single-question toss that stores a team id. A START GAME action distinct from that intent. Removal of the operational `KICK_OFF` control from Live moves with MCT-003.8, the official-start slice required by AR-02. MCT-003.5 stores the toss.

### 2.5 MatchStarted and D1

**Fact.** `V1SemanticTypeCode.matchStarted` maps to `MATCH_STARTED` in `packages/forref_match_core/lib/semantics/match_record_semantic_type.dart`. `MatchApplicationBoundary.commitKickOff` (`match_application_boundary.dart` lines 37–120) writes `MATCH_STARTED`, then `PERIOD_STARTED`, each as its own durable commit. `KickOffMatchStartedIncomplete` (`kick_off_authority.dart` lines 20–28) means the first record is durable and the period record is not. The guard for a second `MATCH_STARTED` runs inside the commit transaction (comment at line 201).

**Fact.** That port is phone SQLite. No watch page imports it. `utils/goal_journal.js` line 6 exports `LOCAL RECORD VERIFIED — D1 UNCERTIFIED`. `admitLocalGoal` returns `authoritativeCaptureAdmitted: false` even when `authorityActivated` is true, and it reads the historical files `forref_watch_provision_v1.root` and `.admission`, not the per-match transfer root.

**Proposal.** Official watch START GAME stays blocked until MCT-003.8. Experimental clock behavior may be studied on the existing prototype files. Those files stay out of the operational sequence and are not official match execution.
**Assumption.** The watch D1 port is specified in MCT-003.8. This file does not design that port.

### 2.6 Mobile configuration after lock

**Fact.** Match Setup `_persistSetup` (`match_setup_page.dart` lines 96–127) writes the Drift aggregate through `session.replace`. Line 99 uses `int.tryParse(_half.text.trim()) ?? 45`, so an unparseable half field becomes 45 minutes. The method does not read `generation_one_authority_roots` or `watch_provision_stages`. `_goLive` (lines 147–160) persists that row, moves `setup` to ready, and pushes `/live`. `apps/referee_phone/lib/routing/app_router.dart` still constructs `LiveMatchPage` for `/live` on this commit.

**Fact.** PR #92 (`4c5ccc7`, branch `cursor/mobile-live-entry-hold-0e7d`) is not an ancestor. Its merge-base with this commit is `main` at `919c906`. It removes production entry into `LiveMatchPage` and re-reads setup status before an upsert. It does not consult the watch authority root. Cherry-picking it is not authorized.

**Reuse.** The existing root row as the signal that a writer has been committed.
**Adapt.** Before any operational lock, a phone write of teams, half duration, or competition rules for that match id must refuse when the generation-1 root exists. The refusal belongs in the persistence authorization used by Setup, not only in navigation. The `?? 45` fallback must not be copied onto the watch.
**Missing.** That refusal. Setup and the durable store are different databases today, so a lock does not freeze the editable match.

### 2.7 Branch ancestry

| PR | Head | In `fe40ed5`? | What this discovery uses it for |
| --- | --- | --- | --- |
| #83 | `cursor/evrec-bip6-001-4ae8` at `70d4e15`, draft, base `cursor/evrec-night-001-4ae8` | Yes | Experimental lock, activation, and goal admission. Hardware sequence in that commit is unrun. |
| #88 | `cursor/mct-001-config-transfer-4ae8` at `f14dd1e`, open, base `cursor/watch-pair-001-4ae8` | Yes | Single-match verified transfer. Ancestor of #91. |
| #91 | `cursor/mct-002-multi-match-4ae8` at `fe40ed5`, open, base #88 | This commit | Multi-match registry, per-match roots, app-owned pairing. |
| #90 | `cursor/mobile-match-preparation-negotiation-0e7d` at `5b798f2`, draft, base `main` | No. Merge-base `919c906`. | Negotiation only. H3–H8 remain open in section 14 of `MOBILE_MATCH_PREPARATION.md`. |
| #92 | `cursor/mobile-live-entry-hold-0e7d` at `4c5ccc7`, open, base `main` | No. Merge-base `919c906`. | Phone live-entry hold. Not inherited. |

**Fact.** `docs/open-decisions.md` on this commit still leaves visual design, pause confirmation, and Firebase project identity open. This discovery does not decide them. No screen is redrawn.

**Fact.** PR #90 section 10, stage G4, says a missing watch file keeps generic labels and the default limit. That sentence contradicts this mission. The operational path must refuse a missing canonical document. It must not adopt G4's fallback.

## 3. Architecture and dependency map

```text
FMobile Drift match
  -> documentForSavedMatch
  -> debug listener (127.0.0.1:47221, one active transfer correlation)
  -> watch runTransfer
       -> per-match root + WATCH_CONFIG_VERIFIED admission
       -> registry index
  -> Officiate select (page-local summary)

Phone lock (present, not reachable from RECEIVE)
  -> generation_one_authority_roots + PHONE_AUTHORITY_LOCKED
  -> does not update Drift
  -> does not start a clock

Watch activate (present, blocked before fetch)
  -> per-match admission WATCH_ACTIVATED
  -> authorityActivated true
  -> goal admission still reads the historical root and still refuses official capture

Foreground utc clock (unrelated files)
  -> forref_clock004_a/b.json
  -> halfLimitMs or 45:00
  -> no match id

Background sampler (different files, not armed for utc_segment)
  -> forref_clock001c_state.json

Phone Match Memory
  -> MATCH_STARTED then PERIOD_STARTED
  -> not called by any watch page
```

**Fact.** CONFIG VERIFIED, `PHONE_AUTHORITY_LOCKED`, and `WATCH_ACTIVATED` are already different markers. Clock phase `READY` means a stopped prototype session. It does not mean MATCH READY. Nothing in the tree derives MATCH READY.

**Proposal.** One operational match is an explicit selector: match id, content hash, writer, generation. Several CONFIG VERIFIED rows may remain. The selector is the only session the foreground clock may open, and only after a later readiness slice. The prototype clock files stay in place and are not relabeled as that match.

## 4. Proposed state-transition contract

These names describe evidence. They are not new semantic types. Persisted evidence wins over the route, the page, and `globalData`.

| Evidence | Required durable inputs | Official time |
| --- | --- | --- |
| CONFIG VERIFIED | Per-match root and admission agree with the registry hash | No |
| LOCK PENDING | A lock request is in flight for that match id and hash | No |
| PHONE LOCKED | Phone transaction committed the generation-1 root and the stage | No |
| WATCH ACTIVATED | Per-match admission read back as `WATCH_ACTIVATED` for that hash and writer | No |
| MATCH READY | Activated admission, canonical half duration, no conflicting selector, required rules present | No |
| START PENDING | One start intent id accepted and not yet read back | No |
| LIVE | Admitted `MATCH_STARTED` plus the period anchor from MCT-003.8 | Yes |
| RECOVERY REQUIRED | Known identity whose checkpoint or record is missing, corrupt, or unproven | No new anchor |

**Proposal.** A lost acknowledgement is unknown. The same match id, hash, writer, generation, and request id are re-read. They are not submitted as a new start. A verified match is never labeled ready. Activation does not call `performIntent`. There is no automatic unlock and no replay that mints a second anchor.

**Fact.** The current phone kick-off can stop between `MATCH_STARTED` and `PERIOD_STARTED`. Copying that sequence onto the watch without a reconciliation rule would violate the governing plan's single-outcome start. That is one reason official LIVE stays blocked.

## 5. Implementation plan for MCT-003.1 through MCT-003.8

**AR-06 order.** MCT-003.1, then MCT-003.2A, MCT-003.2B, MCT-003.2C, MCT-003.3, MCT-003.4, MCT-003.5, MCT-003.8, MCT-003.6, and MCT-003.7. The headings below keep their identifiers. Official Live Match entry is MCT-003.6 and requires MCT-003.8. MCT-003.1, MCT-003.2A, and MCT-003.2B are software closed. MCT-003.2C is conditionally accepted and closed for software by MCT-003.2C-R. MCT-003.3 is not authorized. Stack only on an accepted ancestor. Do not merge PR #91, #90, #92, #88, or #83 as part of a slice. Default the new entry points closed.

### MCT-003.1 — Canonical selected-match resolver

Read-only. Explicit match id to registry row to per-match root and admission to `parseWatchProvisionV1`. Compare hash, writer installation, generation, principal, both team ids, both names, and `halfDurationMs`. Refuse a missing root, a corrupt root, a bad id, a hash conflict, or an unreadable file. Do not repair from the pairing fixture or the latest transfer. Do not call the clock or the lock.

**Status.** Implemented in `apps/forref_watch_zepp/utils/selected_match.js` as `resolveSelectedMatch`. **AR-04** refuses a throwing or malformed installation read with `installation-unreadable` and a null context. MCT-003.2C accepts a `WATCH_ACTIVATED` marker only when the same identity comparisons still hold. The select page does not call the resolver. PREPARE stays the historical path. The hub and Live stay closed. AR-03 fixtures are Match A at 45 minutes, Match B at 35 minutes, and Match C at 30 minutes.

### MCT-003.2A — Configuration integrity and concurrency

**Status.** Software closed at `2e14685a12971698259ea4bc51676fa7b49a2080`. AR-07 and AR-10 stay closed. AR-08.1 rejects a malformed rules field instead of treating it as false or unresolved. AR-08.2 records whether a bound fingerprint came from a stored entry. A missing explicit entry fails closed and is not rebuilt from the unresolved default, including by a write for another match. The primary rules file is read back after replacement. A failed or uncertain persistence outcome is not reported as a successful write. AR-09 is recorded and not implemented. `blockedDuringPrepare` stays. The watch lock request, activation, the hub, the clock, and MATCH READY stay closed. Production code does not start calling the lock.

### MCT-003.2B — Selected-match authority lock

**Status.** Software closed at `ed58175bc0614f516522c601ef3653b46e113da3`. AR-11, AR-12, and AR-13 are closed on that baseline. The controlled entry is `lockSelectedMatchAuthority`. It does not read the transfer listener's match id. The watch methods `SUBMIT_WATCH_LOCK_V1` and `REPORT_WATCH_ACTIVATED_V1` stay refused by `blockedDuringPrepare`. The historical debug `lock` operation does not call this entry. The hub, the clock, and MATCH READY stay closed.

The request names operation `lock`, match id, content hash, writer device, principal, generation 1, and a request id. The request id is correlation. The sporting receipt is the existing `PhoneAuthorityLockReceipt`: hash, writer, generation, and durable. It is returned only for a first commit or a valid replay. Pairing evidence is `readPairedWatch`. The writer must be that installation. Admission calls `resolveUnique` on one registry snapshot. The requested match id must have exactly one row, and that row must be verified with the same hash, installation, generation, and request id. A missing row is `unknown-match`. Two rows are `transfer-ambiguous`. An unreadable file is `registry-unreadable`. The newest registry row and the active correlation file are not substitutes.

`lockSelectedMatchAuthority` on the Match Memory store runs inside the existing immediate transaction. A new lock requires `CONFIG_PREPARED`, no root, no binding, a canonical document that matches the request, a live configuration hash, and competition-rules evidence whose fingerprint was read from a stored entry. An inferred `unresolvedDefault` is `rules-not-explicit`. A binding stored with `rules_explicit = 0` is not admitted and is not upgraded. Uncertain rules stay `rules-uncertain`. `PHONE_AUTHORITY_LOCKED` with the same root and binding replays after those checks: the stage is not rewritten and nothing is inserted. Any other combination of `CONFIG_PREPARED` or `PHONE_AUTHORITY_LOCKED` with a root or binding is `authority-inconsistent` and is left as stored. A later stage is refused as `stage`. Sporting history still refuses the admission. The existing root stays.

A successful transaction result is the admission. A definitive failure is the refusal, including when a root from an earlier commit is still present. An exception before `COMMIT` rolls back and is `phone authority lock aborted`. It is not recovered into a receipt. An exception after `COMMIT` is `phone authority lock unconfirmed`. Recovery submits the same request to the same transaction once. If that second admission replays, the receipt is the same logical receipt and no second root is created. If that second admission refuses, the refusal stands. The stage, the root, and the binding are not read back as a separate admission decision.

Explicit stored rules are evidence for this phone lock. They do not mean FWatch can execute that format. Additional playing time, a penalty shoot-out, and a non-IFAB ruleset remain future readiness gates. This slice does not change the canonical transfer schema.

| Prior durable state | Identical selected-match request | Result |
| --- | --- | --- |
| `CONFIG_PREPARED`, explicit rules, matching identity | First lock | `PHONE_AUTHORITY_LOCKED`, one generation-1 root, one binding, lock receipt |
| `PHONE_AUTHORITY_LOCKED`, root present, binding present, checks still pass | Replay, including a lost response or a process restart | Same logical receipt. No insert |
| `CONFIG_PREPARED` with a root, a binding, or both | Lock | `authority-inconsistent`. No repair |
| `PHONE_AUTHORITY_LOCKED` missing the root, the binding, or both | Lock | `authority-inconsistent`. No insert |
| Any later stage, including `WATCH_ACTIVATED` | Lock | Refused as `stage`. The stored stage stays |
| Integrity failure after a committed root | Lock | The transaction reason stands. No usable receipt. The root stays |
| No prepared stage | Lock | `stage-missing`. No root |
| Hash, writer, principal, or generation differs | Lock | Mismatch. No write |
| Rules inferred or a binding with `rules_explicit = 0` | Lock | `rules-not-explicit`. The flag is not upgraded |
| Rules file uncertain | Lock | `rules-uncertain`. The file is not rewritten |
| Existing sporting history | Lock | `existing phone-authoritative history`. No new root |
| Exception before `COMMIT` | Lock | `phone authority lock aborted`. No receipt. A previously committed root stays. A later identical request may commit only when no root was committed |
| Exception after `COMMIT` | Lock | `phone authority lock unconfirmed`, then one recovery admission. A passing replay returns the same receipt. A failing admission stays a refusal |

**Rollback.** Before any selected lock, removing the phone entry point leaves the prepared rows. After a root exists, do not delete it and do not ship a writer that ignores the binding. The watch caller is still blocked, so stopping the phone entry point stops new locks. An ambiguous attempt is re-read and not undone.

### MCT-003.2C — Watch activation and recovery

**Status.** Conditionally accepted at `8236f27bcbee5286affb3122e15042b1c2a7f3da`. MCT-003.2C-R closes AR-14, AR-15, AR-16, and AR-17 at `ebbf942bb8d99768230fa3fe73bd34107d4aeefb`. The controlled watch function is `activateSelectedMatch`. It runs only when the caller sets `controlled` true. The side service, the provision page, the hub, and Live do not call it. The select page shows one activation row only when `forref_controlled_activation_v1.txt` reads `controlled`. `blockedDuringPrepare` still refuses `SUBMIT_WATCH_LOCK_V1` and `REPORT_WATCH_ACTIVATED_V1`. The historical debug operations `lock` and `activation` do not call `lockSelectedMatchAuthority`. A transferred match is refused before those handlers.

**AR-14 — Historical authority bypass.** One admission path locks a transferred match: operation `selected-lock` calls `lockSelectedMatchAuthority`. A historical `lock` or `activation` whose match is a unique transfer-registry row, whose registry snapshot is unreadable or ambiguous, or whose correlation namespace is `transfer`, is refused. The reason is `historical-authority`, `transfer-ambiguous`, or `registry-unreadable`. The refusal does not fall through to `_lock` or `_rememberActivation`. A selected-match refusal does not continue into the historical handler. A diagnostic session whose correlation file is not the transfer namespace, and whose match is absent from the transfer registry, can still use the historical handlers. The development gates stay default-closed.

**AR-15 — Activation report identity.** The first phone acknowledgement is not accepted because a generation-1 root exists. `admitSelectedActivationReport` reads pairing, `resolveUnique`, and `readSelectedAuthoritySnapshot` twice around one optional recheck. The two snapshots must agree. A change in pairing or transfer evidence is `evidence-unstable` and writes nothing. The first report must match the match id, canonical content hash, paired installation, writer device id, authority principal, generation 1, the verified transfer row, the request id on that row, the durable root, and the explicit configuration binding. Sporting records on that snapshot refuse the first report. An identical stored acknowledgement replays and is not an officiating decision. A stored row that differs is `conflicting-activation` and the file stays. The watch publishes `reported: true` only when the acknowledgement matches the match id, content hash, installation, request id, generation 1, and principal. A response with the right match and hash and a wrong installation, request id, generation, or principal is `request-correlation`. The local marker stays.

**AR-16 — Acknowledgement durability.** `forref_watch_activation_reports_v1.json` is replaced by the same pattern as the rules store: a flushed temporary sibling, a read-back of that sibling, then `rename` onto the primary file. SQLite was not used. The acknowledgement is a small phone-side report, and the rules store already provides a tested replacement that leaves the previous primary file in place when the rename does not happen. The parent directory is not fsynced. Power-loss durability is not claimed. A hook that stops before the rename returns `report-unconfirmed` and keeps the previous matches. A failed primary read-back returns `report-unconfirmed` and does not roll the primary file back. A corrupt file is `report-unreadable` and is not rewritten. Duplicate match ids are `report-ambiguous` and are not rewritten. A missing historical row is not invented. An acknowledgement failure does not delete an authority root or a watch activation marker.

**AR-17 — Connected evidence.** `readPersistentRequestEvidence` reads one snapshot of `forref_watch_match_registry_v1.txt`. The row must already carry that match's request id. An empty request id is `request-correlation` and is not filled in. A later transfer that presents a different request id for a verified match is `conflict` and does not rewrite the row. The phone registry already stored the request id per match. No third store was added. `createSelectedTransport` posts only `selected-lock` and `selected-activation`, and only when `controlled` is true. The side method `SELECTED_MATCH_PROTOCOL_V1` is refused with `prepare-only` unless its params set `controlled` true. It is not added to `blockedDuringPrepare`. The integrated software test runs the watch `activateSelectedMatch` function, through Node, against the phone debug HTTP bridge. Match B activates and is acknowledged while C remains the listener. A second run with transport disabled still resolves B. A third run replays one acknowledgement. The cloud environment has no Zepp login and does not produce a signed Bip 6 package. That package is a local gate.

The states stay distinct: `WATCH_CONFIG_VERIFIED`, then `PHONE_AUTHORITY_LOCKED` on the phone, then `WATCH_ACTIVATED` on the watch admission marker, then a phone acknowledgement in `forref_watch_activation_reports_v1.json`. `WATCH_ACTIVATED` is not MATCH READY and does not start a clock or a sporting record. The phone stage stays `PHONE_AUTHORITY_LOCKED`. The listener correlation file is not rewritten with the selected match.

**Request and receipt.** The watch resolves the explicit match id through `resolveSelectedMatch`. Per-match request evidence supplies the request id, hash, installation, and generation. The latest transfer correlation is not that evidence. The lock body uses operation `selected-lock`. The phone maps that operation to `SelectedMatchLockRequest.operation = 'lock'` and calls `lockSelectedMatchAuthority`. Pairing remains `readPairedWatch`. Registry admission remains `resolveUnique`. The watch accepts the response only through `acceptLock`: durable, disposition `locked`, and the same match id, content hash, installation, request id, and generation 1. A refusal, including `lock-unproven`, does not write an activation marker. `lock-unproven` is an uncertain authority outcome. It is not evidence that authority is absent, and it does not erase a marker that is already stored.

**Activation.** A verified match is persisted with the existing `applyActivation` and `createWatchProvisionAdmission.activate`. The function reads the marker back by resolving the same match again and publishes success only when that resolution is `WATCH_ACTIVATED` with the same identity tuple. A failed write or a failed read-back does not claim activation. A marker that landed and still matches the selected hash is kept. The report uses operation `selected-activation` and type `WATCH_ACTIVATED_V1`. The phone records it only when the selected match is `PHONE_AUTHORITY_LOCKED` with the generation-1 root, the explicit binding, and the same hash, writer, and principal. An identical report replays. A different request id for the same match is `conflicting-activation` and the file stays. A corrupt report file is `report-unreadable` and is not rewritten. A failed report leaves the watch marker.

The debug loopback is the development channel for these two operations. It is not production Bluetooth. The bridge flag `controlledSelectedActivation` defaults to false. Production construction does not set it. When the flag is on and storage or the database is missing, the bridge returns `admission-unwired` and does not fall through to the historical lock.

**One operational match.** Section 9 item 1 remains open. This slice does not deactivate another match, does not replace an activated match, and does not add an exclusivity policy. Per-match admission stays. A conflicting activation is a mismatched receipt for the same match.

| Prior state | Request | Result |
| --- | --- | --- |
| `WATCH_CONFIG_VERIFIED`, phone `CONFIG_PREPARED` | First controlled activation | Phone root and binding, watch `WATCH_ACTIVATED`, then a phone acknowledgement |
| Phone lock committed, response lost | Same request | Phone replays the same receipt. The watch writes one marker |
| Receipt received, watch write interrupted | Same request | No success until read-back shows the marker. A landed matching marker is kept |
| Marker written, read-back fails | Same request | Activation is not published. The previous marker stays |
| Marker committed, report lost | Same request or a later report | The marker stays. `reported` is false until the phone records the same identity |
| Phone recorded the report, response lost | Same report | The acknowledgement file replays. It is not replaced |
| Watch restart, transport down | Resolve the selected match | The local marker still resolves as `WATCH_ACTIVATED` |
| Phone restart | Same report | The acknowledgement file is still the record |
| Both restarted, transport restored | Same report | The marker and the acknowledgement still name the same match |
| Transport down at lock, twice | Activation | `authority: unproven`. No marker write |
| Duplicate lock or report | Same identity | One root, one marker, one acknowledgement row |
| Delayed response for another match | Activation | Refused. Neither match's marker changes |
| Gate off | Selected operation | `prepare-only`. No selected root |
| Historical `lock` or `activation` for a transferred match, including the listener | Authority | `historical-authority`, `transfer-ambiguous`, or `registry-unreadable`. No new root and no acknowledgement |
| Selected-match refusal, then a historical lock of the listener | Authority | The historical handler does not run. No root |
| First report with the wrong request id, installation, or generation | Acknowledgement | Refused. The report file is not created. A local watch marker that already exists stays |
| Pairing or transfer evidence changes between the two admission reads | Acknowledgement | `evidence-unstable`. Nothing is written |
| Acknowledgement replace interrupted before rename | Acknowledgement | `report-unconfirmed`. Previously acknowledged matches stay |
| Corrupt or duplicate acknowledgement file | Acknowledgement | `report-unreadable` or `report-ambiguous`. The file is not rewritten |

**Rollback.** Removing the controlled entry stops new activations. A written `WATCH_ACTIVATED` marker and a committed generation-1 root stay. Do not delete either, and do not clear another match. A failed report does not delete the marker. The phone acknowledgement file is evidence of acknowledgement only. Deleting that file does not revoke the watch marker or the root.

**Hardware.** The Bip 6 protocol is in section 8. This slice does not claim a hardware pass.

### MCT-003.3 — Bind the foreground clock to the match

Keep `openUtcSession` and the elapsed formula. Pass only the canonical positive `halfDurationMs`. Refuse before `positiveLimit` when the limit is absent or differs from the canonical document. **AR-03** assigns Match A 45 minutes, Match B 35 minutes, and Match C 30 minutes. Add match id and content hash to the operational segment, in new files or a proven per-match namespace. Do not import `forref_clock004_*.json` or `forref_clock001c_*.json` as the selected match. Quarantine them. A missing checkpoint for a match that was already started is `RECOVERY REQUIRED`, not a fresh session. Leave `app-service/clock_service.js` on `CLOCK_FILE` in this slice so the sampler's reboot behavior stays as CLOCK-007 left it. A follow-up may attach the service only after a Bip 6 check shows it can read the new files without resuming across reboot. This slice still does not make a checkpoint into `MATCH_STARTED` (**AR-02**).

### MCT-003.4 — Readiness and the hub

Derive readiness from the resolver, the activated admission, a valid bound clock store, and a single selector. Do not write a second sporting state. PREPARE MATCH runs while the debug channel is up. OPEN MATCH works with the phone absent once readiness is stored. Use the real names and duration. Direct routes, back, and resume each re-check the selector. Warm-up does not create official time. The incident action stays visibly unavailable. Clock phase `READY` is not readiness.

### MCT-003.5 — Coin toss

Replace the three-step toss with one question that shows the canonical team names and stores the chosen team id. The slice ends when that choice is stored. Official START GAME is MCT-003.8, after this toss. A clock checkpoint stays outside the toss record. The Live `KICK_OFF` control is not the start action.

### MCT-003.8 — Watch-local MatchStarted and D1

**AR-02.** This slice is the certification gate for official START GAME and a mandatory dependency of MCT-003.6. It adds a watch-local port that commits `MATCH_STARTED` and then `PERIOD_STARTED` under a watch D1 contract, including the existing phone gap where the first record can be durable while the period record is not. The port defines one outcome for that gap before a start is called official. Clock files and experimental journals stay outside the port. Official Live Match entry stays closed until this slice is admitted.

### MCT-003.6 — Live Match cutover

Depends on MCT-003.8. Live boots only with a validated selector and an admitted `MATCH_STARTED` plus period anchor, or an explicit recovery of that same anchor. It shows proven time or uncertainty under the existing temporal policy. Half limits follow AR-03, including the boundary and added time, without changing the wall clock to force a pass. Event capture and the test score stay off the real-match path. `goal_admission.js` keeps reading the historical root until a separate mission. Recovery keeps the same match id and does not mint an anchor.

### MCT-003.7 — Integrated hardware validation

Depends on MCT-003.8. One build records the commit, watch version, phone version, and test counts. Run `npm test` in `apps/forref_watch_zepp`, `flutter analyze` and `flutter test` in `apps/referee_phone`, and `./tool/verify_cloud.sh`. Then the integrated physical protocol in section 8, including official start. A component may have its own hardware check before this slice. Integrated official-start certification happens here, after the D1 contract is admitted. Report software, hardware, and official-record status as separate lines. Tests do not authorize a merge.

**Proposal.** MCT-003.2C-R returns the slice for Architecture Review and for a local hardware-test authorization. The operational watch methods stay blocked. The select-page row appears only when the watch gate file is present. MCT-003.3 and MCT-003.8 stay closed. MCT-003.2A and MCT-003.2B do not enable a button.

## 6. File-level scope and acceptance

| Slice | Files expected to change | Acceptance |
| --- | --- | --- |
| 003.1 | `utils/selected_match.js` and `test/selected_match.test.js`. The architecture note records AR-01 through AR-06. The select page stays unchanged. | Matches A, B, and C resolve to their own hash, teams, and duration: A 45 minutes, B 35 minutes, C 30 minutes. A tampered root, a reloaded store, and a later transfer of another match do not change the resolved identity. A throwing or malformed installation read returns `installation-unreadable` and a null context. No lock call. No clock file write. No installation mint. |
| 003.2A | `sqlite_durable_match_store.dart`, `match_configuration_boundary.dart`, `local_match_database.dart`, `match_session.dart`, `match_competition_rules_store.dart`, and `main.dart`. | **AR-01.** Match B at 35 minutes can be edited before a stage exists. After the stage, a 30-minute edit is refused and a stale hash does not acquire a root. After the root, B stays at 35 minutes across both queue orders, a throw before `COMMIT`, and a process restart. A score-only write is allowed. A and C stay editable. The watch lock request stays blocked. |
| 003.2B | `selected_match_authority_lock.dart`, `sqlite_durable_match_store.dart`, `watch_transfer_registry.dart`, and their tests. The registry is read and not rewritten. Not the watch lock caller. | The selected match's prepared stage is the only lock target. A replay returns the same receipt and does not insert a root. An integrity refusal stays a refusal. Duplicate registry rows do not start the transaction. `blockedDuringPrepare` stays. |
| 003.2C | `selected_activation.js`, `selected_match.js`, `selected_match_activation.dart`, the debug bridge, the watch registry request id, the gated select row, and their tests. Not the clock. | **AR-05, AR-14, AR-15, AR-16, AR-17.** Activate B after C was transferred, through the phone debug bridge. A historical lock of a transferred match creates no root. An interrupted acknowledgement keeps the previous rows. Restart the watch and drop the transport. B's local marker still resolves. A and C stay verified and unactivated. No clock session and no official record. |
| 003.3 | `live_session.js`, `clock_segment.js`, `clock_store_paths.js`, `clock_device.js`, foreground bind, telemetry only where it would otherwise record the prototype as the selected match. Not `app-service/clock_service.js` in the first cut. | **AR-03.** A is 45 minutes, B is 35, C is 30, taken from the canonical documents. Selecting C does not rewrite B's segment. A legacy `forref_clock004` file is not adopted. A corrupt segment for a started match stays unrecovered as a new session. Existing clock tests that use `positiveLimit` still pass because the prototype path is unchanged. |
| 003.4 | `select`, `hub`, `ready`, `warmup`, `incident` pages, and the resolver. No new route. | Select B, prepare, stop the phone, open the hub, and see B's names and 35 minutes. A and C stay verified and unstarted. A direct Live push without a selector is refused. Warm-up does not move the clock phase. |
| 003.5 | `toss` page. | The slice stores the canonical team id from the toss. It does not write `MATCH_STARTED`. Official start remains MCT-003.8. |
| 003.8 | A new watch-local MatchStarted port and its tests. Clock files stay projections. | **AR-02.** `MATCH_STARTED` and `PERIOD_STARTED` commit under a watch D1 contract, including the gap between the two records. A checkpoint or an experimental journal is refused as a substitute. Official Live Match entry stays closed until this slice is admitted. |
| 003.6 | `live` page boot, recovery page, score publish. Depends on 003.8. | B is in the first half at the verified limit, with no network, from the admitted anchor. A and C gain no clock writes. Sleep, reopen, and reboot show the same anchor or an explicit uncertainty. Unsupported capture stays hidden. |
| 003.7 | Evidence notes under `docs/forref-execution/evidence/`. Depends on 003.8. No production flag. | Integrated official-start certification on the device, after the D1 contract is admitted. The three status lines in section 8 are filled from commands that were actually run and from a founder device pass. |

**Proposal.** Rollback of a slice disables the new entry or reverts the slice. It does not delete a registry, a per-match root, an authority root, a segment, or a committed record.

## 7. Failure scenarios and recovery

| Case | Required outcome |
| --- | --- |
| Registry corrupt, or one row fails `entryFrom` | No selection. Existing file kept. No repair from the last transfer. |
| Root missing, unreadable, or hash differs from the registry | Refusal. The other matches stay. |
| `halfDurationMs` missing or not the canonical value | Refusal. `positiveLimit` is not used to fill 45 minutes. |
| Lock response lost before the SQL commit | Stage stays `CONFIG_PREPARED`. Retry uses the same identity. |
| Lock response lost after the SQL commit | One recovery admission. A still-valid lock replays the same receipt and the same root. An integrity failure stays a refusal. |
| Activation write fails | Admission stays `WATCH_CONFIG_VERIFIED`. |
| Activation read-back fails | Not ready. The previous marker is kept. |
| Report lost after a durable activation | Read the admission. Do not activate again as a new generation. |
| Phone edit after lock | Drift write refused. Watch canonical bytes unchanged. |
| Setup half field unparseable | Must not become 45 minutes on a match that already has a verified document. |
| Stale listener bound to match C while the referee chose B | Lock and activation target B or refuse. They do not lock C. |
| Two matches, one global `clockLive` | The unbound session is not treated as the selected match. |
| Legacy segment present | Quarantine. Do not adopt it as B. |
| Corrupt segment after a real start | `RECOVERY REQUIRED`. No fresh `openUtcSession`. |
| Background sampler tick | Still writes only `CLOCK_FILE` until a later service slice. It does not move the operational segment. |
| Direct Live route, back, or resume | Re-check the selector. Refuse when it is absent. |
| No toss choice, or a second START GAME | No new anchor. |
| Crash before commit | No start evidence. |
| Crash after commit and before navigation | Reload the same result. |
| Extra-time stores disagree | Readiness refused. The watch does not guess. H6 is open. |
| Pairing fixture or enroll fixture selected | Refusal. Those team ids stay ineligible. |
| Installation read throws, or the payload is not a string | `installation-unreadable`. Null context. The installation file is left as stored. |

## 8. Validation protocols

### Automated

The pinned tree already reported, in the governing plan and in PR #91, watch `npm test` 296 passed, phone suite 155 passed, and `./tool/verify_cloud.sh` passed. This discovery did not re-run them. Later slices add the cases in section 7 to the existing watch and phone suites and run:

- `npm test` in `apps/forref_watch_zepp`
- `flutter analyze` and `flutter test` in `apps/referee_phone`
- `./tool/verify_cloud.sh` from the repository root

A green run is a software result for that slice. It is not a hardware pass and not an official-record pass.

### Physical device

UI only, on the Amazfit Bip 6, after the software suite for the slice that claims the behavior. Do not uninstall. Do not type a UUID. Do not inspect Zeus, Flutter, or SQLite.

Component checks may run on the slice that owns the behavior. Steps 4 through 6 are the integrated official-start check. They run in MCT-003.7, after MCT-003.8 has admitted the D1 contract.

1. Transfer matches A (45), B (35), and C (30). Restart the watch. All three remain listed.
2. Select B after C was the last transfer. Prepare B while the debug phone is connected. The clock is not running.
3. Stop FMobile and turn Bluetooth off. Open B into the hub. Warm-up and return. Official time has not started.
4. After MCT-003.8, choose the away team by its real name. Start once, then tap again. One admitted start is stored.
5. Live shows B's identity and B's limit from that admitted anchor. Sleep, reopen, and reboot show the same anchor, or an explicit uncertainty.
6. A and C are still verified and unstarted. B is not replaced by a new transfer.

**Status lines, filled only after the corresponding evidence exists:**

- SOFTWARE PASS or FAIL for the slice under test.
- HARDWARE PASS, FAIL, or BLOCKED for the Bip 6.
- OFFICIAL RECORD: blocked, or admitted. D1 on the watch is uncertified until a watch port says otherwise.

### Bip 6 acceptance protocol for MCT-003.2C-R

This protocol is prepared and not executed on a watch. **HARDWARE PASS: none. LOCAL GATE REQUIRED.** A preview QR for version `1.0.37` was issued. Installing it does not certify the watch, and the build is not production-ready.

**Issued preview.** Zeus CLI `1.10.3`, account `7086278471`, target Amazfit Bip 6, device sources `9765120`, `9765121`, `10158337`. App id `29566`, version `1.0.37`, code `37`. `BUILD_NAME` is `activation-037`. `BUILD_REV` is `ad25020dc26a54a03066e1ca1ad597e795982f22`. The package is `apps/forref_watch_zepp/dist/29566-FORREF-1.0.37-20261202220110.zab` (456514 bytes, sha256 `687403470acb609312c3105779a96f66a370e43c9641b1ee1aa96998616cb9e0`). It is not committed. The QR expires `2026-12-09 22:01:13` UTC, which is 00:01 Europe/Bucharest on 10 December 2026. The install link is `zpkd1://api-mifit-de2.zepp.com/custom/tools/app-dial/download/yuSSlzzFqNwbAdRvHMEfVlsuWbpEONSZ`. Scan it from the Zepp app. The previous `watch-sync-036` / `1.0.36` preview is not this build. The phone debug APK built from the same tree is `apps/referee_phone/build/app/outputs/flutter-apk/app-debug.apk` (155 MB, sha256 `a74e66fe0532cac4d33c2bcb46edad2d721a420b17e15ceeefe44e23f9dfa7f3`). It is not committed. This package does not certify a Bip 6 activation.

**Local package, on a machine that is logged in to Zepp.** From `apps/forref_watch_zepp`, run `npx --yes @zeppos/zeus-cli@1.10.3 preview -t "Amazfit Bip 6"`. Record the package path, its sha256, the QR, and the printed expiration. Do not commit the `.zab`. For the phone, from `apps/referee_phone`, run `flutter build apk --debug` and install that debug APK. Do not uninstall the existing watch app or the existing phone app. Do not delete the watch data files or the phone Match Memory database.

**Development gates.** Both stay closed until the founder opens them from the installed apps. A release phone build ignores the file and does not show the control. `SUBMIT_WATCH_LOCK_V1` and `REPORT_WATCH_ACTIVATED_V1` stay refused.

On the watch, open Settings. The row reads `ACTIVATION TEST OFF` in English and `TEST ACTIVARE OPRIT` in Romanian. Tap it once. The same row must then read `ACTIVATION TEST ON` / `TEST ACTIVARE PORNIT`. That tap writes `data://forref_controlled_activation_v1.txt` with the single word `controlled` and reads those bytes back. `ACTIVATION TEST UNREAD` / `TEST ACTIVARE NECITIT` means the write did not verify; stop. Do not edit the watch sandbox by hand. Leave Settings, open the match list, and open Match B. `ACTIVATE` / `ACTIVEAZĂ` is shown only after that read-back.

On the phone, install the debug APK. Open Settings, then Watch provision, then Activation test. The subtitle shows the app support path of `forref_controlled_activation_v1.txt`. Tap the row. The subtitle must then start with `Controlled. The debug gate read back.` A restart of the debug app is not required for the write. After a later restart, when every transferred match is already verified, `WatchSyncCoordinator.restore()` keeps the transfer listener up so selected activation still reaches the phone. The pairing file and the transfer registry are not deleted. A release build has neither the row nor the listener flag.

**Navigation and visible states.** Open the watch select list. C is the latest transferred match. Open B. The status line is the stored admission, read again every time the page paints, including after a watch restart. `Verified · not activated` / `Verificat · neactivat` is `WATCH_CONFIG_VERIFIED`. `Activated` / `Activat` is `WATCH_ACTIVATED`. `Admission unread` / `Admitere necitită` means that admission could not be resolved. The page does not keep a session-only activation note. No clock starts. The phone stage for B stays `PHONE_AUTHORITY_LOCKED`.

**Procedure.**

1. Install the locally built debug phone APK and the Bip 6 preview. Do not destroy existing persistent evidence.
2. Transfer and verify Match A (45-minute halves), Match B (35), and Match C (30). Confirm C is the latest transferred match.
3. Select B. Execute the gated activation.
4. Verify B's authority-lock receipt, the persistent local `WATCH_ACTIVATED` marker, and the phone acknowledgement.
5. Restart FWatch. Disable Bluetooth and phone connectivity. Resolve B from local storage. A and C stay verified and unactivated.
6. Restore connectivity and replay the activation report. Confirm one authority root and one logical acknowledgement for B.
7. Confirm no sporting record and no MATCH READY state.

**Recovery.** If the report is lost, leave the watch marker. Reconnect and send the same report. Do not delete the authority root. If the acknowledgement file is interrupted, the previous acknowledgements stay; retry the same identity. If the gate files are absent, the activation row is hidden and the selected operations return `prepare-only`.

**Diagnostics.** Phone provision lines use `FORREF_PROVISION`. The acknowledgement file is `forref_watch_activation_reports_v1.json` in the phone storage root. The transfer registry is `forref_watch_transfer_registry_v1.json`. Match Memory is `forref_match_memory/match_memory.sqlite`. On the watch, the per-match admission is `forref_watch_transfer_v1.<matchId>.admission` and the registry is `forref_watch_match_registry_v1.txt`. The listener correlation remains the latest transfer and is not the selected match.

The current lines for activation and live entry are: **SOFTWARE PASS recorded in the MCT-003.2C-R review from the commands that were run. HARDWARE PASS: none.** The `1.0.37` preview QR is issued and unexecuted. **OFFICIAL RECORD: blocked. HUMAN GATE PENDING** for the one-operational-match decision and for MCT-003.3.

## 9. Human decisions required

These are unresolved. This file does not choose them.

1. **One operational match.** The proposed distinction, still subject to explicit Founder approval, is: many transferred matches may exist; many of those may be verified configurations; a persistent authority assignment may exist for a match that was locked; one exclusive operational match session is the proposed product invariant, a maximum of one operational match per watch. MCT-003.2C-R does not implement that policy. It does not deactivate, revoke, or replace an existing match. A suspended match does not lose its authority root because another match is selected. The general operational admission gate stays closed. The current clock is already one global session by accident. The policy still needs an explicit yes before MCT-003.3.
2. **H3 from PR #90.** Names and half length may be shown from a CONFIG VERIFIED document because that document already required them. Applying a later file to a running session, and changing that session's limit, stays open. MCT-003.3 waits for this before a running clock accepts a replacement.
3. **H4.** Whether both team names are required before a phone row is eligible to send. Transfer already refuses empty names. The phone list rule is still open.
4. **H6.** Extra time lives in two phone stores that can disagree. Readiness should omit extra time until H6 is signed. That omission is a proposal.
5. **H5, H7, H8.** Unchanged from PR #90 section 14. They are not closed by transfer or by this discovery.
6. **Write authorization.** MCT-003.2A freezes the canonical configuration of a match when its generation-1 root commits, and a throw before `COMMIT` does not leave a binding. MCT-003.2B adds the controlled phone-side selected-match lock. MCT-003.2C adds the controlled watch activation behind a default-off bridge flag. The operational watch caller stays blocked. An ambiguous lock is re-read and not undone. A failed activation report does not erase the watch marker.
7. **Official start.** **AR-02** assigns this to MCT-003.8. The slice has to certify a watch-local MatchStarted and D1 contract, including the gap between `MATCH_STARTED` and `PERIOD_STARTED`. A clock checkpoint or an experimental record does not stand in for that contract. MCT-003.5 stores the toss and does not start the match.
8. **Debug transport.** PREPARE uses the debug loopback listener. It is not a production Bluetooth session. Production permissions stay a later release gate.
9. **Visual design** remains open in `docs/open-decisions.md`. Slices reuse current geometry and copy. They do not draw a new screen.

## 10. Recommendation for the first slice

**Proposal.** MCT-003.2C-R is ready for Founder Architecture Review and for local hardware-test authorization. MCT-003.1, MCT-003.2A, and MCT-003.2B stay software closed. The operational watch lock, the hub, and Live stay closed. AR-05, AR-14, AR-15, AR-16, and AR-17 are closed for the controlled activation path. AR-02 waits for MCT-003.8. MCT-003.3 is not authorized. The Bip 6 package is a local gate.

The controlled activation can be reviewed without the blocked MatchStarted port, without closing the one-operational-match decision, and without weakening `blockedDuringPrepare`. It activates one selected match on the watch. It does not start official time.

**Fact.** Opening Live today starts neither the transferred match nor official time. It boots the global prototype clock, which will show 45:00 when no limit was stored. The operational end state is MCT-003.6 after MCT-003.8, then the integrated device gate in MCT-003.7. The prototype clock remains outside that chain.
