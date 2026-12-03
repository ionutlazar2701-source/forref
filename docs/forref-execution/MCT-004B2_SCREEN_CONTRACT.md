# MCT-004B.2 · Screen-to-contract mapping

Phase A preparation on lifecycle baseline PR #108 at `941f590abe24d11dc29e4cd3c115edb9e8d9b8fc`.

Phase B is closed. A search of open pull requests and `origin` branches on 3 Dec 2026 found no MCT-004B.1 revision, pull request, or integration document. This file does not define a persistence schema, a fixture match id, a score counter, or a substitute start port. Implementation waits for the accepted Codex revision and binds that revision's exports exactly.

Version 1.0.41 is unused in `apps/forref_watch_zepp/app.json` history and is not stamped here.

## Sources reviewed

| Source | Revision | What it supplies |
| --- | --- | --- |
| Live surface | PR #108 `941f590` | `page/gt/match-live` paints phase and time first, then the canonical home and away names as text, then `NOT AN OFFICIAL START`, then Match Controls. `layoutLive` mode A places the names in the home and away rectangles. Those rectangles are not buttons. |
| Event capture | PR #104 `ed7f45b` on `cursor/mce-001c-capture-test-4ae8` | `openControlledWatchCapture` returns `createDraft`, `submit`, `read`, `recover`, `submission`, `observe`, `reconcile`, `annotate`, `resolveSubject`. Goal confirm is `createDraft({ type: "GOAL", teamId })` once, then `submit` of that same draft. `read().score` is the projection. `Confirmed` and `ValidReplay` refresh from `read()`. `OutcomeUnknown` keeps the draft. Numeric totals are withheld unless `score.kind` is `KnownScore`. |
| Controlled start | PR #107 `461d6b2` on `codex/mct-003-8a` | `openControlledWatchStart` returns `read`, `commitKickOff(declaration)`, and `recover`. A non-null `attachment` exists only for `VerifiedStart` or `ValidReplay`. `score` is exposed only on a verified two-receipt frontier. The result keeps `captureStorageCertified`, `authoritativeCaptureAdmitted`, and `officialFirstHalfAuthorized` false. |
| UX map already written for the capture fixture | `docs/forref-execution/MCE-001B_WATCH_EVENT_CAPTURE_UX.md` on PR #104 | TEAM → GOAL → CONFIRM. Yellow, red, and substitution are separate paths and stay off the integrated route. |

## Screen binding

The "accepted port" column names the existing function the future MCT-004B.1 revision has to expose, or replace with a named equivalent. Until that revision is accepted, the live route keeps the current cell.

| Screen element | Current behavior on PR #108 | Accepted port, after MCT-004B.1 | Holds until acceptance |
| --- | --- | --- | --- |
| Phase and time | Primary lines. A digit-only change calls `setWidgetText`. | The lifecycle clock projection, sampled after a verified start attachment and a separate continuity check. | CR-001. The preview clock is not redesigned here. |
| Match identity | `view.matchId` is in the lifecycle record. The glass shows `homeName` and `awayName`. | The same canonical names from the opened activated match. An abbreviation is used only when that string is already on the verified provision. | No abbreviation table is added in this preparation. |
| Score | No numeric score is painted. | `read().score` after the start frontier verifies. `KnownScore` supplies the totals, including the initial 0–0 that the port itself returns. `ScoreConflicted` and every withheld kind paint the port's unavailable or conflict state. | No mutable counter. A previous total is not left on screen when the port withholds numerals. |
| Home and away surfaces | Text in the `layoutLive` home and away rectangles. | Those rectangles become the team entry. The tap calls `createDraft` with `{ type: "GOAL", teamId }` for that canonical team. The next screen is GOAL, then CONFIRM, and CONFIRM calls `submit` with the original draft. | Yellow, red, and substitution writers stay unwired on this route. |
| Duplicate tap | Lifecycle commands already reject a stale page, phase, sequence, or match. | A second CONFIRM resubmits the same draft and must surface `ValidReplay` from `read()`. A callback whose match id differs from the opened lifecycle match is dropped before `submit`. | The page retains the draft object across `OutcomeUnknown` and `recover()`. |
| Match Controls | Secondary route. The engine's `actionsFor` list, with confirmation on end-half, full time, suspend, and abandon. | Unchanged lifecycle commands. | |
| START GAME | `startControlledPreview`. One kickoff intent. The banner stays `NOT AN OFFICIAL START`. | `commitKickOff` with one declaration sample. The clock is attached only after `VerifiedStart` or `ValidReplay` returns an attachment and the temporal projection accepts that anchor. | A 1.0.39 or 1.0.40 lifecycle file is not promoted into a start. The preview designation remains until official admission is authorized. |
| Hub, warm-up, coin toss, half-time, full time, abandon | Preserved on the lifecycle route. | Preserved. Terminal owner release still follows the audited lifecycle read-back. | No sporting writer is added to those pages. |

## What stays outside the integrated route

- `page/gt/event`, `page/gt/live`, and the local goal candidate. That path is a local test presentation. Its copy says the result is not a Match Record, and its log keeps a local `knownScore=0`. The integrated route reads the capture port projection.
- The capture port's temporal field. On PR #104 the controlled boundary has no trusted temporal source. A goal command does not take the lifecycle clock as an official timestamp.
- `captureStorageCertified: false` and `authoritativeCaptureAdmitted: false` on the capture read, and the same closed official flags on the start result.
- The start fixture's coordinated all-file rollback, recorded in `MCT-003.8A_CONTROLLED_START.md` as a production blocker. Phase B uses a separately designated controlled test match and isolated sporting storage named by the accepted contract.
- The lifecycle checkpoint as a start receipt. PR #107's review of the earlier lifecycle tree treats that checkpoint as disposable display state.
- AR-32 through AR-36. They remain on hold from the prior capture order. This mapping does not define them.

## Phase B entry

1. MCT-004B.1 has an accepted Architecture Review revision in this repository.
2. The implementation imports that revision, on a branch based on PR #108.
3. START GAME calls that revision's controlled start, and the clock attaches only after the verified attachment and compatible temporal evidence.
4. The designated test match is isolated from the A45, B35, and C30 lifecycle files and from any promoted 1.0.39 or 1.0.40 preview.
5. Goal capture is TEAM → GOAL → CONFIRM through `createDraft` and `submit` of one draft, and the glass refreshes from `read()`.
6. A uniquely versioned Bip 6 preview follows that integration. 1.0.41 is the proposed code if it is still unused at stamp time.
