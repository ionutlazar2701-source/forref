import 'dart:convert';
import 'dart:io';

import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/match_application/match_application_boundary.dart';
import 'package:referee_phone/officiate/selected_match_authority_lock.dart';

/// Phone acknowledgement that a watch reported local activation.
///
/// This is not the watch admission marker and it is not MATCH READY.
class WatchActivationAcknowledgement {
  const WatchActivationAcknowledgement({
    required this.matchId,
    required this.contentHash,
    required this.installationId,
    required this.requestId,
    required this.generation,
  });

  final String matchId;
  final String contentHash;
  final String installationId;
  final String requestId;
  final int generation;
}

/// Durable phone-side activation reports. Identical rows replay. A different
/// hash or installation is refused and the file stays.
class WatchActivationReportStore {
  WatchActivationReportStore(this.file);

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

  /// `recorded` for a new or identical row. `conflicting-activation` leaves
  /// the file unchanged. `report-unreadable` also leaves it unchanged.
  String record(WatchActivationAcknowledgement report) {
    final current = read();
    if (current == null) return 'report-unreadable';
    final next = [...current];
    final sameId = next.where((row) => row.matchId == report.matchId).toList();
    if (sameId.length > 1) return 'conflicting-activation';
    if (sameId.length == 1) {
      final stored = sameId.single;
      if (!_same(stored, report)) return 'conflicting-activation';
      return 'recorded';
    }
    next.add(report);
    next.sort((a, b) => a.matchId.compareTo(b.matchId));
    final payload = <String, Object?>{
      'v': 1,
      'matches': [for (final row in next) _json(row)],
    };
    try {
      file.parent.createSync(recursive: true);
      final encoded = jsonEncode(payload);
      file.writeAsStringSync(encoded, flush: true);
      if (file.readAsStringSync() != encoded) return 'report-unreadable';
      final checked = read();
      if (checked == null) return 'report-unreadable';
      final saved = checked.where((row) => row.matchId == report.matchId);
      if (saved.length != 1 || !_same(saved.single, report)) {
        return 'report-unreadable';
      }
      return 'recorded';
    } on Object {
      return 'report-unreadable';
    }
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
    if (body['readBack'] != true || body['type'] != 'WATCH_ACTIVATED_V1') {
      return _refused('receipt', requestId);
    }
    final store = boundary.durableStore;
    final stage = await store.readWatchProvisionStage(matchId);
    final root = await store.readGenerationOneAuthorityRoot(matchId);
    final binding = await store.readWatchConfigurationBinding(matchId);
    if (stage == null || root == null || binding == null) {
      return _refused('missing-authority', requestId);
    }
    if (stage.stage != 'PHONE_AUTHORITY_LOCKED' ||
        stage.contentHash != contentHash ||
        stage.writerDeviceId != writer ||
        stage.principalId != principal ||
        root.deviceId != writer ||
        root.principalId != principal ||
        root.generation != 1 ||
        !binding.rulesExplicit ||
        binding.contentHash != contentHash) {
      return _refused('authority', requestId);
    }
    final reports = WatchActivationReportStore(
      File('${storageRoot.path}/${WatchActivationReportStore.fileName}'),
    );
    final recorded = reports.record(
      WatchActivationAcknowledgement(
        matchId: matchId,
        contentHash: contentHash,
        installationId: installationId,
        requestId: requestId,
        generation: 1,
      ),
    );
    if (recorded != 'recorded') return _refused(recorded, requestId);
    return {
      'disposition': 'recorded',
      'reason': '',
      'matchId': matchId,
      'contentHash': contentHash,
      'installationId': installationId,
      'requestId': requestId,
      'generation': 1,
      'saved': false,
      'd1Certified': false,
    };
  }
  return _refused('operation', requestId);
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
  final generation = raw['generation'];
  if (matchId is! String ||
      matchId.isEmpty ||
      contentHash is! String ||
      contentHash.length != 64 ||
      installationId is! String ||
      installationId.isEmpty ||
      requestId is! String ||
      requestId.isEmpty ||
      generation != 1) {
    return null;
  }
  return WatchActivationAcknowledgement(
    matchId: matchId,
    contentHash: contentHash,
    installationId: installationId,
    requestId: requestId,
    generation: generation,
  );
}

Map<String, Object?> _json(WatchActivationAcknowledgement row) {
  return {
    'matchId': row.matchId,
    'contentHash': row.contentHash,
    'installationId': row.installationId,
    'requestId': row.requestId,
    'generation': row.generation,
  };
}

bool _same(
  WatchActivationAcknowledgement left,
  WatchActivationAcknowledgement right,
) {
  return left.matchId == right.matchId &&
      left.contentHash == right.contentHash &&
      left.installationId == right.installationId &&
      left.requestId == right.requestId &&
      left.generation == right.generation;
}
