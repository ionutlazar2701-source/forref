import '../physical/series.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'dart:math' as math;

import 'package:forref_match_core/forref_match_core.dart' as core;

typedef WatchScore = (int, int);

/// A read-only view over the exact steps accepted by RehearsalReturn.
/// No Match Record is created and no legacy score is updated.
class WatchMatchReport {
  WatchMatchReport._(this.events, this.periods, this.score, this.interrupted,
      this.activity, this.activityDamaged, this.version);
  final String version;

  final List<WatchEvent> events;
  final List<WatchPeriod> periods;
  final WatchScore score;
  final bool interrupted;
  final WatchActivity? activity;
  final bool activityDamaged;

  WatchMatchReport withActivity(WatchActivity? data) => WatchMatchReport._(
      events, periods, score, interrupted, data, data == null, version);

  int? get playingMs => interrupted
      ? null
      : periods.fold<int>(0, (total, period) => total + period.elapsedMs!);
  DateTime? get lastAt =>
      events.reversed.map((e) => e.at).whereType<DateTime>().firstOrNull;
  int count(String category, {String? teamId, int? period}) => events
      .where((e) =>
          e.category == category &&
          (teamId == null || e.teamId == teamId) &&
          (period == null || e.period == period))
      .length;

  factory WatchMatchReport.fromVerifiedSteps(
      core.MatchDocumentV1 document, List<String> steps,
      {WatchActivity? activity, bool activityDamaged = false}) {
    final header = core
        .parseAssignmentEnvelopeV2(document.headerCanonical,
            requirePortableCanonical: true)
        .document!;
    final players =
        header.participants ?? const <core.AssignmentParticipantV2>[];
    final events = <WatchEvent>[];
    final periods = <WatchPeriod>[];
    var home = 0, away = 0, elapsed = 0, period = 0, baseMs = 0;
    int? open, held, interval;
    var limit = header.halfDurationMs;
    var interrupted = false;
    var phase = 'PRE';
    for (final raw in steps) {
      final s = jsonDecode(raw) as Map<String, dynamic>;
      final action = s['action'] as String;
      final at = s['at'] as int?;
      final team = s['team'] as String?;
      final discipline = s['discipline'] as Map<String, dynamic>?;
      final subject = discipline?['participantId'];
      String player(int? number, {bool outgoing = true}) {
        if (number == null && (!outgoing || subject == null)) return '';
        final found = players
            .where((p) =>
                p.teamId == team &&
                (outgoing && subject != null
                    ? p.participantId == subject
                    : number != null && p.shirtNumber == number))
            .toList();
        final entry = found.length == 1 ? found.single : null;
        final shirt = number ?? entry?.shirtNumber;
        return [
          if (shirt != null) '#$shirt',
          if (entry?.name != null) entry!.name!
        ].join(' ').trim();
      }

      int? duration;
      final starts = const {
        'KICK_OFF',
        'START_GAME',
        'START_EXTRA_TIME',
        'START_SECOND_HALF'
      }.contains(action);
      final ends = const {
        'END_FIRST_HALF',
        'END_FIRST_HALF_AT_LIMIT',
        'FULL_TIME',
        'FULL_TIME_AT_LIMIT'
      }.contains(action);
      if (starts) {
        if (interval != null) duration = at! - interval;
        interval = null;
        if (period > 0) baseMs += limit;
        period++;
        if (period >= 3) limit = 900000;
        elapsed = 0;
        open = at;
        phase = 'PLAY';
      }
      final inPlay = phase == 'PLAY';
      var time = elapsed + (open == null || at == null ? 0 : at - open);
      if (action.endsWith('_AT_LIMIT')) time = limit + 1800000;
      if (action == 'GOAL') {
        if (team == header.homeTeamId) {
          home++;
        } else {
          away++;
        }
      }
      if (action == 'PAUSE' || action == 'SUSPEND_GAME') {
        elapsed = time;
        open = null;
        if (held != null) duration = at! - held;
        held = at;
      }
      if (action == 'RESUME' || action == 'RESUME_GAME' || ends) {
        if (held != null) duration = at! - held;
        held = null;
        open = ends ? null : at;
      }
      final category = switch (action) {
        'GOAL' => 'goal',
        'SUBSTITUTION' => 'substitution',
        'OBSERVATION' => 'other',
        'DISCIPLINE' =>
          discipline?['sanction'] == 'YELLOW_CARD' ? 'yellow' : 'red',
        _ => 'lifecycle',
      };
      interrupted = action == 'EMERGENCY_FINISH';
      events.add(WatchEvent(
        action: action,
        category: category,
        teamId: team,
        phase: phase,
        period: inPlay ? period : null,
        clockMs: inPlay && at != null ? baseMs + time : null,
        limitMs: baseMs + limit,
        durationMs: duration,
        at: at != null && at <= 8640000000000000
            ? DateTime.fromMillisecondsSinceEpoch(at, isUtc: true)
            : null,
        score: (home, away),
        player: player(s['shirtNumber'] as int?),
        incoming: player(s['incomingNumber'] as int?, outgoing: false),
        teamOfficial: discipline?['kind'] == 'TEAM_OFFICIAL',
        reason: discipline?['code'] as String?,
        observation: s['observation'] as String?,
      ));
      if (ends || (interrupted && inPlay)) {
        periods.add(WatchPeriod(
            period, interrupted ? null : time, limit, (home, away)));
        interval = at;
        phase = action.startsWith('END_FIRST') ? 'BREAK' : 'FT';
      }
    }
    return WatchMatchReport._(
        List.unmodifiable(events),
        List.unmodifiable(periods),
        (home, away),
        interrupted,
        activity,
        activityDamaged,
        sha256
            .convert(utf8.encode(jsonEncode([document.documentHash, steps])))
            .toString());
  }
}

