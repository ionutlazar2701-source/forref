import 'dart:convert';
import 'dart:io';

import 'training_session.dart';

typedef TrainingJson = Map<String, Object?>;

enum TrainingCategory {
  intervals,
  speed,
  endurance,
  agility,
  recovery,
  fitnessTest
}

typedef TrainingWatchTarget = ({String association, String installation});

class SavedTraining {
  SavedTraining(this._row);
  final TrainingJson _row;

  TrainingJson get plan => (_row['plan'] as Map).cast<String, Object?>();
  String get id => plan['planId'] as String;
  String get name => plan['name'] as String;
  TrainingCategory? get category => _category(_row['category']);
  String? get scheduledDay => _row['scheduledDay'] as String?;
  bool get archived => _row['archived'] == true;

  String preparationState(TrainingWatchTarget? target) {
    final row = _row;
    final hash = trainingHash(plan);
    if (row['storedHash'] == hash &&
        _targetMatches(row['storedTarget'], target)) {
      return 'stored';
    }
    if (row['offered'] == true && _targetMatches(row['offerTarget'], target)) {
      return 'offered';
    }
    if (row['storedHash'] != null &&
        _targetMatches(row['storedTarget'], target)) {
      return 'outdated';
    }
    return 'local';
  }

  String get editVersion => trainingHash({
        'plan': plan,
        'category': category?.name,
        'scheduledDay': scheduledDay,
        'archived': archived,
      });

  TrainingCategory? categoryFor(Object? planHash) =>
      _category((_row['categoriesByHash'] as Map?)?[planHash]);
}

class StaleTrainingPlan implements Exception {
  const StaleTrainingPlan();
}

class WarmupAssignment {
  WarmupAssignment(this._row);
  final TrainingJson _row;

  String get matchId => _row['matchId'] as String;
  TrainingJson get plan => (_row['plan'] as Map).cast<String, Object?>();
  String get planId => plan['planId'] as String;
  String get planHash => trainingHash(plan);
  String? get executionId => _row['executionId'] as String?;

  bool matchesPlan(TrainingJson execution) =>
      execution['planId'] == planId && execution['planHash'] == planHash;
}

class TrainingStore {
  TrainingStore(this.root);

  final Directory root;

  // Revisions invalidate presentation indexes only. Storage and transfer
  // checks always read the underlying files, including on a failed write.
  int _revision = 0;
  int _historyRevision = 0;
  int get revision => _revision;
  int get historyRevision => _historyRevision;
  int get executionBytes => _executionsFile.statSync().size;

  void invalidate() {
    _revision++;
    _historyRevision++;
  }

  File get _plansFile => _file('plans');
  File get _executionsFile => _file('executions');
  File get _draftsFile => _file('drafts');
  File get _warmupsFile => _file('warmups');
  File _file(String name) =>
      File('${root.path}/forref_training_${name}_v1.json');

  // Retain the original diagnostic reader. User-facing reads report errors
  // separately from an empty collection, and writes always read strictly.
  List<TrainingJson> readPlans() {
    try {
      return readCatalog().map((entry) => entry.plan).toList();
    } on Exception {
      return [];
    }
  }

  List<SavedTraining> readCatalog() =>
      _planRows().map(SavedTraining.new).toList();

  SavedTraining? savedPlan(String planId) =>
      readCatalog().where((item) => item.id == planId).firstOrNull;

  TrainingJson? plan(String planId) => savedPlan(planId)?.plan;

  TrainingCategory? executionCategory(TrainingJson execution) {
    final item = savedPlan(execution['planId'] as String);
    return item?.categoryFor(execution['planHash']);
  }

  String watchState(String planId) {
    final item = savedPlan(planId);
    if (item == null) return 'missing';
    if (item._row['storedHash'] == trainingHash(item.plan)) return 'stored';
    return item._row['offered'] == true ? 'offered' : 'local';
  }

  String preparationState(String planId, {TrainingWatchTarget? target}) =>
      savedPlan(planId)?.preparationState(target) ?? 'missing';

