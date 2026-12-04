# SSR-001A-R1 · Removed and replaced phone tests

Compared `apps/referee_phone/test` at live-043 `2c3c4a1d7dc30e4781782e525feb8d5bf3d54468` with this branch. Names below are the `test` / `testWidgets` titles that left the phone suite. Titles that only moved onto the next source line, and titles that still run, are not treated as removed.

FMobile sporting authorship was not restored. The deleted success journeys were not copied into a new suite, so the phone test count was not padded back up. Domain lifecycle, recovery, idempotency, and persistence stay in Match Core and the admitted persistence store. Future FWatch acceptance is the place for the phone integration journeys once a watch writer exists. That suite is not started here.

## Obsolete phone-specific behavior

These expected FMobile to author sporting history, or expected the legacy phone database to persist a live sporting document. That behavior is retired.

| Removed title | File |
| --- | --- |
| upsert and get round-trip the canonical match | `local_match_database_test.dart` |
| event + derived score + history write in one save | `local_match_database_test.dart` |
| New Match → Live Match → Kick-off → Goal | `widget_test.dart` |
| failed kick-off does not show started state | `widget_test.dart` |
| incomplete period start is recoverable without a second match start | `widget_test.dart` |
| Suspend match freezes Period 1 without a legacy pause | `widget_test.dart` |
| failed suspension does not show suspended state | `widget_test.dart` |
| Resume match continues Period 1 without legacy resume | `widget_test.dart` |
| failed resume stays suspended | `widget_test.dart` |
| End period freezes Period 1 without legacy half-time | `widget_test.dart` |
| Start Period 2 leaves the interval only after D1 | `widget_test.dart` |
| failed Period 2 start stays on the interval | `widget_test.dart` |
| failed period end stays on active Period 1 | `widget_test.dart` |
| End period 2 freezes the clock without finishing the match | `widget_test.dart` |
| failed Period 2 end stays on active Period 2 | `widget_test.dart` |
| MATCH_MEMORY goal commit does not add a legacy goal event | `goal_cutover_test.dart` |
| failed D1 goal commit does not add a legacy goal event | `goal_cutover_test.dart` |
| known score maps MatchTeamIds from team bindings | `goal_cutover_test.dart` |
| generation other than 1 cannot commit a Goal | `goal_cutover_test.dart` |
| Goal is denied when records exist without a generation-1 root | `goal_cutover_test.dart` |
| kick-off with bound integrity and no goals is KnownScore 0-0 | `goal_cutover_test.dart` |
| saved Goal stays saved when score refresh cannot be proven | `goal_cutover_test.dart` |
| captureAndCommit assigns sequences 1 then 2 | `authoritative_capture_test.dart` |
| recordId is independent from timestamp | `authoritative_capture_test.dart` |
| constructed record carries explicit principal scope and generation | `authoritative_capture_test.dart` |
| projection generation is supplied explicitly | `authoritative_capture_test.dart` |
| commit sends exactly one record to the durable store | `match_application_boundary_test.dart` |
| DurableCommitFailure is propagated as failure | `match_application_boundary_test.dart` |

The phone suite still refuses the corresponding FMobile calls. Those refusal titles are the replacement, not a second copy of the success path.

## Preserved domain invariant

The sporting rule still has a home. The phone file no longer drives it through an FMobile writer.

