import '../physical/series.dart';
import 'dart:convert';

import 'package:crypto/crypto.dart';

const trainingPlanSchema = 'forref.training.plan.v1';
const trainingExecutionSchema = 'forref.training.execution.v1';

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);
const _roles = {'warmup', 'work', 'recovery', 'cooldown', 'repeat'};
const _minMs = 1000;
const _maxMs = 3 * 60 * 60 * 1000;

String canonicalJson(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => key.toString()).toList()..sort();
    return '{${keys.map((key) => '${jsonEncode(key)}:${canonicalJson(value[key])}').join(',')}}';
  }
  if (value is List) {
    return '[${value.map(canonicalJson).join(',')}]';
  }
  return jsonEncode(value);
}

String trainingHash(Object? value) =>
    sha256.convert(utf8.encode(canonicalJson(value))).toString();

/// The watch rejects an empty instruction string. The hash uses the normalized
/// plan, which always carries that field after parsing.
Map<String, Object?> trainingWirePlan(Map<String, Object?> plan) {
  Map<String, Object?> block(Map<String, Object?> source) {
    final copy = Map<String, Object?>.from(source);
    if (copy['instruction'] == '') copy.remove('instruction');
    final children = copy['blocks'];
    if (children is List) {
      copy['blocks'] = [
        for (final child in children)
          if (child is Map) block(child.cast<String, Object?>()) else child,
      ];
    }
    return copy;
  }

  final wired = Map<String, Object?>.from(plan);
  final blocks = wired['blocks'];
  if (blocks is List) {
    wired['blocks'] = [
      for (final child in blocks)
        if (child is Map) block(child.cast<String, Object?>()) else child,
    ];
  }
  return wired;
}

String formatTrainingClock(int ms) {
  final total = ms < 0 ? 0 : (ms / 1000).round();
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = total % 60;
  final body =
      '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  return hours == 0 ? body : '$hours:$body';
}

String? _text(Object? value, int max) {
  if (value is! String) return null;
  final trimmed = value.trim();
  if (trimmed.isEmpty ||
      trimmed.length > max ||
      trimmed.runes.any((code) => code < 32 || code == 127)) {
    return null;
  }
  return trimmed;
}

bool _exact(Map<Object?, Object?> value, List<String> keys) =>
    value.length == keys.length && keys.every(value.containsKey);

Map<String, Object?>? _block(
    Map<Object?, Object?> block, Set<String> ids, bool nested) {
  final role = block['role'];
  final id = block['id'];
  if (role is! String ||
      !_roles.contains(role) ||
      id is! String ||
      !_uuid.hasMatch(id) ||
      !ids.add(id)) {
    return null;
  }
  final name = _text(block['name'], 40);
  if (name == null) return null;
  final rawInstruction = block['instruction'];
  final lookedUp = rawInstruction == null ? '' : _text(rawInstruction, 80);
  if (lookedUp == null) return null;
  final String instruction = lookedUp;
  if (role == 'repeat') {
    final repetitions = block['repetitions'];
    final children = block['blocks'];
    if (nested || repetitions is! int || repetitions < 2 || repetitions > 30) {
      return null;
    }
    if (children is! List || children.isEmpty || children.length > 6) {
      return null;
    }
    final keys = ['blocks', 'id', 'name', 'repetitions', 'role'];
    if (instruction.isNotEmpty) keys.add('instruction');
    if (!_exact(block, keys)) return null;
    final parsedChildren = <Map<String, Object?>>[];
    for (final child in children) {
      if (child is! Map) return null;
      final parsed = _block(child.cast<Object?, Object?>(), ids, true);
      if (parsed == null || parsed['role'] == 'repeat') return null;
      parsedChildren.add(parsed);
    }
    return {
      'id': id,
      'role': role,
      'name': name,
      'repetitions': repetitions,
      'blocks': parsedChildren,
      'instruction': instruction,
    };
  }
  final manual = !block.containsKey('durationMs');
  final durationMs = block['durationMs'];
  if (!manual &&
      (durationMs is! int || durationMs < _minMs || durationMs > _maxMs)) {
    return null;
  }
  final keys = ['id', 'name', 'role'];
  if (!manual) keys.add('durationMs');
  if (instruction.isNotEmpty) keys.add('instruction');
  if (!_exact(block, keys)) return null;
  final parsed = <String, Object?>{
    'id': id,
    'role': role,
    'name': name,
    'instruction': instruction,
  };
  if (!manual) parsed['durationMs'] = durationMs as int;
  return parsed;
}

