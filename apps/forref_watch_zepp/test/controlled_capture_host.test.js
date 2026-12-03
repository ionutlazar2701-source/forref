import assert from "node:assert/strict";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

import { enableControlledCapture } from "../utils/capture_test_gate.js";
import { LAW12_REPORT_CATALOGUE } from "../utils/law12_report_catalogue.js";
import {
  CAPTURE_FIXTURE_MATCH_ID,
  openControlledCaptureHost,
  resetControlledCaptureHostForTests,
} from "../utils/controlled_capture_host.js";
import { createCaptureTestSession } from "../utils/capture_test_session.js";
import { nodeCaptureFs } from "./capture_fs.js";

const INSTALLATION = "11111111-1111-4111-8111-111111111111";

function bench(t) {
  const dir = mkdtempSync(join(tmpdir(), "forref-capture-host-"));
  t.after(() => {
    resetControlledCaptureHostForTests();
    rmSync(dir, { recursive: true, force: true });
  });
  resetControlledCaptureHostForTests();
  const fs = nodeCaptureFs(dir);
  fs.writeFileSync({ path: "forref_watch_installation_v1.txt", data: INSTALLATION });
  const operational = JSON.stringify({ v: 1, matches: [] });
  const pairing = "pairing-sentinel";
  const activation = "activation-sentinel";
  fs.writeFileSync({ path: "forref_watch_match_registry_v1.txt", data: operational });
  fs.writeFileSync({ path: "forref_watch_pair_v1.root", data: pairing });
  fs.writeFileSync({ path: "forref_controlled_activation_v1.txt", data: activation });
  return {
    dir,
    fs,
    operational,
    pairing,
    activation,
    unchanged() {
      assert.equal(fs.readFileSync({ path: "forref_watch_match_registry_v1.txt" }), operational);
      assert.equal(fs.readFileSync({ path: "forref_watch_pair_v1.root" }), pairing);
      assert.equal(fs.readFileSync({ path: "forref_controlled_activation_v1.txt" }), activation);
      assert.equal(fs.readFileSync({ path: "forref_watch_installation_v1.txt" }), INSTALLATION);
    },
  };
}

function openReady(box) {
  assert.equal(enableControlledCapture(box.fs).status, "controlled");
  const session = createCaptureTestSession();
  const opened = session.open(box.fs);
  assert.equal(opened.screen, "live", opened.bannerReason);
  assert.equal(opened.scoreText, "0–0");
  assert.equal(opened.admission.captureStorageCertified, false);
  assert.equal(opened.admission.authoritativeCaptureAdmitted, false);
  assert.equal(opened.rows.some((row) => row.key === "captureExperimental"), true);
  assert.equal(opened.rows.some((row) => row.key === "captureClock"), true);
  return session;
}

test("a closed gate does not create the fixture", (t) => {
  const box = bench(t);
  const session = createCaptureTestSession();
  const opened = session.open(box.fs);
  assert.equal(opened.screen, "closed");
  assert.throws(() => readFileSync(join(box.dir, "forref_watch_controlled_capture_fixture_registry_v1.txt")));
  box.unchanged();
});

test("unreadable operational evidence is refused before a fixture write", (t) => {
  const box = bench(t);
  enableControlledCapture(box.fs);
  const fs = {
    ...box.fs,
    readFileSync(request) {
      if (String(request.path).indexOf("match_registry") >= 0) throw new Error("blocked");
      return box.fs.readFileSync(request);
    },
  };
  const opened = createCaptureTestSession().open(fs);
  assert.equal(opened.screen, "closed");
  assert.equal(opened.bannerReason, "collision-evidence-unreadable");
  assert.throws(() => readFileSync(join(box.dir, "forref_watch_controlled_capture_fixture_registry_v1.txt")));
});

test("an operational identity collision is refused and the registry stays unchanged", (t) => {
  const box = bench(t);
  const collided = JSON.stringify({
    v: 1,
    matches: [{
      matchId: CAPTURE_FIXTURE_MATCH_ID,
      homeTeamId: "team-operational-home",
      homeName: "Home",
      awayTeamId: "team-operational-away",
      awayName: "Away",
      halfDurationMs: 2700000,
      contentHash: "a".repeat(64),
      writerDeviceId: INSTALLATION,
      requestId: "00000000-0000-4000-8000-0000000000aa",
      generation: 1,
      status: "verified",
    }],
  });
  box.fs.writeFileSync({ path: "forref_watch_match_registry_v1.txt", data: collided });
  enableControlledCapture(box.fs);
  const opened = createCaptureTestSession().open(box.fs);
  assert.equal(opened.screen, "closed");
  assert.equal(opened.bannerReason, "operational-identity-collision");
  assert.equal(box.fs.readFileSync({ path: "forref_watch_match_registry_v1.txt" }), collided);
  assert.throws(() => readFileSync(join(box.dir, "forref_watch_controlled_capture_fixture_registry_v1.txt")));
});

