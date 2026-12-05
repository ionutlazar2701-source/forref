import { readEmptyMatchMemory } from "./empty_match_memory.js";

/** Projects the initial score, optionally bound to the assignment already open in the UI. */
export function readAssignedMatchScore({ fs, matchId, assignmentHash }) {
  const memory = readEmptyMatchMemory({ fs, matchId });
  if (memory.status !== "VerifiedEmpty" ||
      (assignmentHash !== undefined && memory.identity.assignmentHash !== assignmentHash)) {
    return { kind: "ScoreUnavailable" };
  }

  const { homeTeamId, awayTeamId } = memory.teamBindings;
  const goalsByTeam = Object.create(null);
  goalsByTeam[homeTeamId] = 0;
  goalsByTeam[awayTeamId] = 0;
  return { kind: "KnownScore", goalsByTeam };
}
