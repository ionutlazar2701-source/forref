import 'dart:math' as math;
import 'series.dart';
import 'session.dart';

// Explicit descriptive bands, not normative cut points. Change the version
// before changing thresholds, admissible intervals, or effort definitions.
const definition = 'FORREF-PPI/1';
const speedLimits = [0.0, 1.0, 7.0, 12.0, 15.0, 19.8, 25.2];
const relativeLimits = [0.0, 50.0, 60.0, 70.0, 80.0, 90.0];
const heartGap = 5000, effortGap = 3000, minimumEffort = 2000;
int band(List<double> limits, double value) =>
    limits.lastIndexWhere((v) => v <= value);
double speed(Edge e) => 36 * e.cm / (e.to - e.from);
double? ratio(num? a, num b) => a == null || b <= 0 ? null : a / b;

class Effort {
  Effort(this.from, this.to, this.meters, this.peak, this.interval);
  final int from, to;
  final int? interval;
  final double meters, peak;
}

List<Effort> findEfforts(List<Edge> edges, double threshold) {
  final results = <Effort>[];
  int? start, end, previous;
  double meters = 0, peak = 0;
  void finish() {
    if (start != null && end! - start! >= minimumEffort) {
      results.add(Effort(start!, end, meters, peak,
          previous == null ? null : start! - previous!));
      previous = end;
    }
    start = null;
    meters = peak = 0;
  }

  for (final e in edges) {
    if (end != e.from || e.to - e.from > effortGap) {
      finish();
      previous = null;
    }
    if (e.to - e.from > effortGap || speed(e) < threshold) {
      finish();
      end = e.to;
      continue;
    }
    end = e.to;
    start ??= e.from;
    peak = math.max(peak, speed(e));
    meters += e.cm / 100;
  }
  finish();
  return results;
}

class Quality {
  Quality(this.span, this.count, List<Window> valid) {
    var cursor = 0;
    for (final w in valid) {
      if (w.from > cursor) gaps.add((from: cursor, to: w.from));
      cursor = math.max(cursor, w.to);
      validMs += w.to - w.from;
      resolutions.add(w.to - w.from);
    }
    if (cursor < span) gaps.add((from: cursor, to: span));
    resolutions.sort();
  }
  final int span, count;
  int validMs = 0;
  final gaps = <Window>[];
  final resolutions = <int>[];
  int? get median =>
      resolutions.isEmpty ? null : resolutions[resolutions.length ~/ 2];
  double? get percent => ratio(100 * validMs, span);
}

class Metrics {
  Metrics(this.session, {this.reference, Phase? phase})
      : from = phase?.from ?? 0,
        to = phase?.to ?? session.span {
    final beats = session.beats;
    var total = 0;
    final hrWindows = <Window>[];
    for (var i = 0; i < beats.length; i++) {
      final b = beats[i];
      if (b.ms >= from && (b.ms < to || b.ms == to && to == session.span)) {
        count++;
        high = math.max(high ?? b.bpm, b.bpm);
        low = math.min(low ?? b.bpm, b.bpm);
      }
      if (i + 1 == beats.length) break;
      final next = beats[i + 1].ms;
      if (next <= b.ms ||
          next - b.ms > heartGap ||
          session.stopped(b.ms, next)) {
        continue;
      }
      final a = math.max(from, b.ms), z = math.min(to, next);
      if (z <= a) continue;
      hrWindows.add((from: a - from, to: z - from));
      total += b.bpm * (z - a);
      if (usableMax != null) {
        hrTime[band(relativeLimits, b.bpm * 100 / usableMax!)] += z - a;
      }
    }
    heart = Quality(span, count, hrWindows);
    mean = ratio(total, heart.validMs);
    final windows = <Window>[];
    int? run;
    for (final e in session.motion) {
      if (e.from < from || e.to > to || session.stopped(e.from, e.to)) continue;
      final dt = e.to - e.from, v = speed(e);
      final zone = band(speedLimits, v);
      speedTime[zone] += dt;
      distances[zone] += e.cm / 100;
      peak = math.max(peak ?? v, v);
      if (dt <= effortGap) {
        if (edges.isEmpty ||
            edges.last.to != e.from ||
            edges.last.to - edges.last.from > effortGap) {
          run = e.from;
        }
        if (e.to - run! >= minimumEffort) qualified = true;
      }
      edges.add(e);
      windows.add((from: e.from - from, to: e.to - from));
    }
    movement = Quality(span, edges.length, windows);
    if (qualified) {
      fast = findEfforts(edges, speedLimits[4]);
      sprints = findEfforts(edges, speedLimits[6]);
    }
  }
  final Session session;
  final int from, to;
  final double? reference;
  int get span => math.max(0, to - from);
  double? get usableMax => reference != null &&
          reference! >= 100 &&
          reference! <= 230 &&
          (sessionPeak ?? 0) <= reference!
      ? reference
      : null;
  late final int? sessionPeak =
      session.beats.fold<int?>(null, (v, b) => math.max(v ?? 0, b.bpm));
  late final Quality heart, movement;
  int count = 0;
  int? low, high;
  double? peak, mean;
  double? get relative =>
      usableMax == null || mean == null ? null : mean! * 100 / usableMax!;
  final hrTime = List.filled(relativeLimits.length, 0);
  final speedTime = List.filled(speedLimits.length, 0);
  final distances = List.filled(speedLimits.length, 0.0);
  final edges = <Edge>[];
  int get effortMs => edges
      .where((e) => e.to - e.from <= effortGap)
      .fold<int>(0, (n, e) => n + e.to - e.from);
  bool qualified = false;
  List<Effort>? fast, sprints;
  double? get distance =>
      edges.isEmpty ? null : distances.reduce((a, b) => a + b);
  double? get avgSpeed => ratio(distance, movement.validMs / 3600);
  double? get perMinute => ratio(distance, movement.validMs / 60000);
  double? get highDistance => edges.isEmpty ? null : distances[4];
  double? get sprintDistance => edges.isEmpty ? null : distances[6];
  double? get interval {
    final times = fast?.map((e) => e.interval).whereType<int>().toList() ?? [];
    return times.isEmpty ? null : times.reduce((a, b) => a + b) / times.length;
  }
}

class Recovery {
  Recovery(this.session, this.phase, {bool reportedInterruption = false}) {
    final prior = session.phases
        .where((p) => p.to == phase.from && !p.recovery && p.complete)
        .lastOrNull;
    interrupted = reportedInterruption ||
        session.stopped(phase.from, phase.to) ||
        !phase.complete;
    if (prior == null || !phase.recovery || reportedInterruption) return;
    final end = session.beats
        .where((p) =>
            p.ms >= prior.from &&
            p.ms <= phase.from &&
            phase.from - p.ms <= 2000)
        .lastOrNull;
    if (end != null && !session.stopped(end.ms, phase.from)) points[0] = end;
    for (final sec in [30, 60, 120]) {
      final target = phase.from + sec * 1000;
      // A boundary shared with resumed exercise belongs to the new exercise.
      final resumes =
          session.phases.any((p) => p.from == phase.to && !p.recovery);
      final p = session.beats
          .where((p) =>
              p.ms >= target &&
              p.ms - target <= 2000 &&
              (p.ms < phase.to || !resumes && p.ms == phase.to))
          .firstOrNull;
      if (p != null && !session.stopped(phase.from, p.ms)) points[sec] = p;
    }
  }
  final Session session;
  final Phase phase;
  bool interrupted = false;
  final points = <int, Beat>{};
  int? reduction(int sec) => points[0] == null || points[sec] == null
      ? null
      : points[0]!.bpm - points[sec]!.bpm;
}
