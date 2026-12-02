import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/match_application/match_application_boundary.dart';
import 'package:referee_phone/officiate/selected_match_authority_lock.dart';
import 'package:referee_phone/officiate/watch_match_transfer.dart';
import 'package:referee_phone/officiate/watch_transfer_registry.dart';

/// Phone acknowledgement that a watch reported local activation.
///
/// This is not the watch admission marker and it is not MATCH READY.
class WatchActivationAcknowledgement {
  const WatchActivationAcknowledgement({
    required this.matchId,
    required this.contentHash,
    required this.installationId,
    required this.requestId,
    required this.principalId,
    required this.generation,
  });

  final String matchId;
  final String contentHash;
  final String installationId;
  final String requestId;
  final String principalId;
  final int generation;
}

/// Debug-build file gate. A release build ignores the file.
bool controlledActivationGate(Directory root) {
  if (!kDebugMode) return false;
  final file = File('${root.path}/$controlledActivationGateName');
  try {
    if (!file.existsSync()) return false;
    return file.readAsStringSync().trim() == 'controlled';
  } on Object {
    return false;
  }
}

const String controlledActivationGateName =
    'forref_controlled_activation_v1.txt';

/// Durable phone-side activation reports.
///
/// A new row replaces the file by writing a temporary sibling, reading it
/// back, and renaming it onto the primary file. The parent directory is not
/// fsynced. Power-loss durability is not claimed. An identical row replays
/// and is not rewritten. A corrupt or ambiguous file is left unchanged.
class WatchActivationReportStore {
  WatchActivationReportStore(this.file);

  bool failBeforeReplaceForTest = false;
  bool failPrimaryReadBackForTest = false;

  static const String fileName = 'forref_watch_activation_reports_v1.json';

  final File file;

  List<WatchActivationAcknowledgement>? read() {
    if (!file.existsSync()) return const [];
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map || decoded['v'] != 1 || decoded['matches'] is! List) {
        return null;
      }
      final matches = <WatchActivationAcknowledgement>[];
      for (final raw in decoded['matches'] as List) {
        final row = _row(raw);
        if (row == null) return null;
        matches.add(row);
      }
      return matches;
    } on Object {
      return null;
    }
  }

  WatchActivationAcknowledgement? find(String matchId) {
    final matches = read();
    if (matches == null) return null;
    final found = matches.where((row) => row.matchId == matchId).toList();
    if (found.length != 1) return null;
    return found.single;
  }

  /// `recorded` for a new or identical row. A conflicting, corrupt, or
  /// ambiguous file is not rewritten. `report-unconfirmed` means the replace
  /// did not complete; a previous primary file is kept when the rename did
  /// not happen.
  String record(WatchActivationAcknowledgement report) {
    final current = read();
    if (current == null) return 'report-unreadable';
    if (_ambiguous(current)) return 'report-ambiguous';
    final next = [...current];
    final sameId = next.where((row) => row.matchId == report.matchId).toList();
    if (sameId.length == 1) {
      if (!_same(sameId.single, report)) return 'conflicting-activation';
      return 'recorded';
    }
    next.add(report);
    next.sort((a, b) => a.matchId.compareTo(b.matchId));
    final encoded = jsonEncode(<String, Object?>{
      'v': 1,
      'matches': [for (final row in next) _json(row)],
    });
    return _replace(encoded, report);
  }

  String _replace(String encoded, WatchActivationAcknowledgement report) {
    final temp = File('${file.path}.tmp');
    try {
      file.parent.createSync(recursive: true);
      temp.writeAsStringSync(encoded, flush: true);
      if (temp.readAsStringSync() != encoded) {
        _deleteQuietly(temp);
        return 'report-unconfirmed';
      }
      if (failBeforeReplaceForTest) {
        _deleteQuietly(temp);
        return 'report-unconfirmed';
      }
      temp.renameSync(file.path);
    } on Object {
      _deleteQuietly(temp);
      return 'report-unconfirmed';
    }
    if (failPrimaryReadBackForTest) return 'report-unconfirmed';
    try {
      if (file.readAsStringSync() != encoded) return 'report-unconfirmed';
    } on Object {
      return 'report-unconfirmed';
    }
    final checked = read();
    if (checked == null || _ambiguous(checked)) return 'report-unconfirmed';
    final saved = checked.where((row) => row.matchId == report.matchId);
    if (saved.length != 1 || !_same(saved.single, report)) {
      return 'report-unconfirmed';
    }
    return 'recorded';
  }
}

