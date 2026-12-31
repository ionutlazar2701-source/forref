import 'dart:io';

import 'package:referee_phone/account/account_store.dart';
import 'package:referee_phone/account/watch_activity.dart';
import 'package:referee_phone/training/training_session.dart';
import 'package:test/test.dart';

void main() {
  late Directory root;
  late AccountStore store;

  setUp(() {
    root = Directory.systemTemp.createTempSync('forref-account-');
    store = AccountStore(root);
    addTearDown(() => root.deleteSync(recursive: true));
  });

  test('an offline local profile requires both names and a valid year', () {
    expect(store.readDisplayName(year: 2026), isNull);
    expect(
        store.saveProfile(const RefereeProfile(firstName: 'Ana', lastName: ''),
            year: 2026),
        isFalse);
    expect(
        store.saveProfile(
            const RefereeProfile(
                firstName: 'Ana', lastName: 'Pop', since: 2027),
            year: 2026),
        isFalse);
    expect(
        store.saveProfile(
            const RefereeProfile(
              firstName: '  Ana ',
              lastName: ' Pop ',
              role: ProfileRole.assistant,
              association: ' Test Association ',
              level: ProfileLevel.regional,
              since: 2011,
            ),
            year: 2026),
        isTrue);
    final reopened = AccountStore(root).readProfile(year: 2026)!;
    expect(reopened.fullName, 'Ana Pop');
    expect(reopened.association, 'Test Association');
    expect(reopened.role, ProfileRole.assistant);
    expect(reopened.level, ProfileLevel.regional);
    expect(reopened.since, 2011);
    expect(reopened.country, isNull);
  });

  test('Select Myself can still read a legacy name after update', () {
    final old = File('${root.path}/${AccountStore.legacyProfilePath}');
    old.createSync(recursive: true);
    old.writeAsStringSync('Dr. Ana de Pop');
    expect(store.readProfile(year: 2026), isNull);
    expect(store.readDisplayName(year: 2026), 'Dr. Ana de Pop');
    expect(
        store.saveProfile(
            const RefereeProfile(firstName: 'Ana', lastName: 'de Pop'),
            year: 2026),
        isTrue);
    expect(AccountStore(root).readDisplayName(year: 2026), 'Ana de Pop');
    expect(old.readAsStringSync(), 'Dr. Ana de Pop');
  });

  test('appearance, time and units reopen without editing original records',
      () {
    const defaults = MobilePresentation();
    expect(store.readPresentation().toJson(), defaults.toJson());
    final performance =
        File('${root.path}/forref_performance_settings_v1.json');
    performance
        .writeAsStringSync('{"imperial":true,"seasonFirst":"2026-09-01"}');
    expect(store.readPresentation().units, MeasurementUnits.imperial);
    expect(
        store.savePresentation(defaults.change(
          appearance: MobileAppearance.dark,
          language: AccountLanguage.romanian,
          use24Hour: false,
          units: MeasurementUnits.metric,
        )),
        isTrue);
    final reopened = AccountStore(root).readPresentation();
    expect(reopened.appearance, MobileAppearance.dark);
    expect(reopened.language, AccountLanguage.romanian);
    expect(reopened.use24Hour, isFalse);
    expect(reopened.units, MeasurementUnits.metric);
    expect(performance.readAsStringSync(),
        '{"imperial":true,"seasonFirst":"2026-09-01"}');
  });

  test('conversions always use original measurements', () {
    const summary = {
      'metrics': {'distanceMeters': 5000, 'maxSpeedMps': 5}
    };
    final measures = readTrainingMeasure(summary);
    expect(measures.distanceMeters, 5000);
    expect(measures.topSpeedMps, 5);
    expect(displayedDistance(measures.distanceMeters!, MeasurementUnits.metric),
        5);
    expect(
        displayedDistance(measures.distanceMeters!, MeasurementUnits.imperial),
        closeTo(3.106856, .000001));
    expect(
        displayedSpeed(measures.topSpeedMps! * 3.6, MeasurementUnits.imperial),
        closeTo(11.1847, .0001));
    expect(displayedSpeed(measures.topSpeedMps! * 3.6, MeasurementUnits.metric),
        18);
    expect(paceSeconds(5000, 1800000, MeasurementUnits.metric), 360);
    expect(paceSeconds(5000, 1800000, MeasurementUnits.imperial), 579);
    expect(paceSeconds(0, 1800000, MeasurementUnits.imperial), isNull);
    expect(summary['metrics']!['distanceMeters'], 5000);
  });

  test('Watch drafts retain preference and stay isolated by installation', () {
    const initial = WatchPreferenceDraft();
    expect(initial.secondHalfPreview(), '57:38');
    final relative = initial.change(half: WatchHalfMode.relative);
    expect(relative.secondHalfPreview(), '12:38');
    final remaining = relative.change(
        time: WatchTimeMode.remaining, language: AccountLanguage.romanian);
    expect(remaining.secondHalfPreview(), '32:22');
    expect(remaining.half, WatchHalfMode.relative);
    expect(remaining.secondHalfPreview(elapsedSeconds: 2760), '00:00');
    expect(store.saveWatchDraft('watch-A', remaining), isTrue);
    final restarted = AccountStore(root);
    expect(
        restarted.readWatchDraft('watch-A').language, AccountLanguage.romanian);
    expect(
        restarted
            .readWatchDraft('watch-A')
            .change(time: WatchTimeMode.elapsed)
            .secondHalfPreview(),
        '12:38');
    expect(restarted.readWatchDraft('watch-B').secondHalfPreview(), '57:38');
    expect(restarted.readWatchDraft(null).language, AccountLanguage.system);
    expect(store.renameWatch('watch-A', 'Bip rehearsal'), isTrue);
    expect(store.nickname('watch-A'), 'Bip rehearsal');
    expect(store.nickname('watch-B'), isNull);
  });

  test('history distinguishes offered, prepared, stored and received evidence',
      () {
    final activity = WatchActivityStore(root);
    final at = DateTime.utc(2026, 12, 9);
    WatchActivity event(WatchActivityKind kind, WatchActivityOutcome outcome,
            {String pair = 'pair-a', String revision = '1'}) =>
        WatchActivity(
            kind: kind,
            outcome: outcome,
            at: at,
            association: pair,
            installation: 'watch-a',
            entity: 'canonical-record',
            revision: revision);
    final offered =
        event(WatchActivityKind.matchOffer, WatchActivityOutcome.pending);
    final prepared =
        event(WatchActivityKind.matchPrepared, WatchActivityOutcome.prepared);
    final stored =
        event(WatchActivityKind.trainingStored, WatchActivityOutcome.stored);
    final received = event(
        WatchActivityKind.trainingReceived, WatchActivityOutcome.received);
    expect(offered.confirmsCommunication, isFalse);
    expect(prepared.confirmsCommunication, isTrue);
    for (final entry in [
      offered,
      prepared,
      stored,
      received,
      received,
      stored
    ]) {
      expect(activity.observe(entry), isTrue);
    }
    expect(
        activity.observe(event(
            WatchActivityKind.trainingStored, WatchActivityOutcome.stored,
            pair: 'pair-b')),
        isTrue);
    final reopened = WatchActivityStore(root).read();
    expect(reopened.map((event) => event.outcome), [
      WatchActivityOutcome.stored,
      WatchActivityOutcome.received,
      WatchActivityOutcome.stored,
      WatchActivityOutcome.prepared,
      WatchActivityOutcome.pending,
    ]);
    expect(reopened.first.association, 'pair-b');
    expect(reopened.first.at, at);
  });

  test(
      'corrupt history is not overwritten and completed checks have real dates',
      () {
    final file = File('${root.path}/${WatchActivityStore.fileName}')
      ..writeAsStringSync('{');
    final journal = WatchActivityStore(root);
    expect(journal.read, throwsFormatException);
    final at = DateTime.utc(2026, 12, 9);
    expect(
        journal.observe(WatchActivity(
          kind: WatchActivityKind.associationVerified,
          outcome: WatchActivityOutcome.confirmed,
          at: at,
          association: 'pair',
          installation: 'watch',
        )),
        isFalse);
    expect(file.readAsStringSync(), '{');
    expect(store.lastCheck(), isNull);
    expect(store.recordCheck(at), isTrue);
    expect(AccountStore(root).lastCheck(), at);
  });
}
