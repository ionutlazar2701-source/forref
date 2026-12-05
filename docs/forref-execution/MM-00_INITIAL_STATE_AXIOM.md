# MM-00 · Initial State Axiom

**Status** · MM-00 accepted. AR-68 places initial score publication before Kick Off when the verified assignment has a positively established empty Match Memory. Neither sporting start record is required for this initial proof.

**Inspected baseline** · PR #116 at `0e98afd12cec4c8dc75cc93cc805a8d1f44144cb`. This is the branch with the verified v2 assignment and actual Watch Pre-Game entry. [Baseline revision](https://github.com/ionutlazar2701-source/forref/tree/0e98afd12cec4c8dc75cc93cc805a8d1f44144cb)

## Contract

An eligible new match's verified initial sporting state is **KnownScore(0–0)**. An initial score is the deterministic result of zero effective goals in a positively verified, complete match history. The proof binds the exact permanent match ID, canonical team bindings, authorized origin and generation, and an integrity-checked initial history frontier. The same verified evidence must reconstruct the same score after restart. Once a goal is effective, reopening or replaying the initial operation must preserve the resulting score.

A valid assignment, a newly opened page, and a read that returns no rows each leave missing proof unresolved. Incomplete, unreadable or uncertain history yields `ScoreUnavailable`. A proven conflict yields `ScoreConflicted` under the existing projection rules. Publish digits only from `KnownScore`. Elapsed-time confidence, clock attachment and permission to enter an official phase remain independent of score proof. [Accepted Goal and Score contract](../forref-development/WAVE1_GOAL_SCORE_CONTRACT.md#L111-L117)

| Case | Expected score |
| --- | --- |
| Correct match, verified initial frontier, zero effective goals | `KnownScore(0–0)` for the two assigned teams |
| Assignment alone, uninitialized storage, or missing proof | `ScoreUnavailable` |
| Interrupted or uncertain history write | `ScoreUnavailable` until completeness is proven |
| Wrong proof scope, sequence gap or unreadable history | Withhold digits under the existing unavailable/conflicted distinction |
| Restart or exact replay | Same proved score and history |
| Previously counted effective goal | Derived score including that goal |

## Findings and minimum implementation

1. **Keep the deterministic projector.** Dart rejects empty history even with a supplied root and bindings. The positive test proves 0–0 with an integrity-bound `MATCH_STARTED` bootstrap and no goals. The proof checks a matching authority-bearing record and a contiguous origin frontier. It does not impose a period-start or clock requirement. [Proof](../../packages/forref_match_core/lib/projection/score_completeness_proof.dart) · [Executable cases](../../packages/forref_match_core/test/goal_score_projection_test.dart)
2. **Connect one proof producer to the assigned Watch session.** The current `openAssignedPreGame` verifies assignment and recipient. Its Hub leaves kickoff on hold and returns no sporting score proof. Use that selected match's verified configuration and the existing Match Memory port to return one typed score result to the owning surface. Treat the current controlled Watch fixture as regression evidence. It withholds score until both durable kickoff receipts verify and keeps its mode isolated. [Assigned entry](../../apps/forref_watch_zepp/utils/assigned_pre_game.js#L78) · [Hub](../../apps/forref_watch_zepp/page/gt/hub/index.page.js#L79) · [Controlled score gate](../../apps/forref_watch_zepp/utils/controlled_watch_capture.js#L453)
3. **Supply a separate verified empty frontier for AR-68.** MM-01 establishes the proof described below. MM-02 makes it projectable before Kick Off and preserves the proof rules for nonempty histories and the referee's actual start declaration.

## Execution evidence

- Match Core `test/goal_score_projection_test.dart` passed **12 tests** under Dart 3.13.2 in an isolated copy of the exact source. The suite covers empty history, verified zero, goal replay, integrity and dependencies.
- Watch `test/controlled_utc_score.test.js` and `test/ssr_001b_r1_pages.test.js` passed **7 tests**. They exercise verified zero after the controlled start pair, interrupted history, restart, and selected-match Pre-Game callbacks. This is baseline evidence. It establishes no production or physical eligibility.

## MM-01 · Empty Match Memory

The foundation exposes three local operations. The caller must own exclusive access to the match through one filesystem adapter.

1. `prepareEmptyMatchMemory({fs, canonicalAssignment})` observes first use before local assignment storage. It returns `Prepared` with a one-use receipt only when the recipient matches and both generations of assignment, known sporting files, and both metadata files are absent. The receipt belongs to that runtime, filesystem adapter, match and exact assignment hash.
2. After ordinary verified assignment storage, `initializeEmptyMatchMemory({fs, matchId, receipt})` verifies the persisted assignment and starts the two metadata writes. It reads back the assignment-side `.memory` witness and the separate `.frontier` before publishing. The same complete pair replays without writes. Neither file contains a sporting record.
3. `readEmptyMatchMemory({fs, matchId})` revalidates the exact assignment and both metadata files. `VerifiedEmpty` includes `memoryId`, `identity` and `frontier: {originSequence: 0, recordCount: 0}`. Identity includes `matchId`, `assignmentHash`, `writerInstallationId`, `principalId` and `generation`.

All new files use `data://`. The witness is `forref_assignment_v2.<matchId>.memory`, which retains the SHA-256 identity of the complete initial frontier. The frontier is `forref_watch_match_memory_v1.<matchId>.frontier`. A missing counterpart, ambiguous write or contradictory file cannot establish an empty frontier. An exact durable pair can verify after lost acknowledgement. With both files absent, a read returns unavailable and neither reopening nor assignment replay can mint first-use evidence. If assignment already exists after an interrupted preparation, MM-01 leaves the match unavailable for explicit recovery.

Coordinated loss or rollback of all retained assignment and memory evidence needs an independent continuity source. Device power-loss behavior and exclusion across runtime instances remain **LOCAL GATE REQUIRED**. A later sporting writer must update the frontier and its recovery evidence so an earlier zero frontier cannot testify to later history. [Implementation](../../apps/forref_watch_zepp/utils/empty_match_memory.js) · [Executable cases](../../apps/forref_watch_zepp/test/empty_match_memory.test.js)

## MM-02 · Known zero score

- Watch `readAssignedMatchScore({fs, matchId})` uses one verified MM-01 read and takes both team IDs from that read's verified assignment. It produces `KnownScore` only for `VerifiedEmpty`. Sporting evidence remains part of the proof check. A legacy clock checkpoint is outside the sporting score read, and Pre-Game entry and fresh-memory initialization keep their existing admission checks. [Watch projection](../../apps/forref_watch_zepp/utils/assigned_match_score.js)
- Dart `VerifiedEmptyScoreEvidence.verify` checks the exact witness and frontier against the canonical assignment and its independently verified hash. Supply the result in `ProjectionContext.verifiedEmptyScoreEvidence` only from a current coherent storage read with verified empty history. The projector consumes it only with an empty record list and matching match and generation. If ordinary history proof is also supplied, its authority and team bindings must agree. Nonempty histories still use the existing resolver and completeness checks. [Dart evidence](../../packages/forref_match_core/lib/projection/verified_empty_score_evidence.dart)
- Both ports use the same test fixture from persisted Watch metadata, including a non-ASCII principal. Verified zero affects the score facet only. It establishes neither clock certainty nor sporting start. The Watch reader remains an application-layer entry point for the empty case. [Parity fixture](../../apps/forref_watch_zepp/test/fixtures/mm_02_verified_empty_score.json)

## MM-03A · Watch assignment receipt

The operational Receive Match handler observes fresh scope before writing the scoped V1 root or V2 assignment. It uses one filesystem adapter for both assignment formats and Match Memory. After the assignment verifies on read-back, it initializes and reads back the two metadata files and checks `readAssignedMatchScore` before sending the existing `ACK_WATCH_CONFIG_VERIFIED_V1`. The verified frontier contains zero sporting records. The result is available at the application boundary.

An exact replay uses the existing proof without rewriting the assignment or frontier. This also covers a lost transport acknowledgement or a lost write result when the complete proof landed. A torn frontier, an existing assignment without initial proof, or a retained receipt with missing scope withholds the acknowledgement and requires recovery. Physical filesystem durability and exclusion remain **LOCAL GATE REQUIRED**. [Receive path](../../apps/forref_watch_zepp/utils/provision_bridge.js) · [Executable cases](../../apps/forref_watch_zepp/test/transfer_receive.test.js)

## MM-03B · Pre-Game score display

The Watch Hub reads `readAssignedMatchScore` for the selected match and requires the same verified assignment hash used to display the teams. It renders home–away digits only from `KnownScore`, looking up both canonical team IDs. Missing or corrupt Match Memory displays localized score uncertainty while keeping verified team names. Each build reads local evidence again without caching a previous score or writing to storage. This does not change transfer, kick-off, clock, or capture behavior. [Page callback coverage](../../apps/forref_watch_zepp/test/ssr_001b_r1_pages.test.js)