/// Debug-bridge answer for the controlled selected-match activation protocol.
///
/// The historical `lock` operation does not call this. General operational
/// access stays closed unless the bridge was opened for this development path.
Future<Map<String, Object?>> answerSelectedWatchAdmission({
  required String operation,
  required Map<String, Object?> body,
  required String installationId,
  required String requestId,
  required Directory? storageRoot,
  required LocalMatchDatabase? database,
  required MatchApplicationBoundary boundary,
}) async {
  if (storageRoot == null || database == null) {
    return _refused('admission-unwired', requestId);
  }
  final matchId = body['matchId'];
  final contentHash = body['contentHash'];
  final writer = body['writerDeviceId'];
  final principal = body['principalId'];
  if (matchId is! String ||
      contentHash is! String ||
      writer is! String ||
      principal is! String) {
    return _refused('message', requestId);
  }
  if (writer != installationId) return _refused('writer', requestId);
  if (operation == 'selected-lock') {
    final result = await lockSelectedMatchAuthority(
      storageRoot: storageRoot,
      database: database,
      boundary: boundary,
      request: SelectedMatchLockRequest(
        operation: 'lock',
        matchId: matchId,
        contentHash: contentHash,
        writerDeviceId: writer,
        principalId: principal,
        generation: 1,
        requestId: requestId,
      ),
    );
    final unproven = result.reason == 'lock-unproven';
    return {
      'disposition': result.locked ? 'locked' : 'refused',
      'durable': result.locked,
      'reason': result.reason,
      'authority':
          result.locked ? 'admitted' : (unproven ? 'unproven' : 'refused'),
      'matchId': matchId,
      'contentHash': contentHash,
      'installationId': installationId,
      'requestId': requestId,
      'generation': 1,
      'saved': false,
      'd1Certified': false,
    };
  }
  if (operation == 'selected-activation') {
    return admitSelectedActivationReport(
      storageRoot: storageRoot,
      database: database,
      boundary: boundary,
      body: body,
      installationId: installationId,
      requestId: requestId,
      generation: 1,
    );
  }
  return _refused('operation', requestId);
}

/// Records a watch activation report after one stable identity check.
///
/// An identical stored acknowledgement replays and is not an officiating
/// decision. A first acknowledgement requires the paired installation, one
/// verified transfer row, and one authority snapshot to agree before and
/// after [beforeRecheck].
Future<Map<String, Object?>> admitSelectedActivationReport({
  required Directory storageRoot,
  required LocalMatchDatabase database,
  required MatchApplicationBoundary boundary,
  required Map<String, Object?> body,
  required String installationId,
  required String requestId,
  required int generation,
  void Function()? beforeRecheck,
}) async {
  if (body['readBack'] != true || body['type'] != 'WATCH_ACTIVATED_V1') {
    return _refused('receipt', requestId);
  }
  final matchId = body['matchId'];
  final contentHash = body['contentHash'];
  final writer = body['writerDeviceId'];
  final principal = body['principalId'];
  if (matchId is! String ||
      contentHash is! String ||
      writer is! String ||
      principal is! String) {
    return _refused('message', requestId);
  }
  if (generation != 1) return _refused('generation', requestId);
  if (writer != installationId) return _refused('writer', requestId);
  final report = WatchActivationAcknowledgement(
    matchId: matchId,
    contentHash: contentHash,
    installationId: installationId,
    requestId: requestId,
    principalId: principal,
    generation: 1,
  );
  final reports = WatchActivationReportStore(
    File('${storageRoot.path}/${WatchActivationReportStore.fileName}'),
  );
  final stored = reports.read();
  if (stored == null) return _refused('report-unreadable', requestId);
  if (_ambiguous(stored)) return _refused('report-ambiguous', requestId);
  final sameId = stored.where((row) => row.matchId == report.matchId).toList();
  if (sameId.length == 1) {
    if (!_same(sameId.single, report)) {
      return _refused('conflicting-activation', requestId);
    }
    return _recorded(report);
  }
  final first = await _activationEvidence(
    storageRoot: storageRoot,
    database: database,
    boundary: boundary,
    matchId: matchId,
  );
  final refused = _evidenceRefusal(first, report);
  if (refused != null) return _refused(refused, requestId);
  if (beforeRecheck != null) beforeRecheck();
  final second = await _activationEvidence(
    storageRoot: storageRoot,
    database: database,
    boundary: boundary,
    matchId: matchId,
  );
  if (!_sameEvidence(first, second)) {
    return _refused('evidence-unstable', requestId);
  }
  final again = _evidenceRefusal(second, report);
  if (again != null) return _refused(again, requestId);
  final recorded = reports.record(report);
  if (recorded != 'recorded') return _refused(recorded, requestId);
  return _recorded(report);
}

