import '../../app_scope.dart';
import '../../infrastructure/match_preparation/match_preparation.dart';
import '../../training/training_store.dart';
import '../matches/match_review.dart';
import '../performance/performance_projection.dart';
import '../performance/performance_source.dart';
import 'home_projection.dart';

enum HomeIssueKind {
  transferPending,
  transferUncertain,
  updatedTraining,
  recordConflict
}

class HomeIssue {
  const HomeIssue(this.kind, {required this.activity});
  final HomeIssueKind kind;
  final HomeActivity activity;
}

class HomeData {
  HomeData({
    required this.matches,
    required this.plans,
    required this.recordings,
    required this.assignments,
    required this.warmupMatches,
    required this.performance,
    required this.transferStates,
    required this.active,
    required this.scheduled,
    required this.recorded,
    required this.issues,
    required this.incomplete,
  });

  final Map<String, MatchReview> matches;
  final Map<String, SavedTraining> plans;
  final Map<String, TrainingEvidence> recordings;
  final Map<String, WarmupAssignment> assignments;
  final Map<String, String> warmupMatches;
  final PerformanceSnapshot performance;
  final Map<String, String?> transferStates;
  final List<HomeActivity> active, scheduled, recorded;
  final List<HomeIssue> issues;
  final bool incomplete;
}

class HomeSource {
  const HomeSource(this.scope);
  final AppScope scope;

