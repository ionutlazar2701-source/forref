# Train and Officiate screen loading

Both apps can open local activities while the peer is offline. The following optimizations affect presentation. A preview never establishes the right to start, edit, record, acknowledge or delete anything.

## Watch

| Operation | First visible data | Work required before an action |
| --- | --- | --- |
| Officiate list | Last known labels, or a loading screen and the first four indexed received matches | Check the selected document in its own scope. Legacy assignments retain their existing selection and admission checks. |
| Received match | The source and destination use the same Loading match panel. An unchanged pre-game selection can show controls on the first detail render. Other selections keep the panel through replay. | Read installation, receipt, document and ordered journal. A yielded replay checks the current file names, identity, document and receipt again before publication. Each write and export still validates the full journal synchronously. |
| Events and archive | The current visit supplies the verified display state. Hiding the page retires it. | Transfer and cleanup retain their independent receipt and chain checks. |
| Train list | Local summaries. Lists over eight rows recycle a bounded set of cells in a native scrolling viewport. | The plan preview reads the selected plan first. Commands wait for the full execution inventory. Start also rechecks the selected revision, active sessions, timing and persistence. |
| Live training and results | The initial validated execution feeds the first tick. Duplicate show callbacks reuse the active refresh. | Time is projected on each tick. A checkpoint skips a track write only if a fresh read matches every serialized byte, including breaks. Execution and timing evidence are still persisted. Submission and removal recheck the selected result. |
| Sync | The page shows the current phase and checks for cancellation between groups. | A directory inventory skips replay for unstarted matches. Every journal candidate still passes full validation. Each message and acknowledgement keeps its normal identity and durability checks. |

Watch 1.0.136 uses Figma 118:155 on Home, both lists, the workout preview and results, and match entry. It renders localized Inter SemiBold 32 text and three exported 70 × 14 pulse phases at 480 ms intervals. The watch switches frames without interpolating opacity. The rectangular surface and the shared background start below the 64 px native status bar. W06 Settings uses 33/18 px menu copy and 29 px nested options, with measured wrapping. The source requests a 32 ms yield for a visible frame. Data readiness controls dismissal. Version 1.0.137 keeps the same Loading panel on Home until all Train summaries are ready. When a row is tapped, the list keeps its title and replaces only its body with Loading. The selected plan and execution inventory or a finished result summary are prepared before navigation. The destination consumes the data once for that visit and selection. Live timing and sensor reads remain on the live page. Returning to the list reads fresh summaries before showing any rows. It ignores repeated taps and cancels pending navigation on hide or destruction. The destination keeps its existing validation and can show controls immediately once ready. The timer is simulated in Node, so its delay is excluded from benchmark durations.

The display reader yields after eight units or the first unit that takes the group over eight milliseconds. A single platform read or hash can exceed the budget. If the native timer is unavailable the page uses setTimeout. Only failure of both schedulers falls back to synchronous execution. Page tickets suppress late callbacks. The document memo compares exact stored envelopes and both IDs. It retains up to three entries with 24,000 total envelope characters and 20,000 per entry. These limits exclude parsed objects. The live training memo lasts one visit and requires an identical read of at most 16,000 characters.

### Received match loading on Bip 6 in 1.0.160

A 1.0.159 device trace recorded an out-of-memory error during evaluation of
the match page, before any detail-page initialization was logged. This can
affect both new and completed matches. The trace also shows a toPrimitive
error in app.js. Its cause is still unconfirmed.

The direct replacement described below now uses two router replacements.
The list hands a match ID to a small loading page. That page paints the same
localized panel, waits one frame (32 ms requested), then opens the detail.
This gives Zepp a chance to release the list before loading the larger page.
Back at the match root takes the reverse path. Back during the handoff or
invalid input returns to the list. Neither route adds a back-stack entry.

The list drops its rows on replacement. Only the selected preview and at most
one cached document envelope of up to 4,096 characters survive the handoff.
Larger rosters remain on disk and are read again. This cache budget does not
limit admissible document sizes. The usual installation, document, receipt
and journal checks still precede any action. Train completion and transfer
rules are unchanged.

