import { readStoredText } from "./goal_journal.js";
import { readDurableInstallation, readDurableText } from "./installation_continuity.js";
import { LAW12_REPORT_CATALOGUE } from "./law12_report_catalogue.js";
import { MATCH_REGISTRY_FILE, commitVerified, readMatchRegistry } from "./match_registry.js";
import { sha256Hex } from "./sha256_hex.js";
import { canonicalWatchProvisionV1, stageMarker } from "./watch_provision.js";
import { openControlledWatchCapture } from "./controlled_watch_capture.js";
import { readControlledCapture } from "./capture_test_gate.js";
import { CONTROLLED_CAPTURE_NAMESPACE } from "./controlled_match_memory.js";

export const CAPTURE_FIXTURE_MATCH_ID = "forref-controlled-capture-fixture";
export const CAPTURE_FIXTURE_HOME = "team-capture-fixture-home";
export const CAPTURE_FIXTURE_AWAY = "team-capture-fixture-away";
export const CAPTURE_FIXTURE_PRINCIPAL = "principal-capture-fixture";
export const CAPTURE_MATCH_STARTED = "capture-fixture-match-started";
export const CAPTURE_PERIOD_STARTED = "capture-fixture-period-started";
export const CAPTURE_FIXTURE_REQUEST = "00000000-0000-4000-8000-00000000c038";

export const CAPTURE_FIXTURE_SUBJECTS = Object.freeze([
  Object.freeze({ id: "participant-capture-h1", kind: "PARTICIPANT", teamId: CAPTURE_FIXTURE_HOME, key: "captureHome1" }),
  Object.freeze({ id: "participant-capture-h2", kind: "PARTICIPANT", teamId: CAPTURE_FIXTURE_HOME, key: "captureHome2" }),
  Object.freeze({ id: "participant-capture-a1", kind: "PARTICIPANT", teamId: CAPTURE_FIXTURE_AWAY, key: "captureAway1" }),
  Object.freeze({ id: "participant-capture-a2", kind: "PARTICIPANT", teamId: CAPTURE_FIXTURE_AWAY, key: "captureAway2" }),
  Object.freeze({ id: "official-capture-h1", kind: "TEAM_OFFICIAL", teamId: CAPTURE_FIXTURE_HOME, key: "captureOfficialHome" }),
  Object.freeze({ id: "official-capture-a1", kind: "TEAM_OFFICIAL", teamId: CAPTURE_FIXTURE_AWAY, key: "captureOfficialAway" }),
]);

const FIXTURE_REGISTRY = "forref_watch_controlled_capture_fixture_registry_v1.txt";
const OWNER_FILE = "forref_controlled_capture_owner_v1.txt";
const INTENT_FILE = "forref_controlled_capture_intent_v1.txt";
const DRAFT_FILE = "forref_controlled_capture_draft_v1.txt";
const FIXTURE_ROOT = "forref_controlled_capture_fixture_store." + CAPTURE_FIXTURE_MATCH_ID + ".root";
const FIXTURE_ADMISSION = "forref_controlled_capture_fixture_store." + CAPTURE_FIXTURE_MATCH_ID + ".admission";
const JOURNAL = CONTROLLED_CAPTURE_NAMESPACE + CAPTURE_FIXTURE_MATCH_ID + ".journal";

const FIXTURE_IDS = new Set([CAPTURE_FIXTURE_MATCH_ID, CAPTURE_FIXTURE_HOME, CAPTURE_FIXTURE_AWAY]);

let held = null;

export function resetControlledCaptureHostForTests() {
  held = null;
}

function refuse(reason) {
  return { ok: false, reason: reason };
}

function writeExact(fs, path, body) {
  try {
    fs.writeFileSync({ path: path, data: body, options: { encoding: "utf8" } });
  } catch (err) {
    return false;
  }
  const back = readStoredText(fs, path);
  return back.status === "ok" && back.text === body || body === "" && back.status === "absent";
}

function claimOwner(fs) {
  if (held && held.token) return { ok: true, token: held.token };
  const existing = readStoredText(fs, OWNER_FILE);
  if (existing.status === "unreadable") return refuse("owner-unreadable");
  const token = "capture-owner-" + Date.now().toString(36) + "-" + Math.random().toString(36).slice(2);
  if (!writeExact(fs, OWNER_FILE, token)) return refuse("owner-unreadable");
  return { ok: true, token: token };
}

