# Train and Officiate screen loading

Both apps can open local activities while the peer is offline. The following optimizations affect presentation. A preview never establishes the right to start, edit, record, acknowledge or delete anything.

## Watch

| Operation | First visible data | Work required before an action |
| --- | --- | --- |
| Officiate list | Last known labels, or a loading screen and the first four verified received matches | Check the selected document in its own scope. Legacy assignments retain their existing selection and admission checks. |
| Received match | The row label changes in place before navigation. The detail screen shows teams while checking storage. | Read installation, receipt, document and ordered journal. A yielded replay checks the current file names, identity, document and receipt again before publication. Each write and export still validates the full journal synchronously. |
| Events and archive | The current visit supplies the verified display state. Hiding the page retires it. | Transfer and cleanup retain their independent receipt and chain checks. |
| Train list | Local summaries. Lists over eight rows use native scroll cells. | The plan preview reads the selected plan first. Commands wait for the full execution inventory. Start also rechecks the selected revision, active sessions, timing and persistence. |
| Live training and results | The initial validated execution feeds the first tick. Duplicate show callbacks reuse the active refresh. | Time is projected on each tick. A checkpoint skips a track write only if a fresh read matches every serialized byte, including breaks. Execution and timing evidence are still persisted. Submission and removal recheck the selected result. |
| Sync | The page shows the current phase and checks for cancellation between groups. | A directory inventory skips replay for unstarted matches. Every journal candidate still passes full validation. Each message and acknowledgement keeps its normal identity and durability checks. |

The display reader yields after eight units or the first unit that takes the group over eight milliseconds. A single platform read or hash can exceed the budget. A missing timer uses the synchronous fallback. Page tickets suppress late callbacks. The document memo compares exact stored envelopes and both IDs. It retains up to three entries with 24,000 total envelope characters and 20,000 per entry. These limits exclude parsed objects. The live training memo lasts one visit and requires an identical read of at most 16,000 characters.

## Mobile

- One SQLite read transaction assembles the configuration list in three ordered reads. Review adds two reads for origins and issued payloads. Single-match details use five queries filtered by ID. Search still spans the full catalog. Match Memory projections, activity receipts and rehearsal replica checks remain independent.
- Known single-match notifications refresh the affected row. Concurrent changes, pairing changes and unknown scopes trigger a full refresh. Inactive primary tabs defer new reads until selected. A screen with pending requests publishes its latest read. No synchronization messages are coalesced.
- Train, Home, Performance and account views share a display index scoped to a storage instance. A write attempt invalidates the appropriate version, including on failure. Rebinding after resume and explicit diagnostics invalidate the display data. Pending history reads for superseded versions are discarded. Transfer, editing, import and durable read-back continue to read storage directly.
- The existing JSON history is still a single file. At 128 KiB and above a Dart isolate reads, decodes, validates, sorts and indexes it. A loaded index retains the decoded executions, including GPS arrays. Block and movement calculations are lazy. Movement searches ordered fixes within each segment and excludes edges across gaps and interval boundaries. The aggregate file is still rewritten and verified on import.
- List work still scales with the number of records and the size of their evidence. This change introduces no database migration, new authority, clock policy, synchronization protocol or official match return.

## Verification

Run `./tool/verify_cloud.sh` from the repository root, `flutter test --no-pub tool/exchange_smoke_test.dart` in `apps/referee_phone`, and `npm test` plus `node test/benchmark_screen_open.mjs` in `apps/forref_watch_zepp`. The Node benchmark drives real page callbacks with simulated routing, timers, storage and widgets. Its first-paint time measures the callback that submits a label. It cannot measure physical display latency.

**LOCAL GATE REQUIRED** for Android and Bip 6. Enable `globalThis.forrefLoadingTrace = true` only in a local diagnostic watch build. Collect `FORREF_SCREEN` stages from tap through label, page initialization, build, storage and ready or blocked. These wall-clock samples contain no activity identifiers and never drive sport time. Use video to check the first visible frame and the interval before the tap callback.

Collect at least 30 cold and warm opens per scenario. Include a disconnected phone, ongoing Sync, rapid Back and reselection, large rosters, 0/26/100 journal steps, 1/20/60 plans, a live session, and a 1,200-fix track. Measure p50 and p95, longest unresponsive interval, peak memory, battery, sensor restart and recovery after forced termination during a checkpoint. The targets for a new match or simple plan are p95 below 100 ms to visible feedback and below 500 ms to a validated action. Physical acceptance remains open.