Map<String, Object?>? parseTrainingPlan(Object? value) {
  if (value is! Map) return null;
  final plan = trainingWirePlan(
    Map<String, Object?>.from(
        value.map((key, item) => MapEntry(key.toString(), item))),
  ).cast<Object?, Object?>();
  if (!_exact(plan, ['blocks', 'name', 'planId', 'revision', 'schema'])) {
    return null;
  }
  if (plan['schema'] != trainingPlanSchema ||
      plan['planId'] is! String ||
      !_uuid.hasMatch(plan['planId'] as String)) {
    return null;
  }
  final revision = plan['revision'];
  final name = _text(plan['name'], 40);
  final blocks = plan['blocks'];
  if (revision is! int || revision < 1 || revision > 1000 || name == null) {
    return null;
  }
  if (blocks is! List || blocks.isEmpty || blocks.length > 12) return null;
  final ids = <String>{};
  final parsedBlocks = <Map<String, Object?>>[];
  for (final block in blocks) {
    if (block is! Map) return null;
    final parsed = _block(block.cast<Object?, Object?>(), ids, false);
    if (parsed == null) return null;
    parsedBlocks.add(parsed);
  }
  return {
    'schema': trainingPlanSchema,
    'planId': plan['planId'],
    'revision': revision,
    'name': name,
    'blocks': parsedBlocks,
  };
}

List<Map<String, Object?>> expandTrainingPlan(Map<String, Object?> plan) {
  final steps = <Map<String, Object?>>[];
  void walk(List<Object?> blocks, int? repeatIndex, int? repeatTotal) {
    for (final raw in blocks) {
      final block = raw as Map<String, Object?>;
      if (block['role'] == 'repeat') {
        final repetitions = block['repetitions'] as int;
        for (var rep = 1; rep <= repetitions; rep++) {
          walk(block['blocks'] as List<Object?>, rep, repetitions);
        }
      } else {
        steps.add({
          'key':
              repeatTotal == null ? block['id'] : '${block['id']}:$repeatIndex',
          'role': block['role'],
          'name': block['name'],
          'durationMs':
              block.containsKey('durationMs') ? block['durationMs'] : null,
          'instruction': block['instruction'] ?? '',
          'repeatIndex': repeatIndex,
          'repeatTotal': repeatTotal,
        });
      }
    }
  }

  walk(plan['blocks'] as List<Object?>, null, null);
  return steps;
}

int plannedDurationMs(Map<String, Object?> plan) =>
    expandTrainingPlan(plan).fold<int>(
      0,
      (sum, step) => sum + ((step['durationMs'] as int?) ?? 0),
    );

/// Static compatibility with the current Zepp v1 parser and training store.
String? watchCompatibility(Map<String, Object?> plan) {
  final parsed = parseTrainingPlan(plan);
  if (parsed == null) return 'invalid';
  final steps = expandTrainingPlan(parsed);
  if (steps.length > 400) return 'steps';
  final at = DateTime.now().millisecondsSinceEpoch;
  // Match the existing Watch serialization and its 16,000 UTF-16 code-unit
  // limit. Runtime pauses and measurements can take additional storage.
  const limit = 16000;
  final completed = {
    'schema': trainingExecutionSchema,
    'executionId': parsed['planId'],
    'planId': parsed['planId'],
    'planRevision': parsed['revision'],
    'planHash': trainingHash(parsed),
    'planName': parsed['name'],
    'startedAtUtc': at,
    'steps': steps,
    'pauses': [],
    'confirms': [
      for (final step in steps)
        if (step['durationMs'] == null) {'key': step['key'], 'atUtc': at},
    ],
    'end': {'atUtc': at, 'reason': 'completed'},
  };
  if (jsonEncode(parsed).length > limit ||
      jsonEncode(completed).length > limit) {
    return 'storage';
  }
  return null;
}

