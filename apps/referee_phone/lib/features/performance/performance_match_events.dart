import 'package:forref_match_core/forref_match_core.dart' as core;

import 'performance_projection.dart';

const _pending =
    (known: Measurement.pending(), verified: Measurement.pending());
const _conflict =
    (known: Measurement.conflict(), verified: Measurement.conflict());

/// The same effective sporting records used by Match Core supply known
/// counts. At present, only the goal proof supplies a verified total.
Map<EventCategory, EventEvidence> projectEventEvidence(
  List<core.MatchRecord> records,
  core.MatchProjectionState state, {
  required bool ended,
  core.MatchTeamId? team,
  String? Function(core.DisciplinarySubjectRef)? teamOfSubject,
}) {
  final authority = state.trustFor(core.ProjectionFacet.authority);
  if (authority == core.ProjectionTrust.conflicted) {
    return {for (final category in EventCategory.values) category: _conflict};
  }
  if (authority != core.ProjectionTrust.trusted) {
    return {for (final category in EventCategory.values) category: _pending};
  }

  bool includesTeam(core.MatchTeamId id) => team == null || team == id;
  bool includesSubject(core.DisciplinarySubjectRef subject) =>
      team == null || teamOfSubject?.call(subject) == team.value;

  final byId = {for (final record in records) record.recordId: record};
  final score = state.scoreProjection;
  final goal = switch (core.resolveEffectiveGoals(recordsById: byId)) {
    core.EffectiveGoalConflicted() => _conflict,
    core.EffectiveGoalUnavailable() => _pending,
    core.EffectiveGoalSet(:final goals) => _goalEvidence(
        goals.where((goal) => includesTeam(goal.scoringTeamId)).length, score,
        ended: ended, team: team),
  };
  return {
    EventCategory.goal: goal,
    EventCategory.yellow: switch (
        core.resolveEffectiveYellows(recordsById: byId)) {
      core.EffectiveYellowConflicted() => _conflict,
      core.EffectiveYellowUnavailable() => _pending,
      core.EffectiveYellowSet(:final yellows) => _known(yellows
          .where((yellow) => yellow.standing && includesSubject(yellow.subject))
          .length),
    },
    EventCategory.red: switch (
        core.resolveEffectiveSendOffs(recordsById: byId)) {
      core.EffectiveSendOffConflicted() => _conflict,
      core.EffectiveSendOffUnavailable() => _pending,
      core.EffectiveSendOffSet(:final sendOffs) =>
        _countSendOffs(sendOffs, includesSubject),
    },
    EventCategory.substitution: switch (
        core.resolveEffectiveSubstitutions(recordsById: byId)) {
      core.EffectiveSubstitutionConflicted() => _conflict,
      core.EffectiveSubstitutionUnavailable() => _pending,
      core.EffectiveSubstitutionSet(:final substitutions) =>
        _known(substitutions
            .where(
                (event) => event.legallyEffective && includesTeam(event.teamId))
            .length),
    },
  };
}

EventEvidence _goalEvidence(int count, core.ScoreProjection score,
    {required bool ended, core.MatchTeamId? team}) {
  if (score is core.ScoreConflicted) return _conflict;
  if (!ended || score is! core.KnownScore) return _known(count);
  final verified = team == null
      ? score.goalsByTeam.values.fold<int>(0, (a, b) => a + b)
      : score.goalsByTeam[team];
  if (verified == null) return _pending;
  return verified != count
      ? _conflict
      : (
          known: Measurement.included(count),
          verified: Measurement.included(verified),
        );
}

EventEvidence _countSendOffs(List<core.EffectiveSendOff> sendOffs,
    bool Function(core.DisciplinarySubjectRef) includesSubject) {
  final effective = sendOffs.where((event) => event.legallyEffective);
  if (effective.any((event) =>
      event.dependencyStatus == core.SendOffDependencyStatus.conflicted)) {
    return _conflict;
  }
  if (effective.any((event) =>
      event.dependencyStatus != core.SendOffDependencyStatus.ready)) {
    return _pending;
  }
  return _known(
      effective.where((event) => includesSubject(event.subject)).length);
}

EventEvidence _known(int count) => count == 0
    ? _pending
    : (
        known: Measurement.included(count),
        verified: const Measurement.pending(),
      );
