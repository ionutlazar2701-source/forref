# AGENTS.md

Ref App is a football referee match app.

## Device operating model

Create on FMobile. Officiate on FWatch. Synchronize on completion.

FMobile creates the permanent match id and supplies teams, participants, rules, and configuration. It transfers a verified configuration to FWatch, receives sporting records, and provides reporting and historical consultation. FMobile does not generate sporting events.

FWatch receives match configurations, executes the match lifecycle, manages match time and phases, generates and persists sporting records, and returns sporting history to FMobile. FWatch does not create matches or invent teams, participants, or configuration.

The match id is a single permanent identity. Normal referee UI shows team names and match details. Zero Activation: a verified transfer is the assignment. There is no separate MATCH READY authority handoff before Watch use. Clock binding is implicit in the opened session. After a verified transfer, FWatch operates offline. Local deletion is optional and only when it is safe. Unsynchronized sporting history is not deleted.

This supersedes phone-based officiating as a fallback, the separate MATCH READY handoff as an operational prerequisite, and FD-02's phone-only initial capture-authority implementation. The historical sentences remain in the documents that recorded them. The decision is [docs/forref-execution/SSR-001A_AUTHORITY.md](docs/forref-execution/SSR-001A_AUTHORITY.md). The reviewed architecture is [docs/forref-execution/SSR-001_ARCHITECTURE.md](docs/forref-execution/SSR-001_ARCHITECTURE.md).

New Match Core, domain, and persistence work stay device-neutral. Do not encode the phone as permanent sporting authority, and do not remove the shared commit capability required by future FWatch execution or inbound replication.

Watch clients are native platform clients. No watch platform or device is production-certified by this policy.

No device may present match-critical Saved success without valid capture authority and the required certified local D1 contract.

Implementation sequencing may exercise shared Match Core before a watch client is complete. Sequencing does not give FMobile a sporting writer.

This repository is in **legacy cutover**: the Flutter shell is reusable; **`packages/match_core` is legacy** and must not define new Match Core semantics.

## Authority hierarchy

Read only what the task needs. Do not read `/docs` wholesale.

| Priority | Source | Use |
| --- | --- | --- |
| 1 | **This file** | Operational rules for every session |
| 2 | [docs/architecture-authority.md](docs/architecture-authority.md) | Frozen FORREF Match Core index (ADR-001→018), flow, prohibitions |
| 3 | **Current code + tests** | What the repo actually does today (legacy truth) |
| 4 | Task-specific UX/product docs | Mechanics only — not Match Memory authority |
| 5 | Legacy docs (bannered) | Historical reference for the old mutable aggregate |

Upstream contracts (frozen outside this repo): **FORREF Match Core Architecture v1.0** (18 ADRs), **Match Operating Model v1.0**, **Domain Clock Policy v1**, **Product Failure Suite v1**, **SC-1→SC-5 Corruption Contract**. The index in `docs/architecture-authority.md` maps them; do not reopen without reporting an explicit contradiction.

## Frozen Match Core rules

Non-negotiable for **new** Match Core work:

- **Match Memory** = immutable authoritative **Match Records**. Current match state = **deterministic, rebuildable, disposable projection**.
- Committed records are **never mutated or deleted** to correct history. Correction and legal supersession create **new** records.
- **D1 durable commit** completes **before** any successful **Saved** acknowledgement. Saved cannot mean RAM, queue, API accepted, Firestore accepted, Bluetooth sent, or phone received.
- After a verified transfer, FWatch is the autonomous capture device. Match-critical capture on that device requires **no phone, network, cloud, Firebase, or peer**. FMobile does not perform that capture. Current operation eligibility still applies on the capture device immediately before a sporting commit: derived admission is not permanent write permission. Offline autonomy, durable provenance, temporal integrity, and D1 remain in force.
- Timer rendering and clock checkpoints are **not** temporal authority. Temporal truth derives from authoritative temporal transitions, evidence, domain clock policy, and temporal corrections.
- **Replication** exchanges immutable Match Records. **No Last Write Wins.** Replication does **not** transfer sporting capture authority.
- Schema upgrades must **not** rewrite historical record semantics.
- **Snapshots** are optimization only — never authority.
- During legacy cutover: **exactly one writable Match Authority**. Legacy `Match` / `MatchSession` and new Match Memory must not both accept writes for the same match.
- New Match Core must **not** depend on legacy `package:match_core`, Flutter, or Firebase.