Each route now imports only the translation tables it needs. Zeus CLI 1.10.3
produced these uncompressed Bip 6 page bytecode sizes in bytes. They measure
packaged code, not device RAM.

| Route | 1.0.159 | 1.0.160 |
| --- | ---: | ---: |
| Home | 78,849 | 34,932 |
| Match List | 164,068 | 120,320 |
| Loading handoff | — | 11,479 |
| Match detail | 240,192 | 213,622 |

On an actual Bip 6, open a received new fixture and a finished fixture
awaiting transfer, return to the list and repeat without restarting.
Check the teams and result against the original records. The expected
FORREF_OPEN log sequence is `load-detail`, `detail-init`, `detail-ready`.
An unverifiable selection must remain blocked (`detail-blocked`).
These markers contain no match or player identifiers.

### Watch match entry and training completion in 1.0.159

A received match tap retires the list reader immediately. The next UI turn
releases the native viewport after the button callback has returned. The
loading panel gets one frame before the match route replaces the list route.
On a committed handoff, the list freezes its last loading frame on hide.
Back from the root of that match reconstructs the list. Direct entries keep
their original caller. Hiding the list cancels either pending timer. Reader
and paint failures invalidate partial actions and allow a fresh verified read.

On automatic completion the watch flushes the track and signal files before
saving the terminal execution with its metrics. It releases the live buffers
before opening the result screen. A pending result uses the recorded end reason
and delivery state. If the first read fails, the page retries once after a
frame and ignores callbacks from a hidden visit. Confirmed results also
require exact on-disk digests.
Neither the route nor its button callbacks retain a parsed trajectory.
Transfer and deletion validate the full recording independently.

**LOCAL GATE REQUIRED**. On a Bip 6 open a newly received match and a finished
match awaiting sync while offline. Check KICK-OFF, SYNC MATCH, Back to the
list, a second open and the unchanged score and events. Run a timed workout
through its automatic end with pulse and GPS, then try the result screen
and Home Sync with distinct sessions. Check the phone history after restart.

### Watch match entry and period confirmation in 1.0.153

When opening a received match, release the native list viewport and the other
roster memos before routing. The selected memo still requires an exact local
envelope read. Returning rebuilds the list from its index. The watch app
provides the associated warm-up reader and sync callback so Zepp need not
bundle the Train store in the match page. A missing callback cannot confirm
delivery. There is no change to the recording or synchronization formats.

If Zepp rejects the loading container, show a static localized loading label.
If painting the selected state fails, retire the partial controls and offer
Retry and Back. Retry keeps the original selection binding and rereads the
journal. An invalid document or stale list row still cannot enable play.

FWATCH page 08, component 210:328, covers the end of either half in regulation
or extra time, the stoppage safety limit and the final Finish operation.
The upper and lower halves are Confirm and Back. Only the pressed text turns
turquoise. Back leaves the pending operation without a journal write.
Closing the last period and finishing the match are still distinct actions.

**LOCAL GATE REQUIRED**. On Bip 6 open a newly transferred fixture, reopen
an active one offline, and consult a finished match. Check cancellation
and a single commit at 45, 90, 105 and 120 minutes and at final Finish.
Compare the native status bar and pressed labels with the reference.
The compiled page size is a regression indicator. No firmware byte limit
or physical-device failure cause is established by the host tests.

### Watch match review in 1.0.149

On FMobile, open Matches → Recorded and select the match. The existing watch replica is read against its exact issuance and verified chain. A valid older return needs no retransmission. Home and the match list show the score and source, without decoding the activity attachment. Match details show the running score at each period end, the event sequence, team and period comparisons, and the watch report. A timed event shows the playing clock and local wall time. The clock excludes paused and suspended time. Extra time starts at 90 and 105 minutes. An emergency finish keeps the events but has no confirmed final duration or final score.

The watch journal is read-only. It does not create official Match Records or change the assignment. When official records exist they retain precedence. The watch journal is still available in the Report tab. Performance counts a match once, keeps watch events separate from verified totals, and uses the observed duration and measurements where available.

