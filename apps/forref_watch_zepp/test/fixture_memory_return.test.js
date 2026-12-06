import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import { completedFixture } from "./fixtures/memory_return_fixture.mjs";
import { returnFixtureMemory } from "../utils/fixture_memory_return.js";
import { sha256Hex } from "../utils/sha256_hex.js";

const vector = JSON.parse(readFileSync(new URL("./fixtures/mdl_02_match_document.json", import.meta.url), "utf8"));
const defaultHeader = JSON.parse(readFileSync(new URL("./fixtures/mm_02_verified_empty_score.json", import.meta.url), "utf8")).assignmentCanonical;
const canonical = JSON.stringify({
  schema: "forref.match-document.v1",
  header: defaultHeader,
  genesis: vector.vectors[0].genesisCanonical,
  records: [],
});
const association = {
  phoneInstallationId: vector.issuerInstallationId,
  watchInstallationId: vector.recipientInstallationId,
  associationId: "44444444-4444-4444-8444-444444444444",
};
const fixture = { canonical, ...association };
const sealed = completedFixture(fixture);
const scope = {
  sealed, association,
  requestId: "55555555-5555-4555-8555-555555555555",
  url: "http://127.0.0.1:47221/watch-transport/v1",
};

test("exact immutable export hashes originals and requires Finish", () => {
  assert.ok(sealed);
  const { manifest, records, evidence } = JSON.parse(sealed.raw);
  const index = JSON.parse(manifest);
  assert.equal(index.scope, "MAIN_REFEREE");
  assert.equal(JSON.parse(sealed.expectedReceipt).scope, index.scope);
  assert.deepEqual(index.records.map((entry) => entry.sha256), records.map(sha256Hex));
  assert.deepEqual(index.evidence.map((entry) => entry.sha256), evidence.map(sha256Hex));
  assert.equal(JSON.parse(sealed.expectedReceipt).exportHash, sha256Hex(manifest));
  assert.equal(completedFixture({ ...fixture, variant: "full-time" }), null);
});

test("each request must confirm its exact seal and current exchange", async () => {
  const send = (change) => returnFixtureMemory({
    ...scope,
    fetchImpl: async (req) => {
      assert.equal(req.url, scope.url);
      assert.equal(req.method, "POST");
      const { protocolVersion, operation, export: raw, ...bindings } = JSON.parse(req.body);
      assert.equal(protocolVersion, 1);
      assert.equal(operation, "memory.return.fixture");
      assert.equal(raw, sealed.raw);
      const reply = { ok: true, disposition: "verified", ...bindings, receipt: sealed.expectedReceipt };
      return { status: 200, body: JSON.stringify({ ...reply, ...change }) };
    },
  });
  assert.deepEqual(await send(), { ok: true, receipt: sealed.expectedReceipt });
  for (const corruption of [
    { matchId: "00000000-0000-4000-8000-000000000000" },
    { requestId: "00000000-0000-4000-8000-000000000000" },
    { receipt: sealed.expectedReceipt + " " },
    { extra: true },
  ]) assert.deepEqual(await send(corruption), { ok: false, reason: "memory-ack" });
});

test("scope mismatches and packets exceeding gateway byte limit never send", async () => {
  let called = false;
  const fetchImpl = () => { called = true; };
  assert.equal((await returnFixtureMemory({
    ...scope, fetchImpl, sealed: { ...sealed, raw: "Ș".repeat(9000) },
  })).reason, "memory-size");
  assert.equal((await returnFixtureMemory({
    ...scope, fetchImpl, association: { ...association, watchInstallationId: association.phoneInstallationId },
  })).reason, "memory-scope");
  assert.equal(called, false);
});
