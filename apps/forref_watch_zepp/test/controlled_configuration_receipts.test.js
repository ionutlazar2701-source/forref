import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createControlledReceiptExchanges } from "../utils/controlled_configuration_receipts.js";
import { configurationReceiptBindingsV1 } from "../utils/match_document_v1.js";

const fixture = JSON.parse(readFileSync(new URL("./fixtures/mdl_02_match_document.json", import.meta.url), "utf8"));
const issuer = fixture.issuerInstallationId;
const aId = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
const bId = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
const requestA = "00000000-0000-4000-8000-000000000001";
const requestB = "00000000-0000-4000-8000-000000000002";
const fresh = "00000000-0000-4000-8000-000000000003";
const a45 = fixture.vectors[2].headerCanonical;
const b35 = a45.replace(aId, bId).replace("2700000", "2100000");
const bindingsA = configurationReceiptBindingsV1(a45, issuer);
const bindingsB = configurationReceiptBindingsV1(b35, issuer);

function box(t) {
  const dir = mkdtempSync(join(tmpdir(), "forref-controlled-receipts-"));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const receiptPath = (id) => join(dir, id + ".json");
  const write = (id, value) => writeFileSync(receiptPath(id), JSON.stringify(value));
  write(aId, { state: "committed", bindings: bindingsA });
  write(bId, { state: "committed", bindings: bindingsB });
  const trust = new Map();
  function proof(confirmation, fromPhone = true) {
    const token = Object.freeze({});
    trust.set(token, { ...confirmation, fromPhone });
    return token;
  }
  const verify = (candidate, token) => {
    const expected = trust.get(token);
    return !!expected && expected.fromPhone &&
      expected.requestId === candidate.requestId &&
      expected.matchId === candidate.matchId && expected.bindings === candidate.bindings;
  };
  const open = (verifyConfirmation = verify) => createControlledReceiptExchanges({
    readDurableReceipt: (id) => JSON.parse(readFileSync(receiptPath(id), "utf8")),
    verifyConfirmation,
  });
  return { dir, receiptPath, write, proof, verify, open };
}

test("lost request retries exactly; lost confirmation closes only that exchange", async (t) => {
  const local = box(t);
  const watch = local.open();
  const first = watch.begin(requestA, a45, issuer).request;
  assert.equal(first.bindings, bindingsA);
  assert.equal(watch.retry(requestA).request, first); // Request lost before delivery.
  assert.equal(watch.begin(requestA, a45, issuer).request, first);
  assert.equal(watch.begin(requestA, b35, issuer).reason, "request-conflict");
  watch.close(requestA); // Phone response lost after its durable commit.
  assert.equal(watch.retry(requestA).reason, "exchange-closed");
  assert.equal(watch.begin(requestA, a45, issuer).reason, "exchange-closed");
  const retry = watch.begin(fresh, a45, issuer).request;
  assert.equal(retry.bindings, first.bindings);
  assert.equal((await watch.confirm(first, local.proof(first))).reason, "exchange-closed");
  assert.equal(watch.retry(fresh).request, retry);
  assert.deepEqual(await watch.confirm(retry, local.proof(retry)), { ok: true, bindings: bindingsA });
  assert.equal((await watch.confirm(retry, local.proof(retry))).reason, "exchange-closed");
});

test("delayed A45 confirmation updates only A45 while B35 remains outstanding", async (t) => {
  const local = box(t);
  const watch = local.open();
  const a = watch.begin(requestA, a45, issuer).request;
  const b = watch.begin(requestB, b35, issuer).request;
  const aAsB = { ...a, requestId: requestB };
  assert.equal((await watch.confirm(aAsB, local.proof(aAsB))).reason, "binding");
  const wrongHash = { ...b, bindings: b.bindings.replace(
    JSON.parse(bindingsB).documentHash, JSON.parse(bindingsA).documentHash,
  ) };
  assert.equal((await watch.confirm(wrongHash, local.proof(wrongHash))).reason, "binding");
  assert.equal((await watch.confirm(b, b.bindings)).reason, "trust");
  assert.equal((await watch.confirm(b, local.proof(b, false))).reason, "trust");
  assert.equal((await watch.confirm(a, local.proof(a))).ok, true);
  assert.equal(watch.retry(requestB).request, b);
  assert.equal((await watch.confirm(b, local.proof(b))).ok, true);
});

test("timing out while proof is being checked cannot consume a stale confirmation", async (t) => {
  const local = box(t);
  let release;
  const watch = local.open(async (candidate, proof) => {
    await new Promise((resolve) => { release = resolve; });
    return local.verify(candidate, proof);
  });
  const a = watch.begin(requestA, a45, issuer).request;
  const checking = watch.confirm(a, local.proof(a));
  watch.closeSession();
  release();
  assert.equal((await checking).reason, "exchange-closed");
  assert.equal(watch.begin(fresh, a45, issuer).reason, "exchange-closed");
});

test("corrupt or incomplete Watch evidence sends no receipt and is never repaired", async (t) => {
  const local = box(t);
  const watch = local.open();
  const a = watch.begin(requestA, a45, issuer).request;
  local.write(aId, { state: "uncertain", bindings: bindingsA });
  assert.equal(watch.retry(requestA).reason, "receipt-evidence");
  assert.equal((await watch.confirm(a, local.proof(a))).reason, "receipt-evidence");
  local.write(aId, { state: "committed" });
  assert.equal(watch.begin(fresh, a45, issuer).reason, "receipt-evidence");
  writeFileSync(local.receiptPath(aId), "{");
  assert.equal(watch.retry(requestA).reason, "receipt-evidence");
  assert.equal(watch.begin(requestB, b35, issuer).ok, true);
  assert.equal(readFileSync(local.receiptPath(aId), "utf8"), "{");
});

test("a fresh Watch process replays only the existing receipt with a new ID", (t) => {
  const local = box(t);
  const old = local.open().begin(requestA, a45, issuer).request;
  const moduleUrl = new URL("../utils/controlled_configuration_receipts.js", import.meta.url).href;
  const restart = spawnSync(process.execPath, ["--input-type=module", "-e", `
    import assert from "node:assert/strict";
    import { readFileSync } from "node:fs";
    import { join } from "node:path";
    import { createControlledReceiptExchanges } from ${JSON.stringify(moduleUrl)};
    const [dir, serialized, header, issuer, nextId] = process.argv.slice(1);
    const old = JSON.parse(serialized);
    let attested;
    const trustedPeerProof = {};
    const watch = createControlledReceiptExchanges({
      readDurableReceipt: (id) => JSON.parse(readFileSync(join(dir, id + ".json"), "utf8")),
      verifyConfirmation: (confirmation, proof) => proof === trustedPeerProof &&
        confirmation.requestId === attested.requestId && confirmation.matchId === attested.matchId &&
        confirmation.bindings === attested.bindings,
    });
    assert.equal(watch.retry(old.requestId).reason, "exchange-closed");
    const { request } = watch.begin(nextId, header, issuer);
    assert.equal(request.bindings, old.bindings);
    assert.equal((await watch.confirm(old, trustedPeerProof)).reason, "exchange-closed");
    assert.equal((await watch.confirm(request, {})).reason, "trust");
    attested = request;
    assert.equal((await watch.confirm(request, trustedPeerProof)).ok, true);
  `, local.dir, JSON.stringify(old), a45, issuer, fresh], { encoding: "utf8" });
  assert.equal(restart.status, 0, restart.stderr);
  assert.equal(JSON.parse(readFileSync(local.receiptPath(aId), "utf8")).bindings, bindingsA);
});