  /// A changed structure or category receives the next wire revision so that
  /// executions retain the category of the plan they used. Scheduling and
  /// receipt evidence stay outside the Watch schema.
  TrainingJson? savePlan(
    TrainingJson plan, {
    TrainingCategory? category,
    String? scheduledDay,
    bool updateMetadata = false,
    ({String? version})? expected,
  }) {
    final parsed = parseTrainingPlan(plan);
    if (parsed == null) return null;
    final rows = _planRows();
    final index = rows.indexWhere(
        (row) => (row['plan'] as Map)['planId'] == parsed['planId']);
    final previous = index < 0 ? null : rows[index];
    final current = previous == null ? null : SavedTraining(previous);
    if (expected != null &&
        (current?.archived == true ||
            expected.version != current?.editVersion)) {
      throw const StaleTrainingPlan();
    }
    final oldPlan = (previous?['plan'] as Map?)?.cast<String, Object?>();
    var stored = parsed;
    final categoryCode =
        updateMetadata ? category?.name : previous?['category'];
    if (oldPlan != null) {
      final currentRevision = oldPlan['revision'] as int;
      final same = categoryCode == previous?['category'] &&
          trainingHash({...parsed, 'revision': currentRevision}) ==
              trainingHash(oldPlan);
      if (!same && currentRevision == 1000) return null;
      stored = {
        ...parsed,
        'revision': same ? currentRevision : currentRevision + 1
      };
    }
    final hash = trainingHash(stored);
    final revised = oldPlan == null || trainingHash(oldPlan) != hash;
    final categories = <String, Object?>{
      ...?(previous?['categoriesByHash'] as Map?)?.cast<String, Object?>(),
    };
    if (revised || !categories.containsKey(hash)) {
      categories[hash] = categoryCode;
    }
    final row = <String, Object?>{
      ...?previous,
      'plan': stored,
      'category': categoryCode,
      'scheduledDay': updateMetadata ? scheduledDay : previous?['scheduledDay'],
      'categoriesByHash': categories,
      if (revised) 'offered': false,
      if (revised) 'offerTarget': null,
    };
    if (index < 0) {
      rows.add(row);
    } else {
      rows[index] = row;
    }
    return _write(_plansFile, rows) ? stored : null;
  }

  bool archive(String planId) {
    final rows = _planRows();
    final index =
        rows.indexWhere((row) => (row['plan'] as Map)['planId'] == planId);
    if (index < 0) return false;
    rows[index] = {...rows[index], 'archived': true, 'offered': false};
    return _write(_plansFile, rows);
  }

  String offer(String planId,
      {TrainingWatchTarget? target, String? expectedHash}) {
    final rows = _planRows();
    final index =
        rows.indexWhere((row) => (row['plan'] as Map)['planId'] == planId);
    if (index < 0 || rows[index]['archived'] == true) return 'missing';
    final row = rows[index];
    final current = SavedTraining(row).plan;
    final hash = trainingHash(current);
    if (expectedHash != null && hash != expectedHash) return 'changed';
    if (row['storedHash'] == hash &&
        _targetMatches(row['storedTarget'], target)) {
      return 'stored';
    }
    if (watchCompatibility(current) != null) return 'incompatible';
    rows[index] = {...row, 'offered': true, 'offerTarget': _targetJson(target)};
    return _write(_plansFile, rows) ? 'offered' : 'storage';
  }

  bool markStored(String planId, int revision, String hash,
      {TrainingWatchTarget? target}) {
    final rows = _planRows();
    final index =
        rows.indexWhere((row) => (row['plan'] as Map)['planId'] == planId);
    if (index < 0) return false;
    final row = rows[index];
    final item = row['plan'] as Map;
    if (item['revision'] != revision || trainingHash(item) != hash) {
      return false;
    }
    if (row['storedHash'] == hash &&
        _targetMatches(row['storedTarget'], target)) {
      return true;
    }
    if (row['offered'] != true || !_targetMatches(row['offerTarget'], target)) {
      return false;
    }
    rows[index] = {
      ...row,
      'storedHash': hash,
      'storedTarget': _targetJson(target),
      'offered': false
    };
    return _write(_plansFile, rows);
  }

