import { options, matchA } from "./controlled_memory_fixture.js";
import { canonicalWatchProvisionV1, stageMarker } from "../../utils/watch_provision.js";
import { sha256Hex } from "../../utils/sha256_hex.js";

export function startFixture(dir, match = matchA) {
  const provision = canonicalWatchProvisionV1(match);
  const contentHash = sha256Hex(provision);
  return {
    deps: {
      ...options(dir), matchId: match.matchId, exclusiveWriter: true,
      openProvision: () => ({
        readRoot: () => ({ status: "ok", text: provision }),
        readAdmission: () => ({ status: "ok", text: stageMarker(contentHash, "WATCH_ACTIVATED") }),
      }),
    },
    declaration: {
      matchId: match.matchId, contentHash, intentId: "deliberate-start-1",
      anchor: {
        kind: "START_GAME_DECLARATION", capturedAt: "2026-10-02T12:00:00.000Z",
        continuityDomainId: "fixture-boot-1", monotonicElapsedMs: 42_321,
      },
    },
  };
}
