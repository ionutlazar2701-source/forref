import 'package:referee_phone/features/home/home_projection.dart';
import 'package:referee_phone/features/performance/performance_projection.dart';
import 'package:test/test.dart';

final now = DateTime(2026, 12, 9, 15, 30);

HomeActivity scheduled(HomeActivityKind kind, String id,
        {DateTime? date, int? time}) =>
    HomeActivity(kind, id,
        day: date, kickoffMinutes: time, action: HomeAction.match);
HomeActivity recorded(
        HomeActivityKind kind, String id, DateTime? observation) =>
    HomeActivity(kind, id,
        day: observation, observedAt: observation, action: HomeAction.result);
HomeProjection project({
  Iterable<HomeActivity> active = const [],
  Iterable<HomeActivity> scheduled = const [],
  Iterable<HomeActivity> recorded = const [],
  Duration? window,
}) =>
    HomeProjection.build(
        now: now,
        active: active,
        scheduled: scheduled,
        recorded: recorded,
        approvedMatchWindow: window);

void main() {
  test('A · new installation has neutral empty facts and greets in local time',
      () {
    final projection = project();
    expect(projection.primary, isNull);
    expect(projection.upcoming, isEmpty);
    expect(projection.recent, isEmpty);
    expect(projection.calendar, isEmpty);
    expect(homeGreeting(DateTime(2026, 12, 9, 11, 59)), HomeGreeting.morning);
    expect(homeGreeting(DateTime(2026, 12, 9, 12)), HomeGreeting.afternoon);
    expect(homeGreeting(DateTime(2026, 12, 9, 18)), HomeGreeting.evening);
  });

  test('B · only an approved window can promote an upcoming match', () {
    final match = scheduled(HomeActivityKind.scheduledMatch, 'match-a',
        date: DateTime(2026, 12, 10), time: 600);
    final training = scheduled(HomeActivityKind.scheduledTraining, 'plan-a',
        date: DateTime(2026, 12, 9));
    final gated = project(scheduled: [match, training]);
    expect(gated.primary, training);
    expect(gated.upcoming, [match]);
    final approved =
        project(scheduled: [match, training], window: const Duration(days: 1));
    expect(approved.primary, match);
    expect(approved.upcoming, [training]);
    expect(
        project(scheduled: [match], window: const Duration(hours: 2)).primary,
        isNull);
  });

  test('calendar day without kick-off is visible without inventing an instant',
      () {
    final match = scheduled(HomeActivityKind.scheduledMatch, 'match-a',
        date: DateTime(2026, 12, 9));
    final passed = scheduled(HomeActivityKind.scheduledMatch, 'match-b',
        date: DateTime(2026, 12, 9), time: 700);
    final projected =
        project(scheduled: [match, passed], window: const Duration(days: 2));
    expect(projected.primary, isNull);
    expect(projected.upcoming, [match]);
    expect(projected.calendar, [passed, match]);
  });

  test('D · unfinished Watch evidence wins even when the last record is old',
      () {
    final a = recorded(HomeActivityKind.matchInProgress, 'match-a',
        DateTime.utc(2026, 12, 8, 20));
    final b = recorded(HomeActivityKind.matchInProgress, 'match-b',
        DateTime.utc(2026, 12, 8, 21));
    final training = scheduled(HomeActivityKind.scheduledTraining, 'plan-a',
        date: DateTime(2026, 12, 9));
    final result =
        recorded(HomeActivityKind.recordedTraining, 'execution-a', now);
    final projected =
        project(active: [a, b], scheduled: [training], recorded: [result]);
    expect(projected.primary, b);
    expect(projected.upcoming, [a, training]);
    expect(projected.recent, [result]);
  });

  test(
      'E · reusable plans without a date and past schedules cannot become primary',
      () {
    final unscheduled =
        scheduled(HomeActivityKind.scheduledTraining, 'reusable');
    final past = scheduled(HomeActivityKind.scheduledTraining, 'past',
        date: DateTime(2026, 12, 8));
    final plan = scheduled(HomeActivityKind.scheduledTraining, 'a',
        date: DateTime(2026, 12, 9));
    final tied = scheduled(HomeActivityKind.scheduledTraining, 'b',
        date: DateTime(2026, 12, 9));
    final match = scheduled(HomeActivityKind.scheduledMatch, 'a',
        date: DateTime(2026, 12, 9));
    final projected =
        project(scheduled: [unscheduled, past, tied, plan, match]);
    expect(projected.primary, plan);
    expect(projected.upcoming, [match, tied]);
    expect(projected.calendar, [past, match, plan, tied]);
  });

  test(
      'F and G · canonical executions and matches appear once per recorded list',
      () {
    final warmup = recorded(HomeActivityKind.recordedWarmup, 'execution-a',
        DateTime(2026, 12, 9, 14));
    final match = recorded(
        HomeActivityKind.recordedMatch, 'match-a', DateTime(2026, 12, 9, 15));
    final duplicate = recorded(HomeActivityKind.recordedTraining, 'execution-a',
        DateTime(2026, 12, 9, 14));
    final projected = project(recorded: [warmup, match, warmup, duplicate]);
    expect(projected.primary, match);
    expect(projected.recent.where((item) => item.id == match.id), [match]);
    expect(projected.recent.where((item) => item.id == warmup.id), [warmup]);
    expect(projected.calendar.length, 2);
  });

  test('recorded dates remain unknown rather than being replaced by today', () {
    final known = recorded(
        HomeActivityKind.recordedMatch, 'established', DateTime(2026, 12, 8));
    final undated = recorded(HomeActivityKind.recordedMatch, 'undated', null);
    final projected = project(recorded: [undated, known]);
    expect(projected.recent, [known, undated]);
    expect(projected.calendar, [known]);
    expect(projected.recent.last.observedAt, isNull);
  });

  test(
      'H · Home and Performance share the same exact Monday-to-Sunday period and null evidence',
      () {
    final week = PerformanceRange.currentWeek(now);
    final detail = PerformanceRange.recent(PerformancePeriod.currentWeek, now);
    expect(week.first, DateTime.utc(2026, 12, 7));
    expect(week.last, DateTime.utc(2026, 12, 13));
    expect(detail.first, week.first);
    expect(detail.last, week.last);
    expect(
        reduceMeasurements(
            const [Measurement.partial(15), Measurement.unavailable()],
            Reduction.sum),
        isNull);
    expect(
        reduceMeasurements(
            const [Measurement.included(0), Measurement.unavailable()],
            Reduction.sum),
        0);
  });
}
