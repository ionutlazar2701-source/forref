# AR-47 · Controlled UTC-only score fixture

Approved scope is an isolated watch fixture for sporting persistence and score testing. This branch is stacked on [PR #111 at 3f267ed](https://github.com/ionutlazar2701-source/forref/tree/3f267edd8b65cdf85e21c084f2a13555abe75dfe). The Cursor integration reference is [PR #110 at 3b765cd](https://github.com/ionutlazar2701-source/forref/tree/3b765cdaadb22d96055d37402b45500cdbca7658).

## Evidence and frozen schemas

A single civil UTC timestamp records the chronology of a deliberate test declaration. It supplies neither elapsed time, temporal continuity, nor evidence of the whistle or ball movement. The declaration, its evidence ID, and the exact planned pair are kept in the witnessed application ledger. `MATCH_STARTED` and `PERIOD_STARTED(1)` are written and read back separately. The second keeps the causal dependency on the first and links to the chronology evidence through the existing `TemporalContext.evidenceIds` and `domain-clock-v1` policy reference. The policy reference identifies the governing rules for evaluating evidence.

The frozen Dart `TemporalEvidence` type permits a UTC `capturedAt` with absent monotonic and continuity-domain fields. The UTC fixture's artifacts contain neither `monotonicElapsedMs` nor `continuityDomainId`. The unchanged elapsed projector yields unresolved continuity and no exact or bounded elapsed from the record. The unchanged score proof validates the scoped contiguous history independently. No production schema, codec or proof change was required. [Temporal evidence type](../../packages/forref_match_core/lib/temporal.dart) · [Elapsed projection](../../packages/forref_match_core/lib/projection/active_period_elapsed.dart) · [Score proof](../../packages/forref_match_core/lib/projection/score_completeness_proof.dart)

Both start facts precede goals in the same unified sporting sequence. The first goal is sequence 3. Score remains unavailable until both causal start records and their receipts verify. Verified starts and zero effective goals give controlled 0–0. The elapsed projection does not supply or gate this score.

## Exact API

Import `openControlledUtcScoreMatch(options)` from `apps/forref_watch_zepp/utils/controlled_watch_capture.js`. It returns version `forref.controlled-utc-score.v1`.

Supply the same constructor options as `openControlledWatchMatch`. The host supplies `controlled: true`, `exclusiveWriter: true`, explicit `matchId`, selected-match registry/installation/provision ports, the synchronous filesystem, a unique `allocateIntentId()`, and `fixtureRecordedAt()` for goal chronology. It pins the canonical match, configuration and writer using verified `WATCH_ACTIVATED` admission. Any optional fixture catalogue or bindings must stay pinned across restart. The explicit UTC entry point is the opt-in. The original monotonic entry point retains its exact declaration shape and behavior. [Base application contract](MCT-004B.1_UNIFIED_MATCH_MEMORY.md)

| Method | Contract |
| --- | --- |
| `commitKickOff(declaration)` | Takes exactly `{intentId, matchId, contentHash, kind:"START_GAME_DECLARATION_UTC_ONLY", capturedAtUtc}`. The match and hash must match the selected provision. The timestamp is canonical UTC ISO 8601 with milliseconds and optional microseconds. Keep the same whole declaration after a retry |
| `recoverStart()` | Resumes the original retained start only. It never advances a pending goal or samples current time |
| `read()` | Returns the base contract's version, match identity, start status, score, pending event and closed gates. It also exposes `elapsedTime: {status:"unavailable"}` and `elapsedTimeCertified: false` |
| `createGoalDraft(teamId)` | Returns `{matchId, contentHash, fixtureVersion:"forref.controlled-utc-score.v1", captureIntentId, command:{type:"GOAL", teamId}}` or `Refused`. The mode tag is part of the retained draft |
| `submitGoal(draft)` | Requires verified starts and the original scoped UTC-mode draft. Returns `Confirmed`, `ValidReplay`, `Refused` or `OutcomeUnknown` with the base result's match and applicable intent/record IDs |
| `recoverEvent()` | Resumes only the pending goal. For a lost acknowledgement with no `pendingEvent`, retry `submitGoal` with the retained original draft |

Start results retain the base `status`, `reason`, `matchId`, `intentId`, `receiptCount`, `recordsVerified` and `recovery`. **`attachment` is always null.** `elapsedTime` is always `{status:"unavailable"}`. Only `VerifiedStart` or `ValidReplay` returns the following verified declaration evidence. All other results return `declarationEvidence: null`.

```ts
type DeclarationEvidence = {
  kind: "START_GAME_DECLARATION_UTC_ONLY"
  evidenceId: string
  capturedAtUtc: string
  matchStartedRecordId: string
  periodStartedRecordId: string
  temporalTrust: "controlled-chronology-verified"
}
```

All UTC outcome and read flags `elapsedTimeCertified`, `captureStorageCertified`, `authoritativeCaptureAdmitted` and `officialFirstHalfAuthorized` remain false. Render score from `read().score` alone. Clear old digits when the port returns unavailable or conflicted. Render elapsed as unavailable even when score is known.

## Isolation and recovery

The standalone namespace is `forref_watch_controlled_utc_score_v1.<matchId>`, with the existing journal, witness, ledger and frontier protocol. It neither reads nor migrates the original unified monotonic fixture, earlier split fixture stores or operational clock checkpoints. The ledger scope and deterministic record IDs are isolated by mode. The same goal intent string in the two modes yields different record IDs. Goal drafts cannot cross the mode boundary. The old monotonic declaration still requires both qualifying monotonic fields and refuses a UTC-only declaration.

| Evidence | Recovery |
| --- | --- |
| Readable empty history | `NotStarted`, no numeric score and no authorization. Await a deliberate test declaration |
| Durable declaration or first start receipt only | Withhold score and evidence publication. Resume the missing exact commit through `recoverStart()` |
| Completed frame without a matching witness or receipt | Recover only when the exact durable intent and independently receipted prefix verify. A torn or contradictory prefix stays unknown |
| Verified starts and possible goal write | Withhold numeric score until the sporting frontier proves the result. Resume through event recovery, never start recovery |
| Acknowledgement lost after all bytes land | Same declaration or goal draft returns `ValidReplay`; no record or score change. Preserve the draft even when no pending event is visible |
| Corrupt or missing chronology evidence or unmatched frontier | Withhold unproven evidence and numeric score. Do not repair by sampling a later UTC timestamp |

## Cursor integration

1. Use a separately designated score-test host for this mode, with its own host-side designation, declaration and pending-draft keys. Admit only the intended test match. Keep branch and runtime ownership exclusive across entry points. Keep the normal controlled monotonic and operational routes on their current ports.
2. On the deliberate test declaration, take one valid device UTC sample and retain the whole scoped declaration before the first ambiguous I/O. Invoke the UTC port directly. When start verifies, display test score and elapsed unavailable. Do not feed the chronology timestamp into `startControlledPreview` or an operational clock attachment, and do not infer a live official phase.
3. Reuse PR #110's corrected same-intent recovery and stale callback guards for the score test. Apply the designated test phase and terminal policy outside the persistence port. Its referenced `draftBody` currently copies only the old draft fields. Preserve `fixtureVersion` when retaining, reading back, confirming and recovering the UTC goal draft, or the UTC port will refuse it. Keep the original action identity even when a fresh snapshot has no `pendingEvent`. [Pinned host reference](https://github.com/ionutlazar2701-source/forref/blob/3b765cdaadb22d96055d37402b45500cdbca7658/apps/forref_watch_zepp/utils/controlled_match_host.js)
4. On Bip 6, exercise fresh isolated score fixtures through no score, 0–0, 1–0 and 1–1, restart, exact start and goal replay, and interrupted writes. Record intent and record IDs and the proof state. This branch does not wire or package PR #110. Physical D1, enforceable cross-runtime ownership and coordinated all-file rollback protection remain **LOCAL GATE REQUIRED**.

## Verification

Run the Watch suite with `npm test` under `apps/forref_watch_zepp`. The [UTC fixture](../../apps/forref_watch_zepp/test/fixtures/controlled_utc_score_fixture.js), [executable Watch tests](../../apps/forref_watch_zepp/test/controlled_utc_score.test.js) and Dart parity suite use the actual emitted fixture pair and goals. They exercise deterministic scoring, a fresh process, interrupted writes, retained intent recovery, mode isolation, and frozen elapsed-time refusal under UTC-only evidence.

390 Watch tests, 403 Match Core tests and 125 Persistence tests passed. Both package analyzers passed under Dart 3.13.2 in an isolated Dart workspace. `./tool/verify_cloud.sh` did not complete successfully. Flutter bootstrap did not finish and the network proxy returned HTTP 403 for the pinned Flutter engine metadata, leaving full-workspace and phone verification open.