During running play FWatch aggregates live heart rate and admitted GPS movements separately from the sporting clock. It checkpoints about every 30 seconds and on transitions. A row holds period, interval index, pulse sample count, sum, minimum, maximum, distance in centimetres, movement milliseconds, and peak cm/s. Intervals are one minute for standard halves. For long custom halves the width is the ceiling of (configured minutes + 30) / 120 in minutes. This bounds the payload to 240 rows. GPS segments are assigned to the interval in which the new fix was accepted. No coordinates or raw pulse series are transmitted. Gaps are not interpolated.

Home Sync and Sync Match first send the journal. If measurements exist, an additional rehearsal.return with empty steps, offset zero, activity and activityHash must be acknowledged by the paired phone for the exact document, chain head and count. The phone validates and stores the optional attachment separately. An identical retry is safe. A conflicting replacement fails. The watch requires confirmation of this attachment and any linked warm-up before local removal is available. Update FMobile before FWatch. Older phones cannot acknowledge an activity attachment.

LOCAL GATE REQUIRED. On Bip 6 record a goal with shirt number, a card, a substitution, a pause and a half-time break. Include unlocked GPS, loss of GPS and screen sleep. Finish offline and retry a disrupted sync. After restarting FMobile check that the same match appears once, filters and chart selections work, and the warm-up is separate from playing time. Verify the watch offers removal only after confirmation.

### Match alerts and assigned warm-ups in 1.0.148

A persisted start, pause, suspension or resumption produces a short strong tap. Closing a period or finishing the match uses a longer cue. At the configured end of playing time, the notification pattern marks the transition to added time without closing the period. For a standard match these boundaries are 45, 90, 105 and 120 minutes. Each running UTC segment supplies the deadline. Pause and suspension cancel it. A resumed segment counts only the playing time left. The active page and the one-shot Zepp alarm share a per-match marker to avoid duplicate signals. The alarm is a reminder only. It never writes the journal, wakes the display or determines elapsed time. Check vibration patterns with the display both active and asleep on Bip 6.

Assign a warm-up on the phone and run Home Sync on the watch. Each sync checks up to 32 verified pre-match IDs per request on the paired link. It downloads only changed plan revisions and stores them by match and installation identities. A matching cached 1.0.147 plan leaves Train after the assigned revision is verified. Other plan revisions and prior standalone recordings stay intact. The phone must also be updated to supply this information.

PRE-MATCH → WARM-UP opens the assigned plan offline. It reuses the Train timer, manual steps, repetitions, sensor recording and recovery controls, then returns to the match. The watch excludes these executions from Train and from standalone result delivery. Without an assignment the standard 15-minute W08 flow remains available. The match timer is independent of both warm-up paths.

Home Sync and SYNC MATCH both send the completed warm-up after the phone accepts the match journal. The phone validates the pinned revision and expanded steps, persists the execution and links it to the same match. The watch checks the echoed request, match, execution and plan digest before cleaning the result and enabling match removal. A mismatched or lost reply leaves the transfer retryable. If a plan changes after recording starts, restore the original assignment on the phone before retrying. No official Match Memory schema changes are involved.

### Officiate on received matches in 1.0.147

The verified match list has no practice badge. A right swipe goes back one screen, including from the event keypad to the selector and from W07 to the list. A left swipe on the card keypad opens team officials. Back never reverses a recorded event or phase change. W10 stores the selected team and W11 starts the first period directly. Changing the team before play appends a new selection and keeps the original. W12 opens on page 1. Swiping right moves toward Controls (page 0) and swiping left moves toward Cautions (page 2). The active warm-up uses the same convention with two pages. Swipe right for Controls and left for its clock. The two main controls are followed by clock pause/resume in the scrollable list. The clock displays continuous elapsed minutes in added time. It uses the configured period length and makes no added-time recommendation. Half-time and final Match Events reuse the verified projection.

Team labels use the available column width even if firmware reports a narrower text measurement. Kit markers follow the visible code. A verified archived match loads the same presentation as a live match. Check three-letter team codes against the list on Bip 6, including after sync and reopening.

