import '../../app_scope.dart';
import '../../infrastructure/match_preparation/match_preparation.dart';
import '../../training/training_store.dart';
import '../../officiate/watch_match_report.dart' show WatchMatchReport;
import '../../training/training_library.dart';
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
    required this.draft,
    required this.documents,
    required this.historyUnavailable,
    required this.planningUnavailable,
    required this.matchReadFailed,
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
  final bool historyUnavailable, planningUnavailable, matchReadFailed;
  final Map<String, String> documents;
  final TrainingJson? draft;

  bool get emptyReadFailure =>
      performance.matches == null &&
      performance.training == null &&
      planningUnavailable &&
      plans.isEmpty &&
      draft == null;
}

class HomeSource {
  const HomeSource(this.scope);
  final AppScope scope;

  Future<HomeData> load({HomeData? previous}) async {
    final documents = <String, String>{};
    final week = PerformanceRange.currentWeek(DateTime.now());
    TrainingJson? draft;
    var draftsUnavailable = false;
    try {
      final store = scope.trainingStore;
      if (store != null) {
        draft = TrainingLibrary.forStore(store).drafts.lastOrNull;
      }
    } catch (_) {
      draftsUnavailable = true;
    }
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
          final document = entry.issuance?.document;
          if (document != null) documents[id] = document.documentHash;
          if (review.hasRecordedParticipation) {
            // List summaries omit the sensor attachment. Only this week's
            // verified watch matches need it for the Home distance series.
            WatchMatchReport? watch;
            if (review.usesWatch && day != null && week.includes(day)) {
              try {
                watch = scope.sync.watchReport(entry);
              } catch (_) {
                // Optional sensor evidence cannot suppress the verified score.
              }
            }
            matchRecords.add(MatchEvidence(
              playingMs: watch?.playingMs,
              activity: watch?.activity?.total,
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
          if (!review.isRecorded &&
              !review.usesWatch &&
              !review.uncertainHistory) {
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

    // A failed read is not an authoritative empty result. Never merge
    // removed rows back into a successfully read list.
    if (matchReadFailed && previous != null) {
      documents.addAll(previous.documents);
      reviews.addAll(previous.matches);
      active.addAll(previous.active);
      scheduled.addAll(previous.scheduled.where((e) => e.isMatch));
      recorded.addAll(previous.recorded.where((e) => e.isMatch));
      issues.addAll(previous.issues.where((e) => e.activity.isMatch));
    }
    final training = await activity;
    final catalog = training.catalog ?? previous?.plans.values;
    final history = training.records ?? previous?.performance.training;
    final links = training.links ?? previous?.performance.warmups;
    final plans = <String, SavedTraining>{
      for (final plan in catalog ?? <SavedTraining>[]) plan.id: plan
    };
    final recordings = <String, TrainingEvidence>{
      for (final evidence in history ?? <TrainingEvidence>[])
        evidence.recording.id: evidence,
    };
    final linked = {
      for (final entry in links?.entries ?? <MapEntry<String, String>>[])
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
      draft: draft,
      documents: documents,
      planningUnavailable:
          matchReadFailed || training.catalog == null || draftsUnavailable,
      historyUnavailable:
          matchReadFailed || training.records == null || training.links == null,
      matchReadFailed: matchReadFailed,
      plans: plans,
      recordings: recordings,
      assignments: {
        for (final assignment in training.assignments ?? [])
          assignment.matchId: assignment
      },
      warmupMatches: linked,
      transferStates: transferStates,
      performance: PerformanceSnapshot(
        training: history,
        warmups: links,
        matches: matchReadFailed ? previous?.performance.matches : matchRecords,
        matchesPartiallyRead: matchReadFailed
            ? previous?.performance.matchesPartiallyRead ?? false
            : matchPartial,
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
