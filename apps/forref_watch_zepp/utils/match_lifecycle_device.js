import { readFileSync, writeFileSync } from "@zos/fs";
import { durablePath, readDurableText } from "./installation_continuity.js";
import { INSTALLATION_FILE } from "./installation_id.js";
import { MATCH_REGISTRY_FILE, transferAdmissionName, transferRootName } from "./match_registry.js";
import { lifecycleOwnerMatch, openActivatedLifecycle } from "./match_lifecycle.js";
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
  if (!owner.matchId) return { ok: false, reason: "no-match", officialMatchStarted: false, officialPeriodStarted: false };
  return openDeviceLifecycle(owner.matchId);
}
