let view = null;

export function recallMatchList() {
  return view;
}

export function rememberMatchList(assigned, received) {
  // Authorization and participants are always loaded by the selected route.
  const matches = assigned.matches.map(({ matchId, homeName, awayName, halfDurationMs, presentation }) =>
    ({ matchId, homeName, awayName, halfDurationMs, presentation }));
  view = { assigned: { ...assigned, matches }, received };
}

export function forgetMatchList() {
  view = null;
}
