# SSR-001A · Founder authority model

**Status.** Architecture Decision. Accepted for implementation from the Founder order on SSR-001A. The reviewed architecture is [SSR-001_ARCHITECTURE.md](SSR-001_ARCHITECTURE.md) at `0a032e27875d2fec4f61e1b96139b2a704af08bf`, carried unchanged. The implementation baseline is PR #110 `2c3c4a1d7dc30e4781782e525feb8d5bf3d54468` (live-043).

## Decision

Create on FMobile. Officiate on FWatch. Synchronize on completion.

FMobile exclusively creates matches and the permanent match id, supplies teams, participants, rules, and configuration, transfers match configurations to FWatch, receives sporting records, and provides reporting and historical consultation. FMobile does not generate sporting events.

FWatch exclusively receives match configurations, executes the match lifecycle, manages match time and phases, generates and persists sporting records, and returns sporting history to FMobile. FWatch does not create matches or invent teams, participants, or configuration.

Additional settled points:

- One permanent match id. Normal referee UI shows team names and match details. The match id stays internal to routing, storage, and diagnostics.
- Zero Activation. A verified transfer is the assignment. A separate MATCH READY authority handoff is not an operational prerequisite.
- Clock binding is implicit in the opened session.
- After a verified transfer, FWatch operates without the phone, network, or cloud.
- Local deletion is optional and only when the deletion policy says it is safe. Unsynchronized sporting history is not deleted.

## Supersedes

These sentences stay in the documents that recorded them. They are not the operating model after this decision.

- Phone-based officiating as a fallback, including the product rule that a phone with no watch must complete every in-match workflow.
- A separate MATCH READY authority handoff before Watch use.
- FD-02 in [FOUNDATION_FREEZE.md](../forref-development/FOUNDATION_FREEZE.md): a phone-only generation-1 MAIN_REFEREE capture-authority root as the initial implementation of the new operating model.

## Preserved

- Device-neutral Match Core. The phone is not encoded as permanent sporting authority, and the watch is not encoded as the only future reader of Match Memory.
- Durable authority provenance: principal, origin device, scope, and generation stay on each record.
- Immutable sporting records. Correction and legal supersession create new records.
- Deterministic, rebuildable projections.
- Temporal integrity under Domain Clock Policy. Timer rendering and checkpoints are not temporal authority.
- D1 durable commit before Saved.
- ADR-001 through ADR-018, as indexed by [architecture-authority.md](../architecture-authority.md). This decision does not reopen them.
- Historical architecture text. This file records the supersession. It does not rewrite those documents in place.

## Application consequence in this slice

FMobile's application boundary, the FMobile-opened durable store, the legacy match session, and the legacy database refuse new sporting writes. Reads, match preparation, configuration transfer, and the watch-lock transaction used by the current transfer path remain. The shared store, opened without the FMobile refusal, still commits. That capability is reserved for future FWatch execution and for a later inbound replica receiver. It is not an FMobile authoring path.

SSR-001B through SSR-001E are not this decision's implementation.
