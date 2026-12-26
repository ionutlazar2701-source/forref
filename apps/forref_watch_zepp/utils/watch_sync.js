import { publishInventory } from "./watch_snapshot.js";
import { indexSegments, SEGMENT_PREFIX } from "./rehearsal_segments.js";
import { createControlledDocumentFetch } from "./controlled_document_fetch.js";
import { createDeviceAssociation } from "./device_association.js";
import { readDurableInstallation } from "./installation_continuity.js";
import { createMatchRehearsal } from "./match_rehearsal.js";
import { createReceivedMatchDocuments } from "./received_match_documents.js";
import { exchangeRehearsal, readRehearsalReceipt, REHEARSAL_PREFIX } from "./rehearsal_archive.js";
import { syncMatchWarmup, syncTraining } from "./training_sync.js";

function peerFor({ sessionId, phoneInstallationId, watchInstallationId }) {
  return { associationId: sessionId, phoneInstallationId, watchInstallationId };
}

export function sameSyncPeer(left, right) {
  return !!left && !!right && left.associationId === right.associationId &&
    left.phoneInstallationId === right.phoneInstallationId && left.watchInstallationId === right.watchInstallationId;
}

export function createWatchSync(fs) {
  const installation = () => readDurableInstallation(fs);
  const associations = createDeviceAssociation(fs);
  const documents = createReceivedMatchDocuments(fs, { indexOnSync: true });
  const rehearsals = createMatchRehearsal({ fs, documents, installation });
  function association(watchId) {
    const identity = installation();
    if (!identity.ok || (watchId && identity.id !== watchId)) return { reason: "association-installation" };
    const state = associations.read(identity.id);
    if (state.status !== "paired") {
      return { reason: state.status === "uncertain" ? "association-unreadable" :
        state.status === "revoked" ? "association-revoked" : "association-absent" };
    }
    return { peer: peerFor(state.tuple) };
  }

  return {
    association,
    async run({ peer, allocate, request, isCurrent, progress }) {
      let reason;
      const current = () => isCurrent() && sameSyncPeer(association().peer, peer);
      const send = async (message) => {
        if (!current() || !sameSyncPeer(message.params, peer)) return null;
        let reply;
        try { reply = await request(message); } catch { reply = null; }
        if (!reason && (!reply || reply.ok === false)) {
          reason = typeof reply?.reason === "string" ? reply.reason : "transport";
        }
        return current() ? reply : null;
      };
      const attempt = async (operation) => {
        try { return await operation(); } catch { return null; }
      };
      const matches = { ok: false, stored: 0, returned: 0 };
      const incomplete = () => ({ ok: false, reason, matches, training: { ok: false, stored: 0, sessions: [] } });
      if (!current()) return incomplete();

      const watchId = peer.watchInstallationId;
      let names;
      try { names = fs.readdirSync({ path: "data://" }); } catch { names = null; }
      const ids = documents.ids(names);
      // A single directory snapshot is a scheduling hint only. Load any
      // candidate from current storage before exporting the exact journal.
      const transfers = [];
      const warmupMatches = new Set();
      const withSteps = new Set();
      for (const name of ids ? names : []) {
        const leaf = name.split("/").pop();
        if (leaf.startsWith(SEGMENT_PREFIX)) {
          withSteps.add(leaf.slice(SEGMENT_PREFIX.length).split(".")[0]);
        }
        if (leaf.startsWith(REHEARSAL_PREFIX)) withSteps.add(leaf.slice(REHEARSAL_PREFIX.length).split(".")[0]);
      }
      let ok = ids != null;
      let scanned = 0;
      for (const id of ids || []) {
        if (progress && scanned++ % 6 === 0) await progress("syncMatches", scanned, ids.length);
        if (!current()) return incomplete();
        const receipt = readRehearsalReceipt(fs, id);
        if (receipt.status === "verified") continue;
        if (receipt.status === "absent" && !withSteps.has(id)) {
          const saved = documents.read(watchId, id);
          if (saved.status !== "read") ok = false;
          else if (saved.phoneInstallationId === peer.phoneInstallationId) warmupMatches.add(id);
          continue;
        }
        const actual = rehearsals.load(id, true);
        if (!actual.ok) { ok = false; continue; }
        indexSegments(fs, id, actual.steps);
        if (actual.current.clock.phase === "READY" && actual.phoneInstallationId === peer.phoneInstallationId) {
          warmupMatches.add(id);
        }
        if (!actual.current.finished) continue;
        const info = {
          matchId: id, watchInstallationId: actual.binding.watchId, phoneInstallationId: actual.phoneInstallationId,
          documentHash: actual.binding.documentHash, count: actual.seq, head: actual.key, steps: actual.steps,
        };
        // This only describes the current exchange. Never use it to release a recording.
        const transfer = { id, journal: "pending", activity: "pending", warmup: "pending" };
        if (actual.phoneInstallationId === peer.phoneInstallationId) transfers.push(transfer);
        const confirmed = await attempt(() => exchangeRehearsal({
          fs, info, transfer, confirmWarmup: syncMatchWarmup, association: () => association(watchId).peer, allocate, request: send, isCurrent: current,
        }));
        if (confirmed) matches.returned++;
        else ok = false;
      }

      if (!current()) return incomplete();
      const receiver = createControlledDocumentFetch({ fs, association, allocate });
      const options = { watchId, request: send, isCurrent: current };
      const listed = await attempt(() => receiver.list(options));
      if (!listed?.ok) ok = false;
      for (const { matchId } of listed?.catalogue?.matches || []) {
        if (!current()) return incomplete();
        const fetched = await attempt(() => receiver.fetch({ ...options, matchId, offers: listed.catalogue }));
        if (!fetched?.ok || !current()) { ok = false; continue; }
        const { verified } = fetched;
        const prior = readRehearsalReceipt(fs, matchId);
        if (prior.status === "verified" && prior.receipt.documentHash === verified.document.documentHash &&
            prior.receipt.phoneInstallationId === peer.phoneInstallationId &&
            prior.receipt.watchInstallationId === watchId &&
            documents.read(watchId, matchId).status === "absent") continue;
        const delivery = await attempt(() => receiver.retainAndReport(fetched, { ...options, documents }));
        if (delivery?.stored) {
          matches.stored++;
          if (prior.status === "absent" && !withSteps.has(matchId)) warmupMatches.add(matchId);
        }
        if (!delivery?.reported) {
          if (delivery?.stored) matches.reportPending = true;
          ok = false;
        }
      }
      if (!current()) return incomplete();
      matches.ok = ok;
      if (progress) {
        await progress("syncTraining");
        if (!current()) return incomplete();
      }
      const training = await attempt(() => syncTraining((method, params) => send({ method, params }), current, [...warmupMatches]));
      if (!training) return incomplete();
      if (training.inventory && current()) {
        const reported = await attempt(() => publishInventory({
          fs, peer, documents, rehearsals, withSteps, current, send, prefs: training.preferences,
          complete: matches.ok && training.ok,
          summary: {
            transfers, matchesStored: matches.stored, plansStored: training.stored,
            sessionsReceived: training.sessions.filter(s => s.confirmed).length,
            sessionsPending: training.sessions.filter(s => !s.confirmed).length,
          },
        }));
        if (!reported) return { ok: false, reason: reason || "inventory", matches, training };
      }
      return { ok: matches.ok && training.ok && current(), reason, matches, training };
    },
  };
}
