# MCT-004B.2 · Screen-to-contract mapping

Phase B entry correction is stamped `live-043` / 1.0.43. The functional commit is `1a13ec11c84da44f3fb799afb1455cf72462075e`. The previous preview was `live-042` / 1.0.42 at `b04963bc1432af0891ecca3eefe89806c097962e`. It integrates PR #111 `3f267edd8b65cdf85e21c084f2a13555abe75dfe` into the lifecycle branch. The merge parents are PR #110 `8a0bcc0e553bb5a8f4e8f58da50f18c0de9967be` and that Codex revision. The lifecycle baseline remains PR #108 `941f590abe24d11dc29e4cd3c115edb9e8d9b8fc`.

The designated score writer is `openControlledUtcScoreMatch()` at `forref.controlled-utc-score.v1`. The application host is `utils/controlled_match_host.js`. The monotonic port `openControlledWatchMatch()` remains in `utils/controlled_watch_capture.js` and is not the host writer. The host does not call `openControlledWatchCapture` or `openControlledWatchStart`.

## Application methods

| Method | Use |
| --- | --- |
| `read()` | Identity, start, `pendingEvent`, and `score`. The glass copies `score` only. |
| `commitKickOff(declaration)` | The original START GAME declaration. A later call with the same declaration is a replay. |
| `recoverStart()` | An interrupted start. It does not submit a goal. |
| `createGoalDraft(teamId)` | One draft for the selected canonical team. Allocation writes no Match Record. |
| `submitGoal(draft)` | Confirmation of that same draft. `ValidReplay` leaves the score unchanged. |
| `recoverEvent()` | The pending goal after restart. It is not a new goal and does not start the match. |

`read().score` is `KnownScore` only after a verified two-receipt start with no pending event. `ScoreUnavailable` and `ScoreConflicted` carry no totals. The page does not contain a `0-0` literal.

## Declaration and clock

The score-test declaration is `{ intentId, matchId, contentHash, kind: "START_GAME_DECLARATION_UTC_ONLY", capturedAtUtc }`. The host writes that object and reads it back before `commitKickOff`. A retry uses the retained object. The timestamp is not passed to `startControlledPreview`, and the host does not fabricate `monotonicElapsedMs`.

Zepp exposes UTC wall time. `deviceUtcCapturedAt()` records that stamp. The monotonic probe still returns `available: false` with blocker `zepp-monotonic-absent`. Elapsed time on the score test is `{ status: "unavailable" }`. A match that is not the designated score test can still run the clock preview.

A painted START GAME, team, GOAL, CONFIRM, CANCEL, or RECOVER action keeps the ticket from that paint. Leaving the page drops that callback. It does not resume or bind a new page when the button is pressed. Recovery of a goal uses the painted capture id and team. An `open` draft is not submitted by recovery. A `submitted` draft whose acknowledgement was lost, and whose `pendingEvent` is null, retries the original branded draft. `settled` is written only after the settlement file is read back.

Host score-test states are `designated`, `score-open`, and `terminal`. Verified start records do not infer an official FIRST HALF. `FULL_TIME` and `ABANDON_GAME` on the designated match close the score test and leave the clock phase READY. They stop while an open draft, a submitted draft, or a pending event is unresolved. The same commands on a match that is not designated still go to the clock.

An empty, truncated, corrupt, or unreadable evidence file is not treated as absence and is not replaced. The intent serial advances only after its designation row is read back. A serial below the sporting floor is `allocator-contradiction` and is not reset. A present monotonic journal, or the previous designation file for the same match, is `cross-mode`.

## Screen binding

| Screen element | Binding |
| --- | --- |
| CONTROLLED TEST | Select, on an activated match whose lifecycle phase is READY. Isolated designation `forref_watch_controlled_utc_score_designation_v1.txt`. Sporting bytes use `forref_watch_controlled_utc_score_v1`. |
| START GAME | Designated match: `beginDeviceControlledStart`. Any other match: the existing preview start. |
| Phase and time | On the score test, elapsed time is unavailable and the clock stays READY. On any other match, the lifecycle projection. Digit-only paints still call `setWidgetText`. CR-001 stays deferred. |
| Score | `readDeviceControlledScore`, which formats `read().score`. No score line on a match that is not the designated test. |
| Home and away | On the designated match, the rectangles open `page/gt/goal`. The path is GOAL, then CONFIRM, for one draft. |
| Yellow, red, substitution | One unavailable label. No writer. |
| Match Controls | On the designated match, confirmed `FULL_TIME` or `ABANDON_GAME` closes the score test. On any other match, the existing clock commands. Unresolved drafts and pending events block closure. |
| Banner | `NOT AN OFFICIAL MATCH` and `ELAPSED UNAVAILABLE` on the score test. |

Goal capture does not start or pause the clock. The host re-reads the selected match and requires score-test state `score-open` before a new goal. Terminal closure refuses a fresh goal. A callback whose page, phase, sequence, or match does not match the open ticket is refused before `submitGoal`.

## Preview package

Zeus CLI `1.10.3`, account `7086278471`, target Amazfit Bip 6, device sources `9765120`, `9765121`, `10158337`. App id `29566`, version `1.0.43`, code `43`, stamp `live-043`. Functional commit `1a13ec11c84da44f3fb799afb1455cf72462075e`. The package is `apps/forref_watch_zepp/dist/29566-FORREF-1.0.43-20261203202548.zab` (773456 bytes, sha256 `fc15899c4c9832e211bd64761e33d8d123da68a045ffa9f7f38b574982d38974`). It is not committed. The device bundles contain `live-043`, that functional commit, `forref.controlled-utc-score.v1`, `START_GAME_DECLARATION_UTC_ONLY`, and the lifecycle refusal tokens (`record-empty`, `record-corrupt`, `record-unreadable`, `owner-without-record`, `record-write-failed`, `record-readback-`, `hub-no-owner`). A refusal on the select screen and hub shows that diagnostic plus `owner=` and `record=`. Empty, unreadable, and contradictory lifecycle files are not overwritten. A readable historical record is accepted before a missing `stat` result can be treated as absence. Zeus printed expiry `2026-12-10 20:25:51` with no zone. The machine clock is UTC, so that is 22:25 Europe/Bucharest on 10 December 2026. The install link is `zpkd1://api-mifit-de2.zepp.com/custom/tools/app-dial/download/EcOuNmeqZbvAhHulJWbBHtlFFFIkohSY`. Scan it from the Zepp app. This package does not certify elapsed time, official Match Record admission, or a physical Bip 6 pass. The affected previous preview is `live-042` / `1.0.42`. Do not uninstall the existing app and do not delete its data files. Install over app id `29566`. Rollback is the previous `1.0.42` package.

## What stays outside this route

- `page/gt/event`, `page/gt/live`, and the local goal candidate.
- PR #104 capture fixtures and their journals. This branch does not modify that PR and does not migrate its history.
- Official Match Record admission. `captureStorageCertified`, `authoritativeCaptureAdmitted`, and `officialFirstHalfAuthorized` stay false.
- Operational elapsed-time certification. Physical installation remains a local hardware gate.