function collision(fs) {
  const read = readDurableText(fs, MATCH_REGISTRY_FILE);
  if (!read || read.status === "unreadable") return "collision-evidence-unreadable";
  const registry = readMatchRegistry({ read: () => read });
  if (!registry.ok) return "collision-evidence-unreadable";
  for (let i = 0; i < registry.matches.length; i += 1) {
    const row = registry.matches[i];
    if (FIXTURE_IDS.has(row.matchId) || FIXTURE_IDS.has(row.homeTeamId) || FIXTURE_IDS.has(row.awayTeamId)) {
      return "operational-identity-collision";
    }
  }
  return "";
}

function historyState(fs) {
  const read = readStoredText(fs, JOURNAL);
  if (read.status === "unreadable") return "unreadable";
  return read.status === "ok" ? "present" : "absent";
}

function bindings() {
  return CAPTURE_FIXTURE_SUBJECTS.map((subject) => ({
    matchId: CAPTURE_FIXTURE_MATCH_ID,
    subjectKind: subject.kind,
    subjectId: subject.id,
    teamId: subject.teamId,
  }));
}

function provisionText(writerDeviceId) {
  return canonicalWatchProvisionV1({
    matchId: CAPTURE_FIXTURE_MATCH_ID,
    principalId: CAPTURE_FIXTURE_PRINCIPAL,
    homeTeamId: CAPTURE_FIXTURE_HOME,
    homeName: "Fixture Home",
    awayTeamId: CAPTURE_FIXTURE_AWAY,
    awayName: "Fixture Away",
    halfDurationMs: 45 * 60 * 1000,
    writerDeviceId: writerDeviceId,
    provisionVersion: 1,
  });
}

function seedFixture(fs, writerDeviceId) {
  const history = historyState(fs);
  if (history === "unreadable") return refuse("fixture-history-unreadable");
  const registry = readStoredText(fs, FIXTURE_REGISTRY);
  const root = readStoredText(fs, FIXTURE_ROOT);
  if (registry.status === "unreadable" || root.status === "unreadable") return refuse("fixture-registry-unreadable");
  if (history === "present" && registry.status !== "ok") return refuse("fixture-registry-missing");
  if (history === "present" && root.status !== "ok") return refuse("fixture-provision-missing");
  if (registry.status === "ok" || root.status === "ok" || history === "present") {
    if (registry.status !== "ok" || root.status !== "ok") return refuse("fixture-provision-missing");
    return { ok: true, seeded: false };
  }
  const canonical = provisionText(writerDeviceId);
  const hash = sha256Hex(canonical);
  if (!writeExact(fs, FIXTURE_ROOT, canonical)) return refuse("fixture-provision-unreadable");
  if (!writeExact(fs, FIXTURE_ADMISSION, stageMarker(hash, "WATCH_CONFIG_VERIFIED"))) return refuse("fixture-provision-unreadable");
  const committed = commitVerified({
    read: () => readStoredText(fs, FIXTURE_REGISTRY),
    write: (body) => writeExact(fs, FIXTURE_REGISTRY, body) ? { status: "ok", text: body } : { status: "unreadable" },
  }, {
    matchId: CAPTURE_FIXTURE_MATCH_ID,
    homeTeamId: CAPTURE_FIXTURE_HOME,
    homeName: "Fixture Home",
    awayTeamId: CAPTURE_FIXTURE_AWAY,
    awayName: "Fixture Away",
    halfDurationMs: 45 * 60 * 1000,
    contentHash: hash,
    writerDeviceId: writerDeviceId,
    requestId: CAPTURE_FIXTURE_REQUEST,
    generation: 1,
    status: "verified",
  });
  if (!committed.ok) return refuse("fixture-registry-unreadable");
  return { ok: true, seeded: true };
}

function allocateIntentId(fs) {
  const current = readStoredText(fs, INTENT_FILE);
  if (current.status === "unreadable") throw new Error("intent-unreadable");
  const previous = current.status === "absent" ? 0 : Number(String(current.text).trim());
  if (!Number.isInteger(previous) || previous < 0) throw new Error("intent-unreadable");
  const next = String(previous + 1);
  if (!writeExact(fs, INTENT_FILE, next)) throw new Error("intent-unreadable");
  return "capture-fixture-intent-" + next;
}

