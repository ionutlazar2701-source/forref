import { readInstallationId } from "./installation_id.js";
import { readMatchRegistry, transferAdmissionName, transferRootName } from "./match_registry.js";
import { createWatchProvisionAdmission, parseWatchProvisionV1 } from "./watch_provision.js";

const FIXTURE_TEAM_IDS = {
  "forref-pair-home": true,
  "forref-pair-away": true,
  "forref-enroll-home": true,
  "forref-enroll-away": true,
};

function refuse(reason) {
  return Object.freeze({ ok: false, reason: reason, context: null });
}

function fixtureTeam(id) {
  return FIXTURE_TEAM_IDS[id] === true;
}

function readOnlyStore(store) {
  return {
    readRoot() {
      return store.readRoot();
    },
    readAdmission() {
      return store.readAdmission();
    },
  };
}

function rootRefusal(read) {
  if (!read || read.status === "absent") return "root-missing";
  if (read.status !== "ok" || !read.text) return "root-unreadable";
  return "";
}

function parseRefusal(reason) {
  if (reason === "halfDurationMs") return "half-duration";
  if (reason === "generation") return "generation";
  if (reason === "writerDeviceId") return "writer";
  if (reason === "matchId") return "match-id";
  if (reason === "teamId") return "team-id";
  if (reason === "principalId") return "principal";
  return "corrupt-root";
}

function admissionRefusal(loaded) {
  if (!loaded) return "admission-invalid";
  if (loaded.state === "AUTHORITY_CONFLICT") {
    return loaded.reason === "installation-identity" ? "installation-identity" : "writer";
  }
  if (loaded.reason === "root-unverified") return "root-unreadable";
  if (loaded.reason === "missing-root" || loaded.state === "UNPROVISIONED") return "root-missing";
  if (loaded.reason === "corrupt-root") return "corrupt-root";
  if (loaded.reason === "admission-unverified") return "admission-unreadable";
  if (loaded.reason === "incomplete-verification") return "admission-missing";
  if (loaded.reason === "admission-mismatch") return "admission-invalid";
  return "admission-invalid";
}

function readableInstallation(store) {
  return {
    read() {
      const read = store.read();
      if (!read || typeof read !== "object" || Array.isArray(read) || typeof read.status !== "string") {
        throw new Error("installation-read");
      }
      if (read.status === "ok" && read.text != null && read.text !== "" && typeof read.text !== "string") {
        throw new Error("installation-read");
      }
      return read;
    },
  };
}

function installationReason(installation) {
  if (!installation || typeof installation !== "object" || typeof installation.ok !== "boolean") {
    return "installation-unreadable";
  }
  if (installation.ok && typeof installation.id === "string" && installation.id) return "";
  if (installation.reason === "unreadable") return "installation-unreadable";
  if (installation.reason === "corrupt") return "installation-corrupt";
  if (installation.ok) return "installation-unreadable";
  return "installation-missing";
}

function ambiguous(matches) {
  const ids = Object.create(null);
  const hashes = Object.create(null);
  for (let i = 0; i < matches.length; i += 1) {
    const row = matches[i];
    if (ids[row.matchId] || hashes[row.contentHash]) return true;
    ids[row.matchId] = true;
    hashes[row.contentHash] = true;
  }
  return false;
}

/**
 * Read-only resolution of one explicit match id.
 *
 * Audited reuse:
 * - readMatchRegistry reads the index text and returns. It does not write.
 * - transferRootName and transferAdmissionName are pure.
 * - parseWatchProvisionV1 is pure.
 * - loadDurable reads the root and the admission. The store passed in exposes
 *   only those two reads.
 * - readInstallationId reads the installation file. On a missing, unreadable,
 *   or corrupt id it logs the existing FORREF_PROVISION diagnostic and writes
 *   nothing. A throw, a non-object read, or a non-string payload becomes
 *   installation-unreadable. The minting installation loader stays unused.
 *
 * The registry row has no principal. The principal is taken from the canonical
 * document. Pair and enroll team ids are refused so a fixture cannot resolve.
 * WATCH_CONFIG_VERIFIED and WATCH_ACTIVATED use the same identity comparisons.
 * The admission state is reported. It is not a second match identity.
 */
