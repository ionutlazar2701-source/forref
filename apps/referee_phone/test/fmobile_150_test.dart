import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:referee_phone/features/match_summary/report_document.dart';
import 'package:referee_phone/features/performance/performance_projection.dart';
import 'package:referee_phone/features/home/home_projection.dart';
import 'package:referee_phone/officiate/minimal_watch_association.dart';
import 'package:referee_phone/officiate/watch_snapshot.dart';
import 'package:referee_phone/training/training_review.dart';
import 'package:referee_phone/training/training_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('forref-v150-'));
  tearDown(() => root.deleteSync(recursive: true));
  test(
      'observations survive a restart and approval follows precisely one version',
      () {
    final a = ReportStore(root, 'a');
    final approved = a.save(a.read(), 'Șut în bară', approveVersion: 'v1');
    expect(ReportStore(root, 'a').read().matches('v1'), isTrue);
    expect(approved.matches('v2'), isFalse);
    expect(ReportStore(root, 'b').read().notes, isEmpty);
    expect(a.save(approved, 'Schimbare').matches('v1'), isFalse);
    expect(() => a.save(approved, 'old edit'), throwsStateError);
  });
  test('Romanian PDF paginates offline', () async {
    final bytes = await renderReport(
        title: 'Raport de meci',
        state: 'Ciornă',
        fixture: 'Iași 2 – 1 Timișoara',
        facts: ['Arbitru Ștefan'],
        timeline: 'Evenimente',
        events: List.generate(140, (i) => '$i · Intră numărul 9 · schimbare'),
        notesLabel: 'Observații',
        notes: 'Țară, șut și înălțime',
        format: PdfPageFormat.a4);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(bytes.length, greaterThan(10000));
  });
  test('snapshot association and order survive reload', () {
    const id = '11111111-1111-4111-8111-111111111111';
    const peer = VerifiedWatchAssociation(
        associationId: id,
        phoneInstallationId: 'phone',
        watchInstallationId: 'watch');
    final s = WatchSnapshotStore(root, peer);
    final b = {
      'associationId': id,
      'phoneInstallationId': 'phone',
      'watchInstallationId': 'watch',
      'requestId': id,
      'complete': false,
      'seq': 3,
      'matches': [
        {
          'id': id,
          'hash': 'a' * 64,
          'status': {
            'phase': 'FIRST_HALF_RUNNING',
            'time': '12:14',
            'seq': 8,
            'home': 1,
            'away': 0,
            'period': 1
          }
        }
      ],
      'plans': [],
      'recordings': []
    };
    final summary = {
      'matchesStored': 0,
      'plansStored': 0,
      'sessionsReceived': 0,
      'sessionsPending': 0,
      'transfers': [
        {
          'id': id,
          'journal': 'received',
          'activity': 'pending',
          'warmup': 'pending'
        }
      ]
    };
    expect(s.accept({...b, 'summary': summary, 'complete': true}), isFalse);
    expect(s.accept({...b, 'summary': summary}), isTrue);
    expect(WatchSnapshotStore(root, peer).snapshot?['summary'], summary);
    expect(s.accept({...b, 'seq': 4, 'watchInstallationId': 'other'}), isFalse);
    expect(s.accept({...b, 'seq': 2}), isFalse);
    expect(WatchSnapshotStore(root, peer).snapshot?['complete'], isFalse);
    expect(s.accept({...b, 'seq': 4, 'complete': true, 'matches': []}), isTrue);
    expect(s.snapshot?['matches'], isEmpty);
  });
  test('Home promotes an exactly 24 hour fixture before training', () {
    final now = DateTime(2026, 1, 1, 12);
    final next = HomeActivity(HomeActivityKind.scheduledMatch, 'm',
        day: DateTime(2026, 1, 2),
        kickoffMinutes: 720,
        action: HomeAction.match);
    expect(
        HomeProjection.build(now: now, active: [], recorded: [], scheduled: [
          next,
          HomeActivity(HomeActivityKind.scheduledTraining, 's',
              day: now, action: HomeAction.trainingPlan)
        ]).primary,
        next);
  });
  test('February and linked warmup are counted once. Missing GPS stays unknown',
      () {
    final range =
        PerformanceRange.recent(PerformancePeriod.month, DateTime(2024, 2, 9));
    expect(range.days, 29);
    TrainingEvidence row(String id, int meters) => TrainingEvidence(
        TrainingRecording({
          'executionId': id,
          'planName': id,
          'startedAtUtc': DateTime(2024, 2, 10).millisecondsSinceEpoch,
          'metrics': {'distanceMeters': meters},
          'track': [],
          'end': {'atUtc': 1},
          'steps': [],
          'pauses': [],
          'confirms': []
        }),
        null);
    final data = PerformanceSnapshot(
        training: [row('a', 1000), row('b', 900)],
        warmups: {'m': 'b'},
        matches: []);
    expect(measuredDistance(distanceRows(data, range, DistanceSource.training)),
        1000);
    expect(
        measuredDistance(distanceRows(data, range, DistanceSource.all)), 1900);
    expect(measuredDistance(distanceRows(data, range, DistanceSource.matches)),
        isNull);
    expect(trainingDifference(6400, 6100)?.absolute, -300);
  });
  test('actual pulse changes and 15 second route breaks survive decoding', () {
    String change(int ms, int bpm) =>
        (ms * 201 + bpm - 30).toRadixString(36).padLeft(4, '0');
    final pulse = trainingPulseChanges(change(500, 98) + change(2600, 123));
    expect(pulse.last, (elapsedMs: 3100, bpm: 123));
    final track = TrainingTrack.read({
      'startedAtUtc': 0,
      'end': {'atUtc': 45000},
      'pauses': [],
      'track': [
        [0, 45, 26],
        [3000, 45.00004, 26],
        [21000, 45.00042, 26],
        [24000, 45.00048, 26]
      ]
    });
    expect(track.partial, isTrue);
    expect(track.segments.length, 2);
    expect(track.movement(0, 45000)?.observedMs, 6000);
  });
}
