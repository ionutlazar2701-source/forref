import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/account/account_store.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/features/home/home_presenter.dart';
import 'package:referee_phone/features/home/home_source.dart';
import 'package:referee_phone/features/performance/performance_projection.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/l10n/app_localizations_ro.dart';
import 'package:referee_phone/officiate/watch_match_report.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';
import 'training_session_test.dart' show acceptancePlan;

class _Database extends LocalMatchDatabase {
  _Database() : super(NativeDatabase.memory());
  bool fail = false;
  @override
  Future<List<MatchListEntry>> listForReview() {
    if (fail) throw const FormatException('read failed');
    return super.listForReview();
  }
}

void main() {
  final l = AppLocalizationsRo();
  test('Cached inventory and pairing changes cannot announce sync success', () {
    final feedback = HomeSyncFeedback();
    feedback.observe('a', {'seq': 4, 'complete': true});
    expect(feedback.result, isNull);
    feedback.observe('a', {'seq': 5, 'complete': false});
    expect(feedback.result, isFalse);
    feedback.observe('a', {'seq': 4, 'complete': true});
    expect(feedback.result, isFalse);
    feedback.observe('a', {'seq': 6, 'complete': true});
    expect(feedback.result, isTrue);
    feedback.observe('b', {'seq': 7, 'complete': true});
    expect(feedback.result, isNull);
  });
  final now = DateTime(2026, 12, 23);
  MatchEvidence match(DateTime day, {int? cm, bool conflict = false}) =>
      MatchEvidence(
          id: day.toIso8601String(),
          date: day,
          role: PerformanceRole.referee,
          competition: null,
          official: true,
          completed: true,
          conflicted: conflict,
          playingMs: 60000,
          activity: cm == null
              ? null
              : WatchMeasures([
                  [1, 0, 0, 0, 0, 0, cm, 60000, 0]
                ]));
  PerformanceSnapshot source(List<MatchEvidence>? matches) =>
      PerformanceSnapshot(matches: matches, training: [], warmups: {});
  test(
      'First use, a zero week, missing sensors and a confirmed zero are distinct',
      () {
    final empty = homeWeek(l, source([]), now, MeasurementUnits.metric);
    expect(empty.counts, (matches: null, training: null));
    expect(empty.caption, l.dashNone);
    final old = homeWeek(
        l, source([match(DateTime(2026, 11))]), now, MeasurementUnits.metric);
    expect(old.counts, (matches: 0, training: 0));
    expect(old.distance, isNull);
    expect(old.caption, l.dashZero);
    final absent =
        homeWeek(l, source([match(now)]), now, MeasurementUnits.metric);
    expect(absent.distance, isNull);
    expect(absent.days, isNull);
    expect(absent.caption, l.dashNoDistance);
    final zero =
        homeWeek(l, source([match(now, cm: 0)]), now, MeasurementUnits.metric);
    expect(zero.distance, '0');
    expect(zero.days![2], 0);
    expect(zero.days![1], isNull);
  });
  test(
      'Weekly partial coverage retains only eligible values, including imperial units',
      () {
    final partial = source(
        [match(now, cm: 710000), match(now, cm: 500000, conflict: true)]);
    final week = homeWeek(l, partial, now, MeasurementUnits.metric);
    expect(week.counts, (matches: 2, training: 0));
    expect(week.caption, l.dashPartial(1, 2));
    expect(week.distance, '7.1');
    expect(week.days![2], 7100);
    final miles = homeWeek(l, partial, now, MeasurementUnits.imperial);
    expect(miles.distance, '4.4');
    expect(miles.unit, 'mi');
    final failed = homeWeek(l, source(null), now, MeasurementUnits.metric);
    expect(failed.counts, (matches: null, training: 0));
    expect(failed.caption, l.dashUnavailable);
  });
  test(
      'Plan summary expands repeats, respects manual phases and never invents a duration',
      () {
    final plan = planPanel(l, acceptancePlan(), stored: true);
    expect(plan.label, l.dashTrainingStored);
    expect(plan.duration, '30:00');
    expect(plan.stages.length, 14);
    final manual = planPanel(l, {
      'name': 'Manual',
      'blocks': [
        {'role': 'work'}
      ]
    });
    expect(manual.duration, isNull);
    expect(manual.stages, isEmpty);
    final draft = planPanel(l, {'blocks': []}, draft: true);
    expect(draft.title, l.dashNewPlan);
    expect(draft.note, l.dashSteps(0));
    expect(draft.duration, isNull);
  });
  test(
      'Home reads a draft, rejects unrelated watch statuses and preserves local rows on read failure',
      () async {
    final root = Directory.systemTemp.createTempSync('forref-home-read-');
    final database = _Database();
    final sync = WatchSyncCoordinator();
    final locale = ValueNotifier<Locale?>(const Locale('ro'));
    addTearDown(() async {
      sync.close();
      locale.dispose();
      await database.close();
      root.deleteSync(recursive: true);
    });
    final scope = AppScope(
        database: database,
        storageRoot: root,
        sync: sync,
        locale: locale,
        child: const SizedBox());
    final row = await database.createMatchDraft(now);
    final read = HomeSource(scope);
    final data = await read.load();
    expect(data.scheduled, isEmpty);
    final draft = fixturePanel(l, data.matches[row.matchId]!, draft: true);
    expect(draft.home.name, l.dashMissingTeam);
    expect(draft.away.code, '—');
    expect(draft.title, l.dashNoDate);
    final observation = {
      'received': now.millisecondsSinceEpoch,
      'matches': [
        {
          'id': row.matchId,
          'hash': 'one',
          'status': {'phase': 'FIRST_HALF_RUNNING'}
        }
      ]
    };
    expect(watchObservations(data, observation), isEmpty);
    data.documents[row.matchId] = 'two';
    expect(watchObservations(data, observation), isEmpty);
    data.documents[row.matchId] = 'one';
    expect(watchObservations(data, observation)[row.matchId]?.received, now);
    final snapshot = {
      'received': now.millisecondsSinceEpoch,
      'matches': [
        {
          'id': row.matchId,
          'hash': 'one',
          'status': {'phase': 'FULL_TIME'}
        }
      ]
    };
    expect(watchObservations(data, snapshot)[row.matchId]?.phase, 'FULL_TIME');
    final pending = {
      ...snapshot,
      'matches': [
        {'id': row.matchId, 'hash': 'one'}
      ],
      'summary': {
        'transfers': [
          {'id': row.matchId, 'journal': 'pending'}
        ]
      }
    };
    expect(watchObservations(data, pending)[row.matchId]?.phase, 'FINISH');
    expect(watchObservations(data, null), isEmpty);
    database.fail = true;
    final cached = await read.load(previous: data);
    expect(cached.matchReadFailed, isTrue);
    expect(cached.matches.keys, [row.matchId]);
    expect(cached.performance.independent(), isEmpty);
    database.fail = false;
    expect((await database.listNewestFirst()).single.events, isEmpty);
  });
}
