# FORREF Mobile Performance Module 001

Performance is a read-only Mobile module backed by the local Matches and Train sources. It is available from the chart icon in either module. Individual results still open in Match Details or Recorded Training Session.

## FMobile 1.0.157 visual revision

The [Performance page in Figma](https://www.figma.com/design/6ds1SWAUwUDbTbMgGkieRM/FMobile?node-id=3-5) defines three tabs sharing one period selection, Sources and Coverage, and the Performance Insight concept. The existing detail pages remain available. No Watch message, Match Memory record, eligibility predicate, persistence format or synchronization handler changes in this revision.

| Figma frames | Rendering and navigation |
| --- | --- |
| P01–P12 | Overview separates first use, empty periods, loading, read failure, saved data offline, refresh, single-source history, GPS coverage, unavailable counts and missing duration. The two count cells open the existing officiating and training analyses. Measured time opens its contributing records. Activities per week opens the selectable timeline. |
| P13–P22 | Physical keeps the distance chart independent of the pulse and active training time rows. Each row opens the records for that period. Comparison and history use the existing Train routes. |
| P23–P31 | Officiating shows recorded matches, roles and recorded events. Selecting an event opens the matching category. Filters, verified totals and match evidence remain in the existing analysis. |
| P32–P38 | Sources describes GPS, pulse, time and events independently. The menu provides the detailed analyses, timeline, retry and physical evolution. |
| P39–P42 | The AI concept is a local visual demonstration. The checkbox starts unchecked, can be checked or withdrawn and is disabled without eligible measurements. Closing the page drops the demonstration state. There is no consent record, data sharing, model call or recommendation. |

The default selection remains four weeks. The selector also offers eight weeks, this week, this month and the user-defined season. A calendar month may need a fifth bar. The bucket span is unchanged from the existing distance view. Missing observations have no bar and tooltips distinguish them from observed zero. The chart and summary use the account unit preference. Recorded partial distance remains visible in the filterable detail when a complete total cannot be confirmed. Independent training time and mean pulse use the existing active-duration and eligible session-mean measures. The frequency readout divides recorded matches plus independent sessions by the selected range in weeks. An unknown count suppresses the rate.

The offline label uses the existing watch link or pairing status. It makes no claim about internet connectivity. Missing measurement states are presentation inputs, never synthetic production values. For example, when a stored execution provides valid time, a missing GPS signal does not remove that time just because a single-source Figma example omits it. The source explanation and chart label describe real measurements instead of prototype data. The concept remains explicitly identified as a demonstration.

### Visual verification

Run the following from the repository root with the pinned Flutter SDK.

```sh
cd apps/referee_phone
mkdir -p /tmp/forref-performance
PERFORMANCE_SCREENSHOTS=/tmp/forref-performance flutter test test/performance_visual_test.dart
flutter test test/performance_flow_test.dart test/performance_projection_test.dart
```

The visual test uses isolated fixtures to reproduce the 42 states at 390 × 844, plus the three full scroll references. It exercises narrow Romanian layouts at 320 × 568 with 160% text and wide English layouts at 430 × 932. The four example buckets and sample figures belong only to the fixture. The integration test opens an execution from a local store and checks the period, offline presentation, coverage and event navigation. The projection tests check independent sources, missing and confirmed zero values, partial GPS, linked warm-ups and incomplete imports.

The four source/insight icons in `assets/fmobile/performance` are native 24 px Figma exports. Other icons reuse the bundled high-resolution FMobile assets. Check high-density display sharpness, system text sizing and scrolling on a physical phone. Founder visual approval remains a separate gate.

## Delivered screens

| Screen | Indicators and views |
| --- | --- |
| Performance | Recorded independent training sessions and duration, recorded matches, matches with linked warm-ups, and a weekly chart with selectable minutes, training sessions or matches. |
| Training Performance | Weekly volume and frequency, weekly average, active weeks, and duration by category. Distance totals, contributing sessions and weekly distance. Speed and heart-rate trends scoped to the same plan and expanded training structure. Session means, extrema, change, combined GPS speed, paired speed and heart-rate charts, and links to Train comparison. |
| Officiating Activity | Recorded match counts and monthly, role and competition distributions. Category-specific known sporting event counts and verified goal totals where established. Physical and playing-time coverage with explanations when evidence is unavailable. Preparation counts, recorded warm-up duration, coverage and recent results. |
| Metric Details | The current value, date range and filters. Supporting records with included, partial, unavailable, pending and conflict states, an included-only filter, coverage and versioned methodology. |

The rolling periods are 28 and 56 civil days including the day Performance opens. Season requires exact start and end dates selected by the referee. The app supplies no federation calendar. Weekly charts begin on the first selected day. Weekly average volume divides by the full selected day count divided by seven. The season dates persist in Mobile Performance settings. Performance follows the measurement units selected in Account.

## Sources and interpretation

- **Independent training** uses each stored Watch execution ID once and excludes every explicit match-linked warm-up. It uses the execution's local start date, recorded active duration and original plan snapshot. Historical categories come from the stored plan revision hash. Older unclassified executions remain visible.
- **Training analysis distance** totals include the Watch distance only when accepted track edges cover recorded active time. Partial distances stay in the source list and do not enter the total. **Speed** uses eligible GPS distance and time for comparable completed executions. Mean session speed gives each session equal weight, while combined speed weights by the corresponding observed active time. The 3 km / 15 min and 6 km / 60 min example produces 9 km/h mean and 7.2 km/h combined.
- **Heart rate** reads the Watch's existing count, sum and maximum. The session average is calculated before display rounding. The longitudinal mean gives each qualified session equal weight and recorded maximum uses sample maxima, independently of GPS. Speed and heart-rate charts share corresponding eligible sessions when paired, with separate scales. Session timelines use timestamped observations when present.
- **Officiating** counts a match once under its existing match date and saved role and competition. Match Memory uses accepted start evidence. Legacy consultation includes a match with saved play evidence. Upcoming matches, unexecuted drafts and rehearsal-only data do not contribute. The three filters affect all Officiating views. Incomplete and conflicted matches with known start evidence remain identifiable, and unresolved match dates or unreadable records receive a scope notice.
- **Sporting events** reuse the Match Core effective goal, yellow-card, send-off and completed-substitution resolvers. Corrections and supersessions follow Core semantics. Verified goal totals require a proven score and a normal terminal transition. Positive known counts and verified totals are separate. A missing category proof cannot produce a verified zero. Coverage counts matches with evidence, rather than estimating how many real events were captured.
- **Preparation** associates the existing explicit warm-up link with the known match population. One linked execution contributes once, stays separate from independent volume and playing time, and remains accessible through the original Train and Match pages.

## Acceptance and dependencies

The local implementation covers period selection, an offline activity overview, training volume, eligible training distance and longitudinal speed and heart-rate analysis. It covers officiating distributions, supported known event statistics, supported verified goal totals, linked warm-ups, source navigation, coverage and methodology. The read-only integration does not create analytical copies of match or training records.

Match playing time and physical observations depend on the linked Watch evidence. The absence of that evidence remains explicit. Verified disciplinary and substitution totals need category-specific completeness evidence. The aggregation supports such evidence when available, including the requested 25 known / 18 verified / 4 of 7 / 4.5 average example. No average warm-up duration is displayed until its denominator is approved.

## Local gate

Exercise the module offline with previously synchronized complete and partial recordings. Check values and source links in both metric and record views, period preservation through navigation, and zero versus unavailable states. Cloud widget captures do not certify device rendering.
