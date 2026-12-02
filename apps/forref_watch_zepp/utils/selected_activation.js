import { readPersistentRequestEvidence } from "./match_registry.js";
import { acceptLock, applyActivation } from "./provision_bridge.js";
import { resolveSelectedMatch } from "./selected_match.js";
import { createWatchProvisionAdmission } from "./watch_provision.js";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

function result(fields) {
  return {
    ok: fields.ok === true,
    stage: fields.stage || "",
    reason: fields.reason || "",
    matchId: fields.matchId || "",
    contentHash: fields.contentHash || "",
    writerDeviceId: fields.writerDeviceId || "",
    principalId: fields.principalId || "",
    generation: fields.generation || 0,
    requestId: fields.requestId || "",
    activated: fields.activated === true,
    reported: fields.reported === true,
    durable: fields.durable === true,
    authority: fields.authority || "",
    admissionState: fields.admissionState || "",
  };
}

function evidenceFor(deps, context) {
  let row;
  try {
    if (deps && typeof deps.readRequestEvidence === "function") {
      row = deps.readRequestEvidence(context.matchId);
    } else if (deps && deps.registry) {
      row = readPersistentRequestEvidence(deps.registry, context.matchId);
    } else {
      return { ok: false, reason: "request-correlation" };
    }
  } catch (err) {
    return { ok: false, reason: "request-correlation" };
  }
  if (!row) return { ok: false, reason: "request-correlation" };
  if (row.ambiguous === true) {
    return { ok: false, reason: row.reason || "transfer-ambiguous" };
  }
  if (row.ok === false) {
    return { ok: false, reason: row.reason || "request-correlation" };
  }
  if (!UUID.test(row.requestId || "")) return { ok: false, reason: "request-correlation" };
  if (row.contentHash !== context.contentHash) return { ok: false, reason: "content-hash" };
  if (row.installationId !== context.writerDeviceId) return { ok: false, reason: "writer" };
  if (row.generation !== 1) return { ok: false, reason: "generation" };
  return { ok: true, requestId: row.requestId };
}

async function ask(deps, body) {
  if (!deps || deps.transportEnabled === false || typeof deps.request !== "function") {
    const error = new Error("transport");
    error.reason = "transport";
    throw error;
  }
  return deps.request(body);
}

async function askLock(deps, body) {
  try {
    return { uncertain: false, body: await ask(deps, body) };
  } catch (err) {
    try {
      return { uncertain: false, body: await ask(deps, body) };
    } catch (again) {
      return { uncertain: true, body: null };
    }
  }
}

function receiptView(context, requestId) {
  return {
    matchId: context.matchId,
    contentHash: context.contentHash,
    installationId: context.writerDeviceId,
    requestId: requestId,
  };
}

function lockBody(context, requestId) {
  return {
    operation: "selected-lock",
    matchId: context.matchId,
    contentHash: context.contentHash,
    installationId: context.writerDeviceId,
    writerDeviceId: context.writerDeviceId,
    principalId: context.principalId,
    generation: 1,
    requestId: requestId,
    readBack: true,
  };
}

/**
 * Controlled development activation for one explicit match.
 *
 * This is not production transport and it is not called by the side service.
 * blockedDuringPrepare still refuses SUBMIT_WATCH_LOCK_V1 and
 * REPORT_WATCH_ACTIVATED_V1. The historical debug lock operation is not used.
 *
 * One operational match per watch is an open founder decision. This function
 * does not deactivate another match and does not invent that policy.
 */
