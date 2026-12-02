import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/match_application/match_application_boundary.dart';
import 'package:referee_phone/officiate/watch_match_transfer.dart';
import 'package:referee_phone/officiate/watch_transfer_registry.dart';

final RegExp _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

final RegExp _hash = RegExp(r'^[0-9a-f]{64}$');

/// Controlled phone-side lock request. The watch protocol does not call this.
///
/// [requestId] is correlation. It is not the sporting authority identity.
class SelectedMatchLockRequest {
  const SelectedMatchLockRequest({
    required this.operation,
    required this.matchId,
    required this.contentHash,
    required this.writerDeviceId,
    required this.principalId,
    required this.generation,
    required this.requestId,
  });

  final String operation;
  final String matchId;
  final String contentHash;
  final String writerDeviceId;
  final String principalId;
  final int generation;
  final String requestId;
}

/// Durable lock outcome. A locked result carries the existing phone receipt.
class SelectedMatchLockResult {
  const SelectedMatchLockResult({
    required this.disposition,
    required this.reason,
    required this.matchId,
    required this.requestId,
    required this.stage,
    this.receipt,
  });

  final String disposition;
  final String reason;
  final String matchId;
  final String requestId;
  final String stage;
  final PhoneAuthorityLockReceipt? receipt;

  bool get locked =>
      disposition == 'locked' && receipt != null && receipt!.usable;
}

/// Resolves [request.matchId] from durable stage, verified transfer, and
/// pairing evidence. The active transfer listener is not an input.
Future<SelectedMatchLockResult> lockSelectedMatchAuthority({
  required Directory storageRoot,
  required LocalMatchDatabase database,
  required MatchApplicationBoundary boundary,
  required SelectedMatchLockRequest request,
}) async {
  final refused = _requestRefusal(request);
  if (refused != null) return _refuse(request, refused);
  final paired = await readPairedWatch(
    storageRoot: storageRoot,
    database: database,
    boundary: boundary,
  );
  if (paired == null) return _refuse(request, 'pairing-unproven');
  if (paired.installationId != request.writerDeviceId) {
    return _refuse(request, 'pairing-mismatch');
  }
  final registry = WatchTransferRegistry(
    File('${storageRoot.path}/${WatchTransferRegistry.fileName}'),
  );
  if (registry.file.existsSync() && registry.read() == null) {
    return _refuse(request, 'registry-unreadable');
  }
  final entry = registry.find(request.matchId);
  if (entry == null) return _refuse(request, 'unknown-match');
  if (entry.phase != 'verified') return _refuse(request, 'transfer-unverified');
  if (entry.generation != request.generation) {
    return _refuse(request, 'generation');
  }
  if (entry.contentHash != request.contentHash) {
    return _refuse(request, 'content-hash');
  }
  if (entry.installationId != request.writerDeviceId) {
    return _refuse(request, 'writer');
  }
  if (entry.requestId != request.requestId) {
    return _refuse(request, 'request-correlation');
  }
  final outcome = await boundary.durableStore.lockSelectedMatchAuthority(
    matchId: request.matchId,
    contentHash: request.contentHash,
    writerDeviceId: request.writerDeviceId,
    principalId: request.principalId,
  );
  final durable = await _readDurableLock(
    boundary: boundary,
    request: request,
  );
  if (durable != null) {
    final replay = outcome is GenerationOneRootCommitSuccess &&
        outcome.diagnostics == 'selected-lock-replay';
    return SelectedMatchLockResult(
      disposition: 'locked',
      reason: replay ? 'replay' : 'lock',
      matchId: request.matchId,
      requestId: request.requestId,
      stage: 'PHONE_AUTHORITY_LOCKED',
      receipt: durable,
    );
  }
  final reason = outcome is GenerationOneRootCommitFailure
      ? outcome.reason
      : 'lock-unproven';
  return _refuse(request, reason);
}

String? _requestRefusal(SelectedMatchLockRequest request) {
  if (request.operation != 'lock') return 'operation';
  if (request.matchId.isEmpty) return 'match-id';
  if (!_hash.hasMatch(request.contentHash)) return 'content-hash';
  if (!_uuid.hasMatch(request.writerDeviceId)) return 'writer';
  if (request.principalId.isEmpty ||
      request.principalId != request.principalId.trim()) {
    return 'principal';
  }
  if (request.generation != 1) return 'generation';
  if (!_uuid.hasMatch(request.requestId)) return 'request-correlation';
  return null;
}

Future<PhoneAuthorityLockReceipt?> _readDurableLock({
  required MatchApplicationBoundary boundary,
  required SelectedMatchLockRequest request,
}) async {
  final store = boundary.durableStore;
  final stage = await store.readWatchProvisionStage(request.matchId);
  final root = await store.readGenerationOneAuthorityRoot(request.matchId);
  final binding = await store.readWatchConfigurationBinding(request.matchId);
  if (stage == null || root == null || binding == null) return null;
  if (stage.stage != 'PHONE_AUTHORITY_LOCKED') return null;
  if (stage.contentHash != request.contentHash ||
      stage.writerDeviceId != request.writerDeviceId ||
      stage.principalId != request.principalId) {
    return null;
  }
  if (root.deviceId != request.writerDeviceId ||
      root.principalId != request.principalId ||
      root.generation != 1) {
    return null;
  }
  if (!binding.rulesExplicit ||
      binding.contentHash != request.contentHash ||
      binding.rulesFingerprint.isEmpty) {
    return null;
  }
  return PhoneAuthorityLockReceipt(
    contentHash: binding.contentHash,
    writerDeviceId: root.deviceId,
    generation: root.generation,
    durable: true,
  );
}

SelectedMatchLockResult _refuse(
    SelectedMatchLockRequest request, String reason) {
  return SelectedMatchLockResult(
    disposition: 'refused',
    reason: reason,
    matchId: request.matchId,
    requestId: request.requestId,
    stage: '',
  );
}