  List<TrainingJson> offeredPlans({TrainingWatchTarget? target}) => [
        for (final row in _planRows())
          if (row['offered'] == true &&
              row['archived'] != true &&
              _targetMatches(row['offerTarget'], target) &&
              watchCompatibility(SavedTraining(row).plan) == null &&
              !(row['storedHash'] == trainingHash(row['plan']) &&
                  _targetMatches(row['storedTarget'], target)))
            SavedTraining(row).plan,
      ];

  List<TrainingJson> readDrafts() {
    final rows = _rows(_draftsFile);
    final keys = <Object?>{};
    for (final row in rows) {
      final blocks = row['blocks'];
      if (row['draftKey'] is! String ||
          !keys.add(row['draftKey']) ||
          row['name'] is! String ||
          (row['baseVersion'] != null && row['baseVersion'] is! String) ||
          blocks is! List ||
          !_validDay(row['scheduledDay']) ||
          (blocks.isNotEmpty &&
              parseTrainingPlan({
                    'schema': trainingPlanSchema,
                    'planId': row['draftKey'],
                    'revision': 1,
                    'name': 'Draft',
                    'blocks': blocks,
                  }) ==
                  null)) {
        throw const FormatException('Invalid training drafts');
      }
    }
    return rows;
  }

  bool saveDraft(TrainingJson draft, {({String? version})? expected}) =>
      _changeDraft(draft['draftKey'], draft, expected);

  bool discardDraft(String key, {({String? version})? expected}) =>
      _changeDraft(key, null, expected);

  bool _changeDraft(
      Object? key, TrainingJson? replacement, ({String? version})? expected) {
    final rows = readDrafts();
    final index = rows.indexWhere((item) => item['draftKey'] == key);
    final current = index < 0 ? null : trainingHash(rows[index]);
    if (expected != null && current != expected.version) return false;
    if (index >= 0) rows.removeAt(index);
    if (replacement != null) rows.add(replacement);
    if (index < 0 && replacement == null) return true;
    return _write(_draftsFile, rows);
  }

  List<WarmupAssignment> readWarmups() {
    final rows = _rows(_warmupsFile);
    final matches = <Object?>{};
    final executions = <Object?>{};
    for (final row in rows) {
      final execution = row['executionId'];
      if (row['matchId'] is! String ||
          !matches.add(row['matchId']) ||
          parseTrainingPlan(row['plan']) == null ||
          (execution != null &&
              (execution is! String || !executions.add(execution)))) {
        throw const FormatException('Invalid warm-up assignments');
      }
    }
    return rows.map(WarmupAssignment.new).toList();
  }

  /// Keep an absent linked execution pending. A conflicting identity or
  /// plan snapshot makes warm-up attribution uncertain.
  Map<String, String> readWarmupLinks({
    List<WarmupAssignment>? assignments,
    List<TrainingJson>? executions,
  }) {
    final links = <String, String>{};
    final records = {
      for (final execution in executions ?? readExecutions())
        execution['executionId']: execution,
    };
    for (final assignment in assignments ?? readWarmups()) {
      final id = assignment.executionId;
      if (id == null) continue;
      final execution = records[id];
      if (execution != null && !assignment.matchesPlan(execution)) {
        throw const FormatException(
            'Warm-up execution does not match the pinned plan');
      }
      links[assignment.matchId] = id;
    }
    return links;
  }

  WarmupAssignment? warmup(String matchId) =>
      readWarmups().where((item) => item.matchId == matchId).firstOrNull;

  bool assignWarmup(String matchId, String planId, {String? expectedPlanHash}) {
    final selected = savedPlan(planId);
    if (selected == null || selected.archived || matchId.isEmpty) return false;
    final hash = trainingHash(selected.plan);
    if (expectedPlanHash != null && expectedPlanHash != hash) return false;
    final existing = warmup(matchId);
    if (existing?.planHash == hash) return true;
    if (existing?.executionId != null) return false;
    return _update(_warmupsFile, 'matchId', matchId, {
      'matchId': matchId,
      'plan': selected.plan,
    });
  }

  bool removeWarmup(String matchId) =>
      warmup(matchId)?.executionId == null &&
      _update(_warmupsFile, 'matchId', matchId, null);

