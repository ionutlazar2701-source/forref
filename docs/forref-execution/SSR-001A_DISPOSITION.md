# SSR-001A · Disposition

Implementation slice on `cursor/ssr-001a-governance-4ae8`, branched from live-043 `2c3c4a1d7dc30e4781782e525feb8d5bf3d54468`. Architecture documents carried from `0a032e27875d2fec4f61e1b96139b2a704af08bf`. This slice is governance and the FMobile authoring freeze. It does not implement SSR-001B–E.

## Disabled authoring paths

| Path | Disposition |
| --- | --- |
| `MatchApplicationBoundary.commitKickOff` | Returns `KickOffAuthorityRejected` (`sporting-authoring-refused`). No store call |
| `commitGoal`, `commitMatchStarted`, `commitPeriodStarted`, `commitNextPeriodStarted`, `commitTemporarySuspensionStarted`, `commitMatchEnded`, `commitPeriodEnded`, `commitTemporarySuspensionEnded`, `captureAndCommit`, `commit` | Return `DurableCommitFailure` with the same reason. No store call |
| FMobile-opened `SqliteDurableMatchStore.commit`, `commitAtNextOriginSequence`, `commitGenerationOneAuthorityRoot` | Return the same refusal before a transaction. `MatchApplicationComposition` opens the store with `SportingAuthoringAdmission.refused` |
| `MatchSession.kickOff`, `pause`, `resume`, `halfTime`, `startSecondHalf`, `extraTime`, `fullTime`, `undoFullTime`, `finish`, `setAddedMinutes`, `saveEvent`, `updateEvent`, `undoLastSave` | Reach `LocalMatchDatabase.upsertMatch`, which refuses a sporting projection change |
| `LocalMatchDatabase.upsertMatch` | A new row must be a prepared baseline (`setup` or `ready`, 0–0, no events, no history, clock stopped). An existing prepared row may change between `setup` and `ready`. Any other sporting difference is refused. An unchanged sporting projection may still update configuration |
| `AppRouter` `/live` | Still opens Live Match for consultation. Kick-off, goal, pause, period, added-time, undo, and finish controls are not in the tree. The page shows the awaiting-watch sentence. Summary no longer finishes the match |
| Settings debug bridge, restore, and enroll/pairing | No sporting commit was found. Restore still restarts listeners. Pairing still creates a prepared match. The activation protocol is unchanged |

Shared `SqliteDurableMatchStore.open` without the refusal still commits. Persistence tests and a future watch or replica receiver use that opener. The phone repository does not.

## Component matrix

| Component | This slice |
| --- | --- |
| FMobile preparation, competition rules, crew, and transfer | Kept |
| Watch-lock transaction used by the current transfer | Kept. It is not the public phone authority-root API |
| Typed and legacy sporting writers on FMobile | Refused |
| Historical reads and projections | Kept |
| Shared Match Core and the admitted store | Kept |
| Activation protocol, global lifecycle owner, clock engine, new event types | Not changed |
| SSR-001B assignment catalogue, SSR-001C session routing, SSR-001D official memory, SSR-001E receipt and deletion | Not started |

## Remaining for SSR-001B

- Replace the separate activation and selected-lock step with the verified assignment, without removing historical readers.
- Versioned complete configuration, including participants, while keeping the v1 canonical reader.
- Per-match catalogue that does not use the global lifecycle owner as admission.
- Refuse a new watch stream for a match whose history is an incompatible phone-produced stream.
- Standardize sporting file classification the way live-043 classified lifecycle files.
- The host recovery and allocator findings in the reconnaissance stay open. They are not fixed here.

## SSR-001A-R1 corrections

Baseline `a49e346687f25c419167231926ef4e7b63f4918c`. SSR-001B–E stay on hold. No activation redesign, no clock redesign, and no new sporting semantics.

| Item | Disposition |
| --- | --- |
| AR-55 Governance consistency | **Corrected.** `AGENTS.md` no longer says the phone app performs local match-critical capture after Match Ready, and it no longer says kick-off starts on the phone. After a verified transfer, FWatch is the autonomous capture device. Current operation eligibility, offline autonomy, durable provenance, temporal integrity, and D1 stay in force on that device. The same MVP sentence in `.cursor/rules/product-context.mdc` matches. Historical product documents were not rewritten |
| AR-56 Preserve regression knowledge | **Recorded.** [SSR-001A_TEST_INVENTORY.md](SSR-001A_TEST_INVENTORY.md) classifies every phone test title removed since live-043 as obsolete phone-specific behavior, a preserved domain invariant with its current home, or a future FWatch acceptance scenario. Reusable lifecycle, recovery, idempotency, and persistence scenarios stay in Match Core and the admitted store. FMobile authorship was not restored. Test count was not padded |
| AR-57 Persistence boundary enforcement | **Enforced.** `LocalMatchDatabase` grants a zone-scoped configuration token only around the prepared-baseline write, and a separate schema token only while creating tables and applying the foreign-key pragma. Insert, update, delete, batch, and custom SQL require one of those tokens. The guard does not classify SQL text. `customSelect` and `customWriteReturning` are not a write channel. A caller outside the configuration zone is refused while that write is in progress. Shared `SqliteDurableMatchStore.open` remains admitted. A historical legacy row planted outside the guarded API stays unchanged and readable |
| AR-58 Retire phone officiating controls | **Retired from normal navigation.** Live Match and Summary no longer show controls that would fail on purpose. Clock, score, and event consultation stay. Setup and the Live Match route stay for preparation and historical reading. The awaiting-watch sentence is localized in English and Romanian |
