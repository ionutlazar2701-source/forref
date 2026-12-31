# FORREF Watch Training Correction Order 001

**Status — LOCAL GATE REQUIRED.** This correction is on `codex/mobile-design-complete` in draft PR #124. The implementation and software checks cover the frozen v5 experience. Device render, elapsed time across physical sleep, and haptics still require the local gate.

## Foreground countdown follow-up

The Founder reported a frozen countdown that jumped to the correct remaining time on Pause or Resume. The previous W04 depended on a callback from the legacy app sampler. A Watch page test reproduced the missing refresh when that sampler delivered no callbacks. W04 now uses the same page-owned one-second refresh as [Match Live](../../apps/forref_watch_zepp/page/gt/match-live/index.page.js). Each refresh still projects from the existing Training UTC anchor. Wake projects immediately, and hiding or leaving W04 retires the callback. A rejected native text update rebuilds the visible countdown. The test verifies both 10:00 → 09:59 before touching the Watch and 09:47 → 09:46 after Resume.

## Root causes and corrections

| Finding | Confirmed cause | Correction |
| --- | --- | --- |
| DEF-01 | W04 used the same muted 20 px rectangular / 22 px round caption for the current phase and supporting headings. | The current phase gets its own centered semibold line at 25 / 28 px, about 25% larger. The 83 / 88 px countdown stays dominant. The line uses the packaged Romanian glyphs and fits its font to the available space. Exceptional plan-supplied names that cannot fit at 16 px use native ellipsis. |
| DEF-02 | The repetition and NEXT labels used 27 px and 24 px heights. The shared placement helper requires 28 px, so it returned invalid 40 px boxes for both. In the baseline this reproduces the visible fragments. The existing Training projector supplied the correct stage, repetition and next phase. | Four separate single-line lanes keep repetition, NEXT, next phase and duration inside the display. Data still comes from the same expanded plan and projection. The existing app timer updates countdown and sensor text in place between phase changes. |
| DEF-03 | W03 started a session, then W04 converted a missing page-local timing instance or a gap over 3.5 seconds into a stored Pause. Either path could send a fresh session to Controls with Resume. The physical report did not include a trace identifying which path fired. | START uses Zepp’s shared time adapter and prepares read-back-verified evidence bound to the exact execution before saving it. The saved execution has no pause interval and W04 opens on Live. Delayed navigation and reopening a page in the same process retain the exact anchor. |
| DEF-04 | Training’s page timer treated callback cadence as temporal continuity. The Officiate UTC segment already catches up from its stored anchor after screen inactivity. | Share Officiate’s Zepp time reader, UTC observation checks and Match Live refresh pattern. Keep Training’s existing projection, controls and execution files. Display inactivity never writes a Pause. |

The supplied `FORREF-W04-Live-Training-Metrics-v5.html` governs placement and hierarchy. `FORREF-Watch-Training-Correction-001-Visual-Evidence.pdf` contains before-and-after W04 widget reconstructions for all five requested Romanian phase names, on both screen profiles. These captures use the native widget inputs and packaged fonts in a renderer. The device compositor and the Founder’s original screenshot were unavailable in this run.

## Timing and persistence

- **Timing source.** The shared `deviceNow()` reads Zepp civil UTC. The existing Training projector derives active time directly from the original start and explicit pause intervals. A timer callback requests a new observation, and neither its count nor its delay adds elapsed time. The shared UTC guard rejects missing or backward time and gaps above the existing six-hour observation bound. Training applies that bound per unobserved interval to preserve the ability to run long supported plans.
- **Start and resume.** W03 reads one device time, prepares and reads back the Training-specific timing file, then saves and reads back the execution. A successful Start produces H01 and Page 1 once. Explicit Pause stores the position independently of future observations. Resume prepares evidence for the new open segment, preserves the existing record and returns to Page 1. Stopwatch rendering, carousel actions and optional sensors cannot change the active-time accumulator.
- **Sleep and wake.** A healthy same-process anchor stays open when the display sleeps. The next observation resolves the current phase and repetition directly. Natural completion is capped at the configured end. If Zepp withholds callbacks while the display is dark, persistence and W04A materialize on the first valid observation after wake. That delay never extends the active duration.
- **Uncertainty.** The Training-only file binds the execution, plan hash, start and pause chain to the current app instance. A reported phone time adjustment, unavailable UTC, backward UTC or an out-of-window observation latches uncertainty. Corrupt evidence and uncertain process continuity withhold timing. None creates a Pause or resets the anchor. UTC within the bound remains **UTC_ASSUMED**. An unreported forward civil-time adjustment inside the bound remains indistinguishable from elapsed time.
- **Existing data.** Finished results and explicitly paused records retain their existing formats. Training does not reinterpret a legacy running checkpoint as the new timing evidence. An existing pause in the previous format can still resume explicitly; the original schema cannot identify whether older software inserted it. Original results, transfer and receipt formats are unchanged. Timed plans are autonomous; existing manual blocks still require deliberate confirmation and keep their unspecified duration.
- **Result exchange.** A verified terminal execution is read back before W04A. A lost, conflicting or unmatched phone acknowledgement leaves the result on the Watch. Existing exact-replay and receipt-gated Delete behavior remains.

