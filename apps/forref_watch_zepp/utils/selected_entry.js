import { activateSelectedMatch } from "./selected_activation.js";
import { createSideSelectedTransport } from "./selected_transport.js";

/// Development entry. A closed gate does not call the phone.
export async function startControlledActivation(deps) {
  if (!deps || deps.controlled !== true) {
    return {
      ok: false,
      stage: "closed",
      reason: "prepare-only",
      activated: false,
      reported: false,
    };
  }
  return activateSelectedMatch({
    controlled: true,
    matchId: deps.matchId,
    registry: deps.registry,
    installation: deps.installation,
    openProvision: deps.openProvision,
    transportEnabled: deps.transportEnabled !== false,
    request: createSideSelectedTransport({
      controlled: true,
      request: deps.sideRequest,
    }),
  });
}
