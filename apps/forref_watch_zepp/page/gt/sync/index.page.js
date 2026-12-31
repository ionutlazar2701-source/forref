import { readFileSync, readdirSync, statSync, writeFileSync } from "@zos/fs";
import { align } from "@zos/ui";
import { push } from "@zos/router";
import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { bindBack, clear, logDevice, paintBase } from "../../../utils/chrome";
import { isTemporaryLinkFailure, nextLinkVisit, requestWithLinkRecovery, retireLinkVisit } from "../../../utils/device_messaging";
import { forgetMatchList } from "../../../utils/match_list_view";
import { newProvisionRequestId, PROVISION_PAGE_TIMEOUT_MS } from "../../../utils/provision_request";
import { appGlobalData } from "../../../utils/state";
import { afterPaint } from "../../../utils/screen_yield";
import { t } from "../../../utils/text";
import { SYNC_SEPARATOR, medium, semibold, watchSurface } from "../../../utils/watch_surface";
import { TEXT_SECONDARY, TEXT_WARNING } from "../../../utils/theme";
import { createWatchSync, sameSyncPeer } from "../../../utils/watch_sync";

const sync = createWatchSync({ readFileSync, readdirSync, statSync, writeFileSync });

Page({
  build() {
    this.metrics = logDevice("sync");
    bindBack(false);
    this.paint();
  },
  onHide() {
    if (this.job) this.notice = "syncIncomplete";
    this.stop();
  },
  onDestroy() { this.stop(); },
  onShow() { if (this.metrics) this.paint(); },
  stop() {
    if (!this.job) return;
    retireLinkVisit(this.job.app, this.job.visit);
    this.job = null;
  },
  paint() {
    clear();
    const m = this.metrics;
    paintBase(m);
    const { round, lane, line, divider, target } = watchSurface(m);
    line(lane(84, 40, 320), t("syncTitle"), 34, { font: semibold });
    if (this.job) {
      line(lane(round ? 250 : 242, 46), t(this.notice), 34, { font: medium });
      line(lane(round ? 289 : 281, 32), this.job.phase || t("syncWait"), round ? 22 : 21, { color: TEXT_SECONDARY });
      return;
    }
    const w = round ? 320 : 342;
    let y = round ? 114 : 108;
    const hint = this.result?.matches.reportPending ? "documentReportPending" :
      this.result && isTemporaryLinkFailure(this.result.reason) ? "syncOpenPhone" :
      this.result?.reason?.startsWith("association") ? "syncPair" : "";
    if (this.notice) {
      const h = hint ? 32 : this.result ? 44 : 74;
      line(lane(y + h / 2, h, w), t(this.notice), this.result ? 26 : 28, { font: medium });
      y += h;
    } else {
      y += 47;
    }
    if (this.result) {
      const { matches, training } = this.result;
      const summary = (kind, ok, incoming, outgoing) => {
        line(lane(y + 12, 24), t(kind), 21, { font: medium, color: ok ? undefined : TEXT_WARNING });
        line(lane(y + 34, 20), t("syncIncoming") + " " + incoming, 17, { color: TEXT_SECONDARY });
        line(lane(y + 54, 20), t("syncOutgoing") + " " + outgoing, 17, { color: TEXT_SECONDARY });
        y += 66;
      };
      summary("syncMatches", matches.ok, matches.stored, matches.returned);
      summary("syncTraining", training.ok, training.stored, training.sessions.filter(item => item.confirmed).length);
      if (hint) {
        line(lane(y + 11, 22, w), t(hint), 17, { color: TEXT_WARNING });
        y += 22;
      }
    }
    const command = (key, action) => {
      const h = this.result ? 56 : 80;
      const row = lane(y + h / 2, h, round && y > 340 ? 296 : w);
      const label = line({ ...row, x: row.x + 4, w: row.w - (round ? 8 : 36) }, t(key), round ? 36 : 34,
        { font: medium, align: round ? align.CENTER_H : align.LEFT });
      if (!round) line({ x: row.x + w - 18, y, w: 18, h }, "›", 26, { font: medium, color: TEXT_SECONDARY });
      target(row, label, action);
      y += h;
    };
    command("syncStart", () => this.start());
    divider(round ? 80 : 24, y - 1, w, SYNC_SEPARATOR);
    command("syncOpenTools", () => push({ url: "page/gt/provision/index.page" }));
  },
  start() {
    if (this.job) return;
    this.result = null;
    const app = typeof getApp === "function" ? getApp() : null;
    if (!app) { this.notice = "syncIncomplete"; this.paint(); return; }
    const job = this.job = { app, visit: nextLinkVisit(app) };
    this.notice = "syncRunning";
    this.paint();
    afterPaint(() => { if (this.job === job) this.execute(job); });
  },
  async execute(job) {
    const { app, visit } = job;
    const { peer } = sync.association();
    const isCurrent = () => this.job === job && appGlobalData(app)?.linkVisit === visit;
    let result = null;
    try {
      if (peer && isCurrent()) {
        result = await sync.run({
          peer, isCurrent, allocate: newProvisionRequestId,
          progress: (phase, index, total) => {
            if (!isCurrent()) return;
            job.phase = t(phase) + (total ? " · " + index + "/" + total : "");
            this.paint();
            return new Promise((resume) => afterPaint(resume));
          },
          request: (message) => requestWithLinkRecovery({
            app, plugin: appPlugin, visit, message, timeout: PROVISION_PAGE_TIMEOUT_MS,
            isCurrent: () => isCurrent() && sameSyncPeer(sync.association().peer, peer),
          }),
        });
      }
    } catch { /* Report the unresolved exchange. */ }
    if (this.job !== job) return;
    if (!isCurrent()) result = null;
    forgetMatchList();
    this.stop();
    this.result = result;
    this.notice = !peer ? "syncPair" : result?.ok ? "syncDone" : "syncIncomplete";
    this.paint();
  },
});
