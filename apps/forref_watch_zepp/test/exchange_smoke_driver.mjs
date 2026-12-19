// Invoked by referee_phone/tool/exchange_smoke_test.dart, not by npm test.
import assert from "node:assert/strict";
import * as host from "node:fs";
import { join } from "node:path";
import { createInterface } from "node:readline";
import { createControlledDocumentFetch } from "../utils/controlled_document_fetch.js";
import { checkDevice, connectDevice, createDeviceAssociation } from "../utils/device_association.js";
import { nextLinkVisit, requestWithLinkRecovery } from "../utils/device_messaging.js";
import { matchIndexName, readIndexRow } from "../utils/match_index.js";
import { segmentName } from "../utils/rehearsal_segments.js";
import { createMatchRehearsal } from "../utils/match_rehearsal.js";
import { dispatchSideRequest, newProvisionRequestId } from "../utils/provision_bridge.js";
import { exchangeRehearsal, readRehearsalReceipt, removeRehearsalFromWatch } from "../utils/rehearsal_archive.js";
import { REHEARSAL_RETURN } from "../utils/rehearsal_return_wire.js";
import { createReceivedMatchDocuments } from "../utils/received_match_documents.js";
import { endTraining, startTraining, TRAINING_PLAN } from "../utils/training_session.js";
import { trainingSideRequest } from "../utils/training_side.js";
import { TRAINING_RESULT } from "../utils/training_wire.js";
import { VISUAL_PAIR_ACK } from "../utils/visual_pair_wire.js";

