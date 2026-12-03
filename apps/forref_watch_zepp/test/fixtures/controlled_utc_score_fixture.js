import { UTC_DECLARATION_KIND } from "../../utils/controlled_start_declaration.js";
import { unifiedMatchFixture } from "./controlled_unified_match_fixture.js";

export function utcScoreFixture(dir, match) {
  const { deps, declaration } = unifiedMatchFixture(dir, match);
  return {
    deps,
    declaration: {
      intentId: declaration.intentId,
      matchId: declaration.matchId,
      contentHash: declaration.contentHash,
      kind: UTC_DECLARATION_KIND,
      capturedAtUtc: declaration.anchor.capturedAt,
    },
  };
}
