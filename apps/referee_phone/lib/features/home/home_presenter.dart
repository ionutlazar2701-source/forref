import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../account/account_store.dart';
import '../../infrastructure/match_preparation/match_preparation.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/match_labels.dart';
import '../../training/training_review.dart';
import '../../training/training_session.dart';
import '../matches/match_review.dart';
import '../performance/performance_projection.dart';
import 'home_dashboard.dart';
import 'home_source.dart';

HomeCounts historyCounts(PerformanceSnapshot source) => (
      matches: source.matchesPartiallyRead ? null : source.matches?.length,
      training: source.independent()?.length,
    );

HomeWeek homeWeek(AppLocalizations l, PerformanceSnapshot source, DateTime now,
    MeasurementUnits units) {
  final week = PerformanceRange.currentWeek(now);
  final history = historyCounts(source);
  final empty = history.matches == 0 && history.training == 0;
  final matches = source.officiated(week);
  final training = source.independent(week);
  final counts = (
    matches: empty ||
            matches == null ||
            matches.isEmpty && source.matchesPartiallyRead
        ? null
        : matches.length,
    training: empty ? null : training?.length
  );
  final rows = distanceRows(source, week, DistanceSource.all);
  // Use only eligible measurements. In particular a track with holes must
  // never manufacture a zero or be counted as complete coverage.
  final measured = rows.where((r) => !r.partial && r.meters != null);
  final total = measuredDistance(measured);
  final days = List<num?>.filled(7, null);
  for (final row in measured) {
    final day = row.date.weekday - 1;
    days[day] = (days[day] ?? 0) + row.meters!;
  }
  final incomplete =
      matches == null || training == null || source.matchesPartiallyRead;
  final caption = empty
      ? l.dashNone
      : incomplete
          ? l.dashUnavailable
          : rows.isEmpty
              ? l.dashZero
              : total == null
                  ? l.dashNoDistance
                  : measured.length < rows.length
                      ? l.dashPartial(measured.length, rows.length)
                      : l.dashMeasured;
  final amount = total == null ? null : displayedDistance(total, units);
  return HomeWeek(counts, caption,
      unit: units == MeasurementUnits.metric ? 'km' : 'mi',
      distance: amount == null
          ? null
          : amount == 0
              ? '0'
              : amount.toStringAsFixed(amount < 0.05 ? 4 : 1),
      days: total != null || (!incomplete && rows.isEmpty) ? days : null);
}

String homeDate(AppLocalizations l, DateTime? day) => day == null
    ? '—'
    : DateFormat('d MMM', l.localeName)
        .format(day)
        .replaceAll('.', '')
        .toUpperCase();

HomeTeam homeTeam(AppLocalizations l, String? name, TeamKit? kit) {
  final colors = <Color>[];
  for (final color in [kit?.primary, kit?.secondary]) {
    if (color == null || color.length != 6) continue;
    final rgb = int.tryParse(color, radix: 16);
    if (rgb != null) colors.add(Color(0xff000000 | rgb));
  }
  final label = name?.trim() ?? '';
  final code = kit?.abbreviation?.trim() ?? '';
  return (
    name: label.isEmpty ? l.dashMissingTeam : label,
    code: code.isEmpty ? '—' : code,
    colors: colors
  );
}

