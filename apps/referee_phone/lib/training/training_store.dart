import 'dart:convert';
import 'dart:io';

import 'training_session.dart';

class TrainingStore {
  TrainingStore(this.root);

  final Directory root;

  File get _plansFile => File('${root.path}/forref_training_plans_v1.json');
  File get _executionsFile => File('${root.path}/forref_training_executions_v1.json');

  List<Map<String, Object?>> readPlans() =>
      _rows(_plansFile).map((row) => (row['plan'] as Map).cast<String, Object?>()).toList();

  Map<String, Object?>? plan(String planId) {
    for (final item in readPlans()) {
      if (item['planId'] == planId) return item;
    }
    return null;
  }

  String watchState(String planId) {
    for (final row in _rows(_plansFile)) {
      final item = (row['plan'] as Map).cast<String, Object?>();
      if (item['planId'] != planId) continue;
      if (row['offered'] != true) return 'local';
      return row['storedHash'] == trainingHash(item) ? 'stored' : 'offered';
    }
    return 'missing';
  }

  /// Saves a normalized plan. A changed body becomes the next revision and
  /// must be sent again. Historical executions keep their own snapshot.
  Map<String, Object?>? savePlan(Map<String, Object?> plan) {
    final parsed = parseTrainingPlan(plan);
    if (parsed == null) return null;
    final rows = _readRows(_plansFile);
    if (rows == null) return null;
    final hash = trainingHash(parsed);
    var revision = parsed['revision'] as int;
    Map<String, Object?>? previous;
    rows.removeWhere((row) {
      final item = (row['plan'] as Map).cast<String, Object?>();
      final same = item['planId'] == parsed['planId'];
      if (same) previous = row;
      return same;
    });
    if (previous != null && previous!['storedHash'] == hash && trainingHash(previous!['plan']) == hash) {
      rows.add(previous!);
      return (previous!['plan'] as Map).cast<String, Object?>();
    }
    if (previous != null) revision = ((previous!['plan'] as Map)['revision'] as int) + 1;
    final stored = {...parsed, 'revision': revision};
    rows.add({'plan': stored, 'offered': false, 'storedHash': null});
    if (!_write(_plansFile, rows)) return null;
    return stored;
  }

  String offer(String planId) {
    final rows = _rows(_plansFile);
    var found = false;
    for (var i = 0; i < rows.length; i++) {
      final item = (rows[i]['plan'] as Map).cast<String, Object?>();
      if (item['planId'] != planId) continue;
      rows[i] = {...rows[i], 'offered': true, 'storedHash': null};
      found = true;
    }
    if (!found || !_write(_plansFile, rows)) return found ? 'storage' : 'missing';
    return 'offered';
  }

  bool markStored(String planId, int revision, String hash) {
    final rows = _rows(_plansFile);
    var stored = false;
    for (var i = 0; i < rows.length; i++) {
      final item = (rows[i]['plan'] as Map).cast<String, Object?>();
      if (item['planId'] != planId || item['revision'] != revision) continue;
      if (rows[i]['offered'] != true || trainingHash(item) != hash) return false;
      rows[i] = {...rows[i], 'storedHash': hash};
      stored = true;
    }
    return stored && _write(_plansFile, rows);
  }

  List<Map<String, Object?>>? offeredPlans() {
    final rows = _readRows(_plansFile);
    if (rows == null) return null;
    final plans = <Map<String, Object?>>[];
    for (final row in rows) {
      final item = _map(row['plan']);
      if (item == null) return null;
      if (row['offered'] == true && row['storedHash'] != trainingHash(item)) plans.add(item);
    }
    return plans;
  }

  List<Map<String, Object?>> readExecutions() => _rows(_executionsFile);

  /// `received` inserts one execution. `duplicate` is the same bytes again.
  /// A different body for the same id is `conflict` and is not stored.
  String saveExecution(Map<String, Object?> execution) {
    final end = execution['end'];
    if (end is! Map || end['atUtc'] is! int) return 'invalid';
    final view = projectTraining(execution, end['atUtc'] as int);
    if (view['ok'] != true) return 'invalid';
    final id = execution['executionId'];
    final encoded = canonicalJson(execution);
    final rows = _readRows(_executionsFile);
    if (rows == null) return 'storage';
    for (final row in rows) {
      if (row['executionId'] != id) continue;
      return canonicalJson(row) == encoded ? 'duplicate' : 'conflict';
    }
    rows.add(execution);
    return _write(_executionsFile, rows) ? 'received' : 'storage';
  }

  List<Map<String, Object?>> _rows(File file) => _readRows(file) ?? [];

  List<Map<String, Object?>>? _readRows(File file) {
    if (!file.existsSync()) return [];
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! List) return null;
      final rows = decoded.map(_map).toList();
      return rows.contains(null) ? null : rows.cast<Map<String, Object?>>();
    } on Object {
      return null;
    }
  }

  bool _write(File file, List<Map<String, Object?>> rows) {
    final text = jsonEncode(rows);
    final temporary = File('${file.path}.tmp');
    temporary.writeAsStringSync(text);
    if (temporary.readAsStringSync() != text) return false;
    temporary.renameSync(file.path);
    return file.readAsStringSync() == text;
  }
}

Map<String, Object?>? _map(Object? value) {
  if (value is! Map) return null;
  final mapped = <String, Object?>{};
  value.forEach((key, item) => mapped[key.toString()] = _value(item));
  return mapped;
}

Object? _value(Object? value) {
  if (value is Map) return _map(value);
  if (value is List) return value.map(_value).toList();
  return value;
}
