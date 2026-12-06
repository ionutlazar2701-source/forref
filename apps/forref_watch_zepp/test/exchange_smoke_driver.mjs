// Invoked by referee_phone/tool/exchange_smoke_test.dart, not by npm test.
import assert from "node:assert/strict";
import * as host from "node:fs";
import { join } from "node:path";
import { createInterface } from "node:readline";
import { createControlledDocumentFetch } from "../utils/controlled_document_fetch.js";
import { checkDevice, connectDevice, createDeviceAssociation } from "../utils/device_association.js";
import { createMatchRehearsal } from "../utils/match_rehearsal.js";
import { dispatchSideRequest } from "../utils/provision_bridge.js";
import { createReceivedMatchDocuments } from "../utils/received_match_documents.js";
import { VISUAL_PAIR_ACK } from "../utils/visual_pair_wire.js";

const [endpoint, directory, watchId, matchIdOnRestart, hashOnRestart] = process.argv.slice(2);
const disk = path => join(directory, path.replace(/^data:\/\//, ""));
const fs = {
  readFileSync: ({ path }) => host.readFileSync(disk(path), "utf8"),
  writeFileSync: ({ path, data }) => host.writeFileSync(disk(path), data, "utf8"),
  statSync: ({ path }) => host.statSync(disk(path)),
  readdirSync: ({ path }) => host.readdirSync(disk(path)),
};

if (endpoint === "offline") {
  const received = createReceivedMatchDocuments(fs);
  assert.deepEqual(received.ids(), [matchIdOnRestart]);
  const result = received.read(watchId, matchIdOnRestart);
  assert.equal(result.document.documentHash, hashOnRestart);
  assert.match(result.header.homeName, /Știința/);
  assert.equal(createDeviceAssociation(fs).read(watchId).status, "revoked");
  console.log("VERIFIED: fresh Watch JS process opened the exact stored draft offline after revocation");
  const dependencies = { fs, documents: received, installation: () => ({ ok: true, id: watchId }) };
  const rehearsal = createMatchRehearsal(dependencies);
  let state = rehearsal.load(matchIdOnRestart);
  const kickoff = 1700000000000;
  for (const [index, [action, team]] of [
    ["KICK_OFF"], ["GOAL", result.header.homeTeamId], ["END_FIRST_HALF"],
    ["START_SECOND_HALF"], ["GOAL", result.header.awayTeamId], ["FULL_TIME"], ["FINISH"],
  ].entries()) {
    state = rehearsal.perform(matchIdOnRestart, state, action, kickoff + index * 60000, team);
    assert.ok(state.ok, `${action}: ${state.reason}`);
  }
  const reopened = createMatchRehearsal(dependencies).load(matchIdOnRestart);
  assert.deepEqual([reopened.current.home, reopened.current.away, reopened.current.finished], [1, 1, true]);
  assert.equal(received.read(watchId, matchIdOnRestart).document.documentHash, hashOnRestart);
  console.log("VERIFIED: completed and reopened a 1–1 rehearsal from the exact phone-issued document, with the receiver offline");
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
    const client = createControlledDocumentFetch({
      fs,
      association: id => {
        const state = store.read(id);
        if (state.status !== "paired") return { reason: "association-absent" };
        const { sessionId, phoneInstallationId, watchInstallationId } = state.tuple;
        return { peer: { associationId: sessionId, phoneInstallationId, watchInstallationId } };
      },
    });
    const listed = await client.list(options);
    assert.equal(listed.ok, true, JSON.stringify(listed));
    const [{ matchId }] = listed.catalogue.matches;
    const copied = createReceivedMatchDocuments(fs);
    let first;
    for (let i = 0; i < 2; i++) {
      const received = await client.fetch({ ...options, matchId, offers: listed.catalogue });
      assert.equal(received.ok, true, JSON.stringify(received));
      assert.ok(copied.retain(received.verified));
      first ??= received.verified.document.canonical;
      assert.equal(received.verified.document.canonical, first);
    }
    const reread = createReceivedMatchDocuments(fs);
    assert.deepEqual(reread.ids(), [matchId]);
    assert.equal(reread.read(watchId, matchId).document.canonical, first);
    assert.ok(store.revoke(watchId, store.read(watchId).tuple));
    assert.equal((await checkDevice(options)).result, "pair-unpaired");
    console.log("VERIFIED: Watch JS and Side Service interoperated with Flutter HTTP, including a lost ACK, exact Unicode replay, one file and revocation");
  } finally {
    lines.close();
  }
}