test("the host is one owner and verified starts are the only 0-0", (t) => {
  const box = bench(t);
  enableControlledCapture(box.fs);
  const first = openControlledCaptureHost(box.fs);
  const second = openControlledCaptureHost(box.fs);
  assert.equal(first.ok, true);
  assert.equal(second, first);
  const started = first.ensureStart();
  assert.equal(started.score.kind, "KnownScore");
  assert.equal(started.score.goalsByTeam[started.teams.home], 0);
  assert.equal(started.score.goalsByTeam[started.teams.away], 0);
  assert.equal(started.confirmedCaptures.filter((row) => row.commandType === "MATCH_STARTED").length, 1);
  assert.equal(started.captureStorageCertified, false);
  const again = first.ensureStart();
  assert.equal(again.confirmedCaptures.length, started.confirmedCaptures.length);
  box.unchanged();
});

test("goal capture uses read().score and replay does not add a goal", (t) => {
  const box = bench(t);
  const session = openReady(box);
  session.click("team-home");
  session.click("goal");
  let snap = session.click("confirm");
  assert.equal(snap.lastStatus, "Confirmed");
  assert.equal(snap.bannerKey, "controlledRecord");
  assert.equal(snap.scoreText, "1–0");
  const intent = snap.draftId;
  snap = session.click("confirm");
  assert.equal(snap.lastStatus, "ValidReplay");
  assert.equal(snap.draftId, intent);
  assert.equal(snap.scoreText, "1–0");
  session.click("back");
  session.click("team-away");
  session.click("goal");
  snap = session.click("confirm");
  assert.equal(snap.lastStatus, "Confirmed");
  assert.equal(snap.scoreText, "1–1");
  assert.equal(snap.diagnostics.confirmedCount, 4);
  box.unchanged();
});

test("restart keeps the fixture history and does not reseed it", (t) => {
  const box = bench(t);
  const session = openReady(box);
  session.click("team-home");
  session.click("goal");
  session.click("confirm");
  session.click("back");
  const count = session.view().diagnostics.confirmedCount;
  resetControlledCaptureHostForTests();
  const restarted = createCaptureTestSession().open(box.fs);
  assert.equal(restarted.scoreText, "1–0");
  assert.equal(restarted.diagnostics.confirmedCount, count);
  assert.equal(restarted.diagnostics.records.filter((row) => row.commandType === "MATCH_STARTED").length, 1);
});

test("an unknown submission keeps its intent and retry does not allocate another", (t) => {
  const box = bench(t);
  let armed = false;
  let seen = 0;
  const fs = {
    ...box.fs,
    writeSync(request) {
      if (armed) {
        seen += 1;
        if (seen === 3) throw new Error("injected");
      }
      return box.fs.writeSync(request);
    },
  };
  assert.equal(enableControlledCapture(fs).status, "controlled");
  const session = createCaptureTestSession();
  const opened = session.open(fs);
  assert.equal(opened.scoreText, "0–0");
  armed = true;
  session.click("team-home");
  session.click("goal");
  const unknown = session.click("confirm");
  assert.equal(unknown.lastStatus, "OutcomeUnknown");
  assert.equal(unknown.scoreText, null);
  assert.equal(unknown.rows.some((row) => row.text && /\d/.test(row.text) && row.text.indexOf("latency") !== 0), false);
  const intent = unknown.draftId;
  const recovered = session.click("retry");
  assert.equal(recovered.lastStatus, "Confirmed");
  assert.equal(recovered.draftId, intent);
  assert.equal(recovered.scoreText, "1–0");
  assert.equal(openControlledCaptureHost(fs).submission(intent).status, "ValidReplay");
});

