import { readFileSync } from "node:fs";
import { completedFixture } from "./memory_return_fixture.mjs";
import { returnFixtureMemory } from "../../utils/fixture_memory_return.js";

const input = JSON.parse(readFileSync(0, "utf8"));
const sealed = completedFixture({ ...input, ...input.association });
if (!sealed) {
  process.stdout.write(JSON.stringify({ ok: false, reason: "memory-seal" }));
} else {
  const { url, ...options } = input;
  let gatewayReason;
  const result = await returnFixtureMemory({
    ...options, url,
    sealed: input.targetMatchId ? { ...sealed, matchId: input.targetMatchId } : sealed,
    fetchImpl: async (request) => {
      const { url: endpoint, ...init } = request;
      if (input.officialOperation) {
        init.body = init.body.replace('"memory.return.fixture"', '"memory.return"');
      }
      const response = await fetch(endpoint, init);
      if (response.status === 409) gatewayReason = (await response.clone().json()).reason;
      if (input.dropAck) {
        await response.arrayBuffer();
        throw new Error("test: drop response after phone commit");
      }
      // Exercise the Zepp runtime's decoded-text fallback as well as native
      // byte responses, including an escaped literal replacement character.
      return input.textOnly ? { status: response.status, text: () => response.text() } : response;
    },
  });
  process.stdout.write(JSON.stringify({ ...result, gatewayReason, export: sealed.raw }));
}