function openPort(fs) {
  return openControlledWatchCapture({
    controlled: true,
    exclusiveWriter: true,
    matchId: CAPTURE_FIXTURE_MATCH_ID,
    catalogue: LAW12_REPORT_CATALOGUE,
    subjectBindings: bindings(),
    fs: fs,
    allocateIntentId: () => allocateIntentId(fs),
    fixtureRecordedAt: () => {
      const stamp = new Date().toISOString();
      if (!/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$/.test(stamp)) throw new Error("timestamp");
      return stamp;
    },
    registry: { read: () => readStoredText(fs, FIXTURE_REGISTRY) },
    installation: { read: () => readDurableText(fs, "forref_watch_installation_v1.txt") },
    openProvision: () => ({
      readRoot: () => readStoredText(fs, FIXTURE_ROOT),
      readAdmission: () => readStoredText(fs, FIXTURE_ADMISSION),
    }),
  });
}

function stable(type, captureIntentId) {
  return { matchId: CAPTURE_FIXTURE_MATCH_ID, captureIntentId: captureIntentId, command: { type: type } };
}

export function ensureControlledCaptureStart(port) {
  let view = port.read();
  if (!view || view.recovery !== "ready") return view;
  const started = (view.confirmedCaptures || []).some((row) => row.commandType === "MATCH_STARTED");
  if (!started) {
    const match = port.submit(stable("MATCH_STARTED", CAPTURE_MATCH_STARTED));
    if (match.status !== "Confirmed" && match.status !== "ValidReplay") return port.read();
    view = port.read();
    if (!view || view.recovery !== "ready") return view;
  }
  const period = (view.confirmedCaptures || []).some((row) => row.commandType === "PERIOD_STARTED");
  if (!period) {
    const opened = port.submit(stable("PERIOD_STARTED", CAPTURE_PERIOD_STARTED));
    if (opened.status !== "Confirmed" && opened.status !== "ValidReplay") return port.read();
  }
  return port.read();
}

function timed(api, op, fn) {
  const start = Date.now();
  try {
    return fn();
  } finally {
    api.latencyMs = Date.now() - start;
    console.log("FORREF_CAPTURE elapsedMs=" + api.latencyMs + " op=" + op);
  }
}

/**
 * One application-owned capture host. The owner token is read back before
 * the port is constructed. A second call in this process returns that port.
 */
export function openControlledCaptureHost(fs) {
  if (held && held.api) return held.api;
  held = { token: "", api: null };
  try {
    if (readControlledCapture(fs) !== "controlled") {
      held = null;
      return refuse("capture-gate-closed");
    }
    const owner = claimOwner(fs);
    if (!owner.ok) {
      held = null;
      return owner;
    }
    held.token = owner.token;
    const blocked = collision(fs);
    if (blocked) {
      held = null;
      return refuse(blocked);
    }
    const installation = readDurableInstallation(fs);
    if (!installation.ok || !installation.id) {
      held = null;
      return refuse(installation.reason === "unreadable" ? "installation-unreadable" : "installation-missing");
    }
    const seeded = seedFixture(fs, installation.id);
    if (!seeded.ok) {
      held = null;
      return seeded;
    }
    const port = openPort(fs);
    const api = {
      ok: true,
      matchId: CAPTURE_FIXTURE_MATCH_ID,
      ownerToken: owner.token,
      latencyMs: 0,
      read: () => timed(api, "read", () => port.read()),
      createDraft: (command) => timed(api, "createDraft", () => port.createDraft(command)),
      submit: (draft) => timed(api, "submit", () => port.submit(draft)),
      observe: (draft) => timed(api, "observe", () => port.observe(draft)),
      reconcile: (observationId, draft) => timed(api, "reconcile", () => port.reconcile(observationId, draft)),
      annotate: (recordId, reason) => timed(api, "annotate", () => port.annotate(recordId, reason)),
      recover: () => timed(api, "recover", () => port.recover()),
      submission: (captureIntentId) => timed(api, "submission", () => port.submission(captureIntentId)),
      resolveSubject: (subject) => port.resolveSubject(subject),
      ensureStart: () => ensureControlledCaptureStart(port),
      remember: (record) => writeExact(fs, DRAFT_FILE, JSON.stringify(record)),
      recall: () => {
        const read = readStoredText(fs, DRAFT_FILE);
        if (read.status !== "ok") return null;
        try {
          return JSON.parse(read.text);
        } catch (err) {
          return null;
        }
      },
      forget: () => {
        if (readStoredText(fs, DRAFT_FILE).status === "absent") return true;
        return writeExact(fs, DRAFT_FILE, "");
      },
    };
    held.api = api;
    return api;
  } catch (err) {
    held = null;
    return refuse("capture-host-unreadable");
  }
}
