# MCT-004B.1 · Unified controlled Match Memory

**For Architecture Review and Cursor integration.** Stacked on [PR #107 at 461d6b2](https://github.com/ionutlazar2701-source/forref/tree/461d6b2e3c58cd2c4853fc450582fc1af991a707). The existing [start declaration contract](MCT-003.8A_CONTROLLED_START.md) and [controlled event contract](../forref-development/watch-app/MCE-001A-R_CAPTURE_CONTRACT.md) define the evidence and Match Record semantics. This slice exposes start and goal capture under one controlled match identity. It authorizes no official capture or clock transition.

## Storage and admission

The application constructs a fresh per-match stream at `forref_watch_controlled_match_memory_v1.<matchId>`. The journal and witness hold one sporting record sequence. The application ledger and frontier hold the original declaration, exact planned start pair, and ordered submission and receipt evidence. They are verification metadata. No file is promoted, imported or consulted from the prior experimental or diagnostic namespaces.

The same synchronous application writer owns both kickoff transitions and goals. Each call checks the explicit selected match, canonical configuration hash, installed writer and durable `WATCH_ACTIVATED` marker. The persisted scope pins this configuration and fixture dependencies. Reentrant mutations for that match are refused across port instances in the same runtime. The host must enforce a sole runtime owner across process and service boundaries. The experimental filesystem protocol provides no device lock.

Kickoff commits `MATCH_STARTED` at sequence 1, verifies and receipts it, then admits `PERIOD_STARTED(1)` at sequence 2 with the exact causal reference and original declaration anchor. Each record uses the same single-record commit and read-back path as a goal. One goal intent can be pending at a time. The event index starts from the independently receipted kickoff prefix and allocates its first sequence at 3. Start replay validates the first two receipt IDs and the entire current frontier. Valid receipts for later events are part of that frontier. Start replay never appends or truncates.

The start attachment attests the same declaration sample as PR #107. It reports controlled evidence trust and `continuity: "unassessed"`. The existing deterministic score projection reads the complete scoped and verified history. It proves 0–0 after both start receipts and counts only admitted goals. The application withholds score while any sporting record is possibly committed and awaits a receipt. It preserves the clock attachment when the sporting prefix is still verifiably intact. There is no clock-derived score.

The common Match Record codec, subject types, discipline, substitution and reason contracts are preserved by regression tests. The unified application surface admits goals only. Existing controlled discipline, substitution, annotation and observation flows remain in their separate fixture port. A later slice can enable applicable commands in the unified application boundary under their accepted rules. No frozen Domain schema changes.

## Exact application API

Import `openControlledWatchMatch(options)` from `apps/forref_watch_zepp/utils/controlled_watch_capture.js`.

Supply an explicit `matchId`, `controlled: true`, `exclusiveWriter: true`, and the selected-match ports `registry`, `installation`, `openProvision(rootName, admissionName)` and the synchronous Zepp-compatible `fs` from PR #107. Supply `allocateIntentId()` for fresh goal draft IDs across restarts and `fixtureRecordedAt()` for goal chronology in canonical UTC ISO 8601. Optional `subjectBindings` and `catalogue` use the PR #103 shapes and are pinned across reopen. The catalogue defaults to `LAW12_REPORT_CATALOGUE`.

| Call | Inputs and output |
| --- | --- |
| `read()` | Side-effect-free current snapshot described below |
| `commitKickOff(declaration)` | PR #107 declaration `{ intentId, matchId, contentHash, anchor: { kind: "START_GAME_DECLARATION", capturedAt, continuityDomainId, monotonicElapsedMs } }`. Returns a start result. The sample comes from the deliberate declaration edge and remains unchanged on retry |
| `recoverStart()` | Reopens and resumes only the original start pair. Returns a start result. Never commits a pending event |
| `createGoalDraft(teamId)` | Pass the canonical home or away team ID from the selected identity. Returns `{matchId, contentHash, captureIntentId, command: {type:"GOAL", teamId}}` or `Refused`. A draft is ephemeral |
| `submitGoal(draft)` | Persist and execute a scoped draft. Repeat the exact draft to replay or recover that intent. Same intent with a different payload is refused |
| `recoverEvent()` | Resume the persisted pending event. Refuses when start is incomplete or there is no pending event. Never starts the match |

`read()` returns `{version:"forref.controlled-match-memory.v1", matchId, identity, start, pendingEvent, score, captureStorageCertified:false, authoritativeCaptureAdmitted:false, officialFirstHalfAuthorized:false}`.

- `identity` is null until a selected scope is verified. Otherwise it is `{matchId, contentHash, principalId, writerDeviceId, generation, authorityScope:"MAIN_REFEREE", homeTeamId, awayTeamId, halfDurationMs}`. It describes verified fixture identity and cannot grant write authority.
- A start result is `{status, reason, matchId, intentId, receiptCount, recordsVerified, recovery, attachment, captureStorageCertified:false, authoritativeCaptureAdmitted:false, officialFirstHalfAuthorized:false}`. `intentId` and `recordsVerified` can be null. Counts refer to start records only. Status is `NotStarted`, `IntentPending`, `IncompleteStart`, `VerifiedStart`, `ValidReplay`, `Refused` or `OutcomeUnknown`. Recovery is `none`, `resume-original`, `inspect-original` or `verified`.
- `attachment` is null unless the original pair and anchor are verified. It carries the unchanged PR #107 shape with canonical match, configuration hash, principal, writer, generation, both record IDs, period index 1, half duration, the original anchor and `domainClockPolicyVersion:"domain-clock-v1"`. Trust is `controlled-declaration-verified` and continuity is `unassessed`. For score always use `read().score`, including after start replay.
- Event results are `{status, reason, matchId, captureIntentId?, recordId?, captureStorageCertified:false, authoritativeCaptureAdmitted:false}`. Status is `Confirmed`, `ValidReplay`, `Refused` or `OutcomeUnknown`. `pendingEvent` is null or `{captureIntentId, recordId}`. Unknown does not authorize replacing an intent or retrying under a different ID.
- `score` is `{kind:"KnownScore", goalsByTeam}`, `{kind:"ScoreUnavailable"}` or `{kind:"ScoreConflicted"}`. Unavailable and conflicted results carry no totals. Never display cached digits when the fresh projection withholds them.

## Recovery and Cursor wiring

| Evidence on reopen | Result and action |
| --- | --- |
| Activated fixture with empty verified history | `NotStarted`, no attachment or score. Goal submission refused |
| Verified declaration with missing first or second start record | `IntentPending` or `IncompleteStart`. Resume original sample and missing commit via `recoverStart` |
| Complete record with exact missing witness or receipt | The designated recovery method can complete proof for that exact record. Complete witness repair requires an exact pending frame and independently receipted prefix |
| Start pair verified and no uncertain event | Verified original attachment and deterministic current score, including after goals and start replay |
| Pending event with intact sporting prefix | Start can stay verified. Score withheld. `recoverEvent` or exact goal resubmission handles the event |
| Torn or conflicting evidence | Preserve the bytes. Withhold unproven attachment and numeric score. A rejected conflicting draft leaves an otherwise verified projection intact |
| Rollback of sporting files while application receipts survive | Frontier mismatch. Neither start replay nor event recovery rewrites history |

1. Keep PR #108's lifecycle and ownership checks. Use its explicit selected match and canonical hash to construct one controlled host. At the deliberate START GAME boundary, call `commitKickOff` with the original captured declaration and resume with the same scope on restart. PR #108's `startControlledPreview` and `performLifecycleCommand` continue to own clock behavior. The result here supplies fixture attachment evidence. It does not reinterpret the UTC checkpoint or terminal preview phases as Match Records. [Pinned lifecycle reference](https://github.com/ionutlazar2701-source/forref/tree/941f590abe24d11dc29e4cd3c115edb9e8d9b8fc)
2. Reuse PR #104's confirm/retry interaction pattern. Wire the Live host to the unified port only. Keep the same draft on repeated taps or unknown results and refresh `read()` after the result. Consume `pendingEvent` on restart. Neither Live nor the old capture host should create starts inline on opening the event surface. [Event UX reference](https://github.com/ionutlazar2701-source/forref/pull/104)
3. Keep established control and phase gates in the lifecycle. This port's goal prerequisite is verified start history. Clock continuity assessments do not change score completeness. A verified attachment cannot authorize official FIRST HALF. For executable usage see the [shared fixture](../../apps/forref_watch_zepp/test/fixtures/controlled_unified_match_fixture.js) and [integration tests](../../apps/forref_watch_zepp/test/controlled_watch_match.test.js).

**Remaining gates.** Physical D1, enforceable cross-runtime writer ownership, and an independent durable frontier for coordinated rollback remain **LOCAL GATE REQUIRED**. An all-file valid-prefix rollback can still look like genuine older history under both experimental witnesses. PR #107's declaration timing decision and device temporal evidence gates still apply. The branch does not change Cursor's lifecycle or clock engine.

## Verification

The Node and Dart suites share the actual emitted fixture pair and goals at sequences 1–4. The unchanged Dart projector verifies 0–0, 1–0 and 1–1 with the current proof and returns unavailable for a sequence gap or absent proof. The Node suite covers process restart, start replay after goals, interrupted start and goal writes, lost receipt, exact recovery, subsequent replay, 45/35/30-minute match isolation, and namespace and writer exclusion.

Results. 384 Watch tests passed, including nine unified application tests. Both isolated Dart analyzers passed, with 403 Match Core and 124 Persistence tests green. The pinned PR #108 lifecycle suite passed its ten tests in a separate checkout. The full `./tool/verify_cloud.sh` run exited 1 because the cloud proxy blocked the pinned Flutter 3.47.2 engine `engine_stamp.json` download with HTTP 403. Rerun with the complete pinned SDK and engine cache in an authorized environment.
