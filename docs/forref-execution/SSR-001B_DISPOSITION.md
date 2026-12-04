# SSR-001B disposition

Implementation on `cursor/ssr-001b-zero-activation-4ae8`, branched from SSR-001A `26f554b20a1d533dac1377466cebb6dbb8ee917d`. The architecture remains PR #114. SSR-001B-R2 corrects the transfer boundary. A verified v2 assignment is required. A historical v1 configuration is not opened and is not downgraded into an assignment.

Physical Bip 6 qualification is **LOCAL GATE REQUIRED**. Cloud execution does not certify a device.

## Component disposition

| Component | Disposition |
| --- | --- |
| `forref.watch-provision.v1` reader | **Kept.** Historical documents still parse. A v2 envelope is rejected by that reader. |
| `forref.assignment.v2` | **Required for the operational transfer and for Pre-Game.** The canonical binds schema, matchId, recipientInstallationId, principalId, generation 1, both teams, participants, half duration, and competition rules. The digest is the sha256 of that canonical. |
| Participant fields | **participantId and teamId are supplied.** name, shirtNumber, and role are in the canonical and are null when the phone did not have them. Shirt is an integer 1–99 or null. Role is `starter`, `substitute`, or null. This is not a complete roster. |
| `VerifiedAssignmentStore` | **One serialized file per matchId, written and read back before the v1 stage is prepared and before `listenForTransfer`.** Issuance reads the saved configuration, then reads it again, and publishes only when both reads have the same signature. The same canonical replays and is not rewritten. A different recipient, principal, or canonical is refused and does not replace the file. A failed rename leaves the primary unpublished so the same canonical can be retried. A lost or mismatched acknowledgement does not delete the file. |
| Quarantine | **Blocks export.** A quarantined committed row refuses the transfer with `quarantine` before a new assignment file is published. |
| Verified receipt | **The Side Service POST body carries** assignmentHash, principalId, and recipientInstallationId when the watch receipt has all three. An incomplete or unreadable set is not posted. A historical acknowledgement with none of those fields stays a v1 body. On the transfer route the phone refuses an absent or unreadable assignment instead of acknowledging v1. The receipt must match the stored canonical and the assignment digest retained in the transfer registry. No second activation handshake was added. |
| Phone sporting writers | **Unchanged refusal.** `captureAndCommit` still returns `sporting-authoring-refused` and does not reach the store. |
| `openAssignedPreGame` | **Requires a verified v2 assignment bound to that match's own root and admission, and to the digest file written with that assignment.** The digest is `forref_assignment_v2.<matchId>.digest`. A changed canonical whose v1 hash is unchanged is `conflict`. A missing digest is `assignment-digest` until the same canonical is transferred again, which writes the digest and does not rewrite a matching canonical. Absent v2 over a readable v1 root is `historical-v1`. Missing, incomplete, corrupt, and unreadable assignment evidence are distinct refusals. The lifecycle owner and the shared registry are not read for this check. |
| Historical evidence | **Journal, witness, ledger, and frontier for every supported namespace** (experimental `forref_watch_controlled_match_v1`, UTC score, match memory, start, and capture), plus declaration, draft, goal, and designation names. Classification reuses the read-first lifecycle reader. Empty is `history-empty`, a ledger or frontier that does not match its frame is `history-corrupt`, an unreadable file is `history-unreadable`, and proven absence continues. A present match-scoped file is `incompatible-history`. Bytes are not rewritten, deleted, or promoted. |
| Installation continuity | **Surviving assignment and match-scoped sporting files block a new installation id.** An unreadable directory listing is `listing-unreadable`, not an empty device. Clock-only files still allow a fresh id. |
| Operational catalogue | **Rebuilt from each match's assignment, root, and admission.** A malformed assignment or a corrupt registry file does not hide the other matches. Duplicate assignment digests are omitted. A missing assignment does not invent teams. |
| Select and Hub | **The selected matchId is the only entry context.** Open Match does not call the legacy lifecycle. Warm-up, incident, and kick-off stay on this screen and do not navigate. SSR-001C owns those actions. |
| Clock, kick-off commit, sporting event types | **Not redesigned.** |

## Migration

No uninstall and no storage clear. The v1 provision root and admission marker stay the configuration read-back. The assignment file is additive. A 1.0.44 assignment without shirt and role keys does not satisfy the canonical and is incomplete, not a silent v1 open. A 1.0.45 assignment without a `.digest` file does not open until the same canonical is transferred again. That replay writes the digest and leaves the matching canonical in place. A changed canonical is a conflict and the old file stays. A corrupt assignment for match A refuses only A. Matches B and C keep their own files. An incompatible sporting file refuses that match and is left on disk. There is no reassignment and no deletion API.

## Package

Watch stamp `ssr-001b-r2`, version `1.0.46`, code `46`, app id `29566`. `BUILD_REV` is the functional commit `8e650cc359ec16b3d0e87ea69f852d1c878b5a0b`. Zeus CLI `1.10.3` built Amazfit Bip 6 sources `9765120`, `9765121`, `10158337` at 23:32 Europe/Bucharest on 4 Dec 2026. The package is `apps/forref_watch_zepp/dist/29566-FORREF-1.0.46-20261204213224.zab` (998070 bytes, sha256 `b80726d56a7724da694c738463cc2815a6036b2328d243ce46dc5d6cf761a9c6`). It is not committed. The device bundle contains `ssr-001b-r2` and that revision in the app and side-service bundles, and `forref.assignment.v2` in the select, provision, and hub page bundles. The side-service bundle contains `assignmentHash`. Installing it on a watch is **LOCAL GATE REQUIRED**. Do not uninstall and do not clear storage.

From `apps/forref_watch_zepp`, logged in to Zeus 1.10.3, rebuild the same tree with:

`npx --yes @zeppos/zeus-cli@1.10.3 build -t "Amazfit Bip 6"`

Send it to a connected Amazfit Bip 6 without uninstalling FORREF and without clearing storage:

`npx --yes @zeppos/zeus-cli@1.10.3 preview -t "Amazfit Bip 6"`

The simulator command for this package is `npx --yes @zeppos/zeus-cli@1.10.3 install --path dist/29566-FORREF-1.0.46-20261204213224.zab --target "Amazfit Bip 6"`. A cloud `preview --local` advertisement used a private VM address and is not an installation path for the watch. Cloud execution did not install the package on a watch or a simulator.
