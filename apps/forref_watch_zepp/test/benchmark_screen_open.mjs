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
import { liveWidgets, pushes, replaces, resetWidgets } from "./platform/zos_bundle.js";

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
const app = { globalData: {} };
globalThis.getApp = () => app;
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
for (let i = 1; i <= 24; i++) shown = writer.perform(id(1), shown, "GOAL", t0 + i * 60000, base.homeTeamId, undefined, { shirtNumber: 5 });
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
const entry = await load("../page/gt/match-entry/index.page.js");
const match = await load("../page/gt/match-rehearsal/index.page.js");
const warm = await load("../page/gt/train-warm/index.page.js");

function drain() {
  for (let turn = 0; globalThis.forrefDeferredTimer; turn++) {
    assert.ok(turn < 512);
    const resume = globalThis.forrefDeferredTimer;
    globalThis.forrefDeferredTimer = null;
    resume();
  }
}

function percentile(samples, ratio) {
  const sorted = samples.slice().sort((a, b) => a - b);
  return Number(sorted[Math.ceil(sorted.length * ratio) - 1].toFixed(3));
}
function measure(spec, expected, fromList, label) {
  const firstPaint = [];
  const ready = [];
  const scans = [];
  for (let i = 0; i < 45; i++) {
    resetWidgets();
    forgetMatchList();
    globalThis.forrefDeferTimers = true;
    globalThis.forrefDeferredTimer = null;
    const instance = Object.create(spec);
    const source = fromList && Object.create(fromList);
    let select;
    const routes = fromList === matches ? replaces : pushes;
    routes.length = 0;
    if (source) {
      source.onInit();
      source.build();
      drain();
      if (fromList === matches) {
        select = liveWidgets().filter(node => node.type === "button" && node.props.click_func)[label]?.props.click_func;
      } else {
        const list = liveWidgets().find(n => n.type === "view-container");
        list.props.scroll_frame_func({ yoffset: 10 * 111 });
        const row = list.children.find(n => n.props.text === label);
        select = list.children.find(n => n.type === "button" && n.props.y === row.props.y - 2)?.props.click_func;
      }
      assert.equal(typeof select, "function");
    }
    const before = fs.directoryReadCount();
    const start = performance.now();
    let painted;
    if (select) {
      select();
      if (fromList === matches) globalThis.forrefDeferredTimer();
      painted = performance.now();
      assert.equal(routes.length, 0);
      assert.ok(liveWidgets().some(node => node.props.text === (fromList === matches ? "Loading match…" : "Loading workout…")));
      assert.equal(fs.directoryReadCount(), before);
      drain();
      assert.equal(routes.length, 1);
      source.onHide();
      if (fromList === matches) {
        source.onDestroy();
        assert.equal(routes[0].url, "page/gt/match-entry/index.page");
        const hop = Object.create(entry);
        hop.onInit(routes[0].params);
        hop.build();
        drain();
        hop.onDestroy();
        assert.equal(routes.at(-1).url, "page/gt/match-rehearsal/index.page");
      }
    }
    instance.onInit?.(routes.at(-1)?.params);
    instance.build();
    painted ??= performance.now();
    drain();
    const stop = performance.now();
    if (fromList === matches) {
      assert.equal(instance.view?.ok, true);
      assert.equal(instance.view.binding.matchId, id(label + 1));
      assert.equal(instance.view.header.homeName, "Home " + (label + 1));
      assert.equal(instance.view.seq, label === 0 ? 26 : 0);
    }
    assert.ok(liveWidgets().some(({ props }) => props?.text?.includes(expected)));
    if (i >= 5) {
      firstPaint.push(painted - start);
      ready.push(stop - start);
      scans.push(fs.directoryReadCount() - before);
    }
    instance.onDestroy?.();
    if (fromList !== matches) source?.onDestroy();
  }
  return {
    firstPaintP50ms: percentile(firstPaint, 0.50), firstPaintP95ms: percentile(firstPaint, 0.95),
    readyP50ms: percentile(ready, 0.50), readyP95ms: percentile(ready, 0.95),
    directoryScans: [...new Set(scans)],
  };
}
systemLog(JSON.stringify({
  matches: measure(matches, "H1"),
  training: measure(train, "Training 1"),
  match: measure(match, "24", matches, 0),
  newMatch: measure(match, "H2 – A2", matches, 1),
  plan: measure(warm, "START", train, "Training 11"),
}, null, 2));