export async function activateSelectedMatch(deps) {
  if (!deps || deps.controlled !== true) {
    return result({ ok: false, stage: "closed", reason: "prepare-only" });
  }
  const matchId = typeof deps.matchId === "string" ? deps.matchId : "";
  const resolved = resolveSelectedMatch(deps);
  if (!resolved.ok) {
    return result({
      ok: false,
      stage: "resolve",
      reason: resolved.reason || "match-id",
      matchId: matchId,
    });
  }
  const context = resolved.context;
  if (context.matchId !== matchId) {
    return result({ ok: false, stage: "resolve", reason: "match-id", matchId: matchId });
  }
  const evidence = evidenceFor(deps, context);
  if (!evidence.ok) {
    return result({
      ok: false,
      stage: "resolve",
      reason: evidence.reason,
      matchId: context.matchId,
      contentHash: context.contentHash,
      writerDeviceId: context.writerDeviceId,
      principalId: context.principalId,
      generation: 1,
    });
  }
  const already = context.admissionState === "WATCH_ACTIVATED";
  if (!already) {
    const asked = await askLock(deps, lockBody(context, evidence.requestId));
    if (asked.uncertain) {
      return result({
        ok: false,
        stage: "lock",
        reason: "transport",
        authority: "unproven",
        matchId: context.matchId,
        contentHash: context.contentHash,
        writerDeviceId: context.writerDeviceId,
        principalId: context.principalId,
        generation: 1,
        requestId: evidence.requestId,
      });
    }
    const locked = asked.body;
    if (locked && locked.reason === "lock-unproven") {
      return result({
        ok: false,
        stage: "lock",
        reason: "lock-unproven",
        authority: "unproven",
        durable: false,
        matchId: context.matchId,
        contentHash: context.contentHash,
        writerDeviceId: context.writerDeviceId,
        principalId: context.principalId,
        generation: 1,
        requestId: evidence.requestId,
      });
    }
    const accepted = acceptLock(locked, receiptView(context, evidence.requestId));
    if (!accepted.ok ||
        !accepted.lockReceipt ||
        accepted.lockReceipt.contentHash !== context.contentHash ||
        accepted.lockReceipt.writerDeviceId !== context.writerDeviceId ||
        accepted.lockReceipt.generation !== 1 ||
        accepted.lockReceipt.durable !== true) {
      return result({
        ok: false,
        stage: "lock",
        reason: accepted.reason || "receipt",
        matchId: context.matchId,
        contentHash: context.contentHash,
        writerDeviceId: context.writerDeviceId,
        principalId: context.principalId,
        generation: 1,
        requestId: evidence.requestId,
      });
    }
    if (typeof deps.openProvision !== "function") {
      return result({ ok: false, stage: "activation", reason: "admission-missing", matchId: context.matchId });
    }
    let store;
    try {
      store = deps.openProvision(context.rootName, context.admissionName);
    } catch (err) {
      return result({ ok: false, stage: "activation", reason: "admission-unreadable", matchId: context.matchId });
    }
    const activation = applyActivation(
      createWatchProvisionAdmission(store),
      locked,
      receiptView(context, evidence.requestId),
    );
    if (!activation.ok) {
      const landed = resolveSelectedMatch(deps);
      if (!(landed.ok && landed.context.admissionState === "WATCH_ACTIVATED" && landed.context.contentHash === context.contentHash)) {
        return result({
          ok: false,
          stage: "activation",
          reason: activation.reason || "activation-readback",
          activated: false,
          matchId: context.matchId,
          contentHash: context.contentHash,
          writerDeviceId: context.writerDeviceId,
          principalId: context.principalId,
          generation: 1,
          requestId: evidence.requestId,
        });
      }
    }
  }
  const proven = resolveSelectedMatch(deps);
  if (!proven.ok || proven.context.admissionState !== "WATCH_ACTIVATED" || proven.context.matchId !== context.matchId || proven.context.contentHash !== context.contentHash || proven.context.writerDeviceId !== context.writerDeviceId || proven.context.principalId !== context.principalId) {
    return result({
      ok: false,
      stage: "readback",
      reason: proven.ok ? "activation-readback" : proven.reason,
      matchId: context.matchId,
      contentHash: context.contentHash,
    });
  }
  const base = {
    matchId: proven.context.matchId,
    contentHash: proven.context.contentHash,
    writerDeviceId: proven.context.writerDeviceId,
    principalId: proven.context.principalId,
    generation: proven.context.generation,
    requestId: evidence.requestId,
    admissionState: "WATCH_ACTIVATED",
    activated: true,
    durable: true,
    authority: "admitted",
  };
  let reported;
  try {
    reported = await ask(deps, {
      operation: "selected-activation",
      type: "WATCH_ACTIVATED_V1",
      readBack: true,
      matchId: proven.context.matchId,
      contentHash: proven.context.contentHash,
      installationId: proven.context.writerDeviceId,
      writerDeviceId: proven.context.writerDeviceId,
      principalId: proven.context.principalId,
      generation: 1,
      requestId: evidence.requestId,
    });
  } catch (err) {
    return result(Object.assign({ ok: true, stage: "report", reason: "report", reported: false }, base));
  }
  if (!reported || reported.disposition !== "recorded" || reported.matchId !== proven.context.matchId || reported.contentHash !== proven.context.contentHash || reported.installationId !== proven.context.writerDeviceId || reported.requestId !== evidence.requestId || reported.generation !== 1 || reported.principalId !== proven.context.principalId) {
    const cross = reported && reported.matchId && reported.matchId !== proven.context.matchId;
    const correlation = reported && reported.disposition === "recorded" && reported.matchId === proven.context.matchId && reported.contentHash === proven.context.contentHash;
    return result(Object.assign({
      ok: true,
      stage: "report",
      reason: cross ? "cross-match" : (correlation ? "request-correlation" : ((reported && reported.reason) || "report")),
      reported: false,
    }, base));
  }
  return result(Object.assign({ ok: true, stage: "reported", reason: "", reported: true }, base));
}
