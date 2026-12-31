import 'dart:math' as math;
import '../officiate/watch_match_report.dart';
import '../training/training_review.dart';
import '../training/training_session.dart';
import 'series.dart';

typedef Window = ({int from, int to});

class Phase {
  const Phase(this.label, this.from, this.to,
      {this.kind = '', this.complete = true, this.official});
  final String label, kind;
  final int from, to;
  final int? official;
  final bool complete;
  bool get recovery => kind == 'recovery' || kind == 'interval';
  int get duration => to - from;
}

/// Consultation only. Elapsed milliseconds = wall clock since first start.
/// Clock stops are recorded independently of the sporting duration.
class Session {
  Session(
      {required this.id,
      required this.name,
      required this.start,
      required this.span,
      required this.active,
      required this.phases,
      required this.beats,
      required this.motion,
      this.stops = const [],
      this.splits = const [],
      this.train = true,
      this.complete = true,
      this.device = '',
      this.legacy = false,
      this.partial = false,
      this.role,
      this.level,
      this.track,
      this.aggregate,
      this.trainingSummary,
      this.satellites,
      this.nominalDate});
  // Zepp product names and source identifiers from the Bip 6 build target.
  String? get brand => switch (device.toLowerCase()) {
        '9765120' || '9765121' || '10158337' || 'bip 6' => 'Amazfit',
        final d when d.startsWith('amazfit ') => 'Amazfit',
        _ => null
      };
  final String? satellites;
  final String id, name, device;
  final String? role, level;
  final int? start, active;
  final DateTime? nominalDate;
  final int span;
  final bool train, complete, legacy, partial;
  final List<Phase> phases, splits;
  final List<Window> stops;
  final List<Beat> beats;
  final List<Edge> motion;
  final TrainingTrack? track;
  final WatchMeasures? aggregate;
  final TrainingMeasure? trainingSummary;
  String get key => '${train ? "TRAIN" : "OFFICIATE"}/$id';
  DateTime? get date =>
      start == null ? nominalDate : DateTime.fromMillisecondsSinceEpoch(start!);
  int? get recoveryMs {
    final recovery = phases.where((p) => p.recovery);
    if (recovery.isEmpty) return null;
    return recovery.fold<int>(0, (n, p) => n + p.duration);
  }

  bool stopped(int a, int b) => stops.any((s) => s.from < b && s.to > a);

  factory Session.training(TrainingRecording r) {
    final x = r.execution;
    final span = ((x['end'] as Map)['atUtc'] as int) - r.start;
    final phases = <Phase>[];
    for (final b in r.blocks) {
      if (b.from == null || b.to == null) continue;
      phases.add(Phase(
          b.step['name'] as String, b.from! - r.start, b.to! - r.start,
          kind: b.step['role'] as String,
          complete: b.completed,
          official: b.activeMs));
    }
    final stops = <Window>[
      for (final pause in (x['pauses'] as List).cast<Map>())
        (
          from: (pause['atUtc'] as int) - r.start,
          to: (pause['resumedAtUtc'] as int? ?? r.start + span) - r.start
        )
    ];
    final raw = x['motionV1'];
    final movement = <Edge>[];
    if (raw is String) {
      movement.addAll(movementEdges(raw));
    } else {
      // Legacy fixes are rounded and sometimes compacted. No invented peaks.
      for (final segment in r.track.segments) {
        for (var i = 1; i < segment.length; i++) {
          final a = segment[i - 1], b = segment[i];
          final dt = b.time - a.time;
          final cm = (trainingFixMeters(a, b) * 100).round();
          if (dt >= 1000 && dt <= 15000 && cm <= (dt * 1.2).round()) {
            movement.add((from: a.time, to: b.time, cm: cm));
          }
        }
      }
    }
    return Session(
        id: r.id,
        name: r.name,
        start: r.start,
        span: span,
        active: r.recorded,
        phases: phases,
        stops: stops,
        track: r.track,
        trainingSummary: r.measures,
        complete: r.completed,
        legacy: raw == null,
        device: x['deviceV1'] as String? ?? '',
        partial: x['pulsePartial'] == true ||
            x['motionPartial'] == true ||
            r.track.partial,
        beats: [
          for (final p in trainingPulseChanges(x['pulseV1'] as String? ?? ''))
            (ms: p.elapsedMs, bpm: p.bpm)
        ],
        motion: movement);
  }

