# Match Memory return · software validation

This is the fixture implementation of the Watch → FMobile return sequence in [SSR-002](SSR-002_ARCHITECTURE.md#verified-transfer-sequences). It does not enable official return, export rehearsal data, alter a sporting record, or add a device UI. The rehearsal install and [physical procedure](OFFLINE_MATCH_REHEARSAL.md) are unchanged.

## What exists

| Step | Software fixture behavior |
|---|---|
| Seal on Watch | The Zepp JS exporter takes the exact issued Match Document and original fixture record/evidence strings. It hashes a canonical manifest binding the match, document, assignment, Genesis, original Watch, expected Mobile, principal, authority scope/generation, count and terminal record/sequence. Each record and evidence artifact has a byte digest. A transport request ID is not a seal ID. |
| Transfer | One bounded POST using the existing Zepp deadline/response codec and FMobile debug loopback gateway. The test explicitly registers `memory.return.fixture`; the normal app does not. Official `memory.return` still refuses, and the Watch app/Side Service does not dispatch the fixture operation. |
| Verify on Mobile | Check the current association and exact local issuance seal, including its original issuer and assigned Watch. Reject out-of-scope records, sequence gaps, duplicate IDs and goal intents, bad digests, absent evidence, and streams without a valid Finish after both halves. Digests bind content; the visual association is not cryptographic authentication. |
| Commit and confirm | An insert-only SQLite transaction commits the original export bytes and the stable receipt together in a separate fixture database. Read back the committed row before replying. An exact retry returns the prior receipt; a different export for the same match is refused. No legacy match rows, issuance or sporting storage are written. |
| Rebuild the report | An explicit fixture API reconstructs the score and ordered goal/phase timeline from the validated committed replica, using the existing core projector. Missing or damaged replica data cannot yield a completed report. No screen, PDF or official elapsed time is published. |

## Fixture profile and acceptance

- One normally finished two-half match with optional goals, one sequenced writer and one synthetic monotonic evidence artifact per record. The test wire namespace has its own version and limits: 32 records maximum, 12,000 UTF-8 bytes for the inner export, and 16,384 UTF-8 bytes for the escaped HTTP packet. Anything outside the supported profile refuses; there is no partial publication or fallback to rehearsal data.
- The fixture envelopes preserve exact JSON string bytes. Match Record fixtures use `adapter-local-v1` as a test representation; this does **not** make the SQLite encoding a portable production contract. No claim is made about Zepp RPC message size, full-match capacity, Bluetooth delivery, clock proof, managed retention, or power-loss durability.
- `apps/referee_phone/test/fixture_match_memory_return_test.dart` uses file-backed SQLite, actual loopback HTTP and fresh Node processes running the Watch exporter. It exercises A45/B35/C30 isolation, `0–0` and `1–1` reports, dropped acknowledgement after commit, reopening both sides, concurrent retries, alternate-seal conflict, wrong association/match/issuer/writer, missing or tampered evidence, Full Time without Finish, an injected database failure, and a damaged receipt. All rejected requests return no receipt.
- `apps/forref_watch_zepp/test/fixture_memory_return.test.js` checks exact hashes, returned receipt and correlation scope, and rejection before sending oversized packets. `./tool/verify_cloud.sh` includes the cross-runtime test; Node 18 or later is required for its test client.

## What moves it to the real workflow

**LOCAL GATE REQUIRED.** The installed Watch must be able to open the original configuration under the assigned writer without activation, preserve authoritative Match Memory across interrupted writes, and establish qualified clock and history continuity. Then freeze the portable record/evidence codec, connect the actual Watch writer and Side Service, and qualify a realistic full match over the physical link. If the measured payload cannot safely fit in one request, transfer bounded parts and publish only the complete verified replica. Verify receipt replay across disconnection, full app restarts and re-pairing before showing completion on the phone. Keep the original Watch records; a fixture receipt does not authorize removal.
