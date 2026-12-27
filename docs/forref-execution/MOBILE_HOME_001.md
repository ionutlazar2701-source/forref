# FORREF Mobile Home Module 001

Home is the first Mobile screen. The primary navigation has Home, Matches, Train and Performance. The FORREF header opens the existing Devices & Sync and My Account views.

## Home 1.0.151 · visual review pending

[Home reference](https://www.figma.com/design/6ds1SWAUwUDbTbMgGkieRM/FMobile?node-id=4-2) and [H01–H45](https://www.figma.com/design/6ds1SWAUwUDbTbMgGkieRM/FMobile?node-id=30-308) supersede the earlier Home layout. The other tabs retain their existing layouts and navigation. The presentation assets use the Figma icon layers and additional weights of Inter, Barlow Condensed and Roboto Mono under the existing OFL licenses in the performance assets directory.

Home presents one primary card, local creation actions, an independent latest report when applicable, and a weekly summary. The profile, guide and device tools remain accessible through the header. The match and training libraries retain their own history, editors and preparation controls. Selecting a day opens its entries. The weekly summary opens Performance for the current week.

- The existing 24-hour priority between a match with known kickoff and a dated training plan is unchanged. The only upcoming fixture can be shown outside that window. Unconfirmed past fixtures do not become results.
- The active watch observation is keyed by association, match and issued document hash. FULL_TIME can precede extra time. H13 requires a pending sealed journal in the transfer summary. Imported records supersede inventory observations. Neither an old inventory nor a new association confirms a fresh successful transfer.
- Empty history is distinct from a measured zero or a week without activity. Missing measurements remain missing. Eligible movement uses Performance observations. Linked warm-ups are excluded from the independent session count.
- Refresh retains prior successful local reads for the same database and storage scope. Reporting still checks the exact report version and approval eligibility. No Home widget writes an official sporting record.
- H12, H41 and H42 are visual fixtures only. The inventory lacks individual in-progress training status and completion metadata. H25 and H44 are also visual fixtures only because watch transport failure cannot establish the phone's internet status. Other variants depend on the actual available evidence. H27 needs a transfer exposing a syncing phase. Partial reads retain valid fields independently.

### Verification

Run the following from the repository root with the pinned Flutter SDK. To export the 45 PNGs, set the HOME_SCREENSHOTS environment variable to an existing absolute output directory. Set `HOME_LOCAL_SCREENSHOTS` to an existing absolute directory to export five additional captures from HomePage using an isolated database and training store.

```sh
cd apps/referee_phone
flutter test test/home_visual_test.dart test/home_local_test.dart test/home_presenter_test.dart test/home_projection_test.dart test/home_flow_test.dart test/mobile_matches_flow_test.dart test/my_account_flow_test.dart
```

The visual tests render the production dashboard and navigation with presentation fixtures. They do not prove physical watch connectivity. **LOCAL GATE REQUIRED** for device checks and Founder approval before proceeding beyond Home.

## Historical implementation through 1.0.150

The following sections record the earlier layout and verification environment.

## Delivered behavior

| Section | Behavior |
| --- | --- |
| Greeting | Uses the device's local civil time, the application's date localization and the first name from the structured local profile. A missing profile uses the neutral greeting. |
| Primary activity | Prioritizes trusted last-recorded unfinished match evidence, then a confirmed fixture within an explicitly approved elapsed window, then dated training, then the latest local result. Established matches with equal priority sort by latest recorded chronology and then canonical ID. Untimed schedules keep their civil dates. |
| Upcoming | Shows saved fixtures and scheduled training together. A draft's seeded date does not establish a schedule. The primary item is excluded from the duplicate upcoming list. Setup, preparation, transfer inspection and result actions open the existing destinations. |
| Weekly activity | Shows the local Monday–Sunday week. Performance's participation, warm-up exclusion, duration and eligible distance rules supply the weekly figures. The calendar exposes separate scheduled and recorded counts, then opens each supporting record. Weekly drill-down opens the existing Performance filters at the same range. |
| Recent activity | Shows a bounded chronological selection of match results, training executions and linked warm-ups. Canonical IDs deduplicate repeats, and an established warm-up classification takes precedence for the same execution. Unknown observation dates are never inferred from the current date. |
| Needs Attention | Shows known draft preparation, pending offers, uncertain transfer evidence, exact outdated training receipts, record conflicts and local read limitations. An alert opens its existing activity details or recovery destination. |
| Watch status | Shares the read-only status with Devices & Sync. A verified association and historical communication leave current reachability unverified. An established link or association issue is surfaced separately. |
| Empty state | Provides direct actions to start local match or training preparation, consult the offline Field Guide, set up a profile or reach Watch setup. |

## Acceptance and dependencies

| Scenario | Verification status |
| --- | --- |
| A · New referee | Empty projection and local greeting boundaries passed. The widget fixture covers Home launch, all four destinations, header actions and the optional profile. The Flutter runner remains blocked. |
| B · Upcoming match | Window priority and a missing kick-off were tested with explicit fixtures. Production lists the prepared match and links to its preparation. Automatic promotion awaits an approved window. |
| C · Match edited after confirmed storage | Unavailable. The current Match Document flow can prove issuance or preparation. It supplies neither an exact remote storage receipt for the active revision nor an editing workflow for issued documents. Train does expose exact outdated-plan receipts when available. |
| D · Active match with disconnected Watch | Priority of stale accepted evidence was tested. Home labels the view as the latest available Watch record and only shows a phase or score supported by the existing projection. Current Watch state, live elapsed and pending Watch-only records remain unverified. The physical disconnection scenario remains open. |
| E · Scheduled training | Dated, untimed, past and reusable unscheduled plans were tested. Home reads the actual plan structure, duration and transfer status. The existing Train schedule is date-only. |
| F · Synchronized match | Canonical deduplication and latest-result ordering passed. The app reloads on resume, existing sync notifications, return from detail actions and pull-to-refresh. Physical Match Memory delivery remains a local gate. |
| G · Linked warm-up | Classification wins over a duplicate training view of the same execution. Existing Train and Performance tests verify the single warm-up link and exclusion from independent volume. |
| H · Partial measurements | Shared projection tests distinguish partial, unavailable and verified zero. Weekly distance exposes supporting coverage and uses the existing display-unit preference. |
| I · Offline launch | Home reads local stores and uses the existing local preparation entry points. The Flutter fixture exercises an unpaired local workspace. Physical launch remains open. |
| J · Personal preferences | Existing storage and unit-conversion regressions passed. The widget fixture covers rereading the profile on return to Home. Physical theme, language and display checks remain open. |

Home can consult incomplete history without marking it as completed. Two ended ordinary periods can be shown as unfinished until the accepted terminal transition exists. Issued Match Documents do not establish Watch storage or record completeness. A disconnected or unavailable Watch does not establish record loss or that unsynchronized records exist.

## Verification

- Eight focused Home tests and 27 My Account, Performance and Train Dart regressions passed.
- Standalone Mobile Dart analysis checks the app against the cached Flutter framework sources.
- `verify_cloud.sh` passed static analysis and all 441 Match Core and 130 Persistence tests. The pinned Flutter engine request returned HTTP 403, blocking Flutter bootstrap, analysis and tests.
- **LOCAL GATE REQUIRED** for widget execution and Android/Bip 6 acceptance. Run the Home, Matches and My Account widget tests with the pinned SDK, then exercise offline launch, scheduled training, an established unfinished match, a returned result, and a linked warm-up through the existing Watch workflow.

```sh
cd apps/referee_phone
flutter test test/home_flow_test.dart test/home_projection_test.dart test/mobile_matches_flow_test.dart test/my_account_flow_test.dart
```
