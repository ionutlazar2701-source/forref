import '../../officiate/watch_match_report.dart';
import '../../training/training_review.dart';
import '../../training/training_store.dart';

enum PerformancePeriod { fourWeeks, eightWeeks, season, currentWeek, month }

enum PerformanceRole { referee, assistant, other, unknown }

enum EventCategory { goal, yellow, red, substitution, other }

enum MeasurementState { included, partial, unavailable, pending, conflict }

enum Reduction {
  sum,
  count,
  mean,
  minimum,
  maximum,
  first,
  latest,
  change,
  percent
}

enum PerformanceUnit { count, rate, time, minutes, meters, kmh, bpm, percent }

DateTime calendarDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);

/// UTC is used as a civil-date coordinate. The stored training instant has
/// already been converted to the app's local date before entering this range.
class PerformanceRange {
  PerformanceRange(DateTime start, DateTime end)
      : first = calendarDay(start),
        last = calendarDay(end) {
    if (last.isBefore(first)) {
      throw ArgumentError('The period ends before it starts');
    }
  }

  factory PerformanceRange.recent(PerformancePeriod period, DateTime today) {
    if (period == PerformancePeriod.currentWeek) {
      return PerformanceRange.currentWeek(today);
    }
    if (period == PerformancePeriod.month) {
      return PerformanceRange(DateTime.utc(today.year, today.month),
          DateTime.utc(today.year, today.month + 1, 0));
    }
    final days = switch (period) {
      PerformancePeriod.fourWeeks => 28,
      PerformancePeriod.eightWeeks => 56,
      PerformancePeriod.month ||
      PerformancePeriod.season ||
      PerformancePeriod.currentWeek =>
        throw ArgumentError('Season needs explicit dates'),
    };
    final last = calendarDay(today);
    return PerformanceRange(last.subtract(Duration(days: days - 1)), last);
  }

  factory PerformanceRange.currentWeek(DateTime date) {
    final day = calendarDay(date);
    final monday = day.subtract(Duration(days: day.weekday - DateTime.monday));
    return PerformanceRange(monday, monday.add(const Duration(days: 6)));
  }

  final DateTime first;
  final DateTime last;
  int get days => last.difference(first).inDays + 1;
  double get weeks => days / 7;

  bool includes(DateTime date) {
    final day = calendarDay(date);
    return !day.isBefore(first) && !day.isAfter(last);
  }

  Iterable<PerformanceRange> weeksInRange() sync* {
    for (var start = first;
        !start.isAfter(last);
        start = start.add(const Duration(days: 7))) {
      final end = start.add(const Duration(days: 6));
      yield PerformanceRange(start, end.isAfter(last) ? last : end);
    }
  }

  Iterable<PerformanceRange> monthsInRange() sync* {
    for (var start = first; !start.isAfter(last);) {
      final next = DateTime.utc(start.year, start.month + 1);
      final end = next.subtract(const Duration(days: 1));
      yield PerformanceRange(start, end.isAfter(last) ? last : end);
      start = next;
    }
  }
}

class Measurement {
  const Measurement.included(num amount)
      : this._(MeasurementState.included, amount);
  const Measurement.partial([num? amount])
      : this._(MeasurementState.partial, amount);
  const Measurement.unavailable() : this._(MeasurementState.unavailable);
  const Measurement.pending() : this._(MeasurementState.pending);
  const Measurement.conflict() : this._(MeasurementState.conflict);
  const Measurement._(this.state, [this.amount]);

  final MeasurementState state;
  final num? amount;
  bool get eligible => state == MeasurementState.included && amount != null;
}

typedef EventEvidence = ({Measurement known, Measurement verified});

class TrainingEvidence {
  const TrainingEvidence(this.recording, this.category);
  final TrainingRecording recording;
  final TrainingCategory? category;

  Measurement get duration => Measurement.included(recording.recorded);

