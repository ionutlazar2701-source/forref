import { SELECTED_MATCH_PROTOCOL_V1 } from "./provision_bridge.js";

function refused(reason) {
  const error = new Error(reason);
  error.reason = reason;
  return error;
}

function selectedOperation(body) {
  return body && (body.operation === "selected-lock" || body.operation === "selected-activation");
}

/// Posts only the selected-match protocol, and only when the caller opened
/// the development gate.
export function createSelectedTransport(options) {
  return async function request(body) {
    if (!options || options.controlled !== true) throw refused("prepare-only");
    if (!selectedOperation(body)) throw refused("operation");
    if (!options || typeof options.post !== "function") throw refused("transport");
    return options.post(body);
  };
}

/// Device messaging wrapper. The side service refuses the same body when
/// `controlled` is not true.
export function createSideSelectedTransport(options) {
  return createSelectedTransport({
    controlled: options && options.controlled === true,
    post(body) {
      if (!options || typeof options.request !== "function") throw refused("transport");
      return options.request({
        method: SELECTED_MATCH_PROTOCOL_V1,
        protocolVersion: 1,
        params: Object.assign({ controlled: true }, body),
      });
    },
  });
}
