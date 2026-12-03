import { readFileSync, writeFileSync } from "@zos/fs";
import { back, push } from "@zos/router";
import { appPlugin } from "@zeppos/zml/3.0/module/messaging/plugin/app";
import { bindBack, clear, logDevice, stack } from "../../../utils/chrome";
import { attachDeviceMessaging } from "../../../utils/device_messaging";
import { durablePath, readDurableText } from "../../../utils/installation_continuity";
import { INSTALLATION_FILE } from "../../../utils/installation_id";
import { MATCH_REGISTRY_FILE, readMatchRegistry, transferAdmissionName, transferRootName } from "../../../utils/match_registry";
import { createFileProvisionStore } from "../../../utils/provision_transport";
import { CONTROLLED_ACTIVATION_FILE, readControlledActivation } from "../../../utils/selected_gate";
import { designateDeviceMatch, openDeviceLifecycle } from "../../../utils/match_lifecycle_device";
import { resolveSelectedMatch } from "../../../utils/selected_match";
import { startControlledActivation } from "../../../utils/selected_entry";
import { t } from "../../../utils/text";
import { TEXT_WARNING } from "../../../utils/theme";

function registryStore() {
  return {
    read() {
      return readDurableText({ readFileSync: readFileSync }, MATCH_REGISTRY_FILE);
    },
  };
}

function installationStore() {
  return {
    read() {
      return readDurableText({ readFileSync: readFileSync }, INSTALLATION_FILE);
    },
  };
}

function gateOpen() {
  return readControlledActivation(() => readDurableText({ readFileSync: readFileSync }, CONTROLLED_ACTIVATION_FILE));
}

function openProvision(matchId) {
  return (rootName, admissionName) => {
    if (rootName !== transferRootName(matchId) || admissionName !== transferAdmissionName(matchId)) return null;
    return createFileProvisionStore({ readFileSync: readFileSync, writeFileSync: writeFileSync }, durablePath(rootName), durablePath(admissionName));
  };
}

function admissionOf(matchId) {
  try {
    return resolveSelectedMatch({
      matchId: matchId,
      registry: registryStore(),
      installation: installationStore(),
      openProvision: openProvision(matchId),
    });
  } catch (err) {
    return null;
  }
}

function admissionLabel(matchId) {
  const resolved = admissionOf(matchId);
  const state = resolved && resolved.ok ? resolved.context.admissionState : "";
  if (state === "WATCH_ACTIVATED") return t("admissionActivated");
  if (state === "WATCH_CONFIG_VERIFIED") return t("configVerified");
  return t("admissionUnread");
}

function runningApp() {
  const lookup = globalThis.getApp;
  return typeof lookup === "function" ? lookup() : null;
}

function minutesOf(entry) {
  return Math.round((entry.halfDurationMs || 0) / 60000);
}

Page({
  onInit() {
    this._matchId = "";
    this._busy = false;
    this._notice = "";
  },
  build() {
    this._metrics = logDevice("select");
    bindBack(false);
    this.paint();
  },
  paint() {
    clear();
    const loaded = readMatchRegistry(registryStore());
    const matches = loaded.ok ? loaded.matches : [];
    const selected = this._matchId
      ? matches.filter((entry) => entry.matchId === this._matchId)[0]
      : null;
    if (selected) {
      const minutes = minutesOf(selected);
      const rows = [
        { label: selected.awayName },
        { label: minutes + " + " + minutes },
        { label: admissionLabel(selected.matchId), color: TEXT_WARNING },
      ];
      const resolved = admissionOf(selected.matchId);
      const activated = !!(resolved && resolved.ok && resolved.context.admissionState === "WATCH_ACTIVATED");
      if (activated) {
        rows.push({
          label: t("openMatch"),
          name: "open-match",
          action: () => this.enter(selected.matchId),
        });
        rows.push({
          label: t("controlledTest"),
          name: "controlled-test",
          action: () => this.control(selected.matchId),
        });
      } else if (gateOpen()) {
        rows.push({
          label: t("controlledActivate"),
          name: "controlled-activate",
          action: () => this.activate(selected.matchId),
        });
      }
      if (this._notice) rows.push({ label: this._notice, color: TEXT_WARNING });
      rows.push({ label: t("matchList"), action: () => this.showList() });
      stack(this._metrics, selected.homeName, rows);
      return;
    }
    const rows = [{ label: t("configVerified"), color: TEXT_WARNING }];
    if (!loaded.ok) rows.push({ label: t("matchesKept"), color: TEXT_WARNING });
    else if (!matches.length) rows.push({ label: t("noVerifiedMatch") });
    for (let i = 0; i < matches.length; i += 1) {
      const entry = matches[i];
      rows.push({
        label: entry.homeName + "  ·  " + entry.awayName,
        name: "select-match-" + i,
        action: () => this.openMatch(entry.matchId),
      });
    }
    rows.push({ label: t("back"), action: () => back() });
    stack(this._metrics, t("availableMatches"), rows);
  },
  openMatch(matchId) {
    this._matchId = matchId;
    this._notice = "";
    this.paint();
  },
  showList() {
    this._matchId = "";
    this._notice = "";
    this.paint();
  },
  control(matchId) {
    const marked = designateDeviceMatch(matchId);
    if (!marked.ok) {
      this._notice = marked.reason === "preview-not-promoted" ? t("lifecycleUncertain") : marked.uncertain ? t("lifecycleUncertain") : t("admissionUnread");
      this.paint();
      return;
    }
    this.enter(matchId);
  },
  enter(matchId) {
    const opened = openDeviceLifecycle(matchId);
    if (!opened.ok) {
      this._notice = opened.uncertain ? t("lifecycleUncertain") : opened.reason === "lifecycle-held" ? t("lifecycleHeld") : t("admissionUnread");
      this.paint();
      return;
    }
    this._notice = "";
    push({ url: "page/gt/hub/index.page" });
  },
  activate(matchId) {
    if (this._busy || !gateOpen()) return;
    this._busy = true;
    const app = runningApp();
    const plugin = typeof appPlugin === "function" ? appPlugin : null;
    let messaging = null;
    try {
      messaging = app ? attachDeviceMessaging(app, plugin, 1) : null;
    } catch (err) {
      messaging = null;
    }
    const request = messaging && typeof messaging.request === "function"
      ? (message) => messaging.request(message, { timeout: 8000 })
      : null;
    startControlledActivation({
      controlled: true,
      matchId: matchId,
      registry: registryStore(),
      installation: installationStore(),
      openProvision: openProvision(matchId),
      sideRequest: request,
    }).then(() => {
      this._busy = false;
      this.paint();
    }).catch(() => {
      this._busy = false;
      this.paint();
    });
  },
});
