import 'dart:convert';

import '../training/training_session.dart';
import '../training/training_store.dart';
import 'minimal_watch_association.dart';

const _ids = {
  'requestId',
  'associationId',
  'phoneInstallationId',
  'watchInstallationId'
};

/// Training plans and results travel on the existing watch link.
/// Nothing here writes a match, a match clock, or Match Memory.
class TrainingExchange {
  TrainingExchange({required this.store, required this.pairing});

  final TrainingStore store;
  final ActiveWatchAssociation pairing;

  Map<String, Object?> handle(Map<String, Object?>? body) {
    if (body == null || body['protocolVersion'] != 1) return _refuse('message');
    final operation = body['operation'];
    if (operation != 'training.plan.pull' &&
        operation != 'training.plan.stored' &&
        operation != 'training.result.push') {
      return _refuse('operation');
    }
    if (!_ids.every(
        (key) => body[key] is String && _uuid.hasMatch(body[key] as String))) {
      return _refuse('message');
    }
    final pair = pairing.readVerifiedAssociation();
    if (pair == null ||
        pair.associationId != body['associationId'] ||
        pair.phoneInstallationId != body['phoneInstallationId'] ||
        pair.watchInstallationId != body['watchInstallationId']) {
      return _refuse(pairing.associationFailure);
    }
    final target = (
      association: pair.associationId,
      installation: pair.watchInstallationId
    );
    try {
      return _exchange(operation as String, body, target);
    } on Exception {
      return _refuse('storage');
    }
  }