## Sleep scenarios and haptics

| Scenario | Automated evidence |
| --- | --- |
| A · 09:45 → 10:45 sleep | Warm-up had 00:15 remaining at 09:45. The next wake observed Recovery 1/12 with 00:15 remaining and 10:45 active. The pause list stayed empty. No missed cue was replayed. |
| B · Sleep through completion | The next observation closed the result at exactly 27:00 with status Completed and opened W04A. No late completion haptic was replayed. |
| C · Pause then sleep | Explicit Pause stopped active time at five seconds of Effort. Sleep preserved the phase and remainder. Resume returned to Live. Recovery Pause/Resume and confirmed early Stop were also exercised. |
| D · Repeated wakes | The fixture jumped directly to Recovery 5/12, Effort 7/12, Recovery 12/12 and Cool-down with no drift. |
| E · Offline | All 26 phases of the offered 27-minute plan ran from local storage with no sensors, phone, network or post-Start interaction in the simulated device harness. The result was readable before opening W04A. |

H01–H11 keep the patterns documented in the [original delivery](WATCH_TRAINING_EXPERIENCE.md). Foreground tests cover timely cues, suppression while paused, natural completion precedence, and no alert replay after a gap. The scheduler uses a short eligibility window for haptic delivery only. The existing Match background experiment did not establish reliable subsecond or one-second delivery across sleep on Bip 6. Zepp documents its app-service system timer as screen-independent, and available evidence does not establish that it can deliver this Training haptic schedule. Training uses the existing foreground path without enabling an uncertified service. Screen-off haptics and immediate dark-screen result writes remain unverified.

## Acceptance matrix

PASS denotes a verified software behavior or completed audit. BLOCKED denotes remaining physical evidence.