const [endpoint, directory, watchId, matchIdOnRestart, hashOnRestart, mode] = process.argv.slice(2);
const disk = path => join(directory, path.replace(/^data:\/\//, ""));
const fs = {
  readFileSync: ({ path }) => host.readFileSync(disk(path), "utf8"),
  writeFileSync: ({ path, data }) => host.writeFileSync(disk(path), data, "utf8"),
  statSync: ({ path }) => host.statSync(disk(path)),
  readdirSync: ({ path }) => host.readdirSync(disk(path)),
  rmSync: ({ path }) => host.unlinkSync(disk(path)),
};

if (endpoint === "offline") {
  const received = createReceivedMatchDocuments(fs);
  assert.deepEqual(received.ids(), [matchIdOnRestart]);
  const result = received.read(watchId, matchIdOnRestart);
  assert.equal(result.document.documentHash, hashOnRestart);
  assert.equal(readIndexRow(fs, watchId, matchIdOnRestart).documentHash, hashOnRestart);
  assert.match(result.header.homeName, /Știința/);
  assert.equal(createDeviceAssociation(fs).read(watchId).status, mode === "keep" ? "paired" : "revoked");
  console.log("VERIFIED: fresh Watch JS process opened the exact stored draft offline");
  const dependencies = { fs, documents: received, installation: () => ({ ok: true, id: watchId }) };
  const rehearsal = createMatchRehearsal(dependencies);
  let state = rehearsal.load(matchIdOnRestart);
  const kickoff = 1700000000000;
  for (const [index, [action, team, discipline]] of [
    ["SELECT_KICKOFF", result.header.homeTeamId], ["START_GAME"], ["GOAL", result.header.homeTeamId],
    ...Array.from({ length: 22 }, () => ["DISCIPLINE", result.header.homeTeamId, {
      sanction: "YELLOW_CARD", kind: "PARTICIPANT", participantId: result.header.participants[0]?.participantId ?? null,
      code: "P_DISSENT", catalogueVersion: "forref.rehearsal-law12.v1",
    }]), ["END_FIRST_HALF"],
    ["START_SECOND_HALF"], ["GOAL", result.header.awayTeamId], ["FULL_TIME"], ["FINISH"],
  ].entries()) {
    if (action === "FINISH") assert.equal(rehearsal.exportFinished(matchIdOnRestart), null);
    state = rehearsal.perform(matchIdOnRestart, state, action, kickoff + index * 60000, team, discipline);
    assert.ok(state.ok, `${action}: ${state.reason}`);
  }
  const reopened = createMatchRehearsal(dependencies).load(matchIdOnRestart);
  assert.deepEqual([reopened.current.home, reopened.current.away, reopened.current.finished], [1, 1, true]);
  assert.equal(received.read(watchId, matchIdOnRestart).document.documentHash, hashOnRestart);
  console.log("VERIFIED: completed and reopened a 1–1 rehearsal from the exact phone-issued document, with the receiver offline");
} else if (["return-staged", "return-storage-failure", "return-drop-ack", "return-cleanup", "revoke"].includes(mode)) {
  const request = message => dispatchSideRequest(message, async ({ body }) => {
    const res = await fetch(`http://${endpoint}/watch-transport/v1`, { method: "POST", body });
    return { status: res.status, body: await res.json() };
  });
  const documents = createReceivedMatchDocuments(fs);
  const pairing = createDeviceAssociation(fs);
  const association = () => {
    const state = pairing.read(watchId);
    if (state.status !== "paired") return null;
    return { associationId: state.tuple.sessionId, watchInstallationId: watchId, phoneInstallationId: state.tuple.phoneInstallationId };
  };
  const rehearsal = createMatchRehearsal({ fs, documents, installation: () => ({ ok: true, id: watchId }) });
  const info = rehearsal.exportFinished(matchIdOnRestart);
  if (mode !== "revoke") {
    const display = rehearsal.display(matchIdOnRestart);
    let frame = display.next();
    while (!frame.done) frame = display.next(true);
    assert.ok(frame.value.ok && frame.value.current.finished);
    assert.ok(host.existsSync(join(directory, segmentName(matchIdOnRestart, 8))));
    assert.equal(frame.value.key, info.head);
  }
  const base = { fs, documents, association, allocate: newProvisionRequestId, isCurrent: () => true, request };
  const direct = (changes) => request({ method: REHEARSAL_RETURN, route: "rehearsal", protocolVersion: 1, params: {
    ...association(), requestId: newProvisionRequestId(), matchId: matchIdOnRestart,
    documentHash: hashOnRestart, head: info.head, count: info.count, offset: 0, steps: [], ...changes,
  } });
  if (mode === "return-staged") {
    assert.equal((await direct({ steps: info.steps.slice(0, 1) })).disposition, "staged");
    assert.equal((await direct({ steps: info.steps.slice(0, 1) })).disposition, "staged");
    assert.equal((await direct({ steps: [info.steps[1]] })).reason, "batch-conflict");
    assert.equal((await direct({})).reason, "replica-missing");
    console.log("VERIFIED: exact staged retry is safe; partial upload is not a receipt");
  } else if (mode === "return-storage-failure") {
    let reason;
    assert.equal(await exchangeRehearsal({ ...base, info, request: async message => {
      const reply = await request(message);
      reason = reply.reason;
      return reply;
    } }), false);
    assert.equal(reason, "storage");
    assert.equal(readRehearsalReceipt(fs, matchIdOnRestart).status, "absent");
    assert.equal(documents.read(watchId, matchIdOnRestart).status, "read");
    console.log("VERIFIED: FMobile replica write failure withheld the receipt and kept Watch files");
  } else if (mode === "return-drop-ack") {
    assert.equal((await direct({ offset: 1, steps: [info.steps[1]] })).reason, "restart-transfer");
    assert.equal((await direct({ associationId: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa" })).reason, "association");
    assert.equal((await direct({ documentHash: "a".repeat(64) })).reason, "issuance");
    assert.equal((await direct({ matchId: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa" })).reason, "issuance");
    const invalid = { ...info, steps: [...info.steps] };
    invalid.steps[1] = invalid.steps[2];
    assert.equal(await exchangeRehearsal({ ...base, info: invalid }), false);
    assert.equal((await direct({})).reason, "replica-missing");
    let staged = 0;
    let lost = false;
    assert.equal(await exchangeRehearsal({ ...base, info, request: async message => {
      const reply = await request(message);
      if (reply.disposition === "staged") staged++;
      if (reply.disposition !== "received") return reply;
      lost = true;
      throw new Error("simulate lost final receipt");
    } }), false);
    assert.ok(staged > 0 && lost);
    assert.equal(readRehearsalReceipt(fs, matchIdOnRestart).status, "absent");
    assert.equal(documents.read(watchId, matchIdOnRestart).status, "read");
    console.log("VERIFIED: full multi-packet return committed before ACK; lost ACK kept the Watch copy");
  } else if (mode === "return-cleanup") {
    assert.equal(await exchangeRehearsal({ ...base, info }), true);
    const { receipt } = readRehearsalReceipt(fs, matchIdOnRestart);
    assert.equal(receipt.head, info.head);
    assert.equal((await direct({ steps: [info.steps[1]] })).reason, "replica-conflict");
    assert.equal(await removeRehearsalFromWatch({ ...base, receipt, request: async () => ({ ok: false }) }), false);
    const copied = documents.read(watchId, matchIdOnRestart).document;
    assert.equal(documents.read(watchId, matchIdOnRestart).status, "read");
    let removed = 0;
    const unreliable = { ...fs, rmSync: (args) => { if (removed++ === 0) fs.rmSync(args); } };
    assert.equal(await removeRehearsalFromWatch({ ...base, fs: unreliable, receipt }), false);
    assert.equal(documents.read(watchId, matchIdOnRestart).status, "read");
    assert.equal(await removeRehearsalFromWatch({ ...base, receipt }), true);
    assert.ok(!host.existsSync(join(directory, matchIndexName(matchIdOnRestart))));
    for (const end of [8, 16, 24]) assert.ok(!host.existsSync(join(directory, segmentName(matchIdOnRestart, end))));
    assert.equal(documents.read(watchId, matchIdOnRestart).status, "absent");
    assert.equal(readRehearsalReceipt(fs, matchIdOnRestart).status, "verified");
    assert.equal(documents.retain({ ...receipt, document: copied }), false);
    assert.equal(rehearsal.load(matchIdOnRestart).reason, "archived");
    console.log("VERIFIED: restart recovered the same receipt; offline removal refused, interrupted cleanup retried, re-fetch blocked");
  } else {
    assert.ok(pairing.revoke(watchId, pairing.read(watchId).tuple));
    assert.equal((await checkDevice({ ...base, store: pairing, watchId })).result, "pair-unpaired");
  }
} else {
  const request = message => dispatchSideRequest(message, async ({ body }) => {
    const res = await fetch(`http://${endpoint}/watch-transport/v1`, {
      method: "POST",
      body,
    });
    return { status: res.status, body: await res.json() };
  });
  const lines = createInterface({ input: process.stdin });
  const it = lines[Symbol.asyncIterator]();
  const waitFor = async text => assert.equal((await it.next()).value, text);
  try {
    const store = createDeviceAssociation(fs);
    const options = { store, watchId, request, isCurrent: () => true };
    if (!matchIdOnRestart) {
      const { comparison } = await connectDevice(options);
      assert.ok(comparison);
      console.log(`COMPARE ${comparison.tuple.code}`);
      await waitFor("approve");
      let discardedAck = false;
      const lost = await connectDevice({
        ...options,
        comparison,
        request: async message => {
          const reply = await request(message);
          if (message.method === VISUAL_PAIR_ACK && reply.ok) {
            discardedAck = true;
            throw new Error("simulate lost reply after commit");
          }
          return reply;
        },
      });
      assert.equal(discardedAck, true);
      assert.equal(lost.comparison.approved, true);
      assert.equal((await connectDevice({ ...options, comparison: lost.comparison })).result, "paired");
      assert.equal((await checkDevice({ ...options, store: createDeviceAssociation(fs) })).result, "pair-verified");
      console.log("PAIRED");
      await waitFor("offered");
    } else {
      assert.equal(store.read(watchId).status, "paired");
    }
    const client = createControlledDocumentFetch({
      fs,
      association: id => {
        const state = store.read(id);
        if (state.status !== "paired") return { reason: "association-absent" };
        const { sessionId, phoneInstallationId, watchInstallationId } = state.tuple;
        return { peer: { associationId: sessionId, phoneInstallationId, watchInstallationId } };
      },
    });
    const app = { globalData: {} };
    const visit = nextLinkVisit(app);
    let dropped;
    let sockets = 0;
    const requestDocuments = (message) => requestWithLinkRecovery({
      app, visit, message, isCurrent: options.isCurrent, timeout: 8000, wait: async () => {},
      plugin: () => ({
        onCreate() {
          sockets++;
          this.globalData.messaging = {
            onCall() {},
            disConnect() {},
            async request(packet) {
              const reply = await request(packet);
              if (matchIdOnRestart && packet.params.matchId && !dropped) {
                assert.equal(reply.ok, true);
                dropped = packet.params.requestId;
                throw new Error("simulate lost configuration reply");
              }
              return reply;
            },
          };
        },
      }),
    });
    const documentOptions = { ...options, request: requestDocuments };
    const listed = await client.list(documentOptions);
    assert.equal(listed.ok, true, JSON.stringify(listed));
    const [{ matchId }] = listed.catalogue.matches;
    const copied = createReceivedMatchDocuments(fs, { indexOnSync: true });
    let first;
    for (let i = 0; i < 2; i++) {
      const received = await client.fetch({ ...documentOptions, matchId, offers: listed.catalogue });
      assert.equal(received.ok, true, JSON.stringify(received));
      if (i === 0) {
        assert.ok(copied.retain(received.verified));
      } else {
        const report = { ...documentOptions, documents: copied };
        const lost = await client.retainAndReport(received, {
          ...report,
          request: async (message) => {
            assert.equal((await requestDocuments(message)).disposition, "stored");
            return null;
          },
        });
        assert.deepEqual(lost, { stored: true, reported: false });
        assert.deepEqual(await client.retainAndReport(received, report), { stored: true, reported: true });
      }
      first ??= received.verified.document.canonical;
      assert.equal(received.verified.document.canonical, first);
    }
    const reread = createReceivedMatchDocuments(fs);
    assert.deepEqual(reread.ids(), [matchId]);
    assert.equal(reread.read(watchId, matchId).document.canonical, first);
    assert.deepEqual((await client.list(documentOptions)).catalogue.matches, []);
    if (matchIdOnRestart) {
      assert.equal(matchId, matchIdOnRestart);
      assert.equal(reread.read(watchId, matchId).document.documentHash, hashOnRestart);
      assert.ok(dropped);
      assert.equal(sockets, 2);
      console.log("VERIFIED: reopened phone and Watch client; original association reused, lost fetch retried, one exact document kept");
      if (mode !== "keep") {
        assert.ok(store.revoke(watchId, store.read(watchId).tuple));
        assert.equal((await checkDevice(options)).result, "pair-unpaired");
      }
    } else {
      const start = 1700000000000;
      const plan = {
        schema: TRAINING_PLAN, planId: newProvisionRequestId(), revision: 1, name: "Ședință GPS",
        blocks: [{ id: newProvisionRequestId(), role: "work", name: "Run", durationMs: 3600000 }],
      };
      const execution = endTraining(startTraining(plan, newProvisionRequestId(), start), start + 3600000, "completed");
      execution.metrics = { hrSamples: 1, hrMax: 140, hrSum: 140, distanceMeters: 1350,
        maxSpeedMps: 2, trackPoints: 1200, trackTruncated: true };
      execution.track = Array.from({ length: 1200 }, (_, i) => [i * 3000, 44.4268, 26.1025]);
      execution.track.splice(42, 0, null);
      for (const disposition of ["received", "duplicate"]) {
        const { phoneInstallationId, watchInstallationId, associationId } = listed.catalogue;
        const params = { requestId: newProvisionRequestId(), phoneInstallationId, watchInstallationId, associationId, execution };
        const reply = await trainingSideRequest({ method: TRAINING_RESULT, params }, ({ body, headers, method }) =>
          fetch(`http://${endpoint}/watch-transport/v1`, { method, headers, body }));
        assert.equal(reply.disposition, disposition);
        assert.equal(reply.requestId, params.requestId);
        assert.equal(reply.executionId, execution.executionId);
        assert.equal(reply.planHash, execution.planHash);
      }
      console.log("VERIFIED: storage report replay and full GPS training upload through the Side Service adapters");
      console.log("VERIFIED: Watch JS and Side Service interoperated with Flutter HTTP, including a lost pairing ACK and one exact Unicode copy");
    }
  } finally {
    lines.close();
  }
}
