# Clock refinement backlog

Deferred observations. An item here is not an authorization to change the clock engine, the UTC-segment window, or lifecycle persistence.

## CR-001 — First paint after reopening the clock surface

Recorded from the founder hardware report on FORREF 1.0.40, lifecycle baseline `941f590abe24d11dc29e4cd3c115edb9e8d9b8fc`.

On the Bip 6, reopening the clock surface can show an older elapsed value for a short interval, and then show the current elapsed time.

Mechanism on that revision. `resumeDeviceLifecycle` opens the saved lifecycle record and `viewOf` calls `present` with `lastUtc` when the caller does not pass a current observation. Display samples of a UTC-segment session do not update `lastUtc`, so the stored observation is the last command. `page/gt/match-live` paints that view immediately, then the one-second interval calls `sampleDeviceClock` with `deviceNow()` and replaces the digits. The first face is a previous observation. It is not a new session and it is not `00:00`.

Status. Deferred. MCT-004B.2 does not change this path. A later refinement has to sample the current observation before the first verified paint, keep the existing continuity checks, and keep a display sample from writing the session.
