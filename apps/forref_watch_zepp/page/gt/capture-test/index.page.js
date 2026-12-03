import { logDevice, bindBack, clear, stack } from "../../../utils/chrome";
import { deviceCaptureFs } from "../../../utils/capture_test_fs";
import { glassLabel } from "../../../utils/capture_test_labels";
import { createCaptureTestSession } from "../../../utils/capture_test_session";
import { localeChoice, t } from "../../../utils/text";

const session = createCaptureTestSession();

function rowLabel(row) {
  if (row.code) return glassLabel(row.code, localeChoice().lang === "ro-RO" ? "ro" : "en");
  const base = row.key ? t(row.key) : "";
  if (!row.text) return base;
  return base ? base + " " + row.text : row.text;
}

function paint() {
  const m = logDevice("capture-test");
  clear();
  const snap = session.view();
  const rows = [];
  if (snap.bannerKey) rows.push({ label: t(snap.bannerKey) });
  for (let i = 0; i < snap.rows.length; i += 1) {
    const row = snap.rows[i];
    rows.push({
      label: rowLabel(row),
      name: row.id || "capture-line-" + i,
      action: row.id ? () => { session.click(row.id); paint(); } : undefined,
    });
  }
  stack(m, t(snap.titleKey), rows);
}

Page({
  build() {
    bindBack(false);
    session.open(deviceCaptureFs());
    paint();
  },
});
