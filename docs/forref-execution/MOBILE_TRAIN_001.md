# FORREF Mobile Train Module 001

The Train module is delivered on `codex/mobile-train-001`, based on Mobile Matches revision `589974ad902fb086a380d59f5195a37326a5ae4d`. Mobile handles preparation, local organization and analysis. Watch runs training independently and records observations. The physical acceptance gate remains open.

## Screens and behavior

| Screen | Delivered behavior |
| --- | --- |
| Train | New Training, saved drafts, Next Session, My Plans, Template Library, Training History, This Week and Latest Session. Scheduled activity and recorded activity appear independently. |
| Training Builder | Create and update named plans, set a category and optional date, add timed or manually completed activities, review duration, and save offline. Individual blocks support presets, custom activity names, optional instructions, duplication, deletion and reordering. A repeat group has one level and repeats every child, including the final recovery. A block awaiting manual completion makes the total planned duration unknown. |
| My Plans and Plan Details | Search, filter, sort, review the expandable structure, save an independent duplicate, archive, prepare for Watch and browse the corresponding execution history. A category change starts a new revision so historical categorization stays bound to its original revision. The schedule has one optional date per reusable plan. |
| Template Library | Browse, filter, search and preview six starter plans. Using a template opens a copy with its own local identities and editable structure. |
| Watch Preparation | Validate against the existing plan schema, snapshot step limit and 16,000 UTF-16 code-unit Watch storage limit. Offer the reviewed revision to the verified watch association. Distinguish an offer with unconfirmed storage from an exact Watch storage receipt. |
| Training History | One entry per recorded execution ID, including interrupted executions. Search, date range and category filters, list and calendar, separate results, selection of two executions for comparison. Records synced before this module may have no known category. |
| Session Details | Review the original snapshot, planned and observed durations, completed repetitions and each activity's observed status. Show eligible GPS segments and fix density, accepted Watch distance and top speed, sampled movement by activity, heart-rate aggregates, and measurement coverage. |
| Session Comparison | Select two distinct executions. Compare known durations, movement with sufficient coverage and eligible aggregate heart rate. Compare matching completed intervals and calculate descriptive signed and percentage differences. A zero reference leaves the percentage unavailable. |
| Match Details → Warm-up | Assign a saved plan to a prepared match, view its pinned revision, prepare it through the same Watch exchange, and link an eligible recorded execution explicitly. Both modules read the same execution. |

## Evidence and existing dependencies

- The plan, execution and training exchange v1 formats remain the existing formats. Schedule, drafts, categories, target-scoped receipts and match warm-up links use local Mobile storage. A receipt belongs to one verified association, watch installation and plan revision. Older unscoped offers and receipts require a fresh offer to confirm storage on the selected watch.
- Watch preparation and result import use the existing debug-gated training exchange. The Phone listener's availability establishes the local endpoint. The exact Watch receipt establishes verified storage. The existing protocol has no separately acknowledged received-only milestone. Interruption stays unresolved until the receipt returns, and the same plan revision can be safely offered again.
- Large plan queues transfer in batches. See [current sync and recovery](SIMPLE_DATA_EXCHANGE.md#current-sync-and-recovery) for retry, GPS track checks and the different result retention options on Watch.
- An active Watch execution owns its expanded plan snapshot. Editing or offering a plan does not update that snapshot. The existing Watch file limit also applies to runtime data such as pauses and measurements, so static compatibility cannot guarantee capacity for arbitrary future recording data.
- The current payload carries heart-rate sample count, sum and maximum. Heart-rate charts, missing time periods, per-block values and interval heart-rate comparisons require timestamped evidence. The results show the available aggregates and identify this limit. Session aggregate comparison requires completed matching structures and equal sample counts and is scoped to the observed samples.
- GPS fixes support a neutral route and fix-density view. Chart geometry follows stored segments. Observed distance and average speed use eligible edges within each activity window, and no edge crossing a gap or activity boundary is estimated. Full-coverage movement differences are withheld when coverage cannot be established. The format does not supply pitch alignment.
- The Watch result identifies the plan and revision. The user supplies the match association by explicitly selecting an unlinked execution of the pinned plan revision. The link persists independently from official match records, Match Memory and the clock. Once a recording is linked, its attribution is retained.

## Verification

| Check | Evidence |
| --- | --- |
| Mobile storage and projection | 11 focused Dart tests passed. Coverage includes 36-minute repeat arithmetic, manual duration, Watch capacity, draft restart, exact target-bound receipt replay, immutable history, malformed storage, partial execution, GPS segmentation, comparison and unique warm-up linkage. |
| Existing Watch training behavior | Six targeted Node tests passed for Watch pages, restart, sensor coverage and result sync. |
| Workspace regressions | `verify_cloud.sh` passed static analysis and all 441 Match Core and 130 Persistence tests. Bootstrap, Flutter analysis, and Flutter tests were blocked by HTTP 403 while fetching the pinned Flutter engine stamp. Standalone Dart analysis of Mobile uses the available Flutter framework sources. |
| Mobile widget and physical acceptance | The builder and history comparison widget tests and existing Mobile training suite require the pinned Flutter engine. Phone and Bip 6 verification remains pending. |

## Local gate

1. Run the existing Mobile training tests and the added widget tests with the pinned Flutter SDK.
2. On Mobile offline, create the 36-minute repeat example, save a draft, relaunch, save the plan, and verify Next Session, the weekly calendar, plan search, templates, archive and comparison navigation.
3. On the existing paired debug build, prepare the plan, interrupt the exchange before its storage receipt, reopen Mobile and retry. Confirm that only the exact revision and target can become confirmed. Offer a revised plan during a paused Watch execution and verify that the active session retains its original steps.
4. Sync a completed session, an interrupted session and one with missing GPS or heart rate. Retry sync and confirm that each original execution appears once with correct coverage. Compare distinct recordings and verify available deltas and unavailable states.
5. Associate a warm-up with a prepared match, run it independently on Watch, and link its exact execution. Confirm the same execution opens from Match Details and Training History and cannot be linked to a second match.

```sh
cd apps/referee_phone
flutter test test/train_module_flow_test.dart test/train_module_test.dart test/training_session_test.dart
```