| ID | Result | Evidence |
| --- | --- | --- |
| AC01 | PASS | Audited the operational UTC segment, separate sampler and app timer. |
| AC02 | PASS | Shared the time reader and UTC guard. Reused the Match Live refresh pattern. |
| AC03 | PASS | Durable start and explicit pauses determine elapsed time before paint. |
| AC04 | PASS | Simulated inactivity never writes Pause. |
| AC05 | BLOCKED | Calculations pass in software. Physical accuracy across Bip 6 sleep remains open. |
| AC06 | PASS | Scenario A crosses Warm-up and Effort before the next observation. |
| AC07 | PASS | Scenarios A and D verify actual repetition after gaps. |
| AC08 | PASS | Interval boundaries remain anchored in the full 27-minute software run. |
| AC09 | PASS | The first simulated wake observation projects the correct state. |
| AC10 | PASS | Scenario B closes on the first observation after the planned end. |
| AC11 | PASS | The terminal record reconstructs precisely 27:00. |
| AC12 | PASS | Rollback, missing time, phone correction, bad checksum, excessive gap and changed app instance withhold time. |
| AC13 | PASS | Full Watch clock, lifecycle and Officiate regressions. |
| AC14 | PASS | W03 writes one execution. |
| AC15 | PASS | W04 reconstructs RUNNING after a 7.5-second launch delay and a fresh page context. |
| AC16 | PASS | That first W04 observation already has 7.5 seconds active. |
| AC17 | PASS | First phase shows 09:53 after that delayed entry. |
| AC18 | PASS | Live is Page 1 on entry. |
| AC19 | PASS | No Resume is needed in the reference run. |
| AC20 | PASS | Repeat and stale Start callbacks are refused. |
| AC21 | PASS | Reopening a page in the same app instance preserves the original start and execution. |
| AC22 | PASS | Swipe and dot actions affect the view only. |
| AC23 | PASS | Explicit Pause freezes the projection. |
| AC24 | PASS | Scenario C excludes paused duration. |
| AC25 | PASS | Effort and Recovery Resume restore the observed position. |
| AC26 | PASS | Resume opens Page 1. |
| AC27 | PASS | Confirmed Stop persists valid partial results. |
| AC28 | PASS | Early and natural end dispositions remain distinct. |
| AC29 | PASS | Renderings and widget assertions verify 25 / 28 px current-phase title. |
| AC30 | PASS | The main 83 / 88 px countdown remains dominant. |
| AC31 | BLOCKED | Simulated lane fit passes. Native long-name rendering remains open. |
| AC32 | BLOCKED | Packaged glyph coverage and simulated renderings pass. Firmware rendering remains open. |
| AC33 | PASS | Both geometry probes verify full-width stage lanes and the five Romanian labels. |
| AC34 | BLOCKED | Widget bounds and single-line policies pass in software. Physical clipping and overlap remain open. |
| AC35 | PASS | v5 hierarchy, carousel, next stage and duration preserved in widget comparison. |
| AC36 | PASS | Displayed labels and duration use the saved plan. |
| AC37 | PASS | Actual page handlers show the projected phase and next stage during automatic transitions. |
| AC38 | PASS | Wake fixtures reconstruct stage and repetition without replay. Physical wake remains open. |
| AC39 | PASS | Ten before-and-after geometry comparisons delivered. |
| AC40 | PASS | One H01 on durable Start, including repeated taps and delayed entry. |
| AC41 | PASS | Foreground target patterns dispatched at the tested boundaries. Actuator timing remains open. |
| AC42 | PASS | Paused observations deliver no transition cues. |
| AC43 | PASS | No historical cues after simulated sleep or reopening. |
| AC44 | PASS | Timely completion dispatches H08 in place of further phase cues. |
| AC45 | BLOCKED | API and previous experiment audited. Physical sleep haptics remain unmeasured. |
| AC46 | PASS | The simulated Watch finishes with its local plan and the phone link disconnected. |
| AC47 | PASS | Sensor absence cannot change the projection or stop execution. |
| AC48 | PASS | Missing metrics display a dash with their unit. |
| AC49 | PASS | W04A opens after the closed execution passes read-back. |
| AC50 | PASS | W04A refusal and missing confirmation preserve the local result. |
| AC51 | PASS | Existing exact replay and receipt-gated cleanup regression. |
| AC52 | PASS | Both terminal dispositions survive the saved result and exchange. |
| AC53 | BLOCKED | The full 27-minute software fixture passed. The full physical run remains open. |
| AC54 | PASS | The timed reference completes in simulation without further gestures or taps. |
| AC55 | BLOCKED | Rectangular and round widget checks passed. Native device validation remains open. |
| AC56 | BLOCKED | The original field symptom is recorded. No corrected-device timing trace is available. |
| AC57 | BLOCKED | No corrected-device haptic trace is available. |
| AC58 | PASS | Watch navigation, plan list, preview and result regressions. |
| AC59 | PASS | Full Watch suite plus isolated Dart Core and Persistence regressions. |
| AC60 | PASS | Remaining timing, rendering, haptic, startup and installation limits are recorded here. |

## Verification and release gates

- Watch `node --test test/*.test.js` — 584 passed with the foreground countdown follow-up.
- Isolated Dart runs with the repository packages — 441 Match Core and 130 Match Persistence passed. Both package analyzers passed under `./tool/verify_cloud.sh`.
- Full `./tool/verify_cloud.sh` could not finish. Flutter's engine download from `storage.googleapis.com` returned HTTP 403. The normal workspace could not resolve the Flutter test SDK.
- `zeus build -t 'Amazfit Bip 6'` received HTTP 403 fetching the Zepp device catalogue. This run produced no installable build or QR.
- No new firmware, app-service permission, Match Record schema, persistence implementation or FMobile change was required. The shared Match clock still applies its existing UTC segment policy.

On a Bip 6, run A–E and capture an independent stopwatch alongside the watch at Start, wake and completion. Record whether each sleep preserves the running app instance and when result persistence becomes visible. Separately record haptic timing with the display dark and awake, including the final three-second sequence and natural completion. Check the five Romanian phases on rectangular and round hardware, then confirm one result in paired FMobile after retry.

No decision is needed for the timed reference flow in the software evidence. If target firmware tears down the app during ordinary sleep, continuous elapsed time on that path requires additional temporal evidence or a product decision about accepting UTC after process recreation. If the referee needs to close a timing-uncertain running record, the result format needs an explicit policy for a partial result with unverified stop chronology. Sleep-state haptics require a qualified delivery mechanism before eyes-free behavior can be accepted.
