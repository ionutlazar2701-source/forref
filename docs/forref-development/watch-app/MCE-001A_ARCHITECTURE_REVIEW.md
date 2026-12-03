# MCE-001A Watch Match Memory and Score Foundation

Baseline `1ba998e997485644ad75f2020b1128be5175c857` (PR #101). This is a controlled Zepp persistence experiment for Architecture Review before MCT-003.3. Production Match Memory admission requires certified D1 and a separate integration decision.

## Discovery

| Source | Reuse and limits |
| --- | --- |
| `forref_match_core` | `MatchRecord`, generation-one `MAIN_REFEREE` authority, match-scoped team and subject bindings, typed payloads, and immutable relationships define the contract. The capture intent key is scoped to match and authority. |
| `forref_match_persistence` | The SQLite store demonstrates transactional origin-sequence allocation, durable evidence, replay/conflict checks, and read-back. The Dart adapter-local record codec is the compatibility oracle for the record carried by the watch experiment. SQLite remains the phone adapter. |
| `score_projection.dart` and `score_completeness_proof.dart` | Preserve `KnownScore`, `ScoreUnavailable`, and `ScoreConflicted`. Dart requires Match Memory authority mode, an applicable generation-one root without predecessor, two canonical team bindings, intact evidence and contiguous single-origin sequences, supported semantics, and resolved dependencies/conflicts. The Dart proof is unchanged. |
| `deterministic_match_projector.dart` | Score is rebuilt from effective goals after proof. Dart orders by origin, sequence, and record ID. Corrections and supersessions require Dart's effective-goal logic and are outside the watch fixture vocabulary. |
| `v1_semantic_payload.dart` | Reuse the production temporal transitions, goal, Yellow v1/v2, send-off, and completed-substitution schemas. Yellow v2 is a payload version under Match Record schema 1. |
| `selected_match.js` | Reuse read-only resolution of the explicitly named match, registry row, canonical provision hash, writer installation, principal, generation, and canonical teams. Verified configuration identifies fixture scope. Activation is a separate state. |
| `goal_admission.js` and `goal_capture.js` | The diagnostic path has a singleton provision root, a match-ID fallback, goal-only pending intent recovery, and a published local-score context. Those entry points are unsuitable for history admission. The stable intent and read-back principles carry forward. |
| `goal_journal.js` | Reuse the low-level append/close/read-back mechanism with explicit paths. Its goal framing, legacy path selection, reconciliation, and acknowledgement manifest belong to the diagnostic goal flow. |
| `capture_candidate.js` | Reuse only stable JSON key ordering. Its bridge journal, fixture team aliases and diagnostic evidence, and candidate semantics are incompatible with this history. |
| `local_test_score.js` | The goal-only preview permits empty 0–0 and deduplicates by intent without comparing the immutable record. The process-wide cache and optional authority checks are unsuitable for a proven match score. |

## Persistence and projection ports

`openControlledWatchMatchMemory(options)` takes `controlled: true`, the explicit `matchId`, the existing `resolveSelectedMatch` dependencies, and a Zepp-compatible synchronous filesystem. Disciplinary or substitution fixtures also supply explicit `subjectBindings` rows with `matchId`, `subjectKind`, `subjectId`, and `teamId`. Each subject requires one binding to a canonical team in that match. The adapter binds the sorted fixture evidence to the selected provision hash and re-resolves the selected match on every operation.

- `append({ captureIntentId, record })` accepts a complete test record with caller-supplied stable record and intent IDs and the next contiguous origin sequence. Retry an uncertain operation with the same bytes and IDs. A byte-equivalent canonical replay returns `replay`. Conflicting record ID, intent, sequence, or authority returns `refused` with `ScoreConflicted`. An attempted conflicting append leaves the previously verified branch readable.
- `read()` rebuilds from the match's persistent journal and witness files. It returns verified entries or a refusal with an empty entry list. The file names contain the explicit canonical match ID in the `forref_watch_controlled_match_v1.` namespace.
- The adapter closes and reads back the appended record and its independent SHA-256 witness, then reopens and validates the whole match history and exact appended bytes. The witness binds each frame to the provision hash and fixture binding evidence. History with a missing or mismatched witness, a torn frame, a sequence gap, or invalid dependencies is refused. There is no partial-prefix publication, repair, or legacy import. The experiment is bounded to 256 records and 4 KiB per frame.
- `local-record-verified` is the strongest write result. Every result carries `captureStorageCertified: false` and `authoritativeCaptureAdmitted: false`. Serialize access through a single synchronous writer. The storage contract requires exclusive access across runtimes and is unfit for concurrent official capture.
- Score comes from the same verified read. This deliberately narrower fixture subset requires `MATCH_STARTED` followed by first `PERIOD_STARTED` with a causal link. Only then are the two canonical team totals initialized and verified goals counted. Empty, start-only, unsupported, or unreadable history exposes no numbers. `KnownScore` carries a team-ID keyed `goalsByTeam`. Neither failure variant carries a numeric fallback. A match with both start facts and no goals produces 0–0.
- The two-file witness detects unilateral truncation and torn updates. A coordinated rollback of both files to the same valid prefix requires an independent durable frontier. Hashes detect corruption and interchanged scopes; they provide no authentication. Host read-back and restart tests do not certify Zepp close semantics, power-loss ordering, or media stability. **LOCAL GATE REQUIRED**.

## Controlled record schemas

The entry wraps an existing `adapter-local-v1` encoded Match Record. Its local `captureIntentId` mirrors the sporting payload field and retains a retry identity for temporal facts, which have no intent field in the Domain payload. The record carries its original ID, match ID, record kind, schema version, UTC timestamp, origin device and sequence, authority scope/principal/active device/generation, relationships, and integrity evidence references. Timestamps are metadata. Controlled fixtures use a null temporal context and do not establish clock evidence. The fixture reader restricts the stream to period 1 and match-phase sporting events.

| Semantic type | Existing payload encoding and required facts |
| --- | --- |
| `MATCH_STARTED` | `temporalFact`, `v1-temporal-transition`, sequence 1. |
| `PERIOD_STARTED` | `temporalFact`, `v1-temporal-transition`, sequence 2, `periodIndex: 1` and a causal dependency on the match start. |
| `GOAL` | `humanDetermination`, `v1-goal`, canonical `scoringTeamId` and capture intent. HOME/AWAY are display roles. |
| `YELLOW_CARD` | `humanDetermination`. Yellow v1 carries `participantId`. Yellow v2 carries `yellowSchemaVersion: 2` and the typed `subjectKind` / `subjectId` pair. Both carry `accountingScope` and intent. Optional situation is participant-only. |
| `SEND_OFF` | `humanDetermination`, `v1-send-off`, typed subject, accounting scope and intent. `DIRECT` has no caution roles or causal links. `SECOND_CAUTION` carries both explicit role IDs and exactly their two causal links to earlier Yellow records for the same typed subject and scope. Counting two Yellows never synthesizes a send-off. |
| `SUBSTITUTION` | `humanDetermination`, `v1-substitution`, distinct outgoing and incoming participant IDs bound to the same canonical team, plus intent. Preparation stays in the initiating workflow. This payload asserts completion. |

## Architecture gates and Cursor integration

- **Reason metadata.** None of the current typed disciplinary payloads has a reason field. The smallest backward-compatible proposal is an optional match/record-ID keyed annotation outside Match Record semantics. Architecture must decide whether the annotation belongs in diagnostic capture, an official report/evidence contract, or a versioned Match Record contract. Decide the taxonomy, governing rules version, correction behavior, and whether a reason enters integrity evidence before any official writer or reader changes. This foundation stops at that gate. Send-off pathway and caution scope remain sporting semantics. There is no reason field in the fixture schema.
- **Roster identity.** Production watch provisioning still needs a source of authoritative match-scoped participant and team-official bindings and any required situation/eligibility evidence. The supplied bindings are fixtures. Display numbers, labels, and team sides cannot allocate identity. Run existing Dart discipline and substitution admission before any official adoption.
- **Temporal integration.** MCT-003.3 should resolve by explicit match ID with the existing selected-match resolver. This port and its controlled starts are independent of clock state and unsuitable as operational clock inputs. Agree on temporal evidence and authoritative commit sequencing at the clock integration boundary.
- **D1 and admission.** Before enabling official capture, certify physical-device durability, atomic recovery/frontier and exclusive writer ownership. Require a production commit/read-back path and the existing Domain completeness proof. Keep fixture files out of official admission and replication. Any diagnostic import needs an explicit approved contract.

## Verification

- Watch suite via `npm test` in `apps/forref_watch_zepp`. Coverage includes A45/B35/C30, missing prerequisites, exact replay, conflicting IDs and authorities, cross-match rejection, write and read-back failures, journal and witness short writes, mutation and prefix truncation, legacy isolation, and a fresh Node process using the same files.
- The shared fixture is decoded and re-encoded by Dart persistence. The Dart projector checks the complete prefixes (0–0, 1–0, 1–1), scope/sequence/dependency failures, absent proof, and an authority conflict. Dart also resolves the explicit participant second-caution and team-official direct send-offs. The watch requires both start facts. The general Dart score proof intentionally accepts a broader history.
- Results for this draft. Watch suite passed 331 tests, including 14 controlled-memory tests. With Dart 3.13.2 in an isolated copy of the two Dart workspace packages, analysis passed and all 403 Match Core and 121 persistence tests passed (including the three parity tests).
- `./tool/verify_cloud.sh` was run from the repository root. Full-workspace bootstrap and phone verification are blocked because the cloud proxy returns HTTP 403 for the pinned Flutter 3.47.2 engine artifacts on `storage.googleapis.com`. Rerun the canonical command with the pinned Flutter SDK and complete engine cache available.
