import assert from "node:assert/strict";
import { closeSync, constants, fsyncSync, openSync, readFileSync, statSync, writeSync } from "node:fs";
import { join } from "node:path";

import { commitVerified, transferRootName } from "../../utils/match_registry.js";
import { createMemoryTextStore } from "../../utils/provision_transport.js";
import { canonicalWatchProvisionV1, stageMarker } from "../../utils/watch_provision.js";
import { sha256Hex } from "../../utils/sha256_hex.js";

const { root, entries } = JSON.parse(readFileSync(
  new URL("./controlled_match_records.json", import.meta.url), "utf8",
));
const matchA = { ...root, homeName: "Nord", awayName: "Sud", halfDurationMs: 45 * 60_000, provisionVersion: 1 };
const matchB = otherMatch("b", 35);
const matchC = otherMatch("c", 30);
const binds = [
  ["PARTICIPANT", "participant-a", root.homeTeamId],
  ["PARTICIPANT", "participant-b", root.awayTeamId],
  ["PARTICIPANT", "participant-c", root.awayTeamId],
  ["TEAM_OFFICIAL", "official-a", root.homeTeamId],
].map(([subjectKind, subjectId, teamId]) => ({ matchId: root.matchId, subjectKind, subjectId, teamId }));

function otherMatch(key, minutes) {
  return {
    ...matchA,
    matchId: matchA.matchId.replaceAll("a", key),
    principalId: "principal-" + key,
    homeTeamId: "team-" + key + "-home",
    awayTeamId: "team-" + key + "-away",
    halfDurationMs: minutes * 60_000,
  };
}

function options(dir) {
  const installation = createMemoryTextStore();
  installation.write(root.writerDeviceId);
  const registry = createMemoryTextStore();
  const provision = new Map();
  for (const [index, document] of [matchA, matchB, matchC].entries()) {
    const text = canonicalWatchProvisionV1(document);
    const contentHash = sha256Hex(text);
    assert.equal(commitVerified(registry, {
      ...document, generation: 1, contentHash, status: "verified",
      requestId: "00000000-0000-4000-8000-00000000000" + index,
    }).ok, true);
    provision.set(transferRootName(document.matchId), {
      readRoot: () => ({ status: "ok", text }),
      readAdmission: () => ({ status: "ok", text: stageMarker(contentHash, "WATCH_CONFIG_VERIFIED") }),
    });
  }
  return {
    controlled: true, matchId: root.matchId, installation, registry, subjectBindings: binds,
    openProvision: (path) => provision.get(path),
    fs: {
      ...constants,
      statSync: ({ path }) => statSync(join(dir, path)),
      readFileSync: ({ path }) => readFileSync(join(dir, path), "utf8"),
      openSync: ({ path, flag }) => openSync(join(dir, path), flag),
      writeSync: ({ fd, buffer }) => writeSync(fd, new Uint8Array(buffer)),
      closeSync: ({ fd }) => { fsyncSync(fd); closeSync(fd); return 0; },
    },
  };
}

export { root, entries, matchA, matchB, matchC, binds, options };
