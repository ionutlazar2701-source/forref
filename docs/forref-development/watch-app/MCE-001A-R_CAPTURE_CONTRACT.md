# MCE-001A-R · Cursor capture contract v1

Target [PR #103](https://github.com/ionutlazar2701-source/forref/pull/103). Baseline `dc8eb632de9a3707c2e92c29cbefdf5a50ae1567`. This interface applies to controlled fixture capture. The existing [MCE-001A architecture review](MCE-001A_ARCHITECTURE_REVIEW.md) continues to describe the underlying record and projection contracts.

| Capability | Status |
| --- | --- |
| AR-22 application capture, identities, serialization and recovery | **IMPLEMENTED**, controlled |
| AR-23 typed outcomes, witnessed submission and receipt frontier, exact witness completion | **IMPLEMENTED**, controlled |
| PD-01 / AR-24 reason state, versioned fixture catalogue, immutable annotation | **IMPLEMENTED**, controlled |
| PD-02 / AR-25 observations, reason state, controlled reconciliation link | **IMPLEMENTED**, controlled |
| AR-26 standing cautions, explicit send-offs, restartable second-caution workflow | **IMPLEMENTED**, controlled |
| Production annotation and independent durable frontier | **PROPOSED** for Architecture Review |
| Official reconciliation, roster identity transfer, Zepp D1 and operational capture | **BLOCKED** pending approved contracts and device evidence |

## Application API

Import `openControlledWatchCapture(options)` from `apps/forref_watch_zepp/utils/controlled_watch_capture.js`. Its version is `forref.controlled-watch-capture.v1`.

Host setup supplies `controlled: true`, `exclusiveWriter: true`, explicit `matchId`, the existing selected-match resolver dependencies, a synchronous Zepp-compatible filesystem, fixture subject bindings, `catalogue`, `allocateIntentId()`, and `fixtureRecordedAt()`. The resolver checks canonical configuration on each operation. The host allocator must return a fresh opaque ID for each new draft. The fixture clock callback returns a UTC record metadata string. No callback supplies temporal authority. The host attests that one runtime owns the fixture namespace. Mutating calls are synchronous and a second in-process writer for that match is refused. Cross-runtime ownership is a host precondition and remains a physical gate.

The Cursor application uses the following methods. The host owns the constructor dependencies and all file access.

| Method | Contract |
| --- | --- |
| `createDraft(command)` | Returns a match-bound draft with one capture intent ID, or `Refused`. An unsubmitted draft only exists in the caller. Discarding it leaves no work to recover. Keep the same draft for repeated taps or an uncertain result. |
| `submit(draft)` | Persists the submitted intent with the exact allocated record ID, sequence, command, authority, selected reason and integrity evidence before writing the sporting journal. The stable record ID is derived from match, writer and intent. The origin sequence comes from the independently receipted prefix. |
| `submission(captureIntentId)` | Read-only. Returns `ValidReplay` for a verified prior submission, `OutcomeUnknown` for unresolved history, or `Refused` when the verified ledger has no such submission. |
| `recover()` | Resumes the single witnessed submission with its persisted bytes. Call explicitly after restart when the view exposes a pending submission. Read never commits a draft. |
| `read()` | Returns match ID, canonical team IDs, verified score, disciplinary view, observations, reason states, confirmed capture summaries and pending submission. `recovery` is `ready`, `outcome-unknown` or `closed`. No raw Match Records are required by the consumer. |
| `resolveSubject({ kind, id })` | `bound` with canonical team ID, `unresolved` or `ambiguous`. Only explicit match-scoped participant or team-official fixture bindings qualify. A shirt number or label is observation data. |
| `observe(draft)` | Writes a local unresolved observation with its own observation ID and capture intent ID. Replay the same draft to query the exact prior outcome. |
| `reconcile(observationId, draft)` | Explicitly submits a valid resolved command linked to the observation. The link persists before the sporting write. A completed link replays with the original draft and refuses a new draft for that observation. |
| `annotate(recordId, reason)` | Adds a reason to a verified sanction in this match. The same value replays. A different value conflicts and preserves the existing annotation. |

### Sporting command inputs

Objects below are closed shapes. IDs come from selected-match or subject resolution. Drafts carry stable match and intent identity separately.

| Type | Additional fields |
| --- | --- |
| `MATCH_STARTED`, `PERIOD_STARTED` | None. These are controlled prerequisite fixtures. The boundary creates the first-period causal link. |
| `GOAL` | `teamId` using the canonical team ID. |
| `YELLOW_CARD` | `subject: { kind, id }`, `reason: null\|{ code, catalogueVersion }`. |
| `SEND_OFF` | Same subject and reason fields, `pathway: "DIRECT"\|"SECOND_CAUTION"`. Second-caution commands also supply `firstCautionRecordId` and `secondCautionRecordId` from the current workflow. |
| `SUBSTITUTION` | `teamId`, `outgoingId`, `incomingId`. Submission asserts completion. A prepared substitution can remain an observation. |

### Typed operation results

- `Confirmed` means the controlled write and its applicable witnesses and receipt were read back.
- `ValidReplay` means the exact operation was previously verified. Replaying a verified sanction or observation creates no additional sporting record.
- `Refused` means the requested operation was rejected. Examples include an unsupported command, conflicting reused intent, absent binding, reason conflict, exhausted capacity and a closed capture gate. A rejected competing submission does not change the verified branch's score or discipline.
- `OutcomeUnknown` means the operation or relevant history cannot be proven from the available bytes. Hold the original intent and consult `read()`, `submission(id)` or `recover()`. Treat a write attempt with uncertain acknowledgement as possible persistence. Never allocate a replacement intent to retry it.
- Mutation results carry the match ID and a reason string. Applicable results also carry record ID, observation ID or capture intent ID. All carry `captureStorageCertified: false` and `authoritativeCaptureAdmitted: false`.

### Score and discipline

A verified match start and first period start yield `KnownScore` at 0–0. The confirmed journal deterministically supplies `goalsByTeam`. A pending possible sporting write withholds the score until the receipt can be proven. A damaged history returns `ScoreUnavailable` or `ScoreConflicted` with no numeric value.

The disciplinary view uses the append-only MATCH subset of Dart caution awareness. Rows identify each typed subject, standing caution count and record IDs, first and second IDs, active caution surface and pending send-off workflow. The explicit send-off list includes pathway and caution role IDs. Two confirmed cautions expose a pending workflow across restart. Confirming it requires a separate event and the exact standing role IDs. An explicit send-off closes that subject's pending workflow. The controlled adapter keeps correction, shootout and supersession outside its supported vocabulary.

Discipline reports `known`, `unavailable` or `conflicted`. An unresolved observation makes discipline unavailable, even if verified standing rows are still available as partial evidence. The view withholds send-off confirmation prompts in that state. It carries observations separately and never synthesizes disciplinary identity, standing sanctions or time from them.

### Reasons and observations

The fixture catalogue has a stable `version` and `entries: [{ code, sanction, subjectKinds }]`. Each code is unique within a catalogue, constrained to `YELLOW_CARD` or `SEND_OFF` and one or both typed subject kinds. Cursor supplies the agreed catalogue to the controlled host. The fixture versions, labels and code set are provisional. The scope pins the supplied catalogue and binding evidence across restart.

A sanction can commit with reason state `pending`. A selected reason is part of the persisted submission before any sporting write. It appears as `selected` on a pending submission and `recorded` after the sanction receipt. A later annotation is witnessed separately under the original match and record IDs. It leaves the sanction bytes and sporting result intact.

Observation drafts have `type`, canonical `teamId`, `subjectKind`, `labels`, `temporalEvidence: { trust, refs }` and `reason` (nullable). Sanctions use `labels: { subject }`. A send-off adds `pathway: "DIRECT"\|"SECOND_CAUTION"\|"unresolved"`. Substitution uses `labels: { outgoing, incoming }`, `subjectKind: "PARTICIPANT"`, and `completion: "prepared"\|"completed"\|"unresolved"`. Labels may contain shirt numbers or descriptive text. Temporal trust is `unavailable` with no references or `unverified` with evidence references. The controlled boundary has no trusted temporal source. Observation data carries no official timestamp.

A later reconciliation command must match the observation's type and team and, for discipline, its typed subject category and any specified pathway. The operator supplies identity through the fixture binding contract. A compatible observed reason follows the link. A disagreeing selected reason is refused. The local relationship carries observation ID and record ID with state `unresolved`, `pending` or `reconciled`. It stays outside the Match Record codec. Official observation/reconciliation meaning requires separate Domain review.

## Recovery and frontier

The application namespace `forref_watch_controlled_capture_v1.<matchId>` contains four files. The sporting `.journal` and `.witness` reuse the accepted codec and discipline. The independent append-only `.ledger` and `.frontier` hold scope-bound submission, observation, annotation and receipt evidence. A valid-prefix rollback of the sporting pair is detectable against later receipts. A valid-prefix rollback of the ledger alone is detectable against its frontier. Every mutation checks readable, ordered, checksum-valid evidence before publication.

| Interruption | Controlled recovery |
| --- | --- |
| Before any bytes are written | A definitive input or capacity refusal leaves existing bytes intact. An I/O error begins as `OutcomeUnknown`. A subsequent complete read can prove the original frontier. Retry with the original draft or resume its already-witnessed intent. |
| Partial sporting journal write | Quarantine as unknown. Keep all bytes and withhold score. |
| Exact complete journal frame with missing witness | Compare the journal to the independently receipted prefix plus the persisted submitted frame, and the witness to the exact prior prefix. Under the exclusive writer gate, append the missing witness and verify the whole history before writing a receipt. |
| Partial sporting witness write | Quarantine as unknown. A partial witness cannot satisfy the exact prior-prefix condition. |
| Both sporting files complete, receipt missing | Replay the verified frame and append the receipt. Score is withheld until the receipt is proven. |
| Receipt persisted, acknowledgement lost | Reopen and verify the receipt and matching sporting history. `submission(id)` or resubmission returns `ValidReplay`. |
| Application ledger or frontier disagrees | Fail closed with unknown. Preserve bytes, including any selected reason or observation link. This experiment provides no repair path for a torn application frontier. |
| Repeated or unrelated submission while unresolved | Resume only the identical persisted intent. Refuse changes to that intent. Another valid intent waits for the unresolved capture. |

Coordinated rollback of all files to the same valid prefix is indistinguishable from that prefix on this device. The proposed production frontier is an independently durable, installation- and match-bound high-water mark with authority generation, sporting sequence and digest, application ordinal and digest. Qualify atomic or ordered publication across the record store and that frontier, including after process death or power loss. A missing or disagreeing trusted anchor must withhold verified score and commit acknowledgement. No supported Zepp primitive has been established here.

## Proposed production annotation contract for separate review

Use an immutable annotation entry with stable `annotationId`, `matchId`, original `sanctionRecordId`, `reasonCode`, `catalogueVersion`, and provenance for the authorized writer and integrity evidence. Resolve the original immutable sanction before admission and validate type, subject kind and catalogue version. Missing annotation yields a pending reason. The initially admitted value is idempotent on exact replay and a different value conflicts. The original sanction and its sporting sequence and effects remain unchanged. Versioned catalogue ownership, authorized enrichment after transfer, legal correction of an annotation, audit/report export and integrity coverage require Architecture Review. There is no approved official annotation writer or schema change in this draft.

## AR-27 · Hardware acceptance protocol

**LOCAL GATE REQUIRED.** All runs use a fresh controlled installation, isolated match IDs, fixture catalogue and the controlled application namespace. Save the firmware, model, build, storage state, exact fixture seed and raw timing/byte logs with the test result.

1. At sporting history sizes 2, 32, 64, 128 and 255, time 30 append-and-read-back operations per size across fresh seeded runs. Record p50, p95 and max time from submit to outcome, plus restart-to-first-score. Separate write and read durations where telemetry supports it. Proposed targets for review are p95 under 400 ms and max under 1 s for a single capture, and restart-to-projection under 2 s. Report measurements against approved targets.
2. At each size, record the byte size of all four files, free storage before/after, and peak and steady memory where exposed. Include the longest legal frame and the largest catalogue/binding fixture. Record any allocation or watchdog failure. The upper bounds are 256 sporting records at 4,096 bytes per frame, 1,024 application rows at 8,192 bytes per frame, and 65 bytes per witness/frontier line. One application slot is reserved for a pending sporting receipt.
3. Exercise record and application-row exhaustion, oversized frames and low free storage. Record the returned status and compare checksums of the previously verified files. Capacity refusal must leave bytes unchanged and previously verified score recoverable. An actual storage write failure must return uncertainty when evidence is incomplete.
4. Force close or kill the process before submission, after intent read-back, after the journal write, after the witness write and after the receipt but before acknowledgement. Inject short writes into both sporting files and into the application frontier. Reopen using the same scope and intent. Compare stable IDs, sequence, reason, observation link and projection against the recovery table.
5. For power-loss testing, repeat interrupted captures on supported firmware using a controlled cut at each writer transition. Test clean and nearly full media. Confirm there is never a successful acknowledgement for a missing record, a duplicate from replay or a trusted numeral derived from partial history. Exercise rollback of the sporting pair while the receipt frontier survives. Measure the behavior of any proposed independent anchor before claiming protection from coordinated rollback.

## Verification

Run the executable integration fixtures with `cd apps/forref_watch_zepp && npm test`. The deterministic fixture entry point is [controlled_capture_fixture.js](../../../apps/forref_watch_zepp/test/fixtures/controlled_capture_fixture.js). The shared Dart parity suite checks the accepted codec, score proof, typed subjects and standing cautions before and after explicit send-off confirmation.

For full local verification, install pinned Flutter 3.47.2 with Dart 3.13.2, populate its engine cache (including Linux test artifacts), put both executables on PATH and run `./tool/verify_cloud.sh` from the repository root. The cloud proxy returned HTTP 403 for `https://storage.googleapis.com/flutter_infra_release/flutter/a804b261645ef8c13eb3d5c44a5c2fb0340c5539/engine_stamp.json`. This blocks full workspace bootstrap and phone verification. Run the two Dart analyzers and suites with the full Flutter workspace resolved or in an isolated Dart-only workspace copy.

Results for this draft. The watch suite passed 349 tests, including the 18 application capture tests. With Dart 3.13.2 in an isolated two-package workspace, both analyzers passed and all 403 Match Core and 122 persistence tests passed. The canonical full-workspace command ran and exited 1 at the Flutter prerequisite above.