  Future<HomeData> load() async {
    final activity = PerformanceSource(scope).readTrainingActivity();
    final reviews = <String, MatchReview>{};
    final matchRecords = <MatchEvidence>[];
    final issues = <HomeIssue>[];
    final active = <HomeActivity>[];
    final scheduled = <HomeActivity>[];
    final recorded = <HomeActivity>[];
    var matchReadFailed = false;
    var matchPartial = false;

    try {
      final list = await scope.database.listForReview();
      for (final entry in list) {
        final match = entry.match;
        try {
          final review = await MatchReview.load(scope, match, entry: entry);
          reviews[match.matchId] = review;
          final id = match.matchId;
          final day = _day(match.date);
          if (review.hasRecordedParticipation) {
            matchRecords.add(MatchEvidence(
              id: id,
              date: day,
              role: _role(review.preparation?.role),
              competition: match.competition,
              official: review.officialHistory,
              fromWatch: review.usesWatch,
              completed: review.usesWatch
                  ? !review.watch!.interrupted
                  : review.temporal.matchNormallyEnded,
              conflicted: review.recordConflict,
            ));
            recorded.add(HomeActivity(HomeActivityKind.recordedMatch, id,
                day: day,
                observedAt: review.latestRecordedAt,
                action: HomeAction.result));
            if (day == null) matchPartial = true;
          }
          if (review.temporal.matchStarted &&
              !review.temporal.matchNormallyEnded &&
              !review.abandoned) {
            active.add(HomeActivity(HomeActivityKind.matchInProgress, id,
                day: day,
                observedAt: review.latestRecordedAt,
                action: HomeAction.matchStatus));
          }
          if (review.recordConflict) {
            issues.add(HomeIssue(HomeIssueKind.recordConflict,
                activity: HomeActivity(HomeActivityKind.recordedMatch, id,
                    action: HomeAction.match)));
            matchPartial = true;
          } else if (review.uncertainHistory) {
            matchPartial = true;
          }
          if (!review.isRecorded && !review.uncertainHistory) {
            final action = switch (review.transfer) {
              MatchTransferStatus.offered ||
              MatchTransferStatus.issued ||
              MatchTransferStatus.uncertain =>
                HomeAction.reviewTransfer,
              MatchTransferStatus.stored ||
              MatchTransferStatus.legacyReceipt =>
                HomeAction.match,
              MatchTransferStatus.unconfirmed => review.prepared
                  ? HomeAction.prepareMatch
                  : HomeAction.matchSetup,
            };
            final activity = HomeActivity(HomeActivityKind.scheduledMatch, id,
                day: day,
                kickoffMinutes: review.preparation?.kickoffMinutes,
                action: action);
            // Creating a draft seeds a date. Only saved preparation attests
            // that the referee picked a schedule for this fixture.
            if (review.prepared && day != null) scheduled.add(activity);
            if (review.transfer == MatchTransferStatus.offered ||
                review.transfer == MatchTransferStatus.uncertain) {
              issues.add(HomeIssue(
                  review.transfer == MatchTransferStatus.offered
                      ? HomeIssueKind.transferPending
                      : HomeIssueKind.transferUncertain,
                  activity: activity));
            }
          }
        } on Exception {
          matchPartial = true;
        } on StateError {
          matchPartial = true;
        }
      }
    } on Exception {
      matchReadFailed = true;
    } on StateError {
      matchReadFailed = true;
    }

    final training = await activity;
    final plans = <String, SavedTraining>{
      for (final plan in training.catalog ?? []) plan.id: plan
    };
    final recordings = <String, TrainingEvidence>{
      for (final evidence in training.records ?? [])
        evidence.recording.id: evidence,
    };
    final linked = {
      for (final entry
          in training.links?.entries ?? <MapEntry<String, String>>[])
        entry.value: entry.key
    };
    final target = scope.sync.trainingWatchTarget;
    final transferStates = <String, String?>{};
    var trainingTransferUnreadable = false;
    for (final plan in plans.values) {
      if (plan.archived) continue;
      String? state;
      if (target != null) {
        try {
          state = plan.preparationState(target);
        } on Exception {
          trainingTransferUnreadable = true;
        } on StateError {
          trainingTransferUnreadable = true;
        }
      }
      transferStates[plan.id] = state;
      final date = _day(plan.scheduledDay);
      final activity = HomeActivity(HomeActivityKind.scheduledTraining, plan.id,
          day: date,
          action: switch (state) {
            'stored' => HomeAction.trainingPlan,
            'offered' => HomeAction.reviewTransfer,
            'outdated' => HomeAction.updateTraining,
            _ => HomeAction.prepareTraining,
          });
      if (date != null) scheduled.add(activity);
      if (state == 'offered' || state == 'outdated') {
        issues.add(HomeIssue(
            state == 'offered'
                ? HomeIssueKind.transferPending
                : HomeIssueKind.updatedTraining,
            activity: activity));
      }
    }
    for (final record in recordings.values) {
      final execution = record.recording;
      recorded.add(HomeActivity(
          linked.containsKey(execution.id)
              ? HomeActivityKind.recordedWarmup
              : HomeActivityKind.recordedTraining,
          execution.id,
          day: execution.date,
          observedAt: execution.date,
          action: HomeAction.result));
    }

    final incomplete = matchReadFailed ||
        matchPartial ||
        training.records == null ||
        training.catalog == null ||
        training.links == null ||
        trainingTransferUnreadable;
    return HomeData(
      matches: reviews,
      plans: plans,
      recordings: recordings,
      assignments: {
        for (final assignment in training.assignments ?? [])
          assignment.matchId: assignment
      },
      warmupMatches: linked,
      transferStates: transferStates,
      performance: PerformanceSnapshot(
        training: training.records,
        warmups: training.links,
        matches: matchReadFailed ? null : matchRecords,
        matchesPartiallyRead: matchPartial,
      ),
      active: active,
      scheduled: scheduled,
      recorded: recorded,
      issues: issues,
      incomplete: incomplete,
    );
  }
}

DateTime? _day(String? date) {
  if (date == null) return null;
  final parsed = DateTime.tryParse(date);
  return parsed == null ? null : calendarDay(parsed);
}

PerformanceRole _role(RefereeRole? role) => switch (role) {
      RefereeRole.referee => PerformanceRole.referee,
      RefereeRole.assistant1 ||
      RefereeRole.assistant2 =>
        PerformanceRole.assistant,
      RefereeRole.fourthOfficial => PerformanceRole.other,
      null => PerformanceRole.unknown,
    };
