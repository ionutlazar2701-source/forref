import { readFileSync } from "node:fs";
import { register } from "node:module";
import { performance } from "node:perf_hooks";
import { strict as assert } from "node:assert";
import { canonicalAssignmentEnvelopeV2, parseAssignmentEnvelopeV2 } from "../utils/assignment_envelope.js";
import { buildMatchDocumentV1 } from "../utils/match_document_v1.js";
import { createReceivedMatchDocuments } from "../utils/received_match_documents.js";
import { createMatchRehearsal } from "../utils/match_rehearsal.js";
import { forgetMatchList } from "../utils/match_list_view.js";
import * as fs from "./platform/fs_backend.js";
import { liveWidgets, resetWidgets } from "./platform/zos_bundle.js";

register("./platform/zos_hooks.js", import.meta.url);

const fixture = JSON.parse(readFileSync(new URL("./fixtures/mm_02_verified_empty_score.json", import.meta.url)));
const base = parseAssignmentEnvelopeV2(fixture.assignmentCanonical, true).document;
const id = (n) => "10000000-0000-4000-8000-" + n.toString(16).padStart(12, "0");
const watch = base.recipientInstallationId;
const phone = id(999);
const documents = createReceivedMatchDocuments(fs);
const t0 = 1700000000000;
const systemLog = console.log;
console.log = () => {};
Date.now = () => t0 + 30 * 60000;
globalThis.getApp = () => ({ globalData: {} });
fs.writeFileSync({ path: "data://forref_watch_installation_v1.txt", data: watch });
for (let i = 1; i <= 20; i++) {
  const matchId = id(i);
  const document = buildMatchDocumentV1(canonicalAssignmentEnvelopeV2({
    ...base, matchId, homeName: "Home " + i, awayName: "Away " + i,
  }));
  assert.ok(documents.retain({ matchId, document, watchInstallationId: watch, phoneInstallationId: phone }));
}
const writer = createMatchRehearsal({ fs, documents, installation: () => ({ ok: true, id: watch }) });
let shown = writer.load(id(1));
shown = writer.perform(id(1), shown, "SELECT_KICKOFF", t0 - 1, base.homeTeamId);
shown = writer.perform(id(1), shown, "START_GAME", t0);
for (let i = 1; i <= 24; i++) shown = writer.perform(id(1), shown, "GOAL", t0 + i * 60000, base.homeTeamId);
assert.equal(shown.current.home, 24);

const { saveTrainingPlan, saveTrainingExecution } = await import("../utils/training_store.js");
const { startTraining, endTraining } = await import("../utils/training_session.js");
for (let i = 1; i <= 20; i++) {
  const plan = saveTrainingPlan({ schema: "forref.training.plan.v1", planId: id(100 + i), revision: 1,
    name: "Training " + i, blocks: [{ id: id(200 + i), role: "work", name: "Work", durationMs: 60000 }] });
  assert.ok(plan);
  if (i <= 10) assert.ok(saveTrainingExecution(endTraining(startTraining(plan, id(300 + i), t0), t0 + 60000, "completed")));
}

let spec;
globalThis.Page = (page) => { spec = page; };
async function load(path) {
  await import(path);
  return spec;
}
const matches = await load("../page/gt/select/index.page.js");
const train = await load("../page/gt/train/index.page.js");
const match = await load("../page/gt/match-rehearsal/index.page.js");
function percentile(samples, ratio) {
  const sorted = samples.slice().sort((a, b) => a - b);
  return Number(sorted[Math.ceil(sorted.length * ratio) - 1].toFixed(3));
}
function measure(spec, expected, matchId) {
  const firstPaint = [];
  const ready = [];
  const scans = [];
  for (let i = 0; i < 45; i++) {
    resetWidgets();
    forgetMatchList();
    globalThis.forrefDeferTimers = true;
    globalThis.forrefDeferredTimer = null;
    const instance = Object.create(spec);
    instance.onInit?.(matchId ? JSON.stringify({ matchId }) : undefined);
    const before = fs.directoryReadCount();
    const start = performance.now();
    if (matchId) Object.create(matches).openReceived(matchId);
    instance.build();
    const painted = performance.now();
    globalThis.forrefDeferredTimer?.();
    const stop = performance.now();
    assert.ok(liveWidgets().some(({ props }) => props?.text?.includes(expected)));
    if (i >= 5) {
      firstPaint.push(painted - start);
      ready.push(stop - start);
      scans.push(fs.directoryReadCount() - before);
    }
    instance.onDestroy?.();
  }
  return {
    firstPaintP50ms: percentile(firstPaint, 0.50), firstPaintP95ms: percentile(firstPaint, 0.95),
    readyP50ms: percentile(ready, 0.50), readyP95ms: percentile(ready, 0.95),
    directoryScans: [...new Set(scans)],
  };
}
systemLog(JSON.stringify({
  matches: measure(matches, "Home 1"),
  training: measure(train, "Training 1"),
  match: measure(match, "24", id(1)),
}, null, 2));
