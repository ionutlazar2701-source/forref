import test from "node:test";
import assert from "node:assert/strict";
import { register } from "node:module";
import { resetPlatformFiles } from "./platform/fs_backend.js";
import { writeFileSync } from "./platform/fs_backend.js";
import { backs, liveWidgets, pushes, replaces, resetWidgets } from "./platform/zos_bundle.js";

register("./platform/zos_hooks.js", import.meta.url);

const plan = {
  schema: "forref.training.plan.v1",
  planId: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",
  revision: 1,
  name: "Interval",
  blocks: [
    { id: "11111111-1111-4111-8111-111111111111", role: "warmup", name: "Warm-up", durationMs: 600000 },
    {
      id: "22222222-2222-4222-8222-222222222222",
      role: "repeat",
      name: "Intervals",
      repetitions: 6,
      blocks: [
        { id: "33333333-3333-4333-8333-333333333333", role: "work", name: "Work", durationMs: 60000 },
        { id: "44444444-4444-4444-8444-444444444444", role: "recovery", name: "Recovery", durationMs: 90000 },
      ],
    },
    { id: "55555555-5555-4555-8555-555555555555", role: "cooldown", name: "Cooldown", durationMs: 300000 },
  ],
};

function labels() {
  return liveWidgets().map((node) => node.props.text).filter((text) => typeof text === "string");
}

function clickLabel(text) {
  const node = [...liveWidgets()].reverse().find((item) => item.props.text === text && item.props.click_func);
  assert.ok(node, text);
  node.props.click_func();
}