The W08 plan is four minutes of easy running, four one-minute work and one-minute recovery pairs, then three minutes of cooldown. It uses its own elapsed-time anchor during this visit. A temporary display hide keeps the anchor. It does not create a Train session or advance match time. W09 writes confirmed pre-kickoff observations separately from disciplinary sanctions.

A verified local journal write for a goal, disciplinary sanction, substitution or pre-match observation triggers one short strong motor cue. Opening, cancelling and replaying an event do not trigger this cue. A failed motor does not change the journal or retry the event.

A 2 × 45 minute assignment offers optional Extra Time after the second whistle, regardless of score. START_EXTRA_TIME opens one more pair of halves after the regulation FULL_TIME entry. The existing UTC clock, controls and journal transitions run again with a 15 minute half limit. The event projection uses periods 3 and 4 and starts at 90:00 and 105:00 respectively. Added time continues until the referee ends the period or the existing 30 minute safety guard applies. The break counts elapsed UTC from the first extra whistle. Match Events can open and close without changing this anchor. At the final decision the referee can finish. Penalty kicks remain disabled. Only FINISH seals a normally ended match for transfer.

The received-document journal and FMobile verifier both support numbered goals, numbered cards, substitution pairs and observations. New goals require a shirt number from 1 to 99. Older goal entries are read in their original form and have no inferred shirt number. The watch retains the original journal until explicit removal with a verified phone copy. Update FMobile with the matching patch before transferring a match with extra time. An older receiver rejects the new action and the watch keeps the unacknowledged journal. The separate official Match Memory writer is unchanged.

LOCAL GATE REQUIRED. On Bip 6 verify the white-to-turquoise press state, event frames, one vibration per recorded event, cancel by dragging out, page gestures, sleep during warm-up and both extra periods, the increasing break timer, stoppage clocks and review after a cold reopen. Disconnect the phone during transfer, then restore the connection and verify the numbered events before testing optional removal.

### Live Training countdown in 1.0.144

During the last 5.5 seconds of a timed phase the live page arms a separate timer for the countdown. On a delayed refresh or wake it recalculates the remaining taps. A normal 3–2–1 is one finite native sequence of three 250 ms pulses, a second apart. If the device rejects a custom sequence, the page or continuous service retries with a finite preset at each remaining second. A pause replaces the sequence with pause feedback. Manual steps have no predicted end.

The continuous service schedules a check five seconds before the first boundary, then validates the current execution and clock before signaling. The page reserves up to eight native boundary alarms first and then up to eight countdown alarms, subject to the device quota. Single-execution alarms can request the remaining sequence if a service timer misses a deadline. Page, service and alarm share a marker for the sequence. A preset records only its own second. These alerts never advance training or turn on the display.

LOCAL GATE REQUIRED. On Bip 6 compare two consecutive 30-second steps with the screen on, then repeat with the screen off and the wrist still. Check three distinct taps before each change and the transition or finish pattern. Pause during the countdown, resume and wake at a boundary to check cancellation and duplicates. Automated tests verify the commands sent to Zepp OS. Physical vibration and firmware behavior require a watch.

### Live Training controls in 1.0.143

