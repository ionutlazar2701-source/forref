import { appGlobalData } from "./state.js";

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

// Independently bundled pages may not share the list module. Only hand
// over the selected row for display and scheduling, never a playable session.
export function previewSelection(entry) {
  const data = appGlobalData();
  if (data) data.matchPreview = entry ? {
    watchId: entry.watchId, phoneInstallationId: entry.phoneInstallationId, documentHash: entry.documentHash,
    assignmentHash: entry.assignmentHash, halfDurationMs: entry.halfDurationMs, presentation: entry.presentation,
    matchId: entry.matchId, homeName: entry.homeName, awayName: entry.awayName, unstarted: entry.unstarted,
  } : null;
}

export function takeSelection(matchId) {
  const data = appGlobalData();
  const entry = data?.matchPreview;
  if (data) data.matchPreview = null;
  if (entry && entry.matchId === matchId) return entry;
  const row = view?.received.matches.find(item => item.matchId === matchId);
  // A resume can follow a local kick-off. A stale list label is still
  // useful, but only a new selection should request the pre-game shortcut.
  return row && { homeName: row.homeName, awayName: row.awayName };
}

export function releaseListRows() {
  view = null;
}

export function forgetMatchList() {
  previewSelection(null);
  releaseListRows();
}