  Map<String, Object?> _exchange(
      String operation, Map<String, Object?> body, TrainingWatchTarget target) {
    if (operation == 'training.plan.pull') {
      // An assignment pins the original revision independently of the
      // editable Train library. Only send the full plan on a cache miss.
      if (body.containsKey('warmupMatchId')) {
        final id = body['warmupMatchId'];
        if (id is! String || !_matchId.hasMatch(id)) return _refuse('message');
        final assigned = store.warmup(id);
        if (assigned == null || assigned.planHash != body['planHash']) {
          return _refuse('conflict');
        }
        return {
          'ok': true,
          'disposition': 'received',
          'requestId': body['requestId'],
          'warmupMatchId': id,
          'planHash': assigned.planHash,
          'plans': [trainingWirePlan(assigned.plan)],
        };
      }
      final ids = body['warmupMatches'];
      final warmups = <String, String?>{};
      if (ids != null) {
        if (ids is! List ||
            ids.isEmpty ||
            ids.length > 32 ||
            ids.any((id) => id is! String || !_matchId.hasMatch(id))) {
          return _refuse('message');
        }
        final assignments = {
          for (final item in store.readWarmups()) item.matchId: item,
        };
        for (final id in ids.cast<String>()) {
          warmups[id] = assignments[id]?.planHash;
        }
      }
      final plans = store.offeredPlans(target: target);
      // The Side Service reader accepts 96 KiB plus 1 KiB of envelope.
      // Each plan adds a quoted SHA-256 hash and two list separators.
      final batch = <TrainingJson>[];
      var budget = 96 * 1024 - warmups.length * 106;
      for (final plan in plans) {
        final wire = trainingWirePlan(plan);
        final encoded = jsonEncode(wire).replaceAll('\uFFFD', r'\ufffd');
        budget -= utf8.encode(encoded).length + 68;
        if (budget < 0) break;
        batch.add(wire);
      }
      if (batch.isEmpty && plans.isNotEmpty) return _refuse('plan');
      return {
        'ok': true,
        'disposition': 'received',
        'requestId': body['requestId'],
        if (ids != null) 'warmups': warmups,
        'plans': batch,
        'hashes': [
          for (final plan in plans.take(batch.length)) trainingHash(plan)
        ],
        'remaining': plans.length - batch.length,
      };
    }
    if (operation == 'training.plan.stored') {
      final planId = body['planId'];
      final revision = body['revision'];
      final hash = body['planHash'];
      if (planId is! String ||
          revision is! int ||
          hash is! String ||
          !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) {
        return _refuse('message');
      }
      return store.markStored(planId, revision, hash, target: target)
          ? {
              'ok': true,
              'disposition': 'stored',
              'stored': true,
              'requestId': body['requestId'],
              'planId': planId,
              'planHash': hash,
              'revision': revision
            }
          : _refuse('plan');
    }
    final execution = body['execution'];
    if (execution is! Map) return _refuse('message');
    final normalized = _map(execution);
    if (normalized == null || !_completeTrack(normalized)) {
      return _refuse('message');
    }
    final matchId = body['warmupMatchId'];
    if (body.containsKey('warmupMatchId')) {
      if (matchId is! String || !_matchId.hasMatch(matchId)) {
        return _refuse('message');
      }
      final assignment = store.warmup(matchId);
      if (assignment == null ||
          !assignment.matchesPlan(normalized) ||
          assignment.plan['revision'] != normalized['planRevision'] ||
          assignment.plan['name'] != normalized['planName'] ||
          trainingHash(expandTrainingPlan(assignment.plan)) !=
              trainingHash(normalized['steps']) ||
          (assignment.executionId != null &&
              assignment.executionId != normalized['executionId'])) {
        return _refuse('conflict');
      }
    }
    final disposition = store.saveExecution(normalized);
    if (disposition == 'received' || disposition == 'duplicate') {
      // A retry can find the execution already saved after a lost link
      // write or reply. Only acknowledge after the association also persists.
      if (matchId is String &&
          !store.linkWarmupExecution(
              matchId, normalized['executionId'] as String)) {
        return _refuse('conflict');
      }
      final end = normalized['end'];
      final at = end is Map ? end['atUtc'] : null;
      final view = at is int
          ? projectTraining(normalized, at)
          : const <String, Object?>{};
      return {
        'ok': true,
        'synced': true,
        if (matchId is String) 'warmupMatchId': matchId,
        'requestId': body['requestId'],
        'disposition': disposition,
        'executionId': normalized['executionId'],
        'planName': normalized['planName'],
        'planHash': normalized['planHash'],
        'reason': end is Map ? end['reason'] : null,
        'activeMs': view['activeMs'] is int ? view['activeMs'] : 0,
      };
    }
    return _refuse(disposition);
  }
}

// Home Sync can remove the Watch copy after a positive reply. Match the
// Watch's track bounds before acknowledging, including gaps and partial GPS.
bool _completeTrack(TrainingJson execution) {
  final metrics = execution['metrics'];
  final expected = metrics is Map ? metrics['trackPoints'] : null;
  final track = execution['track'];
  if (track == null) return expected == null || expected == 0;
  if (track is! List || track.length > 2400) return false;
  var count = 0;
  for (final point in track) {
    if (point == null) continue;
    if (point case [int ms, num latitude, num longitude]) {
      if (ms < 0 ||
          ms > Duration.millisecondsPerDay ||
          !latitude.isFinite ||
          latitude.abs() > 90 ||
          !longitude.isFinite ||
          longitude.abs() > 180) {
        return false;
      }
      count++;
    } else {
      return false;
    }
  }
  return count <= 1200 &&
      (expected == null ||
          expected is int && expected >= 0 && count >= expected);
}

Map<String, Object?> _refuse(String reason) => {'ok': false, 'reason': reason};

final _matchId =
    RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');

final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

Map<String, Object?>? _map(Map<Object?, Object?> value) {
  final mapped = <String, Object?>{};
  value.forEach((key, item) => mapped[key.toString()] = _value(item));
  return mapped;
}

Object? _value(Object? value) {
  if (value is Map) return _map(value.cast<Object?, Object?>());
  if (value is List) return value.map(_value).toList();
  return value;
}
