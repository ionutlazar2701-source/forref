# FMobile Matches Module 001

## FMobile 1.0.158 · Matches and reports

The [Matches reference](https://www.figma.com/design/6ds1SWAUwUDbTbMgGkieRM/FMobile?node-id=3-3) and [adjacent sheets](https://www.figma.com/design/6ds1SWAUwUDbTbMgGkieRM/FMobile?node-id=3-7) cover the register, preparation, details, last received status, match report, personal review, approval and print preview. This update changes the Flutter presentation. The match id, preparation snapshot, issuance lock, local receipt store, sporting records and approval keys retain their existing formats. FWatch retains sporting authority.

* The register keeps the existing schedule order, result eligibility and search predicates. Tap the register heading to search and access the recorded filter. Pull down to refresh. A read failure preserves previously loaded rows.
* Open the team slots to select or enter a team. The preparation menu includes local draft saving. Additional rules, fourth official, library actions and saved participant edits are available in their respective sections. Navigation from the fixture, rules and crew editors discards unapplied field changes. Roster edits go into the current draft. Saving does not initiate a Watch transfer.
* Tap the fixture banner or open the menu for the latest received status. An offer, issuance or inventory entry alone cannot prove storage. Only the matching document acknowledgement allows the confirmed label. Without a matching inventory entry the UI describes the acknowledgement as historical evidence. The monitor remains available to check the transfer.
* Recorded matches open the report. The main timeline filters sporting events. The menu provides full history, statistics, physical data, warm-up, provenance and report actions. A confirmed zero and missing evidence have distinct representations. The elapsed minutes in the effort strip come from recorded playing time when activity is present. Sensor coverage is separate. A missing heart rate does not erase measured distance.
* A referee edits personal notes separately and must save changes before approving. The existing eligibility check and version re-read protect approval. PDF export rechecks the match and personal report. The print preview is a summary. The existing PDF contains the full event list and excludes physical measurements.

### Visual verification

Run the following from `apps/referee_phone` with the pinned SDK.

```sh
MATCHES_SCREENSHOTS=/tmp/forref-matches flutter test test/matches_visual_test.dart
flutter test test/mobile_matches_flow_test.dart test/widget_test.dart test/home_flow_test.dart
```

The test renders the production widgets with isolated fixture values. Output filenames are zero-based. In the review gallery, M01 corresponds to file 0 and M83 to file 82. The Romanian captures use 390 × 844 including six taller scroll references, and a 320 × 568 viewport. The English layout test uses 430 × 932 with text at 150%. The tests check widget layout exceptions, scrolling, unconfirmed transfers, disabled actions and unavailable evidence. The navigation tests exercise local setup, filtering, search, reopening and absence of sporting controls.

| Gallery | Coverage |
| --- | --- |
| M01–M17 | Main screens and populated variants |
| M18–M23 | Full scrolling references |
| M24–M33 | Register filters, empty states, loading, offline, error and mixed records |
| M34–M46 | Validation, saving, unsaved changes, team library, fixture, rules, crew and rosters |
| M47–M52 | Transfer states |
| M53–M62 | Latest snapshot, result receipt, conflict and incomplete records |
| M63–M71 | Timeline, filters, unidentified participants and activity availability |
| M72–M79 | Review, approval and export |
| M80–M83 | Team, player, official and saved-information sheets |

### Differences and operational boundaries

* M42, M52, M59 and M60 are visual fixtures. The native picker prevents invalid calendar dates, issuance freezes the configuration and the transport does not expose separate per-match receiving and interrupted progress. The production UI keeps the transfer monitor and does not infer a transition from silence.
* The historical status uses the actual receipt date. Locked matches retain their edit restriction even when a design example shows an edit action. A draft can be previewed, while approval remains conditional on verified completion. The M73 status symbol follows the reference. Its text states that integrity is unconfirmed and the approval action is disabled.
* Missing team colours and player roles are left unset. The three-character code label is guidance. Longer existing codes remain supported. Native date, time, colour input and print controls, font rasterization, localized text and wrapping can differ from the mockups. At 320 px a capture shows the initial viewport, with further content accessible by scrolling.
* Widget screenshots and cloud tests do not certify physical transfer, printing on a real device or visual acceptance. These remain **LOCAL GATE REQUIRED** and subject to Founder review.

## Historical implementation baseline

Baseline `6e6d9dcee84007f4b03d6886d8f4a61a4a91cf6e` (PR #122). Both English and Romanian use the existing FMobile localization pipeline.

## Delivered screens

- **Matches** groups upcoming fixtures and recorded matches, supports text search and group filters, and opens Match Details. Cards show the saved fixture, kit colours, schedule, competition, referee role, preparation, transfer evidence and a proven final playing score when available.
- **Match setup** supports saving a draft and explicitly confirming a valid fixture. It edits teams, schedule, venue, rules, both squads, team officials and crew. The local Team Library supplies team details and individual roster entries. A saved profile can populate the selected crew role. Match copies remain independent of profile and library edits.
- **Match Details** provides the stored fixture and an explicit Watch offer through the existing Match Document delivery path. Issuance locks editing. The legacy mobile live route opens the read-only details screen.
- **Recorded Match Details** provides Overview, Match Events, Match Statistics, Physical Performance, Pre-match Warm-up and Match Report. The event view supports type and team filters. It distinguishes historical local data and rehearsal receipts from official results. The score uses the existing Match Memory completeness proof and a normal terminal projection. Counts describe the records available and explicit second-caution dismissals.

## Acceptance and dependencies

| Criteria | Execution status |
| --- | --- |
| 1–4 · Create, save, reopen, edit and review | Implemented. The database test reopens SQLite and checks rules, crew, squad, kit, fixture and edit lock. The new Flutter navigation test still needs the pinned engine. |
| 5 · Preparation and transfer status | Match Details distinguishes an open offer, issuance, Watch confirmation of the exact configuration and legacy receipt evidence. Issuance alone leaves storage unconfirmed. See [current sync and recovery](SIMPLE_DATA_EXCHANGE.md#current-sync-and-recovery). |
| 6–7 · Synchronized result, events, statistics and physical data | Read-only consultation is wired to local Match Memory. Official Watch record return is unavailable on this baseline. The delivered return path carries isolated rehearsal evidence. Official synchronization and post-match measurement acceptance remain open. |
| 8–9 · Offline and unavailable states | Fixture storage and library reopening were exercised offline. Synchronized history still requires an eligible replica. Numeric score requires proof. Missing duration, half-time score, extra-time and shootout results, match minutes, activity data and warm-up links are identified as unavailable. |
| 10 · Watch executes the match | The phone module exposes configuration and consultation. The historic live route resolves to read-only details. |
| 11 · Acceptance evidence | Core and persistence regressions, mobile static analysis, preparation model tests and a native SQLite test passed. Flutter widget execution and physical Watch acceptance remain open. |

The supported ruleset is IFAB. Extra-time disposition and the penalty shootout setting use the existing rules contract. The Match Document carries team and player assignments, regulation duration and supported rules. Fixture metadata, kit colours, crew, team officials and the configured extra-time duration stay in the local setup. The current wire contract has no fields for them. The Training module has no match-linked warm-up assignment or result. Its standalone tracks, speed and heart rate cannot establish match activity or pitch alignment. Referee statement capture has no eligible source in this module.

## Verification

- FMobile static analysis passed using Dart 3.13.2 and the pinned Flutter 3.47.2 framework sources.
- Match Core passed 441 tests. Match Persistence passed 130.
- Three preparation tests passed. A native SQLite configuration test passed in an isolated Dart harness using stubs for unused Flutter platform plugins and an injected authorization callback. The test verifies draft refusal at issuance, reopen, empty sporting history, the issuance freeze and exact replay.
- The cloud verification script passed Match Core and Match Persistence analysis and tests. The pinned Flutter runner could not download engine metadata because the proxy returned HTTP 403, so the script could not pass the mobile steps. The widget acceptance test still needs execution with that engine. Physical Watch delivery remains **LOCAL GATE REQUIRED**.