## Cursor execution discipline

- **Current code and tests** = implementation truth for legacy behavior.
- **Frozen architecture / domain docs** (via `architecture-authority.md`) = intended semantics for new core.
- **Historical legacy docs** (`docs/architecture.md`, `docs/data-model.md`, etc.) = reference only — see their banners.
- Use **compact delta execution briefs**; do not re-audit the whole repo unless asked.
- Do not reopen frozen decisions without reporting an explicit contradiction to the user.
- Do not treat ChatGPT/Gemini notes as source of truth.

## Product invariants (still valid)

- **Device model.** See Device operating model above. FMobile prepares and consults. FWatch officiates. Implementation order may be phone → Wear OS → watchOS → Garmin → Zepp last. That order is sequencing, not permission for FMobile to author sporting records.
- **Offline-first.** Local save on the recording device; cloud is later replica, not capture gate.
- **Phone stack:** Flutter + Drift + SQLite shell. **New** Match Core: pure Dart, no Flutter/Firebase.
- **i18n:** RO + EN; English fallback; no hardcoded UI strings.
- **Watch clients:** native only (Kotlin + Wear Compose; SwiftUI). Flutter is not a watch target.
- **MVP UX:** FMobile prepares the match and consults its history. FWatch records kick-off and the rest of the match. Full time ≠ Finish. No billing in match engine. Paid launch: [docs/pricing.md](docs/pricing.md).

## Task-specific reads

When the task touches these areas, read the named doc — not the full tree:

- Live Match UX → [docs/ux-live-match.md](docs/ux-live-match.md)
- Setup / full time / summary / PDF → [docs/ux-pre-post-match.md](docs/ux-pre-post-match.md)
- Scope → [docs/mvp-scope.md](docs/mvp-scope.md)
- Platforms → [docs/platforms.md](docs/platforms.md)
- Product identity → [docs/product.md](docs/product.md)
- Open items → [docs/open-decisions.md](docs/open-decisions.md)
- Foundation freeze candidate (Product Command acceptance pending; WAVE 1 not authorized). FD-02 is superseded for the operating model by SSR-001A → [docs/forref-development/FOUNDATION_FREEZE.md](docs/forref-development/FOUNDATION_FREEZE.md)
- Founder authority model → [docs/forref-execution/SSR-001A_AUTHORITY.md](docs/forref-execution/SSR-001A_AUTHORITY.md)

## Open-decision protocol

If a task requires an item in [docs/open-decisions.md](docs/open-decisions.md) (visual design, Firebase project IDs, pause-confirm tests):

1. Stop.
2. Ask the user.
3. Do not invent a default and proceed.

## Legacy code

`packages/match_core` and `apps/referee_phone/lib/match/match_session.dart` implement a **mutable Match aggregate**. That is legacy. Do not extend it for new authority semantics. New work goes in a **separate package** behind a single commit port (see Legacy Reconciliation Audit 001).

When code exists, keep **task-relevant** docs in sync with behavior. Do not silently reopen frozen architecture; the user must say so.

## Cursor Cloud specific instructions

- Run `./tool/verify_cloud.sh` from the repository root before reporting **COMPLETE**. Do not report complete when verification fails.
- Cloud environments are **Linux**. Use repository-relative paths; never assume Windows drive letters, `C:\...`, or backslash-only path handling.
- Never weaken Match Core, D1, authority, temporal, integrity, or fail-closed invariants for cloud convenience.
- Never modify SQLite durability settings (`journal_mode`, `synchronous`, etc.) merely to make cloud tests faster.
- Do not claim physical-device, field, or signing certification from cloud execution alone.
- Hardware- or credential-dependent tasks must report **`LOCAL GATE REQUIRED`** — see [docs/local-gates.md](docs/local-gates.md).
- Do not attempt Garmin/watch deployment or on-device validation as cloud verification.
- Do not treat cloud VM performance measurements as phone or watch performance certification.
- Use isolated temporary directories for file-backed tests; do not depend on founder-specific filesystem state.