1.0.142 deferred navigation and silently returned to Live if Controls failed to render. Both the dot and the swipe could appear unresponsive. Train now prepares Controls in a native [Zepp GROUP](https://docs.zepp.com/docs/reference/device-app-api/newAPI/ui/widget/GROUP/) above Live. Horizontal swipes and the dots switch visibility in place without scheduling a callback, clearing the page or changing the route. The two targets and status bar remain outside the overlay. Only the visible controls can act. Hide invalidates the callbacks and show restores the input handlers. Timekeeping, background cues and recording continue on the same execution.

When grouping or visibility fails, Train draws the selected sheet directly. If a native text button fails, a label and a transparent touch target retain the same action and bounds. These failures are simulated in Node. The underlying device exception has not been captured.

For a running session that begins with a manual block, the persisted record is checked at the most recent block confirmation. A projection before the confirmation cannot advance that block. Open pauses and finished sessions retain their own validation timestamps.

LOCAL GATE REQUIRED. On Bip 6 open Controls by swiping left and by tapping the left dot. Repeat after sleep. Wait through a phase change on Controls, pause, let the screen sleep, wake and resume. Check the right dot, reverse swipe and Stop cancellation. The workout should stay active without a list visit, duplicate vibration or unintended pause.

### Screen-off training cues in 1.0.141

Train requests background service permission on the first timed step. Accept the Zepp OS prompt for continuous coverage. The separate training service survives page destruction, uses one non-periodic system timer at a time and does not request reboot persistence. It checks the stored workout and UTC evidence at five seconds remaining, then targets the last three seconds and the phase boundary. It does not force the display on. The page owns foreground cues. The service never writes an execution, advances a step or stops the Match service.

A second, single-execution service handles nonpersistent native alarms for up to eight upcoming timed transitions, refreshed by the active page. It backs up boundaries only. Manual steps stop prediction. Controls warns if background operation is limited or unavailable. Pause, stop, completion and discard retire the schedule. Resume recalculates deadlines. The services recheck pause, generation, end and timing evidence. A shared last-cue fingerprint suppresses repeat delivery across wake. Missed cues do not queue up.

LOCAL GATE REQUIRED. On Bip 6 accept background access, start a workout with a 60-second warm-up, 30-second effort and 30-second recovery. Let the display go dark. Compare the three countdown taps and phase patterns against an external timer. Repeat with manual pause before the boundary, resume, stop, and wake at the boundary. Check FORREF_TRAIN_ALERT logs for service start, native reserve, cue source and latency. Logs confirm API dispatch only. Verify physical motor feedback, power saving behavior and notification settings on the watch.

Zepp references: [App Service](https://docs.zepp.com/docs/guides/framework/device/app-service/), [System Timer](https://docs.zepp.com/docs/reference/device-app-api/newAPI/timer/createSysTimer/), [Alarm](https://docs.zepp.com/docs/reference/device-app-api/newAPI/alarm/set/), [Vibrator](https://docs.zepp.com/docs/reference/device-app-api/newAPI/sensor/Vibrator/).

### Live Training in 1.0.140

Train uses the Live Match UTC source and elapsed projection. A step chooses a fresh anchor without resetting total active time. A matching, intact checkpoint survives a process change. Real rollback, a reported phone adjustment, missing evidence and gaps over six hours still fail closed. A suspended page refresh is replaced on show. Either horizontal swipe switches between Live and Controls on valid sessions.

FWATCH 168:82 replaces the press overlay with white to turquoise text. The selected dot remains turquoise. FWATCH 181:362 shows heart rate and distance. Red indicates no valid GPS fix and does not erase the distance. Workout lists never load pulse histories.

The watch records valid HeartRate changes via onCurrentChange with polling fallback. Missing hardware callbacks cannot be reconstructed. Changes are flushed at normal checkpoints, hide and transitions. The optional pulseV1 field uses four base36 characters per change, or ! and ten characters for large deltas. Each word encodes 201 times the delta in milliseconds plus bpm minus 30. Time starts at startedAtUtc, includes manual pause gaps and does not add samples during pauses. The 46,000 byte cap holds 11,500 short changes. pulsePartial marks overflow. Older results omit both fields. The phone validates and preserves the series for future charting. The extra file participates in delivery hashes, confirmed cleanup and deliberate unfinished discard.

LOCAL GATE REQUIRED. Compare both swipe directions and timer recovery after screen-off, across a step and a manual pause, on physical Zepp hardware. Check GPS acquisition and loss outdoors, and verify a synchronized phone result before deletion.

### Train touch feedback in 1.0.138

Enabled targets use the FWATCH 150:82 press overlay (18% of #3FC3BE over black). Native buttons control selection. Touch-down changes the appearance only. Release, moving out, scrolling or leaving the page clears the visual state. Disabled actions remain plain text. The existing two-choice stop confirmation retains its original recording semantics.

Set `FORREF_TRAIN_PROOF_DIR` to an existing directory before running `node --test test/training_pages.test.js` to export simulated widget states for both shapes and languages. Check physical touch cancellation, fast scrolling, clipping and colors on the device.

### Confirmed Train cleanup in 1.0.137

After verified delivery and authorization to delete, cleanup removes the matching plan before the execution so a failed removal can be retried using the stored plan identity. A changed revision, a different plan hash or another execution using that revision preserves the plan. Cleanup checks removal of the local timer, execution, track and delivery receipt before retiring its approval marker. A plan alone cannot establish that an older watch version already delivered and deleted a result.

### Unverified training time

The user can choose Stop session, then Discard, on a readable running workout with unavailable timing. Back or Cancel leaves it intact. The confirmation is invalidated on hide. Before removal the page rechecks the timing gate, execution identity, current bytes, associated GPS track and absence of either delivery receipt. Changed or unreadable records are refused. Removal checks the track before removing the execution last, so failures can be retried. The training plan remains. This operation discards the unfinished recording locally without constructing a time, result or Sync receipt. It cannot remove a completed session, replace a pause, or relax the UTC checks. A partial result with unverified stop chronology remains unsupported.

### Received matches and local history

The received-document route uses the isolated rehearsal journal. Its steps cannot be promoted to official Match Records. The separate assignment and controlled Match Memory routes keep their admission and persistence rules.

- Sync seeds an app-scoped memo after exact read-back. Home Sync also writes one checksummed `forref_match_index_v1.<id>.json` row per document. It holds the two installation IDs, match ID, document and assignment digests, team labels and half duration. The existing display file supplies kits and kickoff details. Only real received document names establish list membership. A missing or unreadable index falls back to full verification and lazy repair. The list skips absent receipt files and schedules at most two roster reads after publication. A selection cancels remaining work.
- The router receives the match ID. A one-use preview carries row details and a scheduling hint. A stale selection that disagrees with a verified configuration is refused and its row is refreshed. On a matching selection the page reuses the already checked kit labels. A memo hit can skip a second timer if the installation, absent receipt, exact document and fresh directory listing all check out. An orphan step or evidence of a missing group prevents the empty-journal shortcut.
- Each completed group of eight steps has a derived `forref_rehearsal_v1_segment.<id>.<end>.txt` file. The writer attempts it only after the eighth step's read-back. To save space, the first seven canonical lines share one copy of their common prefix. The eighth **original** contains the predecessor digest binding the whole group. Display requires all original names, reconstructs the lines, checks the chain through this anchor and reads the remaining tail from originals. A missing, torn or mismatched segment falls back to individual steps. A missing anchor or gap blocks opening. These files can be rebuilt from a verified replay at Sync, including for older journals. They are removed during confirmed cleanup before the document.
- The detail reader can reuse one frozen projection for up to 32 KiB of step text. The budget excludes the projection and object overhead. Reuse requires the same match, writer, issuer and document digest plus exact bytes and predecessor for every step in the prefix. The rest goes through the normal reducer. The memo lasts at most as long as that reader.
- A display read does not inspect the seven individual copies inside an intact anchored group. If an individual copy is later damaged in place, the original score can remain visible until full validation. Commit and export always replay **all original files** synchronously and refuse invalid evidence. The index and segments never authorize recording, reporting or removal. A failed derived write cannot undo a verified step. Wire fields, original journal files, receipt semantics and clock rules are unchanged.

The diagnostics distinguish route dispatch (`officiate.route`), page load (`match-rehearsal.init`), an empty-journal shortcut (`match-rehearsal.pregame`), grouped reads (`match-rehearsal.segment`), reused steps (`match-rehearsal.prefix`), kit metadata completion (`match-rehearsal.presentation`) and submitted controls (`match-rehearsal.ready`). Check both first and lower rows with real kits. Node cannot measure Zepp page loading or flash access.

## Mobile

- One SQLite read transaction assembles the configuration list in three ordered reads. Review adds two reads for origins and issued payloads. Single-match details use five queries filtered by ID. Search still spans the full catalog. Match Memory projections, activity receipts and rehearsal replica checks remain independent.
- Known single-match notifications refresh the affected row. Concurrent changes, pairing changes and unknown scopes trigger a full refresh. Inactive primary tabs defer new reads until selected. A screen with pending requests publishes its latest read. No synchronization messages are coalesced.
- Train, Home, Performance and account views share a display index scoped to a storage instance. A write attempt invalidates the appropriate version, including on failure. Rebinding after resume and explicit diagnostics invalidate the display data. Pending history reads for superseded versions are discarded. Transfer, editing, import and durable read-back continue to read storage directly.
- The existing JSON history is still a single file. At 128 KiB and above a Dart isolate reads, decodes, validates, sorts and indexes it. A loaded index retains the decoded executions, including GPS arrays. Block and movement calculations are lazy. Movement searches ordered fixes within each segment and excludes edges across gaps and interval boundaries. The aggregate file is still rewritten and verified on import.
- List work still scales with the number of records and the size of their evidence. This change introduces no database migration, new authority, clock policy, synchronization protocol or official match return.

## Verification

Run `./tool/verify_cloud.sh` from the repository root, `flutter test --no-pub tool/exchange_smoke_test.dart` in `apps/referee_phone`, and `npm test` plus `node test/benchmark_screen_open.mjs` in `apps/forref_watch_zepp`. The Node benchmark drives real page callbacks with simulated routing, timers, storage and widgets. Its first-paint time measures the callback that submits the panel. It cannot measure physical display latency.

**LOCAL GATE REQUIRED** for Android and Bip 6. Enable `globalThis.forrefLoadingTrace = true` only in a local diagnostic watch build. Collect `FORREF_SCREEN` stages from tap through label, page initialization, build, storage and ready or blocked. These wall-clock samples contain no activity identifiers and never drive sport time. Use video to check the first visible frame and the interval before the tap callback.

Collect at least 30 cold and warm opens per scenario. Include a disconnected phone, ongoing Sync, rapid Back and reselection, large rosters, 0/26/100 journal steps, 1/20/60 plans, a live session, and a 1,200-fix track. Measure p50 and p95, longest unresponsive interval, peak memory, battery, sensor restart and recovery after forced termination during a checkpoint. The targets for a new match or simple plan are p95 below 100 ms to visible feedback and below 500 ms to a validated action. Physical acceptance remains open.

## 1.0.150 — FMobile and sleep recording

FMobile uses the Athletic Precision V2 palette, font assets and navigation.
Home prioritizes a known active match, then a timed fixture within the next
24 hours. An unknown kick-off never creates an inferred active match.
Review opens the immutable recording. Personal notes and approval are local
sidecars bound to the fixture and report version. Changes invalidate approval.
PDF preparation is offline and excludes activity and pulse measurements.

The v1 training pull advertises inventory support. After Home Sync the watch
reports the paired installation, increasing sequence, retained match hashes,
plans, independent recording IDs and last observed scores and clocks. It never
publishes an advancing phone timer. Inventory, display settings read-back and
personal approval are independent of sporting evidence and deletion receipts.
An unreadable inventory or mismatch prevents a successful result. Older peers
continue using their normal receipts without claiming a fresh inventory.
Home Sync also reports current transfer counts and separate journal, physical
activity and associated warm-up results. Pending means unconfirmed. Absent
means there was nothing to send during this exchange. This optional summary
is omitted if it would exceed the packet budget. It never grants deletion.

Live Train loads the original plan by revision and the recorded HR changes by
elapsed wall time. While the page is hidden the existing phase alert service
subscribes to GNSS changes. It saves bounded minute blocks tied to this
execution and pause generation. The page consumes them before the finish
projection and checks the same distance admission rules as foreground fixes.
A pause, rejected spike or interval beyond 15 seconds still breaks the track.
Only interior points are thinned near capacity. A full noncompactable track
still reports truncation. No coordinates are inferred across missing fixes.
The watch needs background service and location permissions. Firmware that
suspends GNSS in a service can still produce gaps. Check with actual hardware.
