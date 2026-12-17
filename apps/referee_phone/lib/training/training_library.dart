import 'dart:io';
import 'dart:isolate';

import 'training_review.dart';
import 'training_store.dart';

/// Disposable presentation data. Never used to authorize an edit, export,
/// receipt or deletion. A plan edit does not invalidate the GPS file.
class TrainingLibrary {
  TrainingLibrary._(this._store, this._history) : _revision = _store.revision;

  static final _libraries = Expando<TrainingLibrary>();
  static TrainingLibrary forStore(TrainingStore store) {
    final old = _libraries[store];
    if (old != null && old._revision == store.revision) return old;
    final history =
        old != null && old._history.revision == store.historyRevision
            ? old._history
            : _History(store);
    return _libraries[store] = TrainingLibrary._(store, history);
  }

  final TrainingStore _store;
  final int _revision;
  final _History _history;

  TrainingWatchTarget? _target;
  final _states = <String, String>{};
  String stateOf(SavedTraining item, TrainingWatchTarget target) {
    if (_target != target) {
      _states.clear();
      _target = target;
    }
    return _states.putIfAbsent(item.id, () => item.preparationState(target));
  }

  late final catalog = _store.readCatalog();
  late final plans = {for (final item in catalog) item.id: item};
  late final drafts = _store.readDrafts();
  late final assignments = _store.readWarmups();
  late final durations = {
    for (final item in catalog)
      item.id: knownTrainingDuration(item.plan['blocks'] as List),
  };
  late final links = _store.readWarmupLinks(
      assignments: assignments,
      executions: [for (final item in recordings) item.execution]);

  Future<void>? prepareHistory() => _history.prepare();
  List<TrainingRecording> get recordings => _history.index.ordered;
  Map<String, TrainingRecording> get byId => _history.index.byId;
  Map<String, List<TrainingRecording>> get byPlan => _history.index.byPlan;
}

class _Index {
  _Index(TrainingStore store) {
    ordered = store.readExecutions().map(TrainingRecording.new).toList()
      ..sort((a, b) => b.start.compareTo(a.start));
    for (final item in ordered) {
      byId[item.id] = item;
      (byPlan[item.planId] ??= []).add(item);
    }
  }

  late final List<TrainingRecording> ordered;
  final byId = <String, TrainingRecording>{};
  final byPlan = <String, List<TrainingRecording>>{};
}

// Pass only the directory to the worker, never the active coordinator or DB.
Future<_Index> _loadLargeHistory(String path) =>
    Isolate.run(() => _Index(TrainingStore(Directory(path))));

class _History {
  _History(this.store) : revision = store.historyRevision;
  final TrainingStore store;
  final int revision;
  _Index? _index;
  Future<void>? _pending;
  Object? _error;

  Future<void>? prepare() {
    if (_index != null || _error != null) return null;
    if (_pending != null) return _pending;
    if (store.executionBytes < 128 * 1024) return null;
    return _pending = _load();
  }

  Future<void> _load() async {
    try {
      final result = await _loadLargeHistory(store.root.path);
      if (revision == store.historyRevision) _index = result;
    } catch (error) {
      _error = error;
    } finally {
      _pending = null;
    }
  }

  _Index get index {
    if (_error != null) {
      throw const FormatException('Unreadable training history');
    }
    if (_pending != null || revision != store.historyRevision) {
      throw StateError('Training history changed or still loading');
    }
    return _index ??= _Index(store);
  }
}
