# FORREF Watch Master Design v1

**Verdict — HOLD · LOCAL GATE REQUIRED.** This implementation is on `codex/mobile-design-complete` in draft PR #124. The operational baseline was `71e1389649eff21b7efd932393da95cc3287e912`. Device acceptance, some data contracts, and several frozen-design reconciliation items remain open.

The Founder’s implementation order governs this work, including the W01 amendment. The supplied contract retains its earlier draft-status text. The supplied Master HTML matches its recorded SHA-256, `ab912018edf54d31a4bf2fcd1a088125c256723f585a3e185c564a18e53096a4`. Its controls and example records were used for visual review only.

## Window register

“Implemented” describes a native surface in the available software path. It carries no device or sporting-authority certification. “Partial” identifies an implemented subset with a specific unresolved requirement.

| Window | Implementation disposition and evidence |
| --- | --- |
| W01 Home | **Implemented in software.** SYNC and SETTINGS/SETĂRI are 24 px rectangular and 26.4 px circular, exactly 1.2 times the frozen values. The existing 134 × 3 and 155 × 3 px gradient assets now have exact logical centers. Primary text sizes, colors, row geometry and destinations are preserved and exercised by the Home route tests. |
| W02 Train | **Existing implementation reused.** Prepared plans, stored executions and the dimmed secondary header render locally. Empty and unreadable stores remain distinct. The reference comparison and the offline Training page test cover the current surface. |
| W03 Plan Preview | **Existing implementation reused.** The 65 px duration, scrollable phase and group structure and guarded Start are provided by the verified Training store. The page test covers repeat totals, one Start and stale-plan refusal. |
| W04 Live Training | **Implemented in software.** The current frozen master specifies a 32 px phase title and 80 px countdown. This revision applies those values, retains the timer’s larger hierarchy, fixed stage lanes, the carousel and the existing shared UTC projection. The countdown regression runs from the real page-owned callback. Device sleep and haptics still need a physical run. |
| W04A Sync Training | **Existing implementation reused.** Sync is identity-bound and Delete requires verified phone storage. Tests exercise blocked deletion, interrupted sync, wrong acknowledgement, replay and deliberate removal. |
| W05 Matches List | **Partial.** OFFICIATE uses the approved secondary heading sizes and flat native scroll rows. Entries still open the same verified assignment or rehearsal. The existing Watch Header carries team names, with no schedule or kit fields. The list preserves practice and synchronized status supplied by the existing data path. |
| W07 Pre-Match | **Partial.** Verified rehearsal shows the Incident, central fixture and Kick-Off, and lower Warm-up layout. Assigned matches still use their read-only preparation view and its existing lifecycle gate. The fixture reader supplies no kit colors. Practice identity stays visible. |
| W08 Warm-up | **Partial.** Rehearsal warm-up uses the shared native session title, timer and control rendering with the existing stopwatch. The received match has no verified warm-up plan link or duration, so scheduled phases and a confirmed match-linked result remain unavailable. |
| W09 Pre-Match Incident | **Partial.** The rehearsal route displays the approved secondary Incident heading and explicit recording unavailable. The admitted pre-match observation writer and category workflow are absent. |
| W10 Coin Toss | **Implemented for rehearsal.** Secondary 28 px heading, question, 3 px horizontal brand divider, neutral 1 px team divider and full team tap surfaces use the original validated kickoff selection. Kit markers have no verified input. The older controlled route retains its original guard. |
| W11 Start Game | **Implemented for rehearsal.** Intentional Start Game, kickoff team, replayed initial score and dedicated separators. The existing confirmation and durable command remain in force. There is no official Start admission through this screen. |
| W12 Live Match | **Implemented for rehearsal.** Page 1 shows clock, actual telemetry and full team tap surfaces. Controls on Page 0 preserve existing suspend, pause and terminal actions. Page 2 groups recorded cautions by team. Live state, limits, uncertainty, carousel and native Back remain covered in software. The Watch Header has no kit fields. |
| W12.1 Event Selector | **Partial.** The four symbols come from the frozen SVG in the original order, with full-quadrant hit targets for eligible goal and card actions. Substitution is visibly inactive. The existing goal action records its team. |
| W12.2 Player Selection | **Blocked for numeric keypad parity.** The active card path keeps the verified roster and existing unlisted-subject options. A jersey number alone cannot select a participant identity. Team goals have no admitted player field in this path. |
| W12.3 Disciplinary Reason | **Partial.** Approved secondary title, neutral list separators and selected-reason state. Save uses the existing versioned catalogue and stable subject. No event is written on selection. Skip is shown inactive because the rehearsal writer requires a reason. |
| W12.4 Substitution Session | **Blocked.** No admitted substitution writer, stoppage accounting or durable pair state exists in this path. |
| W13 Half-Time Break | **Implemented for rehearsal.** The existing 15-minute break projection is presented without match-time writes. Start 2ND Half and Match Events are direct actions. The held match-clock line preserves existing information. |
| W13.1 Match Events | **Implemented for rehearsal.** One read-only renderer from Half-Time and confirmed Full Time. Counts, score and details come from the same verified replay in commit order. A confirmed empty supported category differs from unavailable history. Substitutions show unavailable. Stored participant identity, known time and discipline reason are retained. The demo fixture is excluded. |
| W14 Final 90 min | **Implemented for rehearsal.** The existing confirmed end-of-period action opens the decision view. Finish still requires confirmation. Extra Time and Penalty Kicks are inactive. No timer threshold finalizes the match. |
| W14A Full Time | **Implemented for rehearsal.** Available after verified Finish, including an independently verified archive that remains on the Watch. Score, Match Events and Sync Match derive from that result. Emergency termination keeps its original uncertainty and status path. |
| W14.2 Match Synchronization | **Partial.** Dedicated local-ready, sending, unconfirmed and exact receipt views with match-scoped retry, Done and existing deliberate cleanup. The present exchange cannot reliably distinguish every disconnected, interrupted and unknown transport outcome. The master has English-only synchronization copy. Existing repository Romanian copy is used where available. |