int? _activeBetween(List<Map<String, Object?>> pauses, int from, int to) {
  if (to < from) return null;
  var time = to - from;
  for (final pause in pauses) {
    final at = pause['atUtc'] as int;
    final resumed = pause['resumedAtUtc'] as int?;
    final resume = resumed ?? to;
    final start = at > from ? at : from;
    final stop = resume < to ? resume : to;
    if (stop > start) time -= stop - start;
  }
  return time;
}

int? _utcAfterActive(List<Map<String, Object?>> pauses, int from, int need) {
  var cursor = from;
  var left = need;
  for (final pause in pauses) {
    final at = pause['atUtc'] as int;
    final resumed = pause['resumedAtUtc'] as int?;
    if (at < cursor) {
      if (resumed != null && resumed > cursor) cursor = resumed;
      continue;
    }
    final run = at - cursor;
    if (left <= run) return cursor + left;
    left -= run;
    if (resumed == null) return null;
    cursor = resumed;
  }
  return cursor + left;
}

({int at, bool paused})? _progressAt(Map<String, Object?> execution, int now) {
  final pauses = (execution['pauses'] as List).cast<Map<String, Object?>>();
  final last = pauses.isEmpty ? null : pauses.last;
  if (last != null && last['resumedAtUtc'] == null) {
    final at = last['atUtc'] as int;
    if (now < at) return null;
    return (at: at, paused: true);
  }
  final end = execution['end'] as Map<String, Object?>?;
  final limit = end == null ? now : end['atUtc'] as int;
  final started = execution['startedAtUtc'] as int;
  if (limit < started) return null;
  return (at: now < limit ? now : limit, paused: false);
}

int? _confirmAt(Map<String, Object?> execution, String key) {
  for (final mark
      in (execution['confirms'] as List).cast<Map<String, Object?>>()) {
    if (mark['key'] == key) return mark['atUtc'] as int;
  }
  return null;
}

Map<String, Object?> projectTraining(Map<String, Object?> execution, int now) =>
    _projectTraining(execution, now);

typedef RecordedTrainingBlock = ({
  Map<String, Object?> step,
  int? from,
  int? to,
  int? activeMs,
  bool completed,
});

List<RecordedTrainingBlock> recordedTrainingBlocks(
    Map<String, Object?> execution) {
  final observed = <RecordedTrainingBlock>[];
  final end = execution['end'] as Map;
  final view =
      _projectTraining(execution, end['atUtc'] as int, observe: observed.add);
  if (view['ok'] != true) return [];
  final steps = (execution['steps'] as List).cast<Map<String, Object?>>();
  return [
    ...observed,
    for (final step in steps.skip(observed.length))
      (step: step, from: null, to: null, activeMs: null, completed: false),
  ];
}

Map<String, Object?> _projectTraining(
  Map<String, Object?> execution,
  int now, {
  void Function(RecordedTrainingBlock)? observe,
}) {
  const uncertain = {'ok': false, 'uncertain': true};
  final steps = execution['steps'];
  final started = execution['startedAtUtc'];
  if (execution['schema'] != trainingExecutionSchema ||
      steps is! List ||
      steps.isEmpty) {
    return uncertain;
  }
  if (started is! int || now < started) return uncertain;
  if (execution['pauses'] is! List || execution['confirms'] is! List) {
    return uncertain;
  }
  final end = execution['end'];
  if (end != null &&
      (end is! Map ||
          (end['reason'] != 'completed' && end['reason'] != 'ended-early'))) {
    return uncertain;
  }
  final progress = _progressAt(execution, now);
  if (progress == null) return uncertain;
  final pauses = (execution['pauses'] as List).cast<Map<String, Object?>>();
  var cursor = started;
  void report(Map<String, Object?> step, int until, bool complete) {
    if (observe == null) return;
    final active = _activeBetween(pauses, cursor, until);
    final observed = complete || (active != null && active > 0);
    observe((
      step: step,
      from: observed ? cursor : null,
      to: observed ? until : null,
      activeMs: observed ? active : null,
      completed: complete,
    ));
  }

  var completed = 0;
  var repeatDone = 0;
  var repeatSeen = 0;
  for (var i = 0; i < steps.length; i++) {
    final step = (steps[i] as Map).cast<String, Object?>();
    final repeatTotal = step['repeatTotal'] as int?;
    if (repeatTotal != null && repeatTotal > repeatSeen) {
      repeatSeen = repeatTotal;
    }
    if (step['durationMs'] == null) {
      final confirmed = _confirmAt(execution, step['key'] as String);
      if (confirmed == null) {
        final elapsed = _activeBetween(pauses, cursor, progress.at);
        if (elapsed == null) return uncertain;
        report(step, progress.at, false);
        return _present(execution, progress, step, i, null, elapsed, completed,
            repeatDone, repeatSeen, false, null);
      }
      if (confirmed < cursor) return uncertain;
      if (_activeBetween(pauses, cursor, confirmed) == null) return uncertain;
      report(step, confirmed, true);
      cursor = confirmed;
      completed++;
      if (step['repeatIndex'] != null) repeatDone = step['repeatIndex'] as int;
      continue;
    }
    final duration = step['durationMs'] as int;
    final finish = _utcAfterActive(pauses, cursor, duration);
    if (finish == null || finish > progress.at) {
      final elapsed = _activeBetween(pauses, cursor, progress.at);
      if (elapsed == null || elapsed > duration) return uncertain;
      report(step, progress.at, false);
      return _present(execution, progress, step, i, duration - elapsed, elapsed,
          completed, repeatDone, repeatSeen, false, null);
    }
    report(step, finish, true);
    cursor = finish;
    completed++;
    if (step['repeatIndex'] != null) repeatDone = step['repeatIndex'] as int;
  }
  return _present(execution, progress, null, steps.length, 0, 0, completed,
      repeatDone, repeatSeen, true, cursor);
}

