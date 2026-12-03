import { startFixture } from "./controlled_start_fixture.js";

export function unifiedMatchFixture(dir, match, intentPrefix = "unified-event") {
  const { deps, declaration } = startFixture(dir, match);
  let index = 0;
  return {
    deps: {
      ...deps,
      allocateIntentId: () => intentPrefix + "-" + (++index),
      fixtureRecordedAt: () => "2026-10-02T12:05:00.000Z",
    },
    declaration,
  };
}
