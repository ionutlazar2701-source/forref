import { readFileSync, readdirSync, statSync, writeFileSync } from "@zos/fs";
import { push } from "@zos/router";
import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { bindBack, clear, gradientRule, logDevice, stack } from "../../../utils/chrome";
import { nextLinkVisit, requestWithLinkRecovery, retireLinkVisit } from "../../../utils/device_messaging";
import { forgetMatchList } from "../../../utils/match_list_view";
import { newProvisionRequestId, PROVISION_PAGE_TIMEOUT_MS } from "../../../utils/provision_bridge";
import { afterPaint } from "../../../utils/screen_yield";
import { t } from "../../../utils/text";
import { ACCENT, DIVIDER, TEXT_WARNING } from "../../../utils/theme";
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
    const rows = [];
    if (this.notice) rows.push({ label: t(this.notice), fitText: true,
      color: this.notice === "syncDone" ? undefined : TEXT_WARNING });
    if (this.result) {
      const { matches, training } = this.result;
      const line = (kind, incoming, outgoing) => t(kind) + " · " +
        t("syncIncoming") + " " + incoming + " · " + t("syncOutgoing") + " " + outgoing;
      rows.push({ label: line("syncMatches", matches.stored, matches.returned), fitText: true, color: matches.ok ? undefined : TEXT_WARNING });
      rows.push({ label: line("syncTraining", training.stored, training.sessions.filter((item) => item.confirmed).length),
        fitText: true, color: training.ok ? undefined : TEXT_WARNING });
    }
    if (!this.job) {
      rows.push({ label: t("syncStart"), name: "sync-start", fill: "primary", action: () => this.start() });
      rows.push({ label: t("syncOpenTools"), name: "sync-tools", action: () => push({ url: "page/gt/provision/index.page" }) });
    }
    stack(this.metrics, t("syncTitle"), rows);
    const w = Math.floor(this.metrics.width / 2);
    gradientRule({ x: Math.floor((this.metrics.width - w) / 2), y: this.metrics.round ? 63 : 102, w, h: 1 }, ACCENT, DIVIDER);
  },
  start() {
    if (this.job) return;
    const app = typeof getApp === "function" ? getApp() : null;
    if (!app) { this.notice = "syncIncomplete"; this.paint(); return; }
    this.result = null;
    const job = this.job = { app, visit: nextLinkVisit(app) };
    this.notice = "syncRunning";
    this.paint();
    afterPaint(() => { if (this.job === job) this.execute(job); });
  },
  async execute(job) {
    const { app, visit } = job;
    const { peer } = sync.association();
    const isCurrent = () => this.job === job && app.globalData?.linkVisit === visit;
    let result = null;
    try {
      if (peer && isCurrent()) {
        result = await sync.run({
          peer, isCurrent, allocate: newProvisionRequestId,
          request: (message) => requestWithLinkRecovery({
            app, plugin: appPlugin, visit, message, timeout: PROVISION_PAGE_TIMEOUT_MS,
            isCurrent: () => isCurrent() && sameSyncPeer(sync.association().peer, peer),
          }),
        });
      }
    } catch { /* Report the unresolved exchange. */ }
    if (!isCurrent()) return;
    forgetMatchList();
    this.stop();
    this.result = result;
    this.notice = !peer ? "syncPair" : result?.ok ? "syncDone" : "syncIncomplete";
    this.paint();
  },
});
