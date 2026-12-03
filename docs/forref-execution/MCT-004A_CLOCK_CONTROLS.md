# MCT-004A clock controls

Controlled continuation of the PR #106 lifecycle. Official match, period, and terminal records stay unadmitted.

## Controls

`performLifecycleCommand` sends PAUSE, RESUME, END_FIRST_HALF, START_SECOND_HALF, FULL_TIME, SUSPEND_GAME, RESUME_GAME, ABANDON_GAME, and CONTINUE_FROM_LAST through `applyIntent`. The engine decides which of those the current phase accepts. END_FIRST_HALF, FULL_TIME, SUSPEND_GAME, and ABANDON_GAME require a second confirmation before the engine runs. Every command resolves `WATCH_ACTIVATED` admission again.

The first-half kickoff team cannot change after kickoff. Warm-up cannot start once the match clock has left READY. A warm-up that is still running is stopped, and its elapsed time is kept, before START GAME.

## Clock

New sessions use the CLOCK-004 `utc_segment` engine inside the lifecycle file. They do not use the diagnostic segment files. Elapsed time is the persisted anchor plus the observation, so a screen-off, a sleep, or a process restart keeps the same anchor when the observation is inside the segment window and not backward. That time is UTC_ASSUMED. A missing observation, a backward clock, or a gap beyond the segment window becomes TIME_UNVERIFIED and is written before the UI may treat it as current. CONTINUE_FROM_LAST is the only transition offered from that state. The previous verified digits are not kept on screen as current time, and the session is not replaced with a new READY clock.

Display samples of a UTC-segment session do not write. Sampler sessions already on disk still persist a tick, because their command window is 2500 ms. Command transitions write and read back before a success is returned. FULL_TIME and ABANDON_GAME clear the owner file only after that read-back. The lifecycle file and the activation marker stay.

## Display

The live page keeps phase and the clock face as the primary lines and opens Match Controls beside them. Added time uses the engine face, so a 35-minute half moves from `35:00` to `35 + 00:01`. A digit change updates the existing text widget. The page is rebuilt when the phase, the added-time flag, or the match names change. No score is painted.
