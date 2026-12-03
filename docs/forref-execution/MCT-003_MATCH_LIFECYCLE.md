# MCT-003 match lifecycle

Controlled watch slice on the PR #101 activation baseline. This is not Match Memory and it does not admit `MATCH_STARTED` or `PERIOD_STARTED`.

## Boundary

`openActivatedLifecycle` reuses `resolveSelectedMatch`. The lifecycle opens only when that result is `WATCH_ACTIVATED`. `WATCH_CONFIG_VERIFIED`, unreadable, and conflicting identities stay outside it. Opening reads the local provision, registry, and installation. It does not send another activation request.

The stored record repeats the canonical identity: match id, configuration hash, authority principal, writer device, generation, both team ids and names, and the configured half duration. It is not a second authority root. One owner file names the operational match. A running clock or a running warm-up is unfinished, and opening a different match leaves that record in place.

## Clock

The preview uses the existing `applyIntent`, `sample`, and `present` rules, with `halfLimitMs` set from the canonical half duration. There is no 45-minute fallback. The legacy diagnostic files (`forref_clock001c_state` and the goal journal) are not read or written. A callback whose match id or in-memory nonce does not match the opened match is ignored. Pre-game open creates a `READY` session and does not kick off. After a process restart the same file is loaded; a damaged or duration-mismatched file stays unread as uncertainty and is not replaced.

Warm-up elapsed lives on the lifecycle record and never changes the match clock.

## Navigation

The hub shows the selected names and the configured `N + N` duration, then warm-up, pre-match incident, and kick-off. The incident page can be opened and states that recording is unavailable. The toss page asks only which canonical team takes the first-half kick-off and stores that team id. `START GAME` runs one controlled kick-off and opens the match-scoped clock preview. That preview keeps time and phase as the primary lines, repeats the same match names, and is labelled as not an official start. It does not paint a score and does not call the legacy sporting writers.
