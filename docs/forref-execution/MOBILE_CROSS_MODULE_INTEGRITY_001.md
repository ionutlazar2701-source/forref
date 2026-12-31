# FORREF Mobile Cross-Module Integrity 001

**Mission status — HOLD.** The corrections have focused software evidence. The pinned Flutter runner, the Android/Bip 6 journeys and the product decisions below remain open. The baseline is **a1c8fb8deee95983370f1258293abe36d6d70878** on **codex/mobile-home-001**. The corrective branch is **codex/mobile-cross-module-integrity-001**.

## A. Audit summary

Reviewed all five modules through their routes, local sources, persistence, synchronization boundaries and tests. Existing Match Details, Training Plan Details, Training Session, Performance Metric Details and Devices & Sync remain the canonical destinations.

| Module | Paths and boundaries examined | Evidence and limits |
| --- | --- | --- |
| Home | Entry, header, primary activity, upcoming and recent activity, weekly coverage, attention states, canonical actions | Projection tests cover empty, scheduled and unfinished contexts, calendar ordering and deduplication. Retained tabs and header actions require the Flutter runner. |
| Matches | Setup, library and crew copying, saved drafts, match identity, edit guard, Watch preparation, timeline, score, statistics, warm-up | Native SQLite tests cover stable identity, saved preparation and rules, stale writes and issuance freeze. Core projection tests exercise accepted records and invalidation. The physical result and transfer paths remain open. |
| Train | Builder, repeat groups, library and templates, scheduling, transfer offers and receipts, snapshots, history, comparison, linked warm-ups | File-backed tests exercise save, reopen, exact receipts, duration, repeat groups, historical revisions, comparison and replay. Flutter navigation and Watch exchange remain open. |
| Performance | Civil periods and filters, eligible duration and physical measures, event scope, Preparation, methodology and supporting routes | Projection tests exercise population, coverage, formulae and attribution. Drill-down and return to the original analytical context require the widget run. |
| My Account | Local profile, Select Myself, preferences, common Watch status, Devices & Sync, diagnostics and recovery | Local profile and preference tests pass. Boot, cross-module rendering, large text, physical transport and unsupported administrative actions remain as described below. |

## B. Identified issues

| ID | Severity | Modules | Reproduction and expected behavior | Disposition |
| --- | --- | --- | --- | --- |
| CI-01 | Critical | Matches, Home, Devices & Sync | Open a match twice, save newer preparation and rules, then submit the first editor. The stale editor could replace the newer saved configuration. The stale write must be refused. | Resolved in the transactional preparation write in **LocalMatchDatabase.savePreparation**. The snapshot binds the match, document and rules origin. A native SQLite negative test confirms preservation. |
| CI-02 | Critical | Train, Home, Devices & Sync | Save a training draft, change the saved plan's schedule, then submit the old draft. The old draft could overwrite the saved plan. A second editor could also replace or discard a newer draft. | Resolved in **TrainingStore.savePlan** and the draft write path. A transport receipt can arrive during an edit without invalidating the local edit. Legacy editing drafts with no base revision remain readable and require the current plan to be reopened for edits. Restart, receipt and stale-write tests pass. |
| CI-03 | Critical | Matches, Performance | Consult a legal supersession of a Yellow or substitution. Raw timeline counting could still show the superseded event in Match Details after Performance excluded it. | Resolved in **MatchReview.load** and **projectEventEvidence**. Match and team counts use effective events, canonical assignment participants govern attribution, and the original timeline remains readable. Tests cover supersession, pending totals and verified zero. |
| CI-04 | Major | Matches, Train, Home, Performance, My Account | Link a 15-minute warm-up and record 40 minutes independently. Train's weekly total included the warm-up. A retained link with the right execution ID and wrong plan hash could also misattribute a recording. | Resolved. Weekly volumes are separate, **TrainingStore.readWarmupLinks** checks the exact plan snapshot, a missing linked execution stays pending and an inconsistent link withholds attribution. Confirmation rejects a changed plan preview. Tests cover 15/40, duplicate links, mismatched revisions, replay and restart. |
| CI-05 | Major | Home, Matches, Train, Performance, My Account | Switch tabs after filtering Matches or changing a Performance period. Recreating the primary page discarded the context. Some contextual routes opened another main shell. | Corrected in **PrimaryShell** and **AppRouter**. Visited pages retain state and reread local information on return. Contextual routes open the existing destination with Back. Match Details exposes Devices & Sync. A new search-retention assertion awaits Flutter execution. |
| CI-06 | Major | Train, Home, Performance, My Account | With local storage present and the Watch coordinator unbound, Train alone could report its store unavailable. An interrupted first save could be read as an empty catalog. | Resolved. **AppScope.trainingStore** uses the same local support directory across modules. An unavailable path or interrupted initial write remains uncertain and keeps the original evidence. File-backed tests verify the interrupted-empty distinction. |
| CI-07 | Minor | Train, Home, Performance | Compare an average heart rate of 448/3 or a fully covered zero-distance session. Train used a pre-rounded heart rate and suppressed zero where Performance had evidence. | Resolved using the same measurement and localized formatting. Missing distance stays unavailable and partial distance is labeled. Coverage and measurement parity tests pass. |

