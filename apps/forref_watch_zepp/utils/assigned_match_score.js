import { readEmptyMatchMemory } from "./empty_match_memory.js";

/** Projects the initial score from the verified empty sporting frontier. */
export function readAssignedMatchScore({ fs, matchId }) {
  const memory = readEmptyMatchMemory({ fs, matchId });
  if (memory.status !== "VerifiedEmpty") return { kind: "ScoreUnavailable" };

  const { homeTeamId, awayTeamId } = memory.teamBindings;
  const goalsByTeam = Object.create(null);
  goalsByTeam[homeTeamId] = 0;
  goalsByTeam[awayTeamId] = 0;
  return { kind: "KnownScore", goalsByTeam };
}