test("yellow, direct red, and second caution stay inside the catalogue", (t) => {
  const box = bench(t);
  const session = openReady(box);
  session.click("team-home");
  session.click("yellow");
  assert.equal(session.view().rows.some((row) => row.key === "teamOfficials"), true);
  session.click("player:participant-capture-h1");
  let snap = session.view();
  assert.equal(snap.rows[0].key, "reasonLater");
  assert.equal(snap.rows.some((row) => row.code === "P_DISSENT"), true);
  assert.equal(snap.rows.some((row) => row.code === "P_SERIOUS_FOUL"), false);
  snap = session.click("reason:P_DISSENT");
  assert.equal(snap.lastStatus, "Confirmed");
  assert.equal(snap.scoreText, "0–0");
  session.click("back");
  session.click("team-home");
  session.click("yellow");
  session.click("player:participant-capture-h1");
  snap = session.click("reason-later");
  assert.equal(snap.lastStatus, "Confirmed");
  assert.equal(snap.bannerKey, "controlledRecord");
  const pending = snap.diagnostics.pendingReasons;
  assert.equal(pending.length, 1);
  session.click("back");
  session.click("alerts");
  snap = session.click("complete:" + pending[0].recordId);
  assert.equal(snap.rows.some((row) => row.key === "reasonLater"), false);
  snap = session.click("reason:P_UNSPORTING");
  assert.equal(snap.lastStatus, "Confirmed");
  const recorded = snap.diagnostics.records.find((row) => row.recordId === pending[0].recordId);
  const host = openControlledCaptureHost(box.fs);
  const refined = host.annotate(recorded.recordId, { code: "P_UB_RECKLESS", catalogueVersion: LAW12_REPORT_CATALOGUE.version });
  assert.equal(refined.status, "Refused");
  assert.equal(refined.reason, "reason-refinement-blocked");
  session.click("back");
  session.click("alerts");
  const offer = session.view().rows.find((row) => row.id && row.id.indexOf("sendoff:") === 0);
  assert.ok(offer);
  assert.equal(offer.text.split(" ").length, 2);
  snap = session.click(offer.id);
  assert.equal(snap.lastStatus, "Confirmed");
  assert.equal(snap.diagnostics.sendOffs.length, 1);
  assert.equal(snap.diagnostics.sendOffs[0].pathway, "SECOND_CAUTION");
  assert.equal(snap.diagnostics.pendingReasons.some((row) => row.recordId === snap.diagnostics.sendOffs[0].recordId), false);
  assert.equal(snap.diagnostics.standing.some((row) => row.pendingSendOff), false);
  session.click("back");
  session.click("team-away");
  session.click("red");
  session.click("officials");
  session.click("player:official-capture-a1");
  assert.equal(session.view().rows.some((row) => row.code === "O_VIOLENT_CONDUCT"), false);
  session.click("reason-more");
  while (session.view().rows.some((row) => row.id === "reason-more")) session.click("reason-more");
  assert.equal(session.view().rows.some((row) => row.code === "O_VIOLENT_CONDUCT"), true);
  assert.equal(session.view().rows.some((row) => row.code === "P_SERIOUS_FOUL"), false);
  snap = session.click("reason:O_VIOLENT_CONDUCT");
  assert.equal(snap.lastStatus, "Confirmed");
  const illegal = host.submit(host.createDraft({
    type: "SEND_OFF",
    subject: { kind: "PARTICIPANT", id: "participant-capture-a1" },
    reason: { code: "P_DISSENT", catalogueVersion: LAW12_REPORT_CATALOGUE.version },
    pathway: "DIRECT",
  }));
  assert.equal(illegal.status, "Refused");
  assert.equal(illegal.reason, "reason-incompatible");
  box.unchanged();
});

test("observations keep known references and reconciliation does not replace them", (t) => {
  const box = bench(t);
  const session = openReady(box);
  session.click("team-home");
  session.click("sub");
  session.click("player:participant-capture-h1");
  session.click("player:participant-capture-h2");
  let snap = session.view();
  assert.equal(snap.lastStatus, "Confirmed");
  assert.equal(snap.bannerKey, "controlledRecord");
  assert.equal(snap.scoreText, "0–0");
  session.click("back");
  session.click("team-home");
  session.click("sub");
  session.click("player:participant-capture-h1");
  session.click("unlisted");
  snap = session.click("shirt:10");
  assert.equal(snap.lastStatus, "Confirmed");
  assert.equal(snap.bannerKey, "observationRetained");
  assert.equal(snap.diagnostics.observations[0].labels.incoming, "shirt #10");
  assert.equal(snap.diagnostics.observations[0].knownParticipants.outgoingId, "participant-capture-h1");
  assert.equal(snap.diagnostics.observations[0].knownParticipants.incomingId, null);
  assert.equal(snap.diagnostics.standing.some((row) => row.pendingSendOff), false);
  const observationId = snap.diagnostics.observations[0].observationId;
  const host = openControlledCaptureHost(box.fs);
  const conflict = host.reconcile(observationId, host.createDraft({
    type: "SUBSTITUTION",
    teamId: "team-capture-fixture-home",
    outgoingId: "participant-capture-h2",
    incomingId: "participant-capture-h1",
  }));
  assert.equal(conflict.status, "Refused");
  assert.equal(conflict.reason, "observation-participant-conflict");
  session.click("back");
  session.click("alerts");
  session.click("reconcile:" + observationId);
  snap = session.click("pick:participant-capture-h2");
  assert.equal(snap.lastStatus, "Confirmed");
  assert.equal(snap.bannerKey, "controlledRecord");
  assert.equal(snap.scoreText, "0–0");
  assert.equal(snap.diagnostics.observations[0].reconciliation.status, "reconciled");
  box.unchanged();
});

test("a corrupt history paints no numeric fallback", (t) => {
  const box = bench(t);
  const session = openReady(box);
  const witness = join(box.dir, "forref_watch_controlled_capture_v1." + CAPTURE_FIXTURE_MATCH_ID + ".witness");
  writeFileSync(witness, "broken\n");
  resetControlledCaptureHostForTests();
  const restarted = createCaptureTestSession().open(box.fs);
  assert.equal(restarted.scoreText, null);
  assert.equal(restarted.rows.some((row) => row.text && /^[0-9]/.test(row.text)), false);
  assert.equal(restarted.rows.some((row) => row.key === "scoreUncertain" || row.key === "scoreConflict"), true);
});
