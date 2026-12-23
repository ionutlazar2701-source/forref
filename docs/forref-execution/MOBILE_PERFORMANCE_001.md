# FORREF Mobile Performance Module 001

Performance is a read-only Mobile module backed by the local Matches and Train sources. It is available from the chart icon in either module. Individual results still open in Match Details or Recorded Training Session.

## Delivered screens

| Screen | Indicators and views |
| --- | --- |
| Performance | Recorded independent training sessions and duration, recorded matches, matches with linked warm-ups, and a weekly chart with selectable minutes, training sessions or matches. |
| Training Performance | Weekly volume and frequency, weekly average, active weeks, and duration by category. Distance totals, contributing sessions and weekly distance. Speed and heart-rate trends scoped to the same plan and expanded training structure. Session means, extrema, change, combined GPS speed, paired speed and heart-rate charts, and links to Train comparison. |
| Officiating Activity | Recorded match counts and monthly, role and competition distributions. Category-specific known sporting event counts and verified goal totals where established. Physical and playing-time coverage with explanations when evidence is unavailable. Preparation counts, recorded warm-up duration, coverage and recent results. |
| Metric Details | The current value, date range and filters. Supporting records with included, partial, unavailable, pending and conflict states, an included-only filter, coverage and versioned methodology. |

The rolling periods are 28 and 56 civil days including the day Performance opens. Season requires exact start and end dates selected by the referee. The app supplies no federation calendar. Weekly charts begin on the first selected day. Weekly average volume divides by the full selected day count divided by seven. The season range and unit selection persist in Mobile Performance settings. The existing app had no shared measurement-unit preference, so Performance exposes its own metric and imperial selector.

## Sources and interpretation

- **Independent training** uses each stored Watch execution ID once and excludes every explicit match-linked warm-up. It uses the execution's local start date, recorded active duration and original plan snapshot. Historical categories come from the stored plan revision hash. Older unclassified executions remain visible.
- **Distance** totals include the Watch distance only when accepted track edges cover recorded active time. Partial distances stay in the source list and do not enter the total. **Speed** uses eligible GPS distance and time for comparable completed executions. Mean session speed gives each session equal weight, while combined speed weights by the corresponding observed active time. The 3 km / 15 min and 6 km / 60 min example produces 9 km/h mean and 7.2 km/h combined.
- **Heart rate** reads the Watch's existing count, sum and maximum. The session average is calculated before display rounding. The longitudinal mean gives each qualified session equal weight and recorded maximum uses sample maxima, independently of GPS. Speed and heart-rate charts share corresponding eligible sessions when paired, with separate scales. The current payload does not provide in-session timestamped heart-rate coverage.
- **Officiating** counts a match once under its existing match date and saved role and competition. Match Memory uses accepted start evidence. Legacy consultation includes a match with saved play evidence. Upcoming matches, unexecuted drafts and rehearsal-only data do not contribute. The three filters affect all Officiating views. Incomplete and conflicted matches with known start evidence remain identifiable, and unresolved match dates or unreadable records receive a scope notice.
- **Sporting events** reuse the Match Core effective goal, yellow-card, send-off and completed-substitution resolvers. Corrections and supersessions follow Core semantics. Verified goal totals require a proven score and a normal terminal transition. Positive known counts and verified totals are separate. A missing category proof cannot produce a verified zero. Coverage counts matches with evidence, rather than estimating how many real events were captured.
- **Preparation** associates the existing explicit warm-up link with the known match population. One linked execution contributes once, stays separate from independent volume and playing time, and remains accessible through the original Train and Match pages.

## Acceptance and dependencies

The local implementation covers period selection, an offline activity overview, training volume, eligible training distance and longitudinal speed and heart-rate analysis. It covers officiating distributions, supported known event statistics, supported verified goal totals, linked warm-ups, source navigation, coverage and methodology. The read-only integration does not create analytical copies of match or training records.

The available Mobile source cannot establish exact admitted match playing time or supply eligible match distance, speed or heart rate. Those indicators expose coverage and remain unavailable. Verified disciplinary and substitution totals need category-specific completeness evidence. The aggregation supports such evidence when available, including the requested 25 known / 18 verified / 4 of 7 / 4.5 average example. No average warm-up duration is displayed until its denominator is approved.

## Verification and local gate

- Standalone Mobile Dart analysis checks the app against the available Flutter framework sources.
- Nine focused Dart tests and 11 Train regression tests exercise civil date bounds, replay, immutable history, warm-up exclusion, filters, GPS eligibility, verified zero, the mean and combined-speed example, category coverage, effective event resolution and the yellow-card example.
- `verify_cloud.sh` passed static analysis and all 441 Match Core and 130 Persistence tests. The pinned Flutter engine stamp request returned HTTP 403, blocking Flutter bootstrap, analysis and test steps in that script.
- The Performance widget test and Android acceptance remain pending. Run the widget test on the pinned Flutter SDK, then exercise the module offline with previously synchronized complete and partial recordings. Check the same values and source links in both metric and record views, period preservation through navigation, and zero versus unavailable states.

```sh
cd apps/referee_phone
flutter test test/performance_flow_test.dart test/performance_projection_test.dart test/train_module_test.dart
```
