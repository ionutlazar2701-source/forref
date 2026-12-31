import '../../account/account_store.dart';
import '../../officiate/minimal_watch_association.dart';
import '../../officiate/watch_snapshot.dart';

enum TransferState { waiting, disconnected, partial, missing, confirmed }

/// Reads accepted inventories only. The coordinator checks every match hash
/// against the issued document and writer before persisting a snapshot.
class TransferEvidence {
  const TransferEvidence(this.peer, this.after,
      {this.matchId, this.planId, this.planHash, this.preferences});
  final VerifiedWatchAssociation? peer;
  final int after;
  final String? matchId, planId, planHash;
  final WatchPreferenceDraft? preferences;

  TransferState read(VerifiedWatchAssociation? current, JsonRow? snapshot) {
    final expected = peer;
    if (expected == null || expected != current) {
      return TransferState.disconnected;
    }
    if (snapshot == null) return TransferState.waiting;
    if (snapshot['associationId'] != expected.associationId ||
        snapshot['phoneInstallationId'] != expected.phoneInstallationId ||
        snapshot['watchInstallationId'] != expected.watchInstallationId) {
      return TransferState.disconnected;
    }
    if (!WatchSnapshotStore.valid(snapshot) || snapshot['seq'] <= after) {
      return TransferState.waiting;
    }
    if (snapshot['complete'] != true) return TransferState.partial;
    if (matchId != null &&
        !(snapshot['matches'] as List).any((m) => m['id'] == matchId)) {
      return TransferState.missing;
    }
    if (planId != null &&
        (planHash == null ||
            !(snapshot['plans'] as List)
                .any((p) => p[0] == planId && p[1] == planHash))) {
      return TransferState.missing;
    }
    final prefs = snapshot['preferences'];
    if (preferences != null &&
        (prefs is! Map ||
            !preferences!
                .toJson()
                .entries
                .every((p) => prefs[p.key] == p.value))) {
      return TransferState.missing;
    }
    if (preferences == null &&
        planId == null &&
        matchId == null &&
        snapshot['summary'] == null) {
      return TransferState.missing;
    }
    return TransferState.confirmed;
  }
}