FixturePanel fixturePanel(AppLocalizations l, MatchReview review,
    {String? date,
    bool draft = false,
    bool past = false,
    String? phase,
    String? updated,
    bool disconnected = false}) {
  final prep = review.preparation;
  final home = homeTeam(l, review.match.teams.home.name, prep?.homeKit);
  final away = homeTeam(l, review.match.teams.away.name, prep?.awayKit);
  if (phase != null) {
    final finished = phase == 'FINISH';
    final state = switch (phase) {
      'FINISH' => l.dashFinished,
      'FULL_TIME' => l.watchEndRegulation,
      'HALF_TIME' => l.statusHalfTime,
      'FIRST_HALF_PAUSED' || 'SECOND_HALF_PAUSED' => l.watchPaused,
      'FIRST_HALF_SUSPENDED' || 'SECOND_HALF_SUSPENDED' => l.matchSuspended,
      _ => disconnected ? l.dashStale : l.dashRunning
    };
    return FixturePanel(
        l.dashSnapshot,
        null,
        finished ? l.dashSyncMatch : l.homeMatchStatus,
        home,
        away,
        state,
        l.dashUpdated(updated ?? '—'),
        note: finished
            ? l.dashImportMatch
            : disconnected
                ? l.dashDisconnected
                : l.dashNotLive);
  }
  final role = switch (prep?.role) {
    null => l.dashMissingRole,
    RefereeRole.referee => l.perfMainRole,
    final role => refereeRoleLabel(role, l)
  };
  final stored = review.transfer == MatchTransferStatus.stored;
  final view =
      past || stored || review.transfer == MatchTransferStatus.legacyReceipt;
  return FixturePanel(
      draft
          ? l.dashMatchDraft
          : past
              ? l.dashPast
              : l.dashNextMatch,
      draft ? l.dashNoDate : date,
      draft
          ? l.dashContinue
          : view
              ? l.homeViewMatch
              : l.dashPrepare,
      home,
      away,
      role,
      draft
          ? l.dashDraft
          : past
              ? l.dashUnknown
              : stored
                  ? l.dashStored
                  : l.dashScheduled);
}

PlanPanel planPanel(AppLocalizations l, Map<String, Object?> plan,
    {bool draft = false, bool stored = false}) {
  final name = (plan['name'] as String?)?.trim() ?? '';
  final blocks = plan['blocks'] as List? ?? const [];
  final duration = blocks.isEmpty ? null : knownTrainingDuration(blocks);
  final stages = <HomeStage>[];
  void collect(List steps) {
    for (final step in steps) {
      if (step['role'] == 'repeat') {
        for (int i = 0; i < step['repetitions']; i++) {
          collect(step['blocks'] as List);
        }
      } else if (step['durationMs'] case final int ms when ms > 0) {
        stages.add((role: step['role'] as String, milliseconds: ms));
      }
    }
  }

  if (duration != null) collect(blocks);
  return PlanPanel(
      draft
          ? l.dashTrainingDraft
          : stored
              ? l.dashTrainingStored
              : l.dashNextTraining,
      name.isEmpty ? l.dashNewPlan : name,
      draft ? l.dashEdit : l.dashOpenTraining,
      duration == null ? null : formatTrainingClock(duration),
      stages,
      draft ? l.dashSteps(blocks.length) : l.dashMissingPlan);
}

/// Inventory is an observation scoped to the current association. A receipt
/// from another revision, or one already imported, cannot reopen a match.
typedef HomeObservation = ({String phase, DateTime received});
Map<String, HomeObservation> watchObservations(
    HomeData data, Map<String, dynamic>? inventory) {
  if (inventory == null) return {};
  final time = inventory['received'];
  if (time is! int || time.abs() > 8640000000000000) return {};
  // FWatch omits status after FINISH. A pending journal in the optional
  // transfer summary concerns a sealed match. FULL_TIME alone does not.
  final pending = <String>{
    for (final transfer
        in inventory['summary']?['transfers'] as List? ?? const [])
      if (transfer['journal'] == 'pending') transfer['id'] as String,
  };
  final result = <String, HomeObservation>{};
  for (final row in inventory['matches'] as List) {
    final id = row['id'] as String;
    final review = data.matches[id];
    final status = row['status'];
    if (review == null ||
        status == null && !pending.contains(id) ||
        review.isRecorded ||
        review.usesWatch ||
        review.uncertainHistory ||
        review.recordConflict ||
        !data.documents.containsKey(id) ||
        data.documents[id] != row['hash']) {
      continue;
    }
    result[id] = (
      phase: status == null ? 'FINISH' : status['phase'] as String,
      received: DateTime.fromMillisecondsSinceEpoch(time)
    );
  }
  return result;
}

/// A historical inventory must never be shown as a new successful transfer.
/// Accept only a subsequent sequence within the same paired session.
class HomeSyncFeedback {
  String? _peer;
  int _seq = 0;
  bool? result;

  void observe(String? peer, Map<String, dynamic>? snapshot,
      {bool baseline = false}) {
    final seq = snapshot?['seq'] as int? ?? 0;
    if (baseline || peer == null || peer != _peer) {
      _peer = peer;
      _seq = seq;
      result = null;
    } else if (seq > _seq) {
      _seq = seq;
      result = snapshot?['complete'] as bool?;
    }
  }
}
