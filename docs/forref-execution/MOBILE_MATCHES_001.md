# FMobile Matches Module 001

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
| 5 · Preparation and transfer status | Implemented through the existing controlled offer, issued document and legacy configuration receipt evidence. The current Match Document transport cannot confirm official Watch storage. An offer is transient and an issued document remains storage-unconfirmed. |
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