  Measurement get distance {
    final value = recording.recordedDistanceMeters;
    if (value == null) return const Measurement.unavailable();
    return recording.fullyCoveredMovement == null
        ? Measurement.partial(value)
        : Measurement.included(value);
  }

  Measurement get speed {
    final covered = recording.fullyCoveredMovement;
    if (recording.completed && covered != null) {
      return Measurement.included(covered.speedKmh);
    }
    final sampled = recording.observedMovement;
    return sampled == null
        ? const Measurement.unavailable()
        : Measurement.partial(sampled.speedKmh);
  }

  Measurement get heartAverage {
    final value = recording.measures.heartRateAverage;
    if (value == null) return const Measurement.unavailable();
    return recording.completed
        ? Measurement.included(value)
        : Measurement.partial(value);
  }

  Measurement get heartMaximum {
    final value = recording.measures.hrMax;
    return value == null
        ? const Measurement.unavailable()
        : recording.completed
            ? Measurement.included(value)
            : Measurement.partial(value);
  }
}

class MatchEvidence {
  MatchEvidence({
    required this.id,
    required this.date,
    required this.role,
    required this.competition,
    required this.official,
    required this.completed,
    required this.conflicted,
    this.fromWatch = false,
    this.report,
    this.playingMs,
    this.activity,
    this.homeName,
    this.awayName,
    this.events = const {},
  });

  final String id;
  final DateTime? date;
  final PerformanceRole role;
  final String? competition;
  final bool official;
  final bool fromWatch;
  final int? playingMs;
  final WatchMatchReport? report;
  final WatchMeasures? activity;
  final bool completed;
  final bool conflicted;
  final String? homeName;
  final String? awayName;
  final Map<EventCategory, EventEvidence> events;

  EventEvidence event(EventCategory category) =>
      events[category] ??
      (
        known: const Measurement.unavailable(),
        verified: const Measurement.unavailable(),
      );
}

class PerformanceSnapshot {
  PerformanceSnapshot({
    required this.training,
    required this.warmups,
    required this.matches,
    this.matchesPartiallyRead = false,
    this.categoriesReadable = true,
  });

  /// Null is a read error. An empty list is successfully established absence.
  final List<TrainingEvidence>? training;

  /// Each entry maps one canonical match to its explicitly linked execution.
  final Map<String, String>? warmups;
  final List<MatchEvidence>? matches;
  final bool matchesPartiallyRead;
  final bool categoriesReadable;

  // These indexes belong to one read of the sources. A change replaces
  // the snapshot, while switching periods only filters the ordered rows.
  late final _byExecution = {
    for (final item in training ?? const <TrainingEvidence>[])
      item.recording.id: item,
  };
  late final _linked = warmups?.values.toSet();
  late final _independent = training
      ?.where((item) => !_linked!.contains(item.recording.id))
      .toList()
    ?..sort((a, b) => a.recording.start.compareTo(b.recording.start));
  late final _dated = matches?.where((match) => match.date != null).toList()
    ?..sort((a, b) => a.date!.compareTo(b.date!));

  List<TrainingEvidence>? independent([PerformanceRange? range]) {
    if (_linked == null) return null;
    return _independent
        ?.where((item) => range == null || range.includes(item.recording.date))
        .toList();
  }

  List<MatchEvidence>? officiated(
    PerformanceRange range, {
    PerformanceRole? role,
    String? competition,
    bool unknownCompetition = false,
  }) {
    return _dated
        ?.where((match) =>
            range.includes(match.date!) &&
            (role == null || match.role == role) &&
            (unknownCompetition
                ? match.competition == null
                : competition == null || match.competition == competition))
        .toList();
  }

  TrainingEvidence? warmupFor(String matchId) {
    final id = warmups?[matchId];
    return id == null ? null : _byExecution[id];
  }