Future<_ActivationEvidence> _activationEvidence({
  required Directory storageRoot,
  required LocalMatchDatabase database,
  required MatchApplicationBoundary boundary,
  required String matchId,
}) async {
  final paired = await readPairedWatch(
    storageRoot: storageRoot,
    database: database,
    boundary: boundary,
  );
  final transfer = WatchTransferRegistry(
    File('${storageRoot.path}/${WatchTransferRegistry.fileName}'),
  ).resolveUnique(matchId);
  final authority =
      await boundary.durableStore.readSelectedAuthoritySnapshot(matchId);
  return _ActivationEvidence(paired, transfer, authority);
}

String? _evidenceRefusal(
  _ActivationEvidence evidence,
  WatchActivationAcknowledgement report,
) {
  final paired = evidence.paired;
  if (paired == null) return 'pairing-unproven';
  if (paired.installationId != report.installationId) {
    return 'pairing-mismatch';
  }
  final transfer = evidence.transfer;
  if (transfer is WatchTransferUnreadable) return 'registry-unreadable';
  if (transfer is WatchTransferAmbiguous) return 'transfer-ambiguous';
  if (transfer is! WatchTransferUnique) return 'unknown-match';
  final entry = transfer.entry;
  if (entry.phase != 'verified') return 'transfer-unverified';
  if (entry.generation != 1) return 'generation';
  if (entry.requestId != report.requestId) return 'request-correlation';
  if (entry.contentHash != report.contentHash) return 'content-hash';
  if (entry.installationId != report.installationId) return 'writer';
  final authority = evidence.authority;
  final stage = authority.stage;
  final root = authority.root;
  final binding = authority.binding;
  if (stage == null || root == null || binding == null) {
    return 'missing-authority';
  }
  if (authority.sportingRecords) return 'existing phone-authoritative history';
  if (!binding.rulesExplicit) return 'rules-not-explicit';
  if (stage.stage != 'PHONE_AUTHORITY_LOCKED' ||
      stage.contentHash != report.contentHash ||
      stage.writerDeviceId != report.installationId ||
      stage.principalId != report.principalId ||
      root.deviceId != report.installationId ||
      root.principalId != report.principalId ||
      root.generation != 1 ||
      binding.contentHash != report.contentHash ||
      binding.matchId != report.matchId) {
    return 'authority';
  }
  return null;
}