Map<String, Object?> _present(
  Map<String, Object?> execution,
  ({int at, bool paused}) progress,
  Map<String, Object?>? step,
  int index,
  int? remainingMs,
  int elapsedMs,
  int completed,
  int repeatDone,
  int repeatSeen,
  bool finished,
  int? finishedAtUtc,
) {
  final steps = execution['steps'] as List;
  final next = step != null && index + 1 < steps.length
      ? (steps[index + 1] as Map).cast<String, Object?>()
      : null;
  final end = execution['end'] as Map<String, Object?>?;
  var status = 'running';
  if (end != null) {
    status = end['reason'] as String;
  } else if (progress.paused) {
    status = 'paused';
  } else if (finished) {
    status = 'completed';
  }
  final pauses = (execution['pauses'] as List).cast<Map<String, Object?>>();
  final until = end == null ? progress.at : end['atUtc'] as int;
  final active =
      _activeBetween(pauses, execution['startedAtUtc'] as int, until);
  return {
    'ok': true,
    'uncertain': false,
    'status': status,
    'finished': finished || status == 'completed',
    'finishedAtUtc': finished ? finishedAtUtc : null,
    'paused': status == 'paused',
    'step': step,
    'remainingMs': remainingMs,
    'elapsedMs': elapsedMs,
    'activeMs': active ?? 0,
    'completedSteps': completed,
    'totalSteps': steps.length,
    'repeatDone': repeatDone,
    'repeatSeen': repeatSeen,
    'next': next == null
        ? null
        : {
            'name': next['name'],
            'durationMs': next['durationMs'],
            'role': next['role']
          },
  };
}

Map<String, Object?>? startTraining(
    Map<String, Object?> plan, String executionId, int now) {
  final parsed = parseTrainingPlan(plan);
  if (parsed == null || !_uuid.hasMatch(executionId)) return null;
  final steps = expandTrainingPlan(parsed);
  if (steps.isEmpty) return null;
  return {
    'schema': trainingExecutionSchema,
    'executionId': executionId,
    'planId': parsed['planId'],
    'planRevision': parsed['revision'],
    'planHash': trainingHash(parsed),
    'planName': parsed['name'],
    'startedAtUtc': now,
    'pauses': <Map<String, Object?>>[],
    'confirms': <Map<String, Object?>>[],
    'end': null,
    'steps': steps,
  };
}

Map<String, Object?>? pauseTraining(Map<String, Object?> execution, int now) {
  final view = projectTraining(execution, now);
  if (view['ok'] != true ||
      view['status'] != 'running' ||
      view['finished'] == true) {
    return null;
  }
  final pauses = (execution['pauses'] as List).cast<Map<String, Object?>>();
  return {
    ...execution,
    'pauses': [
      ...pauses,
      {'atUtc': now, 'resumedAtUtc': null}
    ]
  };
}