export function resolveSelectedMatch(deps) {
  const matchId = deps && typeof deps.matchId === "string" ? deps.matchId : "";
  const rootName = transferRootName(matchId);
  const admissionName = transferAdmissionName(matchId);
  if (!rootName || !admissionName) return refuse("match-id");

  if (!deps.registry || typeof deps.registry.read !== "function") return refuse("registry-unreadable");
  let registry;
  try {
    registry = readMatchRegistry(deps.registry);
  } catch (err) {
    return refuse("registry-unreadable");
  }
  if (!registry || !registry.ok) return refuse(registry && registry.reason ? registry.reason : "registry-corrupt");
  if (ambiguous(registry.matches)) return refuse("registry-ambiguous");

  const row = registry.matches.find((item) => item.matchId === matchId);
  if (!row) return refuse("not-in-registry");
  if (row.generation !== 1) return refuse("generation");
  if (fixtureTeam(row.homeTeamId) || fixtureTeam(row.awayTeamId)) return refuse("fixture");

  if (!deps.installation || typeof deps.installation.read !== "function") return refuse("installation-missing");
  let installation;
  try {
    installation = readInstallationId(readableInstallation(deps.installation));
  } catch (err) {
    return refuse("installation-unreadable");
  }
  const failedInstallation = installationReason(installation);
  if (failedInstallation) return refuse(failedInstallation);

  if (typeof deps.openProvision !== "function") return refuse("root-missing");
  let store;
  try {
    store = deps.openProvision(rootName, admissionName);
  } catch (err) {
    return refuse("root-unreadable");
  }
  if (!store || typeof store.readRoot !== "function" || typeof store.readAdmission !== "function") {
    return refuse("root-missing");
  }
  const viewed = readOnlyStore(store);
  let root;
  try {
    root = viewed.readRoot();
  } catch (err) {
    return refuse("root-unreadable");
  }
  const missingRoot = rootRefusal(root);
  if (missingRoot) return refuse(missingRoot);

  const parsed = parseWatchProvisionV1(root.text);
  if (!parsed.document) return refuse(parseRefusal(parsed.reason));
  const document = parsed.document;
  if (document.matchId !== matchId) return refuse("match-id");
  if (fixtureTeam(document.homeTeamId) || fixtureTeam(document.awayTeamId)) return refuse("fixture");

  let loaded;
  try {
    loaded = createWatchProvisionAdmission(viewed).loadDurable(installation.id, false);
  } catch (err) {
    return refuse("admission-unreadable");
  }
  if (!loaded || (loaded.state !== "WATCH_CONFIG_VERIFIED" && loaded.state !== "WATCH_ACTIVATED")) {
    return refuse(admissionRefusal(loaded));
  }
  if (loaded.contentHash !== document.contentHash || loaded.canonical !== document.canonical) {
    return refuse("hash");
  }

  if (document.contentHash !== row.contentHash) return refuse("hash");
  if (document.writerDeviceId !== installation.id || document.writerDeviceId !== row.writerDeviceId) {
    return refuse("writer");
  }
  if (document.homeTeamId !== row.homeTeamId || document.awayTeamId !== row.awayTeamId) return refuse("team-id");
  if (document.homeName !== row.homeName || document.awayName !== row.awayName) return refuse("team-name");
  if (document.halfDurationMs !== row.halfDurationMs) return refuse("half-duration");
  if (!document.principalId) return refuse("principal");

  return Object.freeze({
    ok: true,
    reason: "",
    context: Object.freeze({
      matchId: document.matchId,
      contentHash: document.contentHash,
      writerDeviceId: document.writerDeviceId,
      generation: 1,
      principalId: document.principalId,
      homeTeamId: document.homeTeamId,
      homeName: document.homeName,
      awayTeamId: document.awayTeamId,
      awayName: document.awayName,
      halfDurationMs: document.halfDurationMs,
      admissionState: loaded.state,
      rootName: rootName,
      admissionName: admissionName,
    }),
  });
}
