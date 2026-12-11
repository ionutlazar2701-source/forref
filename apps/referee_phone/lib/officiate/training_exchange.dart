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
      final plans = store.offeredPlans(target: target);
      return {
        'ok': true,
        'disposition': 'received',
        'plans': plans.map(trainingWirePlan).toList(),
        'hashes': [for (final plan in plans) trainingHash(plan)],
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
              'planId': planId,
              'revision': revision
            }
          : _refuse('plan');
    }
    final execution = body['execution'];
    if (execution is! Map) return _refuse('message');
    final normalized = _map(execution);
    if (normalized == null) return _refuse('message');
    final disposition = store.saveExecution(normalized);
    if (disposition == 'received' || disposition == 'duplicate') {
      final end = normalized['end'];
      final at = end is Map ? end['atUtc'] : null;
      final view = at is int
          ? projectTraining(normalized, at)
          : const <String, Object?>{};
      return {
        'ok': true,
        'synced': true,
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

Map<String, Object?> _refuse(String reason) => {'ok': false, 'reason': reason};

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