class WatchPeriod {
  const WatchPeriod(this.number, this.elapsedMs, this.plannedMs, this.score);
  final int number, plannedMs;
  final int? elapsedMs;
  final WatchScore score;

  // Same bound as the watch recorder. Longer custom halves have wider bins.
  int get bucketMs => ((plannedMs + 1800000) / (120 * 60000)).ceil() * 60000;
}

class WatchEvent {
  const WatchEvent(
      {required this.action,
      required this.category,
      required this.teamId,
      required this.period,
      required this.phase,
      required this.at,
      required this.clockMs,
      required this.limitMs,
      required this.durationMs,
      required this.score,
      required this.player,
      required this.incoming,
      required this.teamOfficial,
      required this.reason,
      required this.observation});
  final String action, category, phase, player, incoming;
  final String? teamId, reason, observation;
  final int? period, clockMs, durationMs;
  final int limitMs;
  final DateTime? at;
  final WatchScore score;
  final bool teamOfficial;
}

/// Minute buckets contain admitted observations only. An absent sample is
/// never converted to zero. Coordinates are neither transmitted nor stored.
class WatchActivity {
  WatchActivity._(this.minutes, this.detail);
  final Map<String, dynamic>? detail;
  final List<List<int>> minutes;
  late final total = WatchMeasures(minutes);
  WatchMeasures period(int n) =>
      WatchMeasures(minutes.where((row) => row[0] == n));

  static WatchActivity? parse(String raw, List<WatchPeriod> periods) {
    if (raw.length > 240000) return null;
    try {
      final envelope = jsonDecode(raw);
      Map<String, dynamic>? detail;
      if (envelope is Map) {
        final d = envelope['detail'];
        if (d is! Map<String, dynamic> ||
            d['origin'] is! int ||
            !validDevice(d['model']) ||
            d['hrPartial'] is! bool ||
            d['motionPartial'] is! bool ||
            d['hr'] is! String ||
            d['motion'] is! String) {
          return null;
        }
        final low = d['minUsed'], high = d['maxUsed'];
        if ((low != null || high != null) &&
            (low is! int ||
                high is! int ||
                low < 0 ||
                low > high ||
                high > 255)) {
          return null;
        }
        var last = 0;
        for (final beat in observedPulse(d['hr'] as String)) {
          if (beat.ms < last) return null;
          last = beat.ms;
        }
        last = 0;
        for (final e in movementEdges(d['motion'] as String)) {
          if (e.from < last) return null;
          last = e.to;
        }
        detail = d;
      } else if (raw.length > 13000) {
        return null;
      }
      final data = envelope is Map ? envelope['rows'] : envelope;
      if (data is! List || data.isEmpty || data.length > 240) return null;
      final rows = <List<int>>[];
      var last = -1;
      for (final entry in data) {
        if (entry is! List ||
            entry.length != 9 ||
            !entry.every((e) => e is int && e >= 0)) {
          return null;
        }
        final row = List<int>.from(entry);
        final [p, m, n, sum, low, high, cm, ms, peak] = row;
        if (p < 1 || p > periods.length || m >= 120 || p * 120 + m <= last) {
          return null;
        }
        final half = periods[p - 1];
        if (m * half.bucketMs >= half.plannedMs + 1800000 ||
            (half.elapsedMs != null && m * half.bucketMs > half.elapsedMs!) ||
            n > 60000 ||
            (n == 0
                ? low != 0 || high != 0 || sum != 0
                : low < 30 ||
                    high > 230 ||
                    low > high ||
                    sum < low * (n - 1) + high ||
                    sum > high * (n - 1) + low) ||
            ms > half.plannedMs + 1800000 ||
            peak > 1200 ||
            cm > 110000000 ||
            (ms == 0 ? cm + peak != 0 || n == 0 : cm > ms * 1.2 + 60)) {
          return null;
        }
        last = p * 120 + m;
        rows.add(List<int>.unmodifiable(row));
      }
      return WatchActivity._(List.unmodifiable(rows), detail);
    } on FormatException {
      return null;
    }
  }
}

class WatchMeasures {
  WatchMeasures(Iterable<List<int>> rows) {
    for (final r in rows) {
      samples += r[2];
      _sum += r[3];
      if (r[2] > 0) {
        low = math.min(low ?? r[4], r[4]);
        high = math.max(high ?? r[5], r[5]);
      }
      _cm += r[6];
      gpsMs += r[7];
      _peak = math.max(_peak, r[8]);
    }
  }
  int samples = 0, _sum = 0, _cm = 0, gpsMs = 0, _peak = 0;
  int? low, high;
  int? get bpm => samples == 0 ? null : (_sum / samples).round();
  double? get meters => gpsMs == 0 ? null : _cm / 100;
  double? get speed => gpsMs == 0 ? null : _cm * 36 / gpsMs;
  double? get peak => gpsMs == 0 ? null : _peak * 0.036;
}
