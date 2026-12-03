import { readFileSync, writeFileSync } from "@zos/fs";
import { durablePath, readDurableText } from "./installation_continuity.js";
import { INSTALLATION_FILE } from "./installation_id.js";
import { MATCH_REGISTRY_FILE, transferAdmissionName, transferRootName } from "./match_registry.js";
import {
  beginWarmup,
  bindLifecyclePage,
  chooseKickoffTeam,
  endWarmup,
  lifecycleOwnerMatch,
  openActivatedLifecycle,
  performLifecycleCommand,
  sampleControlledClock,
  sampleWarmup,
  startControlledPreview,
} from "./match_lifecycle.js";
import { createFileProvisionStore } from "./provision_transport.js";

export function deviceLifecycleFs() {
  return { readFileSync: readFileSync, writeFileSync: writeFileSync };
}

export function deviceLifecycleRegistry() {
  return {
    read() {
      return readDurableText({ readFileSync: readFileSync }, MATCH_REGISTRY_FILE);
    },
  };
}

export function deviceLifecycleInstallation() {
  return {
    read() {
      return readDurableText({ readFileSync: readFileSync }, INSTALLATION_FILE);
    },
  };
}

export function deviceLifecycleProvision(matchId) {
  return (rootName, admissionName) => {
    if (rootName !== transferRootName(matchId) || admissionName !== transferAdmissionName(matchId)) return null;
    return createFileProvisionStore(
      { readFileSync: readFileSync, writeFileSync: writeFileSync },
      durablePath(rootName),
      durablePath(admissionName)
    );
  };
}

export function openDeviceLifecycle(matchId) {
  return openActivatedLifecycle({
    matchId: matchId,
    registry: deviceLifecycleRegistry(),
    installation: deviceLifecycleInstallation(),
    openProvision: deviceLifecycleProvision(matchId),
    fs: deviceLifecycleFs(),
  });
}

export function resumeDeviceLifecycle() {
  const owner = lifecycleOwnerMatch(deviceLifecycleFs());
  if (!owner.ok) return owner;
  if (!owner.matchId) return { ok: false, reason: "no-match", officialMatchStarted: false, officialPeriodStarted: false, officialMatchEnded: false };
  return openDeviceLifecycle(owner.matchId);
}

function admissionFor(matchId) {
  return {
    registry: deviceLifecycleRegistry(),
    installation: deviceLifecycleInstallation(),
    openProvision: deviceLifecycleProvision(matchId),
  };
}

export function bindDevicePage(opened) {
  if (!opened || !opened.ok) return opened;
  return Object.assign({}, opened, { ticket: bindLifecyclePage(opened.ticket) });
}

export function chooseDeviceKickoff(matchId, teamId, ticket) {
  return chooseKickoffTeam(deviceLifecycleFs(), matchId, teamId, ticket, admissionFor(matchId));
}

export function beginDeviceWarmup(matchId, utc, ticket) {
  return beginWarmup(deviceLifecycleFs(), matchId, utc, ticket, admissionFor(matchId));
}

export function sampleDeviceWarmup(matchId, utc, ticket) {
  return sampleWarmup(deviceLifecycleFs(), matchId, utc, ticket);
}

export function endDeviceWarmup(matchId, utc, ticket) {
  return endWarmup(deviceLifecycleFs(), matchId, utc, ticket, admissionFor(matchId));
}

export function startDevicePreview(matchId, utc, ticket) {
  return startControlledPreview(deviceLifecycleFs(), matchId, utc, ticket, admissionFor(matchId));
}

export function sampleDeviceClock(matchId, utc, ticket) {
  return sampleControlledClock(deviceLifecycleFs(), matchId, utc, ticket);
}

export function commandDeviceLifecycle(matchId, intent, utc, ticket, confirmed) {
  return performLifecycleCommand({
    fs: deviceLifecycleFs(),
    matchId: matchId,
    intent: intent,
    utc: utc,
    ticket: ticket,
    confirmed: confirmed,
    admission: admissionFor(matchId),
  });
}
