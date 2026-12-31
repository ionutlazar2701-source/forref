import 'package:forref_match_core/forref_match_core.dart' as core;
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:match_core/match_core.dart';

import '../../app_scope.dart';
import '../../officiate/watch_match_report.dart';
import '../../infrastructure/database/local_match_database.dart';
import '../../infrastructure/match_preparation/match_preparation.dart';
import '../../training/training_library.dart';
import '../../training/training_store.dart';
import '../matches/match_review.dart';
import 'performance_match_events.dart';
import 'performance_projection.dart';

class PerformanceSource {
  const PerformanceSource(this.scope);
  final AppScope scope;

  Future<
      ({
        List<SavedTraining>? catalog,
        List<TrainingEvidence>? records,
        List<WarmupAssignment>? assignments,
        Map<String, String>? links,
      })> readTrainingActivity() async {
    final store = scope.trainingStore;
    final library = store == null ? null : TrainingLibrary.forStore(store);
    final pending = library?.prepareHistory();
    if (pending != null) await pending;
    final catalog = _read(() => library?.catalog);
    final plans = _read(() => library?.plans);
    final recordings = _read(() => library?.recordings);
    final training = recordings
        ?.map((recording) => TrainingEvidence(
            recording,
            plans?[recording.planId]
                ?.categoryFor(recording.execution['planHash'])))
        .toList();
    final assignments = _read(() => library?.assignments);
    final links = _read(() => library?.links);
    return (
      catalog: catalog,
      records: training,
      assignments: assignments,
      links: links
    );
  }

  Future<PerformanceSnapshot> load() async {
    final activity = readTrainingActivity();
    List<MatchEvidence>? matches;
    var partiallyRead = false;
    try {
      final fixtures = await scope.database.listForReview();
      matches = [];
      for (final match in fixtures) {
        try {
          final result = await _match(match);
          if (result != null) {
            matches.add(result);
            if (result.date == null || result.conflicted) partiallyRead = true;
          }
        } on Exception {
          partiallyRead = true;
        } on StateError {
          partiallyRead = true;
        }
      }
    } on Exception {
      matches = null;
    } on StateError {
      matches = null;
    }
    final training = await activity;
    return PerformanceSnapshot(
      training: training.records,
      warmups: training.links,
      matches: matches,
      matchesPartiallyRead: partiallyRead,
      categoriesReadable: training.catalog != null,
    );
  }

  Future<MatchEvidence?> _match(MatchListEntry entry) async {
    final fixture = entry.match;
    final preparation = entry.preparation;
    final document = entry.hasDocumentScope;
    final legacyPlayed = hasMatchParticipation(fixture,
        hasDocumentScope: document,
        committedStart: false,
        hasOfficialHistory: false);
    final role = switch (preparation?.role) {
      RefereeRole.referee => PerformanceRole.referee,
      RefereeRole.assistant1 ||
      RefereeRole.assistant2 =>
        PerformanceRole.assistant,
      RefereeRole.fourthOfficial => PerformanceRole.other,
      null => PerformanceRole.unknown,
    };
    final date = DateTime.tryParse(fixture.date);
    final competition = fixture.competition?.trim();
    MatchEvidence describe({
      required bool official,
      required bool completed,
      bool conflicted = false,
      WatchMatchReport? watch,
      Map<EventCategory, EventEvidence> events = const {},
    }) =>
        MatchEvidence(
          id: fixture.matchId,
          date: date,
          role: role,
          competition: competition == '' ? null : competition,
          official: official,
          fromWatch: watch != null,
          report: watch,
          playingMs: watch?.playingMs,
          activity: watch?.activity?.total,
          completed: completed,
          conflicted: conflicted,
          events: events,
          homeName: fixture.teams.home.name,
          awayName: fixture.teams.away.name,
        );

    try {
      final history = await MatchReview.readHistory(scope, fixture);
      if (history != null && history.records.isNotEmpty) {
        final state = history.projection;
        final projected = core.TemporalMatchProjection.derive(
          projection: state,
          records: history.records,
        );
        final started = history.records.any((record) =>
            core.isTemporalTransition(
                record, core.V1SemanticTypeCode.matchStarted));
        if (started) {
          return describe(
            official: true,
            completed: projected.matchNormallyEnded,
            conflicted: state.trustFor(core.ProjectionFacet.authority) ==
                    core.ProjectionTrust.conflicted ||
                state.trustFor(core.ProjectionFacet.temporal) ==
                    core.ProjectionTrust.conflicted,
            events: projectEventEvidence(history.records, state,
                ended: projected.matchNormallyEnded),
          );
        }
        throw StateError('Committed history does not establish a match start');
      }
    } on CommittedRecordQuarantineException {
      throw StateError(
          'Quarantined history cannot establish match participation');
    }
    final watch = scope.sync.watchReport(entry);
    if (watch != null) {
      return describe(
        official: false,
        completed: !watch.interrupted,
        watch: watch,
        events: {
          for (final category in EventCategory.values)
            category: (
              known: Measurement.included(watch.count(category.name)),
              verified: const Measurement.unavailable(),
            ),
        },
      );
    }
    if (document && scope.matchApplication == null) {
      throw StateError('Match Memory consultation unavailable');
    }
    return legacyPlayed
        ? describe(
            official: false, completed: fixture.status == MatchStatus.completed)
        : null;
  }
}

T? _read<T>(T? Function() fn) {
  try {
    return fn();
  } on Exception {
    return null;
  } on StateError {
    return null;
  }
}
