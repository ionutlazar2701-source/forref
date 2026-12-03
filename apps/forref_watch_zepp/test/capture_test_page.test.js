import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";

import { catalogueCoversLabels, glassLabel, presentationMatchesCatalogue } from "../utils/capture_test_labels.js";
import { LAW12_REPORT_CATALOGUE } from "../utils/law12_report_catalogue.js";

const page = readFileSync(new URL("../page/gt/capture-test/index.page.js", import.meta.url), "utf8");
const settings = readFileSync(new URL("../page/gt/settings/index.page.js", import.meta.url), "utf8");
const live = readFileSync(new URL("../page/gt/live/index.page.js", import.meta.url), "utf8");

test("the capture page binds session.click and does not open persistence or the clock", () => {
  assert.equal(page.includes("session.click"), true);
  assert.equal(page.includes("session.open"), true);
  assert.equal(page.includes("stack("), true);
  for (const banned of ["controlled_match_memory", "controlled_capture_ledger", "match_clock", ".journal", ".witness", ".ledger", ".frontier", "openControlledWatchCapture"]) {
    assert.equal(page.includes(banned), false, banned);
  }
  assert.equal(live.includes("capture-test"), false);
  assert.equal(settings.includes("settings-capture-test"), true);
  assert.equal(settings.includes("enableControlledCapture"), true);
  const build = settings.slice(settings.indexOf("Page({"));
  assert.equal(build.includes("enableControlledCapture"), false);
});

test("glass labels and presentation order follow the imported catalogue", () => {
  assert.equal(LAW12_REPORT_CATALOGUE.version, "forref.law12-report.v1");
  assert.equal(catalogueCoversLabels(), true);
  assert.equal(presentationMatchesCatalogue(), true);
  assert.equal(glassLabel("P_UNSPORTING", "en"), "Unsporting");
  assert.equal(glassLabel("P_UNSPORTING", "ro"), "Nesportiv");
  assert.equal(glassLabel("O_LEAVE_TA", "ro"), "Ieșire pentru confrontare");
});