## Definition of Done

| Criterion | Verdict | Evidence or open gate |
| --- | --- | --- |
| DoD-01 Visual Fidelity | BLOCKED | All 21 references were rendered for inspection. W12.2 and W12.4 remain blocked. The window register identifies partial surfaces and layout or data deviations. |
| DoD-02 Geometry Adaptation | BLOCKED | Software compares 390 × 450 and 480 × 480. Native glyph scaling, scrolling, touch and curved-edge fit require both devices. |
| DoD-03 Functional Preservation | BLOCKED | Full Watch software regression passed. The full Flutter gate and physical operation remain open. |
| DoD-04 Navigation Fidelity | BLOCKED | Verified rehearsal Start, Half-Time, history, Finish and Sync navigation passes in software. Numeric player capture and substitution navigation need reconciliation. |
| DoD-05 Unified Match Events | PASS | Both existing rehearsal entry points use one read-only view. Tests verify the second-half event is included at Full Time, the commit head survives navigation unchanged and Back restores the entry context. No independent half-specific timeline remains in the rehearsal route. |
| DoD-06 Operational States | BLOCKED | Existing temporal uncertainty, partial results and sync refusal remain visible. Missing writer and transport capabilities prevent acceptance of every master state. |
| DoD-07 Domain Integrity | PASS | Match Core, Match Memory, receipt schemes, clock policy and assignment schema were preserved. The history addition is a projection of verified rehearsal steps. Card Save and terminal commands still use the existing writer and verification. |
| DoD-08 Performance | BLOCKED | Watch tests cover deferred list loading and scope of reads. No native latency, memory, or power measurements are available. Large event histories and both list geometries remain in the physical check. |
| DoD-09 Scope Compliance | PASS | Extra Time and Penalty Kicks remain pending. No new sporting admission, event type or competing clock was introduced. |
| DoD-10 Design Authority | BLOCKED | Source and amendment applied where possible. The known visual, hardware and data differences below still require review. |
| DoD-11 Validation | PASS | All PASS claims are scoped to verifiable software behavior. Device and contract gaps are listed separately. |
| DoD-12 Home Visual Polish | PASS | Widget assertions prove 20 → 24 and 22 → 26.4 px, 3 px height, exact horizontal center and the same four touch routes. Physical rasterization is tracked under DoD-02. |

## Evidence

- `FORREF-W01-Home-Before-After.pdf` contains four before-and-after comparisons in EN and RO. The comparison starts at the actual repository baseline, whose gradient image assets were already 3 px thick. The Founder’s physical screenshot is a visual reference. The Watch widget reconstructions contain no synthetic platform status bar.
- `FORREF-Watch-Master-Design-Evidence.pdf` pairs Chromium frames from the frozen HTML with Watch widget reconstructions using local fixtures. It covers both geometries and identifies the blocked substitution view. W12 controls and cautions, and W13.1 overview and card detail, are included. These are software renderings, with fixture identities distinct from the example prototype clubs.
- The full Watch run passed **584 tests** using `node --test test/*.test.js`. Coverage includes unchanged Home routes, deferred list loading, verified match isolation, durable explicit Start and Finish, failed or mismatched phone receipts, the unified history’s original playback order, stable subject binding, the 27-minute Training reference and countdown refresh after Resume.
- `./tool/verify_cloud.sh` was attempted. Both Dart package analyzers passed. Flutter engine retrieval from `storage.googleapis.com` returned HTTP 403, blocking FMobile verification and the normal Flutter workspace’s test dependency resolution. Isolated Dart runs passed 441 Match Core and 130 Match Persistence tests.
- Zeus build for Amazfit Bip 6 returned HTTP 403 at its device catalogue. No installable package or QR was produced. Snapshots and tests do not establish device behavior.

## Decisions and physical follow-up

1. **Fixture data and staged readiness.** The verified Watch Header currently supplies names, participant bindings, duration and supported rules. Fixture date, kit marker colors, and an associated warm-up plan need approved provenance before they can be shown. Keep the existing assignment preparation gate.
2. **Capture.** Reconcile number entry with explicit participant selection, incident admission and pending reasons before enabling their deferred approved states. Substitutions require the existing product and persistence gates to be closed. An inactive icon, a diagnostic entry or an HTML fixture cannot grant admission.
3. **Transport.** Define the final Romanian W14.2 copy and transport state distinctions. Existing explicit removal remains available after the verified rehearsal copy. This adds an auxiliary action to the success screen and needs visual review alongside the master’s Done.
4. **Visual acceptance.** Measure both Home dividers and auxiliary text on round and rectangular devices. Native integer pixel rounding can affect the fractional 26.4 px font request and the x=162.5 origin of the odd-width round asset. The native status area, safe text lanes, verified practice label, match-clock metadata, supported control labels and guarded confirmation surfaces can differ from the demo. Check the revised icon targets, vertical divider scaling, all three match pages, and long Romanian names on device.
5. **Reliability and performance.** Run the ordinary physical Match and Training journeys with sleep and wake, back and rapid taps, a long verified history, no link, retries and a verified exact phone receipt. Retain the temporal and persistence gates. Keep Extra Time and Penalty Kicks pending.

The mission remains on hold until mandatory design, functional and physical acceptance can be supported.
