# MCT-004B.2 · Screen-to-contract mapping

Phase B score test is stamped `live-042` / 1.0.42. The functional commit is `b04963bc1432af0891ecca3eefe89806c097962e`. The previous preview was `live-041` / 1.0.41 at `b17c39f7f5fc76ad25247004a1d2116025e9f2ef`. It integrates PR #111 `3f267edd8b65cdf85e21c084f2a13555abe75dfe` into the lifecycle branch. The merge parents are PR #110 `8a0bcc0e553bb5a8f4e8f58da50f18c0de9967be` and that Codex revision. The lifecycle baseline remains PR #108 `941f590abe24d11dc29e4cd3c115edb9e8d9b8fc`.

The sporting writer is `openControlledWatchMatch()` in `apps/forref_watch_zepp/utils/controlled_watch_capture.js`. The application host is `utils/controlled_match_host.js`. It does not call `openControlledWatchCapture` or `openControlledWatchStart`.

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

The declaration is `{ intentId, matchId, contentHash, anchor }` and the anchor is `{ kind: "START_GAME_DECLARATION", capturedAt, continuityDomainId, monotonicElapsedMs }`. The host writes that object and reads it back before `commitKickOff`. A retry uses the retained object.

Zepp exposes UTC wall time and no monotonic elapsed source. `deviceStartSample()` probes `getTime` and the monotonic method names, logs that probe, and still returns `available: false`. The blocker is `zepp-monotonic-absent` when no monotonic method is present, and `monotonic-present-unadopted` when one is present but Architecture Review has not adopted it. The device does not invent a continuity domain or a monotonic value, and it does not call `commitKickOff` in that case. A caller that already holds a real sample passes that sample through the same host function. `temporalTrust: "controlled-declaration-verified"` and `continuity: "unassessed"` stay unproven elapsed time. No new preview is packaged while this blocker remains.

A painted START GAME, team, GOAL, CONFIRM, CANCEL, or RECOVER action keeps the ticket from that paint. Leaving the page drops that callback. It does not resume or bind a new page when the button is pressed. A verified start replay leaves the clock file unchanged after pause, resume, suspension, and later periods. It does not compare the declaration anchor with the current open segment.

A retained declaration or goal draft that cannot be read is `lifecycle-uncertain` and is left in place. `open` has not been submitted: the screen shows that team and capture id, then CONFIRM or CANCEL. CANCEL does not submit. `submitted` is awaiting verification, including a committed goal whose acknowledgement was lost and whose `pendingEvent` is null. Retry uses the same capture id. `settled` is written only after the settlement file is read back. `FULL_TIME` and `ABANDON_GAME` also stop when a submitted draft has no known result.

The designated score test uses `openControlledUtcScoreMatch()` at `forref.controlled-utc-score.v1`. START GAME retains one `START_GAME_DECLARATION_UTC_ONLY` and does not pass that timestamp to `startControlledPreview`. The live surface reads `read().score` and shows elapsed time as unavailable, with NOT AN OFFICIAL MATCH. A match that is not the designated score test can still run the clock preview. The monotonic fixture port is unchanged.

After `VerifiedStart` or `ValidReplay`, the host checks match identity, configuration hash, authority context, both start record ids, and the original anchor. It then attaches the existing lifecycle clock at the declaration `capturedAt`. It does not mint a second kickoff timestamp. A lifecycle file that is already past READY is not promoted.

## Screen binding

| Screen element | Binding |
| --- | --- |
| CONTROLLED TEST | Select, on an activated match whose lifecycle phase is READY. One designation file, stable across restart. Sporting bytes use `forref_watch_controlled_match_memory_v1`. |
| START GAME | Designated match: `beginDeviceControlledStart`. Any other match: the existing preview start. |
| Phase and time | The lifecycle projection. Digit-only paints still call `setWidgetText`. CR-001 stays deferred. |
| Score | `readDeviceControlledScore`, which formats `read().score`. No score line on a match that is not the designated test. |
| Home and away | On the designated match, the rectangles open `page/gt/goal`. The path is GOAL, then CONFIRM, for one draft. |
| Yellow, red, substitution | One unavailable label. No writer. |
| Match Controls | Existing lifecycle commands. `FULL_TIME` and `ABANDON_GAME` return `event-unresolved` while `read().pendingEvent` is set. The pending event is not deleted. |
| Banner | `NOT AN OFFICIAL START`. After attachment, `TIME UNASSESSED` is shown with it. |

Goal capture does not pause the clock. The host re-reads the selected match and the lifecycle phase immediately before a new goal. Half-time, suspension, terminal closure, and an unverified phase refuse a new goal. Clock pause does not. A callback whose page, phase, sequence, or match does not match the open ticket is refused before `submitGoal`.

## What stays outside this route

- `page/gt/event`, `page/gt/live`, and the local goal candidate.
- PR #104 capture fixtures and their journals. This branch does not modify that PR and does not migrate its history.
- Official Match Record admission. `captureStorageCertified`, `authoritativeCaptureAdmitted`, and `officialFirstHalfAuthorized` stay false.
- A monotonic clock on Zepp. Physical D1 and a real continuity domain remain a local hardware gate.
