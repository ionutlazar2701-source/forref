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

const _unconfirmedPrefix = 'phone authority lock unconfirmed:';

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

/// Resolves [request.matchId] from one registry snapshot, the paired
/// installation, and the selected-match transaction.
///
/// Durable authority, current admission, and recovery are separate. A stored
/// root does not override an integrity refusal. Only an unconfirmed commit
/// enters recovery, and recovery is the same transaction run again. The
/// active transfer listener is not an input.
///
/// The operational watch transport is not wired here. Before that transport
/// may call this function, pairing must still be [readPairedWatch], the
/// registry snapshot must contain exactly one record for the requested match,
/// and the historical debug lock handler must not be used as a fallback.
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
  final resolution = WatchTransferRegistry(
    File('${storageRoot.path}/${WatchTransferRegistry.fileName}'),
  ).resolveUnique(request.matchId);
  if (resolution is WatchTransferUnreadable) {
    return _refuse(request, 'registry-unreadable');
  }
  if (resolution is WatchTransferAmbiguous) {
    return _refuse(request, 'transfer-ambiguous');
  }
  if (resolution is! WatchTransferUnique) {
    return _refuse(request, 'unknown-match');
  }
  final entry = resolution.entry;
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
  final outcome = await _admit(boundary, request);
  if (outcome is GenerationOneRootCommitFailure &&
      outcome.reason.startsWith(_unconfirmedPrefix)) {
    final recovered = await _admit(boundary, request);
    if (recovered is GenerationOneRootCommitFailure &&
        recovered.reason.startsWith(_unconfirmedPrefix)) {
      return _refuse(request, 'lock-unproven');
    }
    return _classified(request, recovered);
  }
  return _classified(request, outcome);
}

Future<GenerationOneRootCommitResult> _admit(
  MatchApplicationBoundary boundary,
  SelectedMatchLockRequest request,
) {
  return boundary.durableStore.lockSelectedMatchAuthority(
    matchId: request.matchId,
    contentHash: request.contentHash,
    writerDeviceId: request.writerDeviceId,
    principalId: request.principalId,
  );
}

SelectedMatchLockResult _classified(
  SelectedMatchLockRequest request,
  GenerationOneRootCommitResult outcome,
) {
  if (outcome is GenerationOneRootCommitSuccess) {
    final replay = outcome.diagnostics == 'selected-lock-replay';
    return SelectedMatchLockResult(
      disposition: 'locked',
      reason: replay ? 'replay' : 'lock',
      matchId: request.matchId,
      requestId: request.requestId,
      stage: 'PHONE_AUTHORITY_LOCKED',
      receipt: PhoneAuthorityLockReceipt(
        contentHash: request.contentHash,
        writerDeviceId: request.writerDeviceId,
        generation: request.generation,
        durable: true,
      ),
    );
  }
  final failure = outcome as GenerationOneRootCommitFailure;
  return _refuse(request, failure.reason);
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
