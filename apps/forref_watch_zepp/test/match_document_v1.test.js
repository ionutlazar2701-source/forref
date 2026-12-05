import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";

import { parseAssignmentEnvelopeV2 } from "../utils/assignment_envelope.js";
import {
  buildMatchDocumentV1, configurationReceiptBindingsV1,
  parseMatchDocumentV1, parseMatchGenesisV1,
} from "../utils/match_document_v1.js";

const load = (name) => JSON.parse(readFileSync(new URL("./fixtures/" + name + ".json", import.meta.url), "utf8"));
const { recipientInstallationId, issuerInstallationId, vectors, reject } = load("mdl_02_match_document");
const { assignmentCanonical: header } = load("mm_02_verified_empty_score");
const { genesisCanonical: genesis } = vectors[0];
const documentBytes = (header, genesis) => JSON.stringify({
  schema: "forref.match-document.v1", header, genesis, records: [],
});
const canonical = documentBytes(header, genesis);
const parse = (raw) => parseMatchDocumentV1(raw, { expectedRecipientInstallationId: recipientInstallationId });

for (const vector of vectors) {
  test("shared bytes and hashes: " + vector.name, () => {
    const assignment = vector.headerCanonical ?? header;
    const expectedDocument = documentBytes(assignment, vector.genesisCanonical);
    const built = buildMatchDocumentV1(assignment);
    assert.ok(built);
    assert.equal(built.headerCanonical, assignment);
    assert.equal(built.genesis.canonical, vector.genesisCanonical);
    assert.equal(built.canonical, expectedDocument);
    assert.equal(built.genesis.assignmentHash, vector.assignmentHash);
    assert.equal(built.genesis.genesisHash, vector.genesisHash);
    assert.equal(built.documentHash, vector.documentHash);
    assert.deepEqual(parse(expectedDocument), built);
    assert.equal(parseMatchGenesisV1(vector.genesisCanonical, assignment).originSequence, 0);
    assert.equal(built.genesis.recordCount, 0);
    if (vector.receiptBindings !== undefined) {
      assert.equal(configurationReceiptBindingsV1(assignment, issuerInstallationId), vector.receiptBindings);
    }
  });
}

for (const [target, label, from, to] of reject) {
  test("shared rejection: " + target + " " + label, () => {
    const original = { header, genesis, document: canonical }[target];
    const changed = original.replace(from, to);
    assert.notEqual(changed, original);
    if (target === "header") {
      assert.equal(buildMatchDocumentV1(changed), null);
      assert.equal(parse(documentBytes(changed, genesis)), null);
    } else if (target === "genesis") {
      assert.equal(parseMatchGenesisV1(changed, header), null);
      assert.equal(parse(documentBytes(header, changed)), null);
    } else {
      assert.equal(parse(changed), null);
    }
  });
}

test("a valid document must still match independent caller bindings", () => {
  const expected = parse(canonical).genesis;
  const bindings = {
    expectedRecipientInstallationId: recipientInstallationId,
    expectedMatchId: expected.matchId,
    expectedPrincipalId: expected.principalId,
    expectedAssignmentHash: expected.assignmentHash,
  };
  assert.ok(parseMatchDocumentV1(canonical, bindings));
  assert.equal(parseMatchDocumentV1(canonical), null);
  for (const [key, value] of Object.entries(bindings)) {
    assert.equal(parseMatchDocumentV1(canonical, { ...bindings, [key]: value + "-other" }), null);
  }
  for (const invalid of ["", "[]", "{}", "null", '{"header":4}', null, {}]) {
    assert.equal(parse(invalid), null);
  }
});

test("configuration receipt bindings are stable and endpoint-specific", () => {
  const bindings = configurationReceiptBindingsV1(header, issuerInstallationId);
  assert.equal(bindings, vectors[0].receiptBindings);
  assert.equal(bindings.includes("requestId"), false);
  const anotherIssuer = "33333333-3333-4333-8333-333333333333";
  assert.equal(configurationReceiptBindingsV1(header, anotherIssuer), bindings.replace(issuerInstallationId, anotherIssuer));
  for (const invalid of [recipientInstallationId, issuerInstallationId + "\n", "not-an-installation", null]) {
    assert.equal(configurationReceiptBindingsV1(header, invalid), null);
  }
  assert.equal(configurationReceiptBindingsV1(" " + header, issuerInstallationId), null);
  assert.ok(parseAssignmentEnvelopeV2(" " + header + "\n").document);
});
