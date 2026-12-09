import 'package:forref_match_core/forref_match_core.dart' as core;
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:match_core/match_core.dart';

import '../../app_scope.dart';
import '../../infrastructure/database/local_match_database.dart';
import '../../infrastructure/match_preparation/match_preparation.dart';
import '../../training/training_review.dart';
import '../../training/training_store.dart';
import '../matches/match_review.dart';
import 'performance_match_events.dart';
import 'performance_projection.dart';

class PerformanceSource {
  const PerformanceSource(this.scope);
  final AppScope scope;

  ({
    List<SavedTraining>? catalog,
    List<TrainingEvidence>? records,
    List<WarmupAssignment>? assignments,
    Map<String, String>? links,
  }) readTrainingActivity() {
    final root = scope.storageRoot;
    final store =
        scope.sync.trainingStore ?? (root == null ? null : TrainingStore(root));
    final catalog = _read(() => store?.readCatalog());
    final plans = {for (final plan in catalog ?? []) plan.id: plan};
    final executions = _read(() => store?.readExecutions());
    final training = executions?.map((row) {
      final recording = TrainingRecording(row);
      return TrainingEvidence(
          recording, plans[recording.planId]?.categoryFor(row['planHash']));
    }).toList();
    final assignments = _read(() => store?.readWarmups());
    final links = _read(() {
      if (assignments == null) return null;
      final records = {
        for (final row in executions ?? []) row['executionId']: row
      };
      final linked = <String, String>{};
      for (final assignment in assignments) {
        final id = assignment.executionId;
        if (id == null) continue;
        final row = records[id];
        if (row != null &&
            (row['planId'] != assignment.planId ||
                row['planHash'] != assignment.planHash)) {
          throw const FormatException(
              'Warm-up execution does not match the pinned plan');
        }
        linked[assignment.matchId] = id;
      }
      return linked;
    });
    return (
      catalog: catalog,
      records: training,
      assignments: assignments,
      links: links
    );
  }

  Future<PerformanceSnapshot> load() async {
    final training = readTrainingActivity();
    List<MatchEvidence>? matches;
    var partiallyRead = false;
    try {
      final fixtures = await scope.database.listNewestFirst();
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
    return PerformanceSnapshot(
      training: training.records,
      warmups: training.links,
      matches: matches,
      matchesPartiallyRead: partiallyRead,
      categoriesReadable: training.catalog != null,
    );
  }

  Future<MatchEvidence?> _match(Match fixture) async {
    final preparation = await scope.database.readPreparation(fixture.matchId);
    final document =
        await scope.database.hasMatchDocumentScope(fixture.matchId);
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
      Map<EventCategory, EventEvidence> events = const {},
    }) =>
        MatchEvidence(
          id: fixture.matchId,
          date: date,
          role: role,
          competition: competition == '' ? null : competition,
          official: official,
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