  factory Session.match(String id, String name, WatchMatchReport? report,
      {DateTime? date, String? role, String? level}) {
    final phases = <Phase>[], splits = <Phase>[];
    final stops = <Window>[];
    int? start, held, opened, prior;
    var span = 0, invalid = false;
    for (final event in report?.events ?? const <WatchEvent>[]) {
      final at = event.at?.millisecondsSinceEpoch;
      if (at == null) continue;
      final action = event.action;
      if (const {
        'START_GAME',
        'KICK_OFF',
        'START_EXTRA_TIME',
        'START_SECOND_HALF'
      }.contains(action)) {
        start ??= at;
        opened = at - start;
        if (prior != null && prior < opened) {
          phases.add(Phase('HT', prior, opened, kind: 'interval'));
        }
      }
      if (start == null) continue;
      final t = at - start;
      if (t < 0) {
        invalid = true;
        continue;
      }
      if (action == 'PAUSE' || action == 'SUSPEND_GAME') held ??= t;
      final ends = action.startsWith('END_FIRST_HALF') ||
          action.startsWith('FULL_TIME') ||
          action == 'EMERGENCY_FINISH';
      if (held != null &&
          (ends || action == 'RESUME' || action == 'RESUME_GAME')) {
        if (t > held) stops.add((from: held, to: t));
        held = null;
      }
      if (!ends ||
          opened == null ||
          phases.where((p) => !p.recovery).length >= report!.periods.length) {
        continue;
      }
      final period = report.periods[phases.where((p) => !p.recovery).length];
      final label =
          period.number <= 2 ? 'H${period.number}' : 'ET${period.number - 2}';
      if (t < opened) {
        invalid = true;
        break;
      }
      phases.add(Phase(label, opened, t,
          kind: 'play',
          official: period.elapsedMs,
          complete: period.elapsedMs != null));
      span = t;
      prior = t;
      final elapsed = period.elapsedMs;
      if (elapsed != null && elapsed <= t - opened) {
        int wall(int relative) {
          var time = opened! + relative;
          for (final s in stops) {
            if (s.from >= opened && s.from < time) time += s.to - s.from;
          }
          return math.min(t, time);
        }

        for (var offset = 0;
            offset < math.min(elapsed, period.plannedMs);
            offset += 900000) {
          final end =
              math.min(offset + 900000, math.min(elapsed, period.plannedMs));
          splits.add(Phase(
              '$label · ${offset ~/ 60000}–${(end / 60000).toStringAsFixed(1)} min',
              wall(offset),
              wall(end),
              official: end - offset));
        }
        if (elapsed > period.plannedMs) {
          splits.add(Phase('$label · AT', wall(period.plannedMs), t,
              official: elapsed - period.plannedMs));
        }
      }
      opened = null;
    }
    final detail = report?.activity?.detail;
    final beats = <Beat>[], edges = <Edge>[];
    if (start != null && detail != null) {
      final delta = (detail['origin'] as int) - start;
      for (final p in observedPulse(detail['hr'] as String)) {
        final t = delta + p.ms;
        if (t < 0 || t > span || beats.isNotEmpty && t < beats.last.ms) {
          invalid = true;
          continue;
        }
        beats.add((ms: t, bpm: p.bpm));
      }
      for (final e in movementEdges(detail['motion'] as String)) {
        final a = delta + e.from, b = delta + e.to;
        if (a < 0 || b > span || edges.isNotEmpty && a < edges.last.to) {
          invalid = true;
          continue;
        }
        edges.add((from: a, to: b, cm: e.cm));
      }
    }
    return Session(
        id: id,
        name: name,
        start: start,
        nominalDate: date,
        span: span,
        active: report?.playingMs,
        train: false,
        role: role,
        level: level,
        phases: phases,
        splits: splits,
        stops: stops,
        beats: beats,
        motion: edges,
        aggregate: report?.activity?.total,
        satellites: detail?['minUsed'] == null
            ? null
            : '${detail!["minUsed"]}–${detail["maxUsed"]}',
        legacy: detail == null,
        complete: report != null && !report.interrupted,
        device: detail?['model'] as String? ?? '',
        partial: invalid ||
            report?.activityDamaged == true ||
            detail?['hrPartial'] == true ||
            detail?['motionPartial'] == true);
  }
}