bool _sameEvidence(_ActivationEvidence left, _ActivationEvidence right) {
  final leftPair = left.paired;
  final rightPair = right.paired;
  if (leftPair == null || rightPair == null) return leftPair == rightPair;
  if (leftPair.installationId != rightPair.installationId) return false;
  if (leftPair.matchId != rightPair.matchId) return false;
  final leftTransfer = left.transfer;
  final rightTransfer = right.transfer;
  if (leftTransfer is! WatchTransferUnique ||
      rightTransfer is! WatchTransferUnique) {
    return false;
  }
  final a = leftTransfer.entry;
  final b = rightTransfer.entry;
  if (a.matchId != b.matchId ||
      a.phase != b.phase ||
      a.contentHash != b.contentHash ||
      a.installationId != b.installationId ||
      a.requestId != b.requestId ||
      a.generation != b.generation) {
    return false;
  }
  final leftAuthority = left.authority;
  final rightAuthority = right.authority;
  if (leftAuthority.sportingRecords != rightAuthority.sportingRecords) {
    return false;
  }
  final leftStage = leftAuthority.stage;
  final rightStage = rightAuthority.stage;
  final leftRoot = leftAuthority.root;
  final rightRoot = rightAuthority.root;
  final leftBinding = leftAuthority.binding;
  final rightBinding = rightAuthority.binding;
  if (leftStage == null ||
      rightStage == null ||
      leftRoot == null ||
      rightRoot == null ||
      leftBinding == null ||
      rightBinding == null) {
    return false;
  }
  return leftStage.stage == rightStage.stage &&
      leftStage.contentHash == rightStage.contentHash &&
      leftStage.writerDeviceId == rightStage.writerDeviceId &&
      leftStage.principalId == rightStage.principalId &&
      leftRoot.deviceId == rightRoot.deviceId &&
      leftRoot.principalId == rightRoot.principalId &&
      leftRoot.generation == rightRoot.generation &&
      leftBinding.contentHash == rightBinding.contentHash &&
      leftBinding.rulesExplicit == rightBinding.rulesExplicit &&
      leftBinding.rulesFingerprint == rightBinding.rulesFingerprint;
}

class _ActivationEvidence {
  const _ActivationEvidence(this.paired, this.transfer, this.authority);

  final PairedWatch? paired;
  final WatchTransferResolution transfer;
  final SelectedAuthoritySnapshot authority;
}

Map<String, Object?> _recorded(WatchActivationAcknowledgement report) {
  return {
    'disposition': 'recorded',
    'reason': '',
    'matchId': report.matchId,
    'contentHash': report.contentHash,
    'installationId': report.installationId,
    'requestId': report.requestId,
    'principalId': report.principalId,
    'generation': report.generation,
    'saved': false,
    'd1Certified': false,
  };
}

Map<String, Object?> _refused(String reason, String requestId) {
  return {
    'disposition': 'refused',
    'durable': false,
    'reason': reason,
    'authority': reason == 'lock-unproven' ? 'unproven' : 'refused',
    'requestId': requestId,
    'generation': 1,
    'saved': false,
    'd1Certified': false,
  };
}

WatchActivationAcknowledgement? _row(Object? raw) {
  if (raw is! Map) return null;
  final matchId = raw['matchId'];
  final contentHash = raw['contentHash'];
  final installationId = raw['installationId'];
  final requestId = raw['requestId'];
  final principalId = raw['principalId'];
  final generation = raw['generation'];
  if (matchId is! String ||
      matchId.isEmpty ||
      contentHash is! String ||
      contentHash.length != 64 ||
      installationId is! String ||
      installationId.isEmpty ||
      requestId is! String ||
      requestId.isEmpty ||
      principalId is! String ||
      principalId.isEmpty ||
      generation != 1) {
    return null;
  }
  return WatchActivationAcknowledgement(
    matchId: matchId,
    contentHash: contentHash,
    installationId: installationId,
    requestId: requestId,
    principalId: principalId,
    generation: generation,
  );
}

Map<String, Object?> _json(WatchActivationAcknowledgement row) {
  return {
    'matchId': row.matchId,
    'contentHash': row.contentHash,
    'installationId': row.installationId,
    'requestId': row.requestId,
    'principalId': row.principalId,
    'generation': row.generation,
  };
}

bool _ambiguous(List<WatchActivationAcknowledgement> rows) {
  final seen = <String>{};
  for (final row in rows) {
    if (!seen.add(row.matchId)) return true;
  }
  return false;
}

void _deleteQuietly(File file) {
  try {
    if (file.existsSync()) file.deleteSync();
  } on FileSystemException {
    // The primary file is unchanged. A leftover temporary file is not read.
  }
}

bool _same(
  WatchActivationAcknowledgement left,
  WatchActivationAcknowledgement right,
) {
  return left.matchId == right.matchId &&
      left.contentHash == right.contentHash &&
      left.installationId == right.installationId &&
      left.requestId == right.requestId &&
      left.principalId == right.principalId &&
      left.generation == right.generation;
}
