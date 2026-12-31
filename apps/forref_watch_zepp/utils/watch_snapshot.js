import { readExchangeFile, writeExchangeFile } from "./exchange_file.js";
import { rehearsalFace, rehearsalPeriod } from "./match_rehearsal.js";
import { trainingInventory, trainingRequestId } from "./training_store.js";
import { trainingHash } from "./training_session.js";
import { prefsPath, restoreDisplay, valid } from "./watch_display.js";
const orderPath = "data://forref_inventory_order_v1.json";
export async function publishInventory({ fs, peer, documents, rehearsals, withSteps, current, send, prefs, complete, summary }) {
  const ids = documents.ids(fs.readdirSync({ path: "data://" }));
  const items = trainingInventory();
  if (!ids || !items.plans.ok || !items.executions.ok || items.plans.unreadable || items.executions.unreadable) return false;
  const matches = [];
  for (const id of ids) {
    const doc = documents.read(peer.watchInstallationId, id);
    if (doc.status !== "read") return false;
    if (doc.phoneInstallationId !== peer.phoneInstallationId) continue;
    const row = { id, hash: doc.document.documentHash };
    if (withSteps.has(id)) {
      const loaded = rehearsals.load(id, true);
      if (!loaded.ok || loaded.binding.documentHash !== row.hash) return false;
      const s = loaded.current;
      if (s.clock.phase !== "READY" && !s.finished) row.status = {
        seq: loaded.seq, phase: s.clock.phase, period: rehearsalPeriod(s), home: s.home, away: s.away,
        time: rehearsalFace(s, Date.now()) || null,
      };
    }
    matches.push(row);
  }
  if (!current()) return false;
  const order = readExchangeFile(fs, orderPath, 256);
  if (order.status === "uncertain") return false;
  const last = order.status === "read" ? JSON.parse(order.text) : {};
  const seq = last.association === peer.associationId ? last.seq + 1 : 1;
  if (!Number.isSafeInteger(seq) || !writeExchangeFile(fs, orderPath,
      JSON.stringify({ association: peer.associationId, seq }), 256)) return false;
  if (valid(prefs) && current()) {
    writeExchangeFile(fs, prefsPath, JSON.stringify({ association: peer.associationId, value: prefs }), 512);
  }
  const params = {
    ...peer, requestId: trainingRequestId(), seq, complete, matches,
    preferences: restoreDisplay(fs, peer),
    plans: items.plans.items.map(p => [p.planId, trainingHash(p)]),
    recordings: items.executions.items.filter(e => !e.warmup).map(e => e.executionId),
  };
  // Preserve the base inventory if a long optional transfer summary would exceed the link limit.
  if (summary && JSON.stringify({ ...params, summary }).length <= 16000) params.summary = summary;
  if (!current() || JSON.stringify(params).length > 16000) return false;
  const reply = await send({method:"WATCH_SNAPSHOT_V1",params});
  return reply?.ok && reply.requestId === params.requestId && reply.seq === seq;
}
