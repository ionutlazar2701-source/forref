import { Time } from "@zos/sensor";
import { closeSync, O_APPEND, O_CREAT, O_WRONLY, openSync, readFileSync, statSync, writeFileSync, writeSync } from "@zos/fs";
import { deviceNow } from "./clock_device.js";
import { probeTimeSources, startSampleFromProbe } from "./device_time_probe.js";
import {
  beginControlledGoal,
  cancelControlledGoal,
  confirmControlledGoal,
  controlledLifecycleCommand,
  designateControlledMatch,
  readControlledDesignation,
  readControlledScore,
  recoverControlledEvent,
  startControlledMatch,
} from "./controlled_match_host.js";
import { durablePath, readDurableText } from "./installation_continuity.js";
import { INSTALLATION_FILE } from "./installation_id.js";
import { MATCH_REGISTRY_FILE, transferAdmissionName, transferRootName } from "./match_registry.js";
import {
  beginWarmup,
  bindLifecyclePage,
  chooseKickoffTeam,
  endWarmup,
  inspectLifecycleEvidence,
  lifecycleOwnerMatch,
  openActivatedLifecycle,
  sampleControlledClock,
  sampleWarmup,
  startControlledPreview,
} from "./match_lifecycle.js";
import { createFileProvisionStore } from "./provision_transport.js";

export function deviceLifecycleFs() {
  return { readFileSync: readFileSync, writeFileSync: writeFileSync, statSync: statSync };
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

export function inspectDeviceLifecycle(matchId) {
  return inspectLifecycleEvidence(deviceLifecycleFs(), matchId);
}

export function resumeDeviceLifecycle() {
  const owner = lifecycleOwnerMatch(deviceLifecycleFs());
  if (!owner.ok) {
    console.log("FORREF_LIFECYCLE hub-reopen refuse=" + (owner.diagnostic || owner.reason));
    return owner;
  }
  if (!owner.matchId) {
    return {
      ok: false,
      reason: "no-match",
      diagnostic: "hub-no-owner",
      officialMatchStarted: false,
      officialPeriodStarted: false,
      officialMatchEnded: false,
    };
  }
  const opened = openDeviceLifecycle(owner.matchId);
  if (!opened.ok) console.log("FORREF_LIFECYCLE hub-reopen refuse=" + (opened.diagnostic || opened.reason));
  return opened;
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

function sportingPath(path) {
  const name = String(path || "");
  return name.indexOf("data://") === 0 ? name : durablePath(name);
}

export function deviceSportingFs() {
  return {
    statSync({ path }) {
      return statSync({ path: sportingPath(path) });
    },
    readFileSync(request) {
      return readFileSync({ path: sportingPath(request.path), options: request.options });
    },
    openSync({ path, flag }) {
      return openSync({ path: sportingPath(path), flag: flag });
    },
    writeSync(request) {
      return writeSync(request);
    },
    closeSync(request) {
      return closeSync(request);
    },
    writeFileSync({ path, data, options }) {
      return writeFileSync({ path: sportingPath(path), data: data, options: options });
    },
    O_WRONLY: O_WRONLY,
    O_CREAT: O_CREAT,
    O_APPEND: O_APPEND,
  };
}

export function deviceAnyProvision() {
  return (rootName, admissionName) => {
    const prefix = "forref_watch_transfer_v1.";
    if (typeof rootName !== "string" || rootName.indexOf(prefix) !== 0 || rootName.slice(-5) !== ".root") return null;
    const matchId = rootName.slice(prefix.length, rootName.length - 5);
    if (transferRootName(matchId) !== rootName || transferAdmissionName(matchId) !== admissionName) return null;
    return createFileProvisionStore(
      { readFileSync: readFileSync, writeFileSync: writeFileSync },
      durablePath(rootName),
      durablePath(admissionName)
    );
  };
}

function deviceGoalRecordedAt() {
  const ms = deviceNow();
  if (ms == null) throw new Error("fixture-timestamp-unavailable");
  return new Date(ms).toISOString();
}

export function deviceStartSample() {
  let target = null;
  try {
    target = new Time();
  } catch (err) {
    target = null;
  }
  const sample = startSampleFromProbe(probeTimeSources(target));
  console.log(
    "FORREF_TIME_PROBE utc=" + (sample.utcPresent ? "present" : "absent") +
      " monotonic=" + (sample.monotonicPresent ? "present" : "absent") +
      " adopted=false blocker=" + sample.blocker
  );
  return sample;
}

function controlledContext(matchId) {
  return {
    matchId: matchId,
    lifecycleFs: deviceLifecycleFs(),
    sportingFs: deviceSportingFs(),
    registry: deviceLifecycleRegistry(),
    installation: deviceLifecycleInstallation(),
    openProvision: deviceAnyProvision(),
    fixtureRecordedAt: deviceGoalRecordedAt,
  };
}

export function designateDeviceMatch(matchId) {
  return designateControlledMatch(controlledContext(matchId));
}

export function deviceControlledDesignation() {
  return readControlledDesignation(deviceLifecycleFs());
}

export function deviceUtcCapturedAt() {
  const ms = deviceNow();
  if (ms == null) return "";
  return new Date(ms).toISOString();
}

export function beginDeviceControlledStart(ticket, capturedAtUtc) {
  const stamp = typeof capturedAtUtc === "string" ? capturedAtUtc : deviceUtcCapturedAt();
  return startControlledMatch(controlledContext(ticket && ticket.matchId), ticket, stamp);
}

export function readDeviceControlledScore(matchId) {
  return readControlledScore(controlledContext(matchId));
}

export function beginDeviceGoal(ticket, teamId) {
  return beginControlledGoal(controlledContext(ticket && ticket.matchId), ticket, teamId);
}

export function confirmDeviceGoal(ticket, draft) {
  return confirmControlledGoal(controlledContext(ticket && ticket.matchId), ticket, draft);
}

export function cancelDeviceGoal(ticket, draft) {
  return cancelControlledGoal(controlledContext(ticket && ticket.matchId), ticket, draft);
}

export function recoverDeviceEvent(ticket, painted) {
  return recoverControlledEvent(controlledContext(ticket && ticket.matchId), ticket, painted);
}

export function commandDeviceLifecycle(matchId, intent, utc, ticket, confirmed) {
  return controlledLifecycleCommand({
    matchId: matchId,
    intent: intent,
    utc: utc,
    ticket: ticket,
    confirmed: confirmed,
    lifecycleFs: deviceLifecycleFs(),
    sportingFs: deviceSportingFs(),
    registry: deviceLifecycleRegistry(),
    installation: deviceLifecycleInstallation(),
    openProvision: deviceAnyProvision(),
    fixtureRecordedAt: deviceGoalRecordedAt,
  });
}