## C. Remediation and preserved behavior

- Configuration checks run in the existing write path before replacement. Training receipts stay scoped to the exact plan revision and Watch association. Already-issued Match Documents retain their freeze.
- A match count uses recorded participation. A training count uses execution identity and the execution's original snapshot. A warm-up has one execution ID, one exact plan binding and its own preparation contribution. Unit conversion starts from original measurements.
- Matches and Train still own their editors and result screens. Home links by canonical ID. Performance passes period and filter context through its detail routes. My Account uses the shared device status and existing diagnostics routes.
- Changes are confined to Mobile presentation, consultation and local preparation. Official sporting provenance, historical records, Watch authority, the transfer protocol and the accepted temporal policies remain in force.

## D. Acceptance results

### Mandatory journeys

| Journey | Status | Evidence and remaining work |
| --- | --- | --- |
| 01 New referee | BLOCKED | Local profile persistence and Select Myself compatibility pass. Run My Account → Home → match crew → Save under Flutter. |
| 02 Match preparation | BLOCKED | Native SQLite preparation, reopening, stale refusal and issuance freeze pass. Run the UI and existing Devices & Sync preparation flow. Physical storage remains a device gate. |
| 03 Recorded match | BLOCKED | Core and Persistence tests plus the shared effective-event projection pass. Run the linked Match Details, Home Recent and Performance drill-down with admitted match history. Physical result receipt remains open. |
| 04 Training preparation | BLOCKED | The 36-minute repeat structure, final recovery, offline reopening and exact offer states pass at the data boundary. Builder → Plan Details → Watch Preparation requires Flutter. |
| 05 Recorded training | BLOCKED | Distinct execution IDs, preserved historical snapshots, comparison rules and Performance eligibility pass. The history, comparison and metric drill-down journey requires Flutter. |
| 06 Match-linked warm-up | BLOCKED | Exact assignment, one execution link, stale preview refusal and the 15/40-minute split pass. The Matches, Train and Performance route journey requires Flutter. |
| 07 Personal preferences | BLOCKED | Preference persistence and conversion from original values pass. Theme, English/Romanian, system behavior, units and time format across the rendered modules require Flutter and a phone run. |
| 08 Configuration change | BLOCKED | Exact training revision and stored-target evidence pass in file-backed tests. Current Match Document delivery proves issuance. Changing a device-stored issued match needs an approved revision and storage-receipt contract. |
| 09 Offline operation | BLOCKED | Store and projection tests run independently of Watch and Internet. The Android restart after disabling Internet and disconnecting a Watch remains unverified. |
| 10 Application restart | BLOCKED | The SQLite database and file-backed profile, preferences, plans, links and executions reopen in isolated store instances. Full application restart and resume need Flutter and Android. |
| 11 Partial information | BLOCKED | Software tests distinguish unavailable, partial, conflicted, pending and verified zero. The rendered Home → Performance → Metric Details journey requires Flutter. |
| 12 Repeated record receipt | PASS | Controlled evidence satisfies this journey. Training replay and conflicting-body preservation run through TrainingStore. Repeated identity does not increase Home or Performance contributions. SQLite Match Core replay and reopen tests preserve one committed record. Physical transport receipt is a separate gate. |

### General acceptance criteria