Map<String, Object?>? resumeTraining(Map<String, Object?> execution, int now) {
  final view = projectTraining(execution, now);
  final pauses = (execution['pauses'] as List).cast<Map<String, Object?>>();
  if (view['ok'] != true ||
      view['status'] != 'paused' ||
      now < (pauses.last['atUtc'] as int)) {
    return null;
  }
  return {
    ...execution,
    'pauses': [
      for (var i = 0; i < pauses.length; i++)
        i == pauses.length - 1
            ? {'atUtc': pauses[i]['atUtc'], 'resumedAtUtc': now}
            : pauses[i],
    ],
  };
}

class TrainingMeasure {
  const TrainingMeasure({
    this.hrMax,
    this.heartRateAverage,
    this.distanceKm,
    this.speedKmh,
    this.distanceMeters,
    this.topSpeedMps,
    this.trackPoints = 0,
    this.trackPartial = false,
  });

  final int? hrMax;
  final double? heartRateAverage;
  int? get hrAvg => heartRateAverage?.round();
  final String? distanceKm;
  final String? speedKmh;
  final int? distanceMeters;
  final num? topSpeedMps;
  final int trackPoints;
  final bool trackPartial;

  bool get hasTrack => trackPoints > 0;
}

/// Reads a training measurement. Missing or rejected numbers stay null.
TrainingMeasure readTrainingMeasure(Map<String, Object?> execution) {
  final raw = execution['metrics'];
  int? hrMax;
  double? heartRateAverage;
  String? distanceKm;
  String? speedKmh;
  int? distanceMeters;
  num? topSpeedMps;
  var partial = false;
  if (raw is Map) {
    final samples = raw['hrSamples'];
    final sum = raw['hrSum'];
    final max = raw['hrMax'];
    if (samples is int &&
        samples > 0 &&
        sum is int &&
        max is int &&
        max >= 30 &&
        max <= 230 &&
        sum >= 30 * samples + max - 30 &&
        sum <= max * samples) {
      hrMax = max;
      heartRateAverage = sum / samples;
    }
    final meters = raw['distanceMeters'];
    if (meters is int && meters > 0 && meters <= 200000) {
      distanceMeters = meters;
      distanceKm = (meters / 1000).toStringAsFixed(2);
    }
    final mps = raw['maxSpeedMps'];
    if (mps is num && mps > 0 && mps <= 12) {
      topSpeedMps = mps;
      speedKmh = (mps * 3.6).toStringAsFixed(1);
    }
    partial = raw['trackTruncated'] == true;
  }
  var trackPoints = 0;
  final track = execution['track'];
  if (track is List) {
    for (final point in track) {
      if (point is List && point.length == 3) trackPoints += 1;
    }
  }
  return TrainingMeasure(
    hrMax: hrMax,
    heartRateAverage: heartRateAverage,
    distanceKm: distanceKm,
    speedKmh: speedKmh,
    distanceMeters: distanceMeters,
    topSpeedMps: topSpeedMps,
    trackPoints: trackPoints,
    trackPartial: partial && trackPoints > 0,
  );
}

Map<String, Object?>? endTraining(
    Map<String, Object?> execution, int now, String reason) {
  final view = projectTraining(execution, now);
  if (view['ok'] != true || execution['end'] != null) return null;
  if (reason == 'completed') {
    final at = view['finishedAtUtc'];
    if (view['finished'] != true || at is! int) return null;
    return {
      ...execution,
      'end': {'atUtc': at, 'reason': 'completed'}
    };
  }
  if (reason != 'ended-early' || view['finished'] == true) return null;
  return {
    ...execution,
    'end': {'atUtc': now, 'reason': 'ended-early'}
  };
}

/// Validates the existing Watch training snapshot before storing or displaying
/// it. Missing optional sensors do not invalidate the execution.
// Mirrors training_pulse.js. Each change includes elapsed wall milliseconds
// from the workout start, so a chart can show gaps without inventing beats.
Iterable<({int elapsedMs, int bpm})> trainingPulseChanges(String data) sync* {
  if (data.length > 46000) throw const FormatException('Pulse limit');
  var elapsed = 0;
  final digits = RegExp(r'^[0-9a-z]+$');
  for (var i = 0; i < data.length;) {
    final wide = data[i] == '!';
    if (wide) i++;
    final end = i + (wide ? 10 : 4);
    if (end > data.length) throw const FormatException('Incomplete pulse');
    final word = data.substring(i, end);
    if (!digits.hasMatch(word)) throw const FormatException('Invalid pulse');
    final n = int.parse(word, radix: 36);
    if (wide && n < 1679616) throw const FormatException('Invalid gap');
    elapsed += n ~/ 201;
    yield (elapsedMs: elapsed, bpm: n % 201 + 30);
    i = end;
  }
}