| Removed phone title | Where the invariant still runs |
| --- | --- |
| kick-off creates one MATCH_STARTED with allocated sequence; second MATCH_STARTED fails closed and does not consume a sequence; recordedAt does not choose sporting order; PERIOD_STARTED without MATCH_STARTED fails closed; PERIOD_STARTED with the wrong start id fails closed | `packages/forref_match_core/test/temporal_match_projection_test.dart` (`match start without a period is authoritative and incomplete`, `period 1 is active only with a causal match-start dependency`, `recordedAt does not choose the active period`, `period start without the match-start dependency is not running`). Sequence allocation and a failed commit that consumes no sequence: `packages/forref_match_persistence/test/origin_sequence_allocation_test.dart`, `sqlite_durable_match_store_test.dart` (`duplicate replay remains idempotent`, `origin-sequence conflict fails closed`) |
| end period writes one PERIOD_ENDED; wrong period, open suspension, and missing evidence write nothing; two active period starts make period end ambiguous; 45:00 stays active until the referee ends the period; two suspensions then period end freeze 25s | `packages/forref_match_core/test/active_period_elapsed_test.dart` (`45:00 is display information and does not end the period`, `period end freezes playing elapsed after two suspension cycles`, `45:00 does not end the period and an explicit end can be another value`) |
| formal suspension is one record on the active period lineage; duplicate suspension and early suspension write nothing; two open periods cannot be suspended; commit failure leaves the period running | `temporal_match_projection_test.dart` (`formal suspension stays on the active period`, `a suspension that misses the period lineage is not formal`) and `active_period_elapsed_test.dart` (`formal suspension freezes playing elapsed at the boundary`, `overlapping suspension starts do not invent playing elapsed`, `a second end of one suspension does not invent playing elapsed`) |
| resume closes the open suspension; resume without an open suspension writes nothing; a second cycle is 22s of play; reopen reconstructs every closed cycle | `active_period_elapsed_test.dart` (`resumption continues the frozen playing elapsed once`, `an end that misses the suspension lineage stays open`, `two suspension cycles sum playing segments and keep both intervals`, `an open final suspension freezes the summed playing segments`) |
| period end produces interval projection; reopen reconstructs interval and does not start period 2 | `temporal_match_projection_test.dart` (`period 1 ended with no later period produces interval-active projection`, `a later period start clears interval-active projection`) and `active_period_elapsed_test.dart` (`interval keeps final elapsed without an active period identity`) |
| start period 2 writes one record tied to period 1 end; period 1 suspension history does not enter period 2 elapsed | `temporal_match_projection_test.dart` (`period 2 that follows period 1 end is the active period`) and `active_period_elapsed_test.dart` (`period 2 elapsed uses its own anchor and ignores period 1`) |
| end period 2 writes one PERIOD_ENDED; threshold does not end period 2; explicit period 2 end at 45:00 is the referee boundary; ambiguous lineage does not end period 2; two period 2 suspensions freeze 26s | `active_period_elapsed_test.dart` (`period 2 end freezes 26s and leaves period 1 at 17s`, `an end during an open suspension does not invent final playing elapsed`) |
| NONE_REQUIRED, unresolved rules, additional playing phase, active period, open suspension, and shoot-out cases for terminal eligibility; eligible MATCH_ENDED; blocked MATCH_ENDED; duplicate MATCH_ENDED; failed MATCH_ENDED consumes no origin sequence; shoot-out after match end does not block MATCH_ENDED | `packages/forref_match_core/test/normal_match_end_eligibility_test.dart` (the eligibility cases by the same conditions, including `an existing MATCH_ENDED blocks a second normal end` and `eligibility projection and live match UI do not commit MATCH_ENDED`) |
| reopen reconstructs trusted started projection; reopen after both commits reconstructs period 1; reopen after MATCH_STARTED only stays incomplete; committed MATCH_ENDED reconstructs; MATCH_ENDED survives close and reopen; reopen keeps the frozen boundary | `packages/forref_match_persistence/test/sqlite_durable_match_store_test.dart` (`successful append survives close and reopen`), `origin_sequence_allocation_test.dart` (`close reopen continues from committed frontier`), `goal_capture_intent_admission_test.dart` (`after DurableCommitSuccess close reopen keeps record and intent`) |
| capture identity, principal, scope, and generation on a constructed record | Still required on every admitted `MatchRecord`. The phone suite no longer constructs a successful sporting record to prove the fields. Persistence commit tests carry `originDeviceId`, `originSequence`, and `integrity` on records that do commit |

These phone titles were reflowed and still run. They are not removed:

- `period anchor plus live evidence derives elapsed and ticking writes nothing`
- `reopen with a new continuity domain does not invent exact elapsed`
- `cut-over clock source does not read legacy elapsed or commit on tick`
- `composition root keeps storage separate from legacy Drift path`
- `command path derives no fixture finality and writes no legacy terminal`

Prepared baseline round-trip, configuration updates, and transfer tests stayed. A sporting document and a legacy event rewrite are refused.

## Future FWatch acceptance scenario

The integration shape of the removed phone journeys belongs on FWatch when SSR-001C/D provide a watch writer. They are not reimplemented on FMobile and they are not added as a dormant phone suite.

- Kick-off writes MATCH_STARTED then PERIOD_STARTED, a duplicate start consumes no sequence, and a failed period start retries without a second match start.
- Ending period 1, starting period 2, and ending period 2, including a failure that consumes no sequence and a clock threshold that does not auto-end.
- Formal suspension and resume cycles, including a failed resume that leaves the suspension open and a reopen that reconstructs closed cycles.
- MATCH_ENDED only from an eligible lineage, with a failed commit consuming no sequence and a reopen reconstructing the ended match.
- Goal capture that commits on the watch, survives a failed score refresh, and does not write a legacy phone event.
- `captureAndCommit` assigning sequences 1 then 2 on the watch origin.

## Added in this correction

These are boundary proofs, not replacements for the journeys above.

| Title | What it proves |
| --- | --- |
| direct table writes leave a historical legacy match unchanged | Typed writes, `batch`, comment-prefixed and `WITH` statements, `customSelect`, and `customWriteReturning` throw `ConfigurationFrozen`. The same refusals hold while an authorized configuration write is in progress. The historical row stays readable |
| application code does not open a sporting writer beside the guards | Feature and infrastructure Dart does not call those mutation APIs or `SqliteDurableMatchStore.open`, except the guarded database and the composition root that passes `SportingAuthoringAdmission.refused` |
| reopening FMobile composition stays refused while an admitted store can commit | A second phone composition cannot append. `SqliteDurableMatchStore.open` without the refusal still commits |