| No. | Criterion | Status | Evidence |
| --- | --- | --- | --- |
| 1 | Audit all five modules | PASS | Section A covers their routes, storage, state and evidence. |
| 2 | Verify relevant journeys | BLOCKED | Complete end-to-end status is tracked above. |
| 3 | Resolve in-scope inconsistencies | BLOCKED | CI-01–07 have corrective changes. UI regression verification remains open. |
| 4 | Equivalent cross-module information | BLOCKED | Common read models and projections pass focused tests. Whole-app presentation remains unverified. |
| 5 | Match preparation coherence | BLOCKED | Native SQLite tests pass. The complete setup and device preparation route remains open. |
| 6 | Training preparation coherence | BLOCKED | Plan, revision, archive, draft and duration tests pass. The full Builder and preparation routes remain open. |
| 7 | Recorded match and training coherence | BLOCKED | Effective event, immutable execution, coverage and comparison tests pass. Canonical screen journeys remain open. |
| 8 | No warm-up double-count | PASS | The exact linkage and 15/40-minute calculation tests pass. |
| 9 | Performance agrees with supporting records | BLOCKED | Projection and denominator tests pass. Supporting-record drill-down requires Flutter. |
| 10 | Home reflects actual context | BLOCKED | Date, priority and deduplication tests pass. Upcoming-match promotion awaits window approval and rendered contexts require Flutter. |
| 11 | Profile and preferences integrate | BLOCKED | Local persistence passes. Application-wide rendering and Select Myself journey remain open. |
| 12 | Device information is consistent | BLOCKED | Home and Devices & Sync share a status, and exact training receipts have software coverage. Current reachability and real timing of exchange require physical evidence. |
| 13 | Operational states follow evidence | BLOCKED | Read failures, conflict, unavailable metrics and historical attribution have focused coverage. Rendered and interrupted device outcomes remain open. |
| 14 | Confirmed local persistence across restart | BLOCKED | File and SQLite reopen tests pass. Android process restart remains open. |
| 15 | Fundamental offline access | BLOCKED | Local data paths are independent of transport. All five modules still require the disconnected Android journey. |
| 16 | Original history protected | PASS | Replay/conflict and immutable-plan tests pass. Match consultation keeps the original timeline. |
| 17 | Existing features remain operational | BLOCKED | Standalone analyzer and reachable regression suites pass. The full Mobile suite is blocked. |
| 18 | Preserve sporting authority and canonical functionality | PASS | Mobile uses the existing Match Application, Core and read models. Preparation tests assert an empty sporting event list. |
| 19 | Acceptance evidence for each completed criterion | PASS | Each PASS points to executed tests or a specific source audit. |
| 20 | No critical or major unresolved integrity defect | BLOCKED | Corrective paths are present and focused evidence passes. The widget and device gates prevent closure. |

### Executed verification

| Check | Result |
| --- | --- |
| home_projection_test.dart, train_module_test.dart, performance_projection_test.dart, my_account_store_test.dart | **38 passed** with the standalone Dart runner. Includes the 25 known / 18 verified / 4.5 average / 4 of 7 Yellow Card example with controlled coverage. |
| mobile_match_configuration_test.dart | **2 passed** against the real injected native SQLite executor. An isolated Dart harness used fail-if-called stubs solely for the unused Flutter database opener and path provider. The harness verifies configuration logic and SQLite transactions, with Android bootstrap still open. |
| Standalone Dart analysis of apps/referee_phone | **PASS**, using cached Flutter framework sources. |
| ./tool/verify_cloud.sh | Analyses for Core and Persistence passed, with **441 Core and 130 Persistence tests passed**. Flutter bootstrap, analysis and tests were blocked by HTTP 403 while fetching the pinned engine stamp. |
| Targeted Flutter tests | **BLOCKED** before tests loaded. The engine is **a804b261645ef8c13eb3d5c44a5c2fb0340c5539** from the pinned Flutter 3.47.2 environment. |
| Rendered UI, airplane mode, physical transfers and process restart on Android/Bip 6 | **NOT TESTED**. No target phone or Watch was available. |

## E. Dependencies and Founder decisions

- **Founder review** is required for the upcoming-match preparation window. Home already lists dated confirmed fixtures. Its primary activity can promote within an explicit approved window.
- **Match Document integration** must establish exact Watch storage for the specific document revision, as well as approved handling of edits after issuance. Current issuance, legacy receipts and training receipts retain their own meanings.
- **Recorded-match coverage** still depends on authoritative replicated history. Official playing-time totals, physical match measurements and exhaustive discipline totals remain evidence-gated. The analytical tests model verified discipline coverage where supplied. Current Mobile history does not prove that coverage. Warm-up average denominator policy remains open.
- **Physical Watch qualification** must exercise actual pairing, match and training exchange, interrupted or repeated receipt, and offline behavior. A verified association and recent communication establish limited facts about current reachability. Existing platform limits on Watch settings, retirement/restore and report export remain visible in My Account.
- **Mission Reliability** owns extended interruption, storage failure, crash recovery, power-loss and endurance testing. Flutter journey checks and normal offline Android/Bip 6 use remain required for this mission.

## F. Final mission status

**HOLD.** Run the blocked Mobile suite with Flutter 3.47.2, complete the local acceptance journeys on Android/Bip 6, and obtain the Founder decisions where they affect the listed outcomes.
