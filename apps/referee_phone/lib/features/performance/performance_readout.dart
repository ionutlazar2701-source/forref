import 'performance_projection.dart';

/// The dashboard and the filterable distance detail share bucket boundaries.
/// A missing observation never produces a zero-height observation.
class DistanceSeries {
  DistanceSeries(PerformanceRange range, List<DistanceObservation> rows)
      : meters = measuredDistance(rows),
        span = range.days <= 7
            ? 1
            : range.days <= 56
                ? 7
                : (range.days / 12).ceil() {
    groups = List<num?>.filled((range.days / span).ceil(), null);
    for (final row in rows) {
      final index =
          calendarDay(row.date).difference(range.first).inDays ~/ span;
      if (row.meters != null) {
        groups[index] = (groups[index] ?? 0) + row.meters!;
      }
    }
  }

  final num? meters;
  final int span;
  late final List<num?> groups;
}

enum PerformanceSection { overview, physical, officiating }

enum PerformanceLoad {
  loading,
  error,
  ready,
  refreshing,
  offline,
  seasonMissing
}

enum SignalCoverage { empty, missing, partial, available }

/// Presentation only. Nulls and unknown provenance are deliberately retained.
class PerformanceReadout {
  const PerformanceReadout({
    this.load = PerformanceLoad.ready,
    this.noHistory = false,
    this.emptyPeriod = false,
    this.incompleteImport = false,
    this.fromWatch = false,
    this.matches,
    this.sessions,
    this.main,
    this.assistant,
    this.cautions,
    this.sendOffs,
    this.goals,
    this.minutes,
    this.frequency,
    this.pulse,
    this.distance,
    this.gps = SignalCoverage.empty,
    this.heart = SignalCoverage.empty,
  });

  final PerformanceLoad load;
  final bool noHistory, emptyPeriod, incompleteImport, fromWatch;
  final int? matches, sessions, main, assistant;
  final num? cautions, sendOffs, goals, minutes, frequency, pulse;
  final DistanceSeries? distance;
  final SignalCoverage gps, heart;

  bool get missingCounts => matches == null || sessions == null;
  bool get missingEvents =>
      cautions == null || sendOffs == null || goals == null;
  bool get hasEligible =>
      pulse != null ||
      minutes != null && minutes! > 0 ||
      gps == SignalCoverage.available;
  bool get failed => load == PerformanceLoad.error;
  bool get loading => load == PerformanceLoad.loading;

  factory PerformanceReadout.fromSnapshot(
      PerformanceSnapshot data, PerformanceRange range,
      {PerformanceLoad load = PerformanceLoad.ready}) {
    final sessions = data.independent(range);
    final matches = data.officiated(range);
    if (sessions == null && matches == null) {
      return const PerformanceReadout(load: PerformanceLoad.error);
    }
    final incomplete = data.matchesPartiallyRead ||
        (matches?.any((m) => m.conflicted) ?? false);
    final sourcesKnown = sessions != null && matches != null && !incomplete;
    final noHistory = sourcesKnown &&
        data.independent()!.isEmpty &&
        data.matches!.isEmpty &&
        data.training!.isEmpty;
    final rows = distanceRows(data, range, DistanceSource.all);
    final series = DistanceSeries(range, rows);
    final empty = sourcesKnown && !noHistory && rows.isEmpty;
    final gps = rows.isEmpty && sourcesKnown
        ? SignalCoverage.empty
        : series.meters == null
            ? SignalCoverage.missing
            : !sourcesKnown ||
                    rows.any((row) => row.partial || row.meters == null)
                ? SignalCoverage.partial
                : SignalCoverage.available;
    final rates = sessions?.map((row) => row.heartAverage).toList() ?? [];
    final pulse = reduceMeasurements(rates, Reduction.mean);
    final heart = sessions != null && sessions.isEmpty
        ? SignalCoverage.empty
        : pulse == null
            ? SignalCoverage.missing
            : coverageOf(rates).eligible < rates.length
                ? SignalCoverage.partial
                : SignalCoverage.available;
    final durations =
        sessions?.map((row) => row.duration) ?? const <Measurement>[];
    final ms = reduceMeasurements(durations, Reduction.sum);
    final rolesKnown = matches != null &&
        !incomplete &&
        matches.every((m) => m.role != PerformanceRole.unknown);
    int? countRole(PerformanceRole role) =>
        rolesKnown ? matches.where((m) => m.role == role).length : null;

    // "Recorded" follows the same known evidence as the event detail.
    // Do not infer a total from an incomplete set of contributing matches.
    num? events(EventCategory category) {
      if (matches == null || incomplete) return null;
      final values = matches.map((m) => m.event(category).known);
      if (values.any((m) => !m.eligible)) return null;
      return reduceMeasurements(values, Reduction.sum);
    }

    return PerformanceReadout(
      load: load,
      noHistory: noHistory,
      emptyPeriod: empty,
      incompleteImport: incomplete,
      fromWatch: matches?.any((m) => m.fromWatch) ?? false,
      matches: incomplete && matches?.isEmpty == true ? null : matches?.length,
      sessions: sessions?.length,
      main: countRole(PerformanceRole.referee),
      assistant: countRole(PerformanceRole.assistant),
      cautions: events(EventCategory.yellow),
      sendOffs: events(EventCategory.red),
      goals: events(EventCategory.goal),
      minutes: empty
          ? 0
          : ms == null
              ? null
              : ms / 60000,
      frequency: !sourcesKnown || noHistory
          ? null
          : (sessions.length + matches.length) / range.weeks,
      pulse: pulse,
      distance: series,
      gps: gps,
      heart: heart,
    );
  }
}
