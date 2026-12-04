# MM-00 · Initial State Axiom

**Status** · Draft for architecture review. The linked Google Docs source was unreachable from this environment. This contract uses the requested outcome and the repository's accepted score rules. Confirm the exact publication point against the external source before implementation.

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
3. **Resolve when initial proof is required.** If the contract means verified kickoff, the existing causal start and durable read-back shape can feed the proof with no score-rule change. If the contract requires 0–0 before kickoff, the current proof cannot satisfy it. Review an explicit durable initialization proof for the complete empty frontier and its effect on the frozen completeness contract. Preserve sporting start as the referee's actual declaration. Never synthesize a start or interpret a missing journal as initialization.

## Execution evidence

- Match Core `test/goal_score_projection_test.dart` passed **12 tests** under Dart 3.13.2 in an isolated copy of the exact source. The suite covers empty history, verified zero, goal replay, integrity and dependencies.
- Watch `test/controlled_utc_score.test.js` and `test/ssr_001b_r1_pages.test.js` passed **7 tests**. They exercise verified zero after the controlled start pair, interrupted history, restart, and selected-match Pre-Game callbacks. This is baseline evidence. It establishes no production or physical eligibility.

**Blocker** · The workspace proxy refused the Google Docs connection with HTTP 403, and Chromium reported `ERR_TUNNEL_CONNECTION_FAILED`. The external wording, especially whether 0–0 is required before kickoff, remains unverified.

**Recommended next task** · After confirming the publication point, wire the smallest qualifying proof producer into one assigned match entry point. Add focused tests for verified initial zero, interrupted proof, restart replay and an existing nonzero score. Keep Match Record schemas and current proof behavior unless a specific contract change is approved.
