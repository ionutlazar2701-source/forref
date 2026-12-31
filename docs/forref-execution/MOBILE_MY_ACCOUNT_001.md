# FORREF Mobile My Account Module 001

My Account and Devices & Sync open from the main application header. The old Settings route opens My Account. This work builds on the delivered Performance revision and uses the existing Match, Train and Watch application boundaries.

## Delivered screens

| Screen | Delivered behavior |
| --- | --- |
| My Account | The profile header opens the full editor. The Profile row edits the two structured name fields together while preserving optional metadata. Existing name-only records use the full editor. The menu retains the advanced personal, device, data and support destinations and locally observed attention items. |
| Referee Profile | First and last name, optional country, association, primary role, level and year. Required-field and year validation, save confirmation and unsaved-change protection. Match Configuration's Select Myself reads the structured profile or an existing legacy name and copies it into the selected fixture role. Profile changes affect future use. |
| Appearance & Localization | Light, Dark and System appearance. System, English and Romanian language. 24-hour and 12-hour presentation. Metric and imperial units for distance, speed and pace. A preview uses example data. The qualifying clock, raw measurement evidence and user-entered text are independent of presentation. |
| Devices & Sync | Existing visual-code association on eligible debug builds. An associated installation, its local nickname, the latest observed communication, transfer evidence and current reachability are distinct. The contents sheet reads the latest accepted inventory for that installation. The menu retains association, diagnostic, device and transfer history actions, plus existing Match and Train destinations. |
| Transfer History and Device Capabilities | Local chronology of newly observed Watch exchanges. Exact training storage receipts and accepted result receipts retain their association, device and record identity. Match Document preparation is shown without a claim of Watch storage. Capabilities are scoped to demonstrated observations. |
| Watch Preferences | A local draft for elapsed or remaining time, continuous or period-relative second-half display and language. The preview shows the requested second-half examples, after-regulation behavior and temporal uncertainty. The previous elapsed setting remains retained when Remaining is selected. |
| Data & Privacy | Measured sizes for recognized local files, including profile and settings. Physical measurements embedded in training are counted once. Android permission inspection and a System Settings shortcut. The page links to canonical records and explains available data ownership options. |
| Backup & Restore | Proposed Full and Essential scope, Watch-only record exclusions, destination and recovery requirements, and clearly unavailable creation/restoration actions. |
| Diagnostics & Recovery | Read-only checks for local records, Match Memory conflicts, known pending offers and existing receipt evidence. A completed check time, links to affected records, and a Lost Watch view. Preview and explicit Android share chooser for a technical summary. |
| Field Guide, Help and About | Searchable offline guides in English and Romanian, contextual troubleshooting, installed Android version and build code when available, privacy information and Flutter's third-party licence view. |

## Accepted scope and dependencies

- Fundamental operations work with a local profile. No online account is required. Existing name-only data remains readable without guessing first and last names. Licence-number capture awaits a data protection policy.
- Appearance, language, time and units are stored separately from sporting and training records. Mobile uses these settings across Matches, Train and Performance. If no Mobile unit preference exists, the previous Performance-only preference supplies the initial unit. The season remains in the existing Performance file.
- The visual-code exchange and transfers retain their existing debug-build gating. Confirmed contact is historical evidence. It does not imply a currently connected Watch. Verified installation identity does not establish hardware model, Watch app version, available device storage, operational readiness or D1.
- Mobile can inspect returned results and existing evidence. The Watch initiates result transfer. The current Watch training exchange removes its local copy after Mobile acknowledges receipt, so the Mobile receive workflow that retains both copies remains unavailable. There is also no verified remote inventory for active executions or unresolved Watch-only records. Safe removal, lost-device retirement and replacement authority remain gated.
- A draft can be offered through the existing display preference queue. Only a matching inventory confirms the requested time mode, second-half display and language. Orientation, timeout, wake behavior, haptic controls and personalized alerts have no established configuration contract at this boundary.
- The monitor records the association, both installation identifiers and the current inventory sequence when opened or retried. Success requires a newer, complete, accepted inventory. Individual offers require the issued match, the exact plan ID and revision hash, or all requested preference values. A general exchange requires a summary. Activity history can indicate progress only. Closing the monitor leaves the transport running.
- The numbered Figma variants A01–A32, D01–D08 and S01–S38 use the shared Flutter views in a test harness. Demonstration text, device model, Bluetooth state, permissions, progress phases and failure causes supplied by visual fixtures are never used as production evidence. H01–H45 retain their original layout and use 4× exports of the same Home symbols.
- Transfer history records observable events from this revision forward. Older activity and recovery operations require existing persisted evidence. A local offer has no verified remote outcome, and failure to save UI history cannot change a protocol acknowledgement.
- Recognized files are measured directly. Free space, temporary-data scope and records outside the inspected stores are identified as unknown. Structured exports, destructive cleanup, protected backups, restoration and permanent removal await the relevant evidence or policies. Support contact, release notes, legal terms and verified developer information require configured sources.

The implementation supplies the available local administration and presentation functions. Acceptance for remote preference application, safe Watch retirement, non-deleting synchronization, approved data export/backup/removal and full Android/Watch operation remains open.

## Verification

- Run `./tool/verify_cloud.sh` from the repository root. For component and flow screenshots, set `ACCOUNT_SCREENSHOTS` to an existing output directory before running the widget tests. Files prefixed with `live-` capture production screens during widget interactions using isolated test storage and test inventories. These are software tests.
- **LOCAL GATE REQUIRED** for the Android build, native permissions and share chooser, and Bip 6. Start Mobile offline, create a profile, verify Select Myself copies it into a new match, and check theme, language, clock format and units across restart. In the existing debug build, confirm the visual-code flow and exact training storage receipts with the Watch. Inspect the Waiting, Limited Visibility and unavailable states before exercising the diagnostic preview and Android share chooser.

```sh
cd apps/referee_phone
flutter test test/account_hub_flow_test.dart test/account_transfer_evidence_test.dart test/account_visual_test.dart test/home_visual_test.dart
flutter test test/my_account_flow_test.dart test/my_account_store_test.dart test/performance_flow_test.dart test/train_module_flow_test.dart
flutter build apk --debug
```