test("Train lists a stored plan and a restarted session shows the block that time has reached", async (t) => {
  resetPlatformFiles();
  resetWidgets();
  pushes.length = 0;
  replaces.length = 0;
  backs.length = 0;
  globalThis.forrefVibrations = 0;
  globalThis.getApp = () => ({ globalData: {} });
  t.after(() => {
    resetPlatformFiles();
    resetWidgets();
    delete globalThis.forrefVibrations;
    delete globalThis.getApp;
    delete globalThis.testAppPlugin;
  });
  const store = await import("../utils/training_store.js");
  const session = await import("../utils/training_session.js");
  const saved = store.saveTrainingPlan(plan);
  assert.ok(saved);
  assert.ok(store.saveTrainingPlan({ ...plan, planId: "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb", name: "Sprints" }));
  assert.ok(store.saveTrainingPlan({ ...plan, planId: "cccccccc-cccc-4ccc-8ccc-cccccccccccc", name: "Recovery" }));
  assert.equal(session.formatTrainingClock(session.plannedDurationMs(saved)), "30:00");
  globalThis.Page = (spec) => { globalThis.trainPage = spec; };
  await import("../page/gt/train/index.page.js");
  delete globalThis.Page;
  globalThis.trainPage.onInit();
  globalThis.trainPage.build();
  assert.ok(labels().some((text) => text.includes("Interval") && text.includes("30:00")));
  assert.ok(labels().some((text) => text.includes("Sprints")));
  assert.ok(labels().some((text) => text.includes("Recovery")));
  assert.equal(labels().includes("NEXT"), false);
  assert.equal(labels().includes("PREVIOUS"), false);
  assert.equal(labels().includes("SYNCHRONIZE") || labels().includes("NOT SYNCHRONIZED"), true);
  globalThis.Page = (spec) => { globalThis.warmPage = spec; };
  await import("../page/gt/train-warm/index.page.js");
  delete globalThis.Page;
  globalThis.warmPage.onInit(JSON.stringify({ planId: saved.planId }));
  globalThis.warmPage.build();
  assert.ok(labels().includes("START TRAINING"));

  const first = session.startTraining(saved, "dddddddd-dddd-4ddd-8ddd-dddddddddddd", Date.now() - 601000);
  const second = session.startTraining(saved, "eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee", Date.now());
  assert.equal(first.planHash, second.planHash);
  assert.notEqual(first.executionId, second.executionId);
  assert.ok(store.saveTrainingExecution(first));
  globalThis.warmPage.build();
  assert.equal(labels().includes("START TRAINING"), false);
  assert.ok(labels().includes("RESUME"));
  globalThis.Page = (spec) => { globalThis.livePage = spec; };
  await import("../page/gt/train-live/index.page.js");
  delete globalThis.Page;
  globalThis.livePage.onInit(JSON.stringify({ executionId: first.executionId }));
  globalThis.livePage.build();
  assert.ok(labels().includes("Work"));
  assert.ok(labels().some((text) => text.startsWith("REP 1/6")));
  assert.ok(labels().some((text) => text.includes("Recovery") && text.includes("01:30")));
  assert.equal(globalThis.forrefVibrations, 1);
  clickLabel("PAUSE");
  assert.ok(labels().includes("RESUME"));
  clickLabel("END SESSION");
  clickLabel("CONFIRM END");
  assert.equal(replaces.at(-1).url, "page/gt/train-done/index.page");
  assert.equal(pushes.some((item) => item.url === "page/gt/train-done/index.page"), false);
  const opened = replaces.length;
  globalThis.livePage.build();
  assert.equal(replaces.length, opened, "returning to the finished session does not open the summary again");
  const ended = store.trainingExecution(first.executionId);
  assert.equal(ended.end.reason, "ended-early");
  assert.notEqual(ended.end.reason, "completed");

  const finished = session.endTraining(second, Date.now() + 30 * 60 * 1000, "completed");
  assert.ok(store.saveTrainingExecution(finished));
  globalThis.Page = (spec) => { globalThis.donePage = spec; };
  await import("../page/gt/train-done/index.page.js");
  delete globalThis.Page;
  globalThis.donePage.onInit(JSON.stringify({ executionId: second.executionId }));
  globalThis.donePage.build();
  assert.ok(labels().includes("COMPLETED"));
  assert.ok(labels().some((text) => text.includes("30:00")));
  assert.ok(labels().some((text) => text.includes("14")));
  assert.ok(labels().includes("SYNCHRONIZE"));
  assert.ok(labels().includes("BACK"));
  clickLabel("BACK");
  assert.equal(backs.length, 1);

  const watchId = "11111111-1111-4111-8111-111111111111";
  const calls = [];
  writeFileSync({ path: "data://forref_watch_installation_v1.txt", data: watchId });
  writeFileSync({
    path: "data://forref_device_association_v2.json",
    data: JSON.stringify({
      state: "paired",
      watchInstallationId: watchId,
      associationId: "33333333-3333-4333-8333-333333333333",
      phoneInstallationId: "22222222-2222-4222-8222-222222222222",
    }),
  });
  globalThis.testAppPlugin = () => ({
    onCreate() {
      this.globalData.messaging = {
        onCall() {},
        request(message) {
          calls.push(message.method);
          const execution = message.params && message.params.execution;
          if (execution) {
            return Promise.resolve({
              ok: true,
              synced: true,
              disposition: "received",
              executionId: execution.executionId,
              planHash: execution.planHash,
              planName: execution.planName,
              reason: execution.end.reason,
            });
          }
          return Promise.resolve({ ok: true, plans: [], hashes: [] });
        },
      };
    },
  });
  clickLabel("SYNCHRONIZE");
  await new Promise((resolve) => setImmediate(resolve));
  assert.ok(calls.includes("WATCH_TRANSPORT_TRAINING_RESULT_V1"));
  assert.ok(labels().includes("SAVED ON PHONE"));
  assert.ok(labels().includes("REMOVED FROM WATCH"));
  assert.ok(labels().includes("BACK"));
  assert.equal(backs.length, 1);
  assert.equal(store.trainingExecution(first.executionId), null);
  assert.equal(store.trainingExecution(second.executionId), null);
  assert.equal(store.trainingPlan(saved.planId).name, "Interval");

  const heldId = "ffffffff-ffff-4fff-8fff-ffffffffffff";
  const held = session.endTraining(session.startTraining(saved, heldId, Date.now()), Date.now() + 1000, "ended-early");
  assert.ok(store.saveTrainingExecution(held));
  const sync = await import("../utils/training_sync.js");
  const refused = await sync.syncTraining(() => Promise.resolve({ ok: true, plans: [], hashes: [] }));
  assert.equal(refused.ok, false);
  assert.equal(store.trainingExecution(heldId).planName, "Interval");
  const mismatched = await sync.syncTraining((method, params) => Promise.resolve(params && params.execution
    ? { ok: true, synced: true, disposition: "received", executionId: "00000000-0000-4000-8000-000000000000", planHash: params.execution.planHash }
    : { ok: true, plans: [], hashes: [] }));
  assert.equal(mismatched.ok, false);
  assert.equal(store.trainingExecution(heldId).end.reason, "ended-early");

  store.saveTrainingPlan(plan);
  const renamed = store.saveTrainingPlan({ ...saved, name: "Changed", revision: 2 });
  assert.equal(renamed.name, "Changed");
  assert.equal(store.trainingPlan(saved.planId).name, "Changed");
  assert.equal(store.trainingExecution(heldId).planName, "Interval");
});