  Measurement warmupPresence(String matchId) {
    if (warmups == null) return const Measurement.pending();
    if (warmups![matchId] == null) return const Measurement.unavailable();
    return warmupFor(matchId) == null
        ? const Measurement.pending()
        : const Measurement.included(1);
  }
}

typedef ReducedCoverage = ({
  int eligible,
  int known,
  int partial,
  int unavailable,
  int pending,
  int conflict,
});

ReducedCoverage coverageOf(Iterable<Measurement> source) {
  final counts = <MeasurementState, int>{};
  var total = 0;
  for (final measure in source) {
    counts.update(measure.state, (count) => count + 1, ifAbsent: () => 1);
    total++;
  }
  int count(MeasurementState state) => counts[state] ?? 0;
  return (
    eligible: count(MeasurementState.included),
    known: total,
    partial: count(MeasurementState.partial),
    unavailable: count(MeasurementState.unavailable),
    pending: count(MeasurementState.pending),
    conflict: count(MeasurementState.conflict),
  );
}

num? reduceMeasurements(Iterable<Measurement> source, Reduction rule) {
  final values = source.where((m) => m.eligible).map((m) => m.amount!).toList();
  if (rule == Reduction.count) return values.length;
  if (values.isEmpty) return null;
  final total = values.fold<num>(0, (sum, v) => sum + v);
  return switch (rule) {
    Reduction.sum => total,
    Reduction.mean => total / values.length,
    Reduction.minimum => values.reduce((a, b) => a < b ? a : b),
    Reduction.maximum => values.reduce((a, b) => a > b ? a : b),
    Reduction.first => values.first,
    Reduction.latest => values.last,
    Reduction.change => values.length < 2 ? null : values.last - values.first,
    Reduction.percent => values.length < 2
        ? null
        : trainingDifference(values.first, values.last)?.percent,
    Reduction.count => values.length,
  };
}

double? coveragePercentage(ReducedCoverage coverage) =>
    coverage.known == 0 ? null : 100 * coverage.eligible / coverage.known;

double? combinedTrainingSpeed(num meters, num elapsedMs) =>
    elapsedMs <= 0 ? null : 3600 * meters / elapsedMs;

enum DistanceSource { all, training, matches, warmup }

typedef DistanceObservation = ({
  DateTime date,
  String id,
  DistanceSource source,
  String title,
  num? meters,
  bool partial
});

List<DistanceObservation> distanceRows(
    PerformanceSnapshot data, PerformanceRange range, DistanceSource source) {
  final rows = <DistanceObservation>[];
  final linked = data.warmups?.values.toSet();
  if (linked != null) {
    for (final entry in data.training ?? const <TrainingEvidence>[]) {
      final rec = entry.recording;
      if (!range.includes(rec.date)) continue;
      final kind = linked.contains(rec.id)
          ? DistanceSource.warmup
          : DistanceSource.training;
      if (source != DistanceSource.all && source != kind) continue;
      rows.add((
        date: rec.date,
        id: rec.id,
        source: kind,
        title: rec.name,
        meters: rec.recordedDistanceMeters,
        partial: rec.track.partial || rec.fullyCoveredMovement == null
      ));
    }
  }
  if (source == DistanceSource.all || source == DistanceSource.matches) {
    for (final m in data.officiated(range) ?? const <MatchEvidence>[]) {
      final stats = m.activity;
      rows.add((
        date: m.date!,
        id: m.id,
        source: DistanceSource.matches,
        title: [m.homeName, m.awayName].whereType<String>().join(' – '),
        meters: m.conflicted ? null : stats?.meters,
        partial: m.conflicted || !m.completed || stats?.gpsMs != m.playingMs
      ));
    }
  }
  return rows..sort((a, b) => a.date.compareTo(b.date));
}

num? measuredDistance(Iterable<DistanceObservation> rows) {
  final known = rows.map((row) => row.meters).whereType<num>();
  return known.isEmpty ? null : known.reduce((a, b) => a + b);
}
