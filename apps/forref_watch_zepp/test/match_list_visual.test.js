import test from "node:test";
import assert from "node:assert/strict";
import { register } from "node:module";
import { liveWidgets, resetWidgets } from "./platform/zos_bundle.js";
import * as fs from "./platform/fs_backend.js";
import { ACCENT, TEXT_PRIMARY } from "../utils/theme.js";
import { canonicalAssignmentEnvelopeV2 } from "../utils/assignment_envelope.js";
import { buildMatchDocumentV1 } from "../utils/match_document_v1.js";
import { createReceivedMatchDocuments } from "../utils/received_match_documents.js";
import { durablePath } from "../utils/installation_continuity.js";
import { INSTALLATION_FILE } from "../utils/installation_id.js";
import { forgetMatchList } from "../utils/match_list_view.js";

register(new URL("./platform/zos_hooks.js", import.meta.url));
const { matchListSurface } = await import("../utils/match_list_surface.js");
const { clear, metrics } = await import("../utils/chrome.js");
const { t } = await import("../utils/text.js");
let spec;
globalThis.Page = page => { spec = page; };
await import("../page/gt/select/index.page.js");

const presentation = {
  home: { abbreviation: "BVB", primary: "000000", secondary: "FFD600" },
  away: { abbreviation: "RMA", primary: "FFFFFF", secondary: "723CD0" },
  date: "2026-12-15", kickoffMinutes: 1140,
};
const entry = { homeName: "Borussia Dortmund", awayName: "Real Madrid", presentation };
function reset(round, ro) {
  clear();
  resetWidgets();
  forgetMatchList();
  fs.resetPlatformFiles();
  const app = { globalData: { display: "A", localeTest: ro ? "ro-RO" : "" } };
  globalThis.getApp = () => app;
  globalThis.testDeviceInfo = round ? { screenShape: 1, width: 480, height: 480 } : { screenShape: 0, width: 390, height: 450 };
}
const nodes = type => liveWidgets().filter(n => n.type === type);
const labels = () => nodes("text").map(n => n.props.text);
const fills = () => nodes("fill").map(n => n.props.color);

for (const round of [true, false]) for (const ro of [true, false]) {
  test("W05 full rows, press/cancel, scroll, date and kit order " + (round ? "round " : "rect ") + (ro ? "RO" : "EN"), () => {
    reset(round, ro);
    const taps = [];
    const rows = Array.from({ length: 10 }, (_, i) => ({ entry, action: () => taps.push(i) }));
    matchListSurface(metrics(), t("officiateTitle"), rows);
    const view = nodes("view-container")[0];
    const { x, y, w, h, scroll_enable } = view.props;
    assert.deepEqual([x, y, w, h, scroll_enable], round ? [80, 120, 320, 280, 1] : [24, 94, 342, 330, 1]);
    assert.deepEqual(labels().slice(0, 5), [
      ro ? "ARBITREAZĂ" : "OFFICIATE", "BVB", "RMA", "vs", ro ? "15 dec. · 19:00" : "15 Dec · 19:00",
    ]);
    assert.deepEqual(fills().slice(1, 6), [0x697b83, 0, 0xffd600, 0xffffff, 0x723cd0]);
    assert.equal(view.children[0].props.h, 5 * h);
    const buttons = nodes("button");
    assert.equal(buttons.length, 10);
    buttons.forEach(({ props }, i) => assert.deepEqual([props.x, props.y, props.w, props.h], [0, i * h / 2, w, h / 2]));
    const before = JSON.stringify(view);
    for (const event of ["out", "up"]) {
      buttons[1].emit("down");
      assert.deepEqual(nodes("text").filter(n => n.props.color === ACCENT).map(n => n.props.text), ["BVB", "RMA"]);
      assert.equal(nodes("text")[1].props.color, TEXT_PRIMARY);
      buttons[1].emit(event);
      assert.equal(JSON.stringify(view), before);
    }
    buttons[9].props.click_func();
    assert.deepEqual(taps, [9]);
  });
}

test("W05 renders an offline received copy with independent missing fields and 00:00", () => {
  reset(true, true);
  const watchInstallationId = "22222222-2222-4222-8222-222222222222";
  const matchId = "33333333-3333-4333-8333-333333333333";
  const phoneInstallationId = "11111111-1111-4111-8111-111111111111";
  fs.writeFileSync({ path: durablePath(INSTALLATION_FILE), data: watchInstallationId });
  const document = buildMatchDocumentV1(canonicalAssignmentEnvelopeV2({
    matchId, recipientInstallationId: watchInstallationId, principalId: "referee",
    homeName: "Știința Târgu Mureș", awayName: "Real Madrid", homeTeamId: "team1", awayTeamId: "team2",
    halfDurationMs: 2700000, participants: null, competitionRules: null,
  }));
  const matchPresentation = {
    ...presentation, matchId, assignmentHash: document.genesis.assignmentHash, kickoffMinutes: 0,
    home: { abbreviation: "  ", primary: null, secondary: "FFC000" },
    away: { abbreviation: "RMA", primary: "FFFFFF", secondary: "bad" },
  };
  assert.ok(createReceivedMatchDocuments(fs).retain({ matchId, phoneInstallationId, watchInstallationId, document, matchPresentation }));
  const page = Object.create(spec);
  page.onInit();
  page.build();
  assert.deepEqual(labels(), ["ARBITREAZĂ", "ȘTM", "RMA", "vs", "15 dec. · 00:00", "SIMULARE"]);
  assert.deepEqual(fills().slice(-4), [0x697b83, 0xffc000, 0xffffff, 0x697b83]);
});

test("W05 unavailable and empty have distinct noninteractive localized messages", () => {
  for (const state of ["", "unavailable"]) {
    reset(false, false);
    matchListSurface(metrics(), t("officiateTitle"), [], state);
    assert.deepEqual(labels().slice(1), state ? ["Matches unavailable", "Local storage could not be read"]
      : ["No matches ready", "Prepare on your phone"]);
    assert.equal(nodes("button").length, 0);
  }
});

test("W05 long codes keep both lines and all kit markers inside their own row", () => {
  reset(true, false);
  const data = { ...presentation, home: { abbreviation: "FCSB LONG" }, away: { abbreviation: "WWWWWWWWWWWW" } };
  matchListSurface(metrics(), "OFFICIATE", [{ entry: { ...entry, presentation: data }, action() {} }]);
  assert.deepEqual(labels().slice(1, 5), ["FCSB", "LONG", "WWWWWW", "WWWWWW"]);
  const view = nodes("view-container")[0];
  for (const { props: p } of view.children.slice(1)) assert.ok(p.x >= 0 && p.x + p.w <= 320 && p.y >= 0 && p.y + p.h <= 140);
  nodes("button")[0].emit("down");
  assert.equal(nodes("text").filter(n => n.props.color === ACCENT).length, 4);
});