bool validRecordedTraining(Map<String, Object?> execution) {
  final id = execution['executionId'];
  final planId = execution['planId'];
  final hash = execution['planHash'];
  final revision = execution['planRevision'];
  final start = execution['startedAtUtc'];
  final end = execution['end'];
  final steps = execution['steps'];
  final pauses = execution['pauses'];
  final confirms = execution['confirms'];
  if (execution['schema'] != trainingExecutionSchema ||
      id is! String ||
      !_uuid.hasMatch(id) ||
      planId is! String ||
      !_uuid.hasMatch(planId) ||
      hash is! String ||
      !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash) ||
      revision is! int ||
      revision < 1 ||
      revision > 1000 ||
      _text(execution['planName'], 40) == null ||
      start is! int ||
      start < 0 ||
      end is! Map ||
      steps is! List ||
      steps.isEmpty ||
      steps.length > 400 ||
      pauses is! List ||
      confirms is! List) {
    return false;
  }
  final at = end['atUtc'];
  final reason = end['reason'];
  if (at is! int ||
      at < start ||
      at > 8640000000000000 ||
      (reason != 'completed' && reason != 'ended-early')) {
    return false;
  }
  if (['motionV1', 'motionPartial', 'deviceV1'].any(execution.containsKey)) {
    final words = execution['motionV1'];
    if (words is! String ||
        execution['motionPartial'] is! bool ||
        !validDevice(execution['deviceV1'])) {
      return false;
    }
    try {
      var cursor = 0;
      for (final edge in movementEdges(words)) {
        if (edge.from < cursor || edge.to > at - start) return false;
        cursor = edge.to;
      }
    } on FormatException {
      return false;
    }
  }
  if (execution.containsKey('pulseV1') ||
      execution.containsKey('pulsePartial')) {
    final data = execution['pulseV1'];
    if (data is! String || execution['pulsePartial'] is! bool) return false;
    try {
      if (trainingPulseChanges(data).any((p) => p.elapsedMs > at - start)) {
        return false;
      }
    } on FormatException {
      return false;
    }
  }
  final stepKeys = <String>{};
  final manualKeys = <String>{};
  for (final step in steps) {
    if (step is! Map<String, Object?>) return false;
    final key = step['key'];
    final role = step['role'];
    final duration = step['durationMs'];
    final repeat = step['repeatIndex'];
    final total = step['repeatTotal'];
    if (key is! String ||
        !stepKeys.add(key) ||
        !_roles.contains(role) ||
        role == 'repeat' ||
        _text(step['name'], 40) == null ||
        duration != null &&
            (duration is! int || duration < _minMs || duration > _maxMs) ||
        (repeat == null) != (total == null) ||
        repeat != null &&
            (repeat is! int ||
                total is! int ||
                repeat < 1 ||
                repeat > total ||
                total > 30)) {
      return false;
    }
    if (duration == null) manualKeys.add(key);
  }
  int? boundary = start;
  for (final pause in pauses) {
    if (pause is! Map<String, Object?> || boundary == null) return false;
    final began = pause['atUtc'];
    final resumed = pause['resumedAtUtc'];
    if (began is! int ||
        began < boundary ||
        began > at ||
        resumed != null &&
            (resumed is! int || resumed < began || resumed > at)) {
      return false;
    }
    boundary = resumed as int?;
  }
  for (final mark in confirms) {
    if (mark is! Map<String, Object?>) return false;
    final key = mark['key'];
    final time = mark['atUtc'];
    if (key is! String ||
        !manualKeys.remove(key) ||
        time is! int ||
        time < start ||
        time > at) {
      return false;
    }
  }
  final view = projectTraining(execution, at);
  if (view['ok'] != true) return false;
  if (reason == 'completed') return view['finishedAtUtc'] == at;
  return view['finishedAtUtc'] == null;
}