  bool linkWarmupExecution(String matchId, String executionId) {
    final assignments = readWarmups();
    final assignment =
        assignments.where((item) => item.matchId == matchId).firstOrNull;
    final execution = readExecutions()
        .where((item) => item['executionId'] == executionId)
        .firstOrNull;
    if (assignment == null ||
        execution == null ||
        !assignment.matchesPlan(execution)) {
      return false;
    }
    if (assignment.executionId != null) {
      return assignment.executionId == executionId;
    }
    if (assignments.any((item) => item.executionId == executionId)) {
      return false;
    }
    return _update(_warmupsFile, 'matchId', matchId, {
      ...assignment._row,
      'executionId': executionId,
    });
  }

  List<TrainingJson> readExecutions() {
    final rows = _rows(_executionsFile);
    final ids = <Object?>{};
    if (rows.any(
        (row) => !validRecordedTraining(row) || !ids.add(row['executionId']))) {
      throw const FormatException('Invalid training executions');
    }
    return rows;
  }

  /// Identical synchronization is idempotent and a conflicting body never
  /// replaces a saved snapshot.
  String saveExecution(TrainingJson execution) {
    if (!validRecordedTraining(execution)) return 'invalid';
    final id = execution['executionId'];
    final encoded = canonicalJson(execution);
    try {
      final rows = readExecutions();
      for (final row in rows) {
        if (row['executionId'] != id) continue;
        return canonicalJson(row) == encoded ? 'duplicate' : 'conflict';
      }
      rows.add(execution);
      return _write(_executionsFile, rows) ? 'received' : 'storage';
    } on Exception {
      return 'storage';
    }
  }

  List<TrainingJson> _planRows() {
    final rows = _rows(_plansFile);
    final ids = <Object?>{};
    for (final row in rows) {
      final plan = parseTrainingPlan(row['plan']);
      final categories = row['categoriesByHash'];
      if (plan == null ||
          !ids.add(plan['planId']) ||
          !_validDay(row['scheduledDay']) ||
          categories != null && categories is! Map) {
        throw const FormatException('Invalid training plans');
      }
    }
    return rows;
  }

  List<TrainingJson> _rows(File file) {
    final type = FileSystemEntity.typeSync(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound &&
        root.existsSync() &&
        FileSystemEntity.typeSync('${file.path}.tmp', followLinks: false) ==
            FileSystemEntityType.notFound) {
      return [];
    }
    if (type != FileSystemEntityType.file) {
      throw const FormatException('Training storage is unavailable');
    }
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! List || decoded.any((item) => item is! TrainingJson)) {
      throw const FormatException('Invalid training storage');
    }
    return decoded.cast<TrainingJson>();
  }

  bool _update(File file, String key, Object? id, TrainingJson? replacement) {
    final rows = _rows(file)..removeWhere((item) => item[key] == id);
    if (replacement != null) rows.add(replacement);
    return _write(file, rows);
  }

  bool _write(File file, List<TrainingJson> rows) {
    final text = jsonEncode(rows);
    final temporary = File('${file.path}.tmp');
    try {
      temporary.writeAsStringSync(text, flush: true);
      if (temporary.readAsStringSync() != text) return false;
      temporary.renameSync(file.path);
      return file.readAsStringSync() == text;
    } on FileSystemException {
      return false;
    } finally {
      // A failed first write can leave a temporary file. The next view must
      // distinguish that evidence from an empty collection.
      _revision++;
      if (file.path == _executionsFile.path) _historyRevision++;
    }
  }
}

TrainingCategory? _category(Object? value) => TrainingCategory.values
    .where((category) => category.name == value)
    .firstOrNull;

TrainingJson? _targetJson(TrainingWatchTarget? target) => target == null
    ? null
    : {'association': target.association, 'installation': target.installation};

bool _targetMatches(
        Object? evidence, TrainingWatchTarget? target) =>
    target == null
        ? evidence == null
        : evidence is Map &&
            evidence['association'] == target.association &&
            evidence['installation'] == target.installation;

bool _validDay(Object? day) =>
    day == null ||
    day is String &&
        RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day) &&
        DateTime.tryParse(day)?.toIso8601String().startsWith(day) == true;
