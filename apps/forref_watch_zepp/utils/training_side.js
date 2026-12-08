import { readConfigurationHttpBody } from "./controlled_document_wire.js";
import {
  PROVISION_BRIDGE_URL,
  PROVISION_DEADLINE_MS,
  classifyFetchFailure,
  fetchWithDeadline,
} from "./provision_bridge.js";
import { trainingOperation } from "./training_wire.js";

export function trainingSideRequest(req, fetchImpl) {
  const operation = trainingOperation(req && req.method);
  if (!operation) return null;
  const params = (req && req.params) || {};
  const packet = { protocolVersion: 1, operation: operation };
  const keys = Object.keys(params);
  for (let i = 0; i < keys.length; i += 1) packet[keys[i]] = params[keys[i]];
  return fetchWithDeadline(async () => {
    const response = await fetchImpl({
      url: PROVISION_BRIDGE_URL,
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(packet),
    });
    const status = response && (response.status ?? response.statusCode);
    const body = await readConfigurationHttpBody(response);
    if (status !== 200 || !body || body.ok !== true) {
      return { ok: false, reason: (body && body.reason) || "exchange" };
    }
    return body;
  }, PROVISION_DEADLINE_MS).catch((err) => ({ ok: false, reason: classifyFetchFailure(err) }));
}
