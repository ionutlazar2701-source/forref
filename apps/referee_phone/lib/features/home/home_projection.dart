import '../performance/performance_projection.dart';

enum HomeActivityKind {
  matchInProgress,
  scheduledMatch,
  scheduledTraining,
  recordedMatch,
  recordedTraining,
  recordedWarmup,
}

enum HomeActivityScope { match, plan, execution }

enum HomeAction {
  matchStatus,
  match,
  matchSetup,
  prepareMatch,
  reviewTransfer,
  trainingPlan,
  prepareTraining,
  updateTraining,
  result
}

enum HomeGreeting { morning, afternoon, evening }

HomeGreeting homeGreeting(DateTime local) => local.hour < 12
    ? HomeGreeting.morning
    : local.hour < 18
        ? HomeGreeting.afternoon
        : HomeGreeting.evening;

// The product has not approved an elapsed match preparation window.
const Duration? approvedHomeMatchPreparationWindow = null;

/// An activity refers to a canonical destination. Civil dates and observed
/// timestamps have separate meanings and never substitute for one another.
class HomeActivity {
  const HomeActivity(
    this.kind,
    this.id, {
    this.day,
    this.kickoffMinutes,
    this.observedAt,
    required this.action,
  });

  final HomeActivityKind kind;
  final String id;
  final DateTime? day, observedAt;
  final int? kickoffMinutes;
  final HomeAction action;

  bool get isScheduled =>
      kind == HomeActivityKind.scheduledMatch ||
      kind == HomeActivityKind.scheduledTraining;
  bool get isMatch =>
      kind == HomeActivityKind.matchInProgress ||
      kind == HomeActivityKind.scheduledMatch ||
      kind == HomeActivityKind.recordedMatch;
  (HomeActivityScope, String) get identity => (
        isMatch
            ? HomeActivityScope.match
            : isScheduled
                ? HomeActivityScope.plan
                : HomeActivityScope.execution,
        id,
      );
}

class HomeProjection {
  HomeProjection._(
      {required this.primary,
      required this.upcoming,
      required this.recent,
      required this.calendar});
  final HomeActivity? primary;
  final List<HomeActivity> upcoming, recent, calendar;

  factory HomeProjection.build({
    required DateTime now,
    required Iterable<HomeActivity> active,
    required Iterable<HomeActivity> scheduled,
    required Iterable<HomeActivity> recorded,
    Duration? approvedMatchWindow = approvedHomeMatchPreparationWindow,
  }) {
    final today = calendarDay(now);
    final week = PerformanceRange.currentWeek(now);
    final schedule = scheduled
        .where((activity) => activity.day != null)
        .toList()
      ..sort(_bySchedule);
    final upcoming = schedule
        .where((activity) => _stillUpcoming(activity, now, today))
        .toList();
    final knownInProgress = active.toList()..sort(_byLatestEvidence);
    final unique = <(HomeActivityScope, String), HomeActivity>{};
    final ordered = recorded.toList()..sort(_byLatestEvidence);
    for (final item in ordered) {
      final current = unique[item.identity];
      if (current == null ||
          current.kind == HomeActivityKind.recordedTraining &&
              item.kind == HomeActivityKind.recordedWarmup) {
        unique[item.identity] = item;
      }
    }
    final recent = unique.values.toList()..sort(_byLatestEvidence);
    final inWindow = approvedMatchWindow == null
        ? null
        : upcoming.where((activity) {
            // A day-only fixture remains in the list. An elapsed preparation window
            // requires a known kick-off time.
            final minutes = activity.kickoffMinutes;
            if (activity.kind != HomeActivityKind.scheduledMatch ||
                minutes == null) {
              return false;
            }
            final date = activity.day!;
            final kickoff = DateTime(
                date.year, date.month, date.day, minutes ~/ 60, minutes % 60);
            final distance = kickoff.difference(now);
            return !distance.isNegative && distance <= approvedMatchWindow;
          }).firstOrNull;
    final primary = knownInProgress.firstOrNull ??
        inWindow ??
        upcoming
            .where((activity) =>
                activity.kind == HomeActivityKind.scheduledTraining)
            .firstOrNull ??
        recent.firstOrNull;
    final upcomingRows = [
      ...knownInProgress.skip(1),
      ...upcoming.where((item) => item.identity != primary?.identity)
    ];
    return HomeProjection._(
      primary: primary,
      upcoming: upcomingRows,
      recent: recent,
      calendar: [...schedule, ...recent]
          .where((item) => item.day != null && week.includes(item.day!))
          .toList(),
    );
  }
}

bool _stillUpcoming(HomeActivity item, DateTime local, DateTime today) {
  final day = calendarDay(item.day!);
  if (day.isBefore(today)) return false;
  final kickoff = item.kickoffMinutes;
  return day != today ||
      kickoff == null ||
      kickoff >= local.hour * 60 + local.minute;
}

int _bySchedule(HomeActivity a, HomeActivity b) {
  final date = calendarDay(a.day!).compareTo(calendarDay(b.day!));
  if (date != 0) return date;
  final time = (a.kickoffMinutes ?? 1440).compareTo(b.kickoffMinutes ?? 1440);
  return time == 0 ? _stableOrder(a, b) : time;
}

int _byLatestEvidence(HomeActivity a, HomeActivity b) {
  final aDate = a.observedAt;
  final bDate = b.observedAt;
  if (aDate != null && bDate != null) {
    final order = bDate.compareTo(aDate);
    if (order != 0) return order;
  } else if (aDate != null || bDate != null) {
    return aDate == null ? 1 : -1;
  }
  return _stableOrder(a, b);
}

int _stableOrder(HomeActivity a, HomeActivity b) {
  final kind = a.kind.index.compareTo(b.kind.index);
  return kind == 0 ? a.id.compareTo(b.id) : kind;
}
