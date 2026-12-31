import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart' as core;
import 'package:referee_phone/features/performance/performance_match_events.dart';
import 'package:referee_phone/features/performance/performance_projection.dart';
import 'package:referee_phone/features/performance/performance_readout.dart';
import 'package:referee_phone/training/training_review.dart';
import 'package:referee_phone/training/training_session.dart';
import 'package:referee_phone/training/training_store.dart';
import 'package:test/test.dart';

const _planId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
String _id(int index) =>
    'abcd0000-0000-4000-8000-${index.toString().padLeft(12, '0')}';
final _trainingPlan = parseTrainingPlan({
  'schema': trainingPlanSchema,
  'planId': _planId,
  'revision': 1,
  'name': 'Intervals',
  'blocks': [
    {'id': _id(1), 'role': 'work', 'name': 'Running', 'durationMs': 15000},
  ],
})!;
final _start = DateTime(2026, 12, 8, 10).millisecondsSinceEpoch;

TrainingJson _execution(int id,
        {int duration = 15000, TrainingJson extra = const {}}) =>
    {
      ...endTraining(startTraining(_trainingPlan, _id(id), _start)!,
          _start + duration, duration == 15000 ? 'completed' : 'ended-early')!,
      ...extra,
    };

TrainingEvidence _evidence(TrainingJson row) =>
    TrainingEvidence(TrainingRecording(row), TrainingCategory.intervals);

MatchEvidence _match(
  String id, {
  PerformanceRole role = PerformanceRole.referee,
  String? competition,
  DateTime? day,
  Map<EventCategory, EventEvidence> events = const {},
}) =>
    MatchEvidence(
      id: id,
      date: day ?? DateTime.utc(2026, 12, 8),
      role: role,
      competition: competition,
      official: true,
      completed: true,
      conflicted: false,
      events: events,
    );

void main() {
  final december =
      PerformanceRange.recent(PerformancePeriod.month, DateTime(2026, 12, 8));

  test(
      'Performance distinguishes missing sources from empty and out-of-period history',
      () {
    PerformanceReadout view(
            List<TrainingEvidence>? sessions, List<MatchEvidence>? matches) =>
        PerformanceReadout.fromSnapshot(
            PerformanceSnapshot(
                training: sessions, matches: matches, warmups: {}),
            december);
    final first = view([], []);
    expect(first.noHistory, isTrue);
    expect(first.minutes, isNull);
    expect(first.frequency, isNull);
    expect(first.matches, 0);
    expect(first.goals, isNull);
    final empty = view([], [_match('old', day: DateTime.utc(2025))]);
    expect(empty.emptyPeriod, isTrue);
    expect(empty.minutes, 0);
    expect(empty.frequency, 0);
    final partial = view(null, [_match('A', role: PerformanceRole.unknown)]);
    expect(partial.matches, 1);
    expect(partial.sessions, isNull);
    expect(partial.main, isNull);
    expect(partial.assistant, isNull);
    expect(partial.frequency, isNull);
    expect(view(null, null).load, PerformanceLoad.error);
  });

  test(
      'Performance keeps recorded zeros distinct from pending and incomplete event totals',
      () {
    const zero =
        (known: Measurement.included(0), verified: Measurement.unavailable());
    final a = _match('A',
        role: PerformanceRole.assistant,
        events: {for (final category in EventCategory.values) category: zero});
    final b = _match('B', events: {
      EventCategory.yellow: zero,
      EventCategory.goal: (
        known: const Measurement.included(3),
        verified: const Measurement.pending()
      )
    });
    PerformanceReadout view(List<MatchEvidence> matches,
            {bool partial = false}) =>
        PerformanceReadout.fromSnapshot(
            PerformanceSnapshot(
                training: [],
                matches: matches,
                warmups: {},
                matchesPartiallyRead: partial),
            december);
    final single = view([a]);
    expect(single.main, 0);
    expect(single.assistant, 1);
    expect(single.goals, 0);
    expect(single.sendOffs, 0);
    final mixed = view([a, b]);
    expect(mixed.goals, 3);
    expect(mixed.cautions, 0);
    expect(mixed.sendOffs, isNull);
    final incomplete = view([a, b], partial: true);
    expect(incomplete.goals, isNull);
    expect(incomplete.assistant, isNull);
    expect(incomplete.matches, 2);
    expect(incomplete.frequency, isNull);
    expect(view([], partial: true).matches, isNull);
  });

  test('rolling and explicit season use civil dates and the full denominator',
      () {
    final today = DateTime(2026, 12, 8, 23, 58);
    final four = PerformanceRange.recent(PerformancePeriod.fourWeeks, today);
    expect(four.first, DateTime.utc(2026, 11, 11));
    expect(four.last, DateTime.utc(2026, 12, 8));
    expect(four.weeks, 4);
    expect(four.weeksInRange().map((bucket) => bucket.days), [7, 7, 7, 7]);
    expect(four.includes(DateTime(2026, 12, 8, 23, 59, 59)), isTrue);
    expect(four.includes(DateTime(2026, 12, 9)), isFalse);
    expect(four.includes(DateTime(2026, 11, 10, 23, 59, 59)), isFalse);
    expect(
        PerformanceRange.recent(PerformancePeriod.eightWeeks, today).days, 56);
    expect(() => PerformanceRange.recent(PerformancePeriod.season, today),
        throwsArgumentError);
    final season =
        PerformanceRange(DateTime(2024, 2, 27), DateTime(2024, 3, 10));
    expect(season.days, 13);
    expect(season.weeks, 13 / 7);
    expect(season.weeksInRange().map((bucket) => bucket.days), [7, 6]);
    expect(season.monthsInRange().map((bucket) => bucket.days), [3, 10]);
  });

  test('sync replay counts each execution once and excludes linked warm-ups',
      () {
    final root =
        Directory.systemTemp.createTempSync('forref-performance-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    final store = TrainingStore(root);
    store.savePlan(_trainingPlan);
    final warmup = _execution(2);
    final independent = _execution(3, duration: 6000);
    expect(store.saveExecution(warmup), 'received');
    expect(store.saveExecution(warmup), 'duplicate');
    expect(store.saveExecution(independent), 'received');
    expect(store.assignWarmup('match-a', _planId), isTrue);
    expect(store.linkWarmupExecution('match-a', _id(2)), isTrue);
    expect(store.assignWarmup('match-b', _planId), isTrue);
    expect(store.linkWarmupExecution('match-b', _id(2)), isFalse);
    final reopened = TrainingStore(root);
    final snapshot = PerformanceSnapshot(
      training: reopened.readExecutions().map(_evidence).toList(),
      matches: [_match('match-a'), _match('match-b')],
      warmups: reopened.readWarmupLinks(),
    );
    final selected =
        PerformanceRange(DateTime(2026, 12, 8), DateTime(2026, 12, 8));
    final training = snapshot.independent(selected)!;
    expect(training.single.recording.id, _id(3));
    expect(training.single.duration.amount, 6000);
    final warm = snapshot.warmupFor('match-a')!;
    expect(warm.recording.id, _id(2));
    expect(warm.duration.amount, 15000);
    final population = snapshot.officiated(selected)!;
    final coverage = coverageOf(
        population.map((match) => snapshot.warmupPresence(match.id)));
    expect(coverage.eligible, 1);
    expect(coverage.known, 2);
    expect(coveragePercentage(coverage), 50);
    expect(reopened.readExecutions(), hasLength(2));
  });

  test('weekly preparation and training preserve the 15/40 minute split', () {
    TrainingEvidence workout(int key, int minutes) {
      final ms = minutes * 60000;
      final plan = parseTrainingPlan({
        ..._trainingPlan,
        'blocks': [
          {'id': _id(1), 'role': 'work', 'name': 'Running', 'durationMs': ms},
        ],
      })!;
      return _evidence(endTraining(
          startTraining(plan, _id(key), _start)!, _start + ms, 'completed')!);
    }

    final week = PerformanceRange.currentWeek(DateTime(2026, 12, 8));
    final snapshot = PerformanceSnapshot(
      training: [workout(5, 15), workout(6, 40)],
      matches: [_match('match-a')],
      warmups: {'match-a': _id(5)},
    );
    expect(snapshot.officiated(week), hasLength(1));
    expect(snapshot.independent(week), hasLength(1));
    expect(snapshot.independent(week)!.single.duration.amount, 40 * 60000);
    expect(snapshot.warmupPresence('match-a').amount, 1);
    expect(snapshot.warmupFor('match-a')!.duration.amount, 15 * 60000);
  });

  test('unreadable warm-up links withhold independent scope', () {
    final data = PerformanceSnapshot(
        training: [_evidence(_execution(2))], matches: [], warmups: null);
    expect(data.independent(), isNull);
    expect(data.warmupPresence('a').state, MeasurementState.pending);
    final empty = PerformanceSnapshot(training: [], matches: [], warmups: {});
    expect(empty.independent(), isEmpty);
    expect(empty.warmupPresence('a').state, MeasurementState.unavailable);
  });

  test(
      'role and competition filters preserve unknowns and match calendar dates',
      () {
    final matches = [
      _match('ref', competition: 'League'),
      _match('assistant', role: PerformanceRole.assistant, competition: 'Cup'),
      _match('unknown', role: PerformanceRole.unknown),
      _match('outside', competition: 'League', day: DateTime.utc(2026, 12, 9)),
    ];
    final data =
        PerformanceSnapshot(training: [], warmups: {}, matches: matches);
    final selected =
        PerformanceRange(DateTime(2026, 12, 1), DateTime(2026, 12, 8));
    expect(data.officiated(selected)?.map((row) => row.id),
        ['ref', 'assistant', 'unknown']);
    expect(
        data
            .officiated(selected,
                role: PerformanceRole.assistant, competition: 'Cup')
            ?.single
            .id,
        'assistant');
    expect(
        data.officiated(selected,
            role: PerformanceRole.assistant, competition: 'League'),
        isEmpty);
    expect(data.officiated(selected, unknownCompetition: true)?.single.id,
        'unknown');
  });

  test('GPS totals and speed require coverage while heart rate is independent',
      () {
    final completeGps = {
      'metrics': {
        'distanceMeters': 66,
        'trackPoints': 2,
        'trackTruncated': false
      },
      'track': [
        [0, 0.0, 0.0],
        [15000, 0.0, 0.0006]
      ],
    };
    final qualified = _evidence(_execution(2, extra: completeGps));
    expect(qualified.distance.state, MeasurementState.included);
    expect(qualified.distance.amount, 66);
    expect(qualified.speed.state, MeasurementState.included);
    expect(qualified.heartAverage.state, MeasurementState.unavailable);

    final sampledOnly = _evidence(_execution(3, extra: {
      'metrics': {
        'distanceMeters': 66,
        'trackPoints': 2,
        'trackTruncated': true,
        'hrSamples': 3,
        'hrMax': 151,
        'hrSum': 448
      },
      'track': [
        [2000, 0.0, 0.0],
        [14000, 0.0, 0.0006]
      ],
    }));
    expect(sampledOnly.distance.state, MeasurementState.partial);
    expect(sampledOnly.distance.amount, 66);
    expect(sampledOnly.speed.state, MeasurementState.partial);
    expect(sampledOnly.heartAverage.amount, 448 / 3);
    expect(sampledOnly.recording.measures.heartRateAverage, 448 / 3);
    expect(sampledOnly.heartMaximum.amount, 151);

    final noGps = _evidence(_execution(4, extra: {
      'metrics': {
        'hrSamples': 2,
        'hrMax': 130,
        'hrSum': 240,
        'distanceMeters': 0
      },
    }));
    expect(noGps.distance.state, MeasurementState.unavailable);
    expect(noGps.recording.recordedDistanceMeters, isNull);
    expect(noGps.speed.state, MeasurementState.unavailable);
    expect(noGps.heartAverage.amount, 120);
    final zero = _evidence(_execution(5, extra: {
      'metrics': {
        'distanceMeters': 0,
        'trackPoints': 2,
        'trackTruncated': false
      },
      'track': [
        [0, 0.0, 0.0],
        [15000, 0.0, 0.0]
      ],
    }));
    expect(zero.distance.state, MeasurementState.included);
    expect(zero.distance.amount, 0);
    expect(zero.recording.recordedDistanceMeters, 0);
    final readout = PerformanceReadout.fromSnapshot(
        PerformanceSnapshot(
            training: [qualified, sampledOnly, noGps, zero],
            matches: [],
            warmups: {'m': zero.recording.id}),
        december,
        load: PerformanceLoad.offline);
    expect(readout.gps, SignalCoverage.partial);
    expect(readout.distance!.meters, 132);
    expect(readout.distance!.groups, [null, 132, null, null, null]);
    expect(readout.heart, SignalCoverage.partial);
    expect(readout.pulse, (448 / 3 + 120) / 2);
    expect(readout.sessions, 3);
    expect(readout.frequency, 3 / december.weeks);
    expect(readout.minutes, 0.75);
    final stationary = PerformanceReadout.fromSnapshot(
        PerformanceSnapshot(training: [zero], matches: [], warmups: {}),
        december);
    expect(stationary.gps, SignalCoverage.available);
    expect(stationary.distance!.meters, 0);
    expect(stationary.distance!.groups, [null, 0, null, null, null]);
    expect(stationary.heart, SignalCoverage.missing);
    expect(zero.speed.amount, 0);
  });

  test(
      'means distinguish per-session weighting, combined speed and reference zero',
      () {
    const speeds = [
      Measurement.included(12),
      Measurement.included(6),
      Measurement.partial(80)
    ];
    expect(reduceMeasurements(speeds, Reduction.mean), 9);
    expect(reduceMeasurements(speeds, Reduction.change), -6);
    expect(reduceMeasurements(speeds, Reduction.percent), -50);
    expect(combinedTrainingSpeed(9000, 75 * 60000), 7.2);
    expect(combinedTrainingSpeed(9000, 0), isNull);
    expect(
        reduceMeasurements(
            const [Measurement.included(0), Measurement.included(6)],
            Reduction.percent),
        isNull);
    expect(reduceMeasurements(const [Measurement.unavailable()], Reduction.sum),
        isNull);
    expect(
        reduceMeasurements(const [Measurement.included(0)], Reduction.sum), 0);
    expect(
        reduceMeasurements(const [Measurement.included(0)], Reduction.change),
        isNull);
  });

  test(
      'complete GPS, partial, missing, pending and conflicted have separate coverage',
      () {
    final points = [
      for (var i = 0; i < 5; i++) const Measurement.included(300),
      const Measurement.partial(100),
      const Measurement.unavailable(),
      const Measurement.unavailable(),
    ];
    final coverage = coverageOf(points);
    expect(coverage.eligible, 5);
    expect(coverage.known, 8);
    expect(coverage.partial, 1);
    expect(coverage.unavailable, 2);
    expect(coveragePercentage(coverage), 62.5);
    expect(coveragePercentage(coverageOf([])), isNull);
    expect(reduceMeasurements(points, Reduction.sum), 1500);
    final ambiguous =
        coverageOf(const [Measurement.pending(), Measurement.conflict()]);
    expect(ambiguous.pending, 1);
    expect(ambiguous.conflict, 1);
    expect(coveragePercentage(ambiguous), 0);
  });

  test('event category coverage uses verified matches for averages', () {
    const known = [3, 4, 4, 7, 2, 2, 3];
    final matches = [
      for (var i = 0; i < known.length; i++)
        _match('$i', events: {
          EventCategory.yellow: (
            known: Measurement.included(known[i]),
            verified: i < 4
                ? Measurement.included(known[i])
                : const Measurement.pending(),
          )
        }),
    ];
    final knownYellow =
        matches.map((row) => row.event(EventCategory.yellow).known);
    final verifiedYellow =
        matches.map((row) => row.event(EventCategory.yellow).verified);
    expect(reduceMeasurements(knownYellow, Reduction.sum), 25);
    expect(reduceMeasurements(verifiedYellow, Reduction.sum), 18);
    expect(reduceMeasurements(verifiedYellow, Reduction.mean), 4.5);
    expect(coverageOf(verifiedYellow).eligible, 4);
    expect(coverageOf(verifiedYellow).known, 7);
    expect(
        reduceMeasurements(
            matches.map((row) => row.event(EventCategory.red).verified),
            Reduction.sum),
        isNull);
  });

  test(
      'accepted match records use effective goal semantics and require proven zero',
      () {
    final home = core.MatchTeamId('team-home');
    final away = core.MatchTeamId('team-away');
    const match = 'match';
    const authority = core.AuthorityContext(
      scope: core.MainRefereeScope(),
      principal: core.AuthorityPrincipal(principalId: 'ref'),
      activeCaptureDevice: core.ActiveCaptureDevice(deviceId: 'watch'),
      generation: core.AuthorityGeneration(value: 1),
    );
    core.MatchRecord record(
            int index, core.RecordKind type, core.V1SemanticPayload payload,
            {List<core.RecordRelationship> relations = const []}) =>
        core.MatchRecord(
          recordId: _id(index),
          matchId: match,
          recordKind: type,
          schemaVersion: 1,
          recordedAt: DateTime.utc(2026, 12, 8),
          originDeviceId: 'watch',
          originSequence: index,
          payload: payload,
          authorityContext: authority,
          relationships: relations,
          integrity: core.IntegrityMetadata(evidenceRefs: ['evidence-$index']),
        );
    final records = [
      record(
          1,
          core.RecordKind.temporalFact,
          core.TemporalTransitionPayload(
            semanticType: core.V1SemanticTypeCode.matchStarted,
          )),
      record(
          2,
          core.RecordKind.humanDetermination,
          core.GoalPayload(
            scoringTeamId: home,
            captureIntentId: _id(88),
          )),
    ];
    final proof = core.ScoreCompletenessProof(
      matchAuthorityMode: core.MatchAuthorityMode.matchMemory,
      teamBindings: [
        core.MatchTeamBinding(matchId: match, teamId: home),
        core.MatchTeamBinding(matchId: match, teamId: away),
      ],
      generationOneRoot: const core.GenerationOneAuthorityRoot(
          matchId: match, principalId: 'ref', deviceId: 'watch'),
    );
    final projector =
        core.DeterministicMatchProjector(core.ProductionSemanticsResolver());
    core.MatchProjectionState state(List<core.MatchRecord> records,
            {bool proven = true}) =>
        projector.projectRecords(
            matchId: match,
            records: records,
            context: core.ProjectionContext(
              evaluatedAuthorityGeneration: 1,
              scoreCompletenessProof: proven ? proof : null,
            ));
    final live = projectEventEvidence(records, state(records), ended: false);
    expect(live[EventCategory.goal]?.known.amount, 1);
    expect(live[EventCategory.goal]?.verified.state, MeasurementState.pending);
    final terminal = projectEventEvidence(records, state(records), ended: true);
    expect(terminal[EventCategory.goal]?.verified.amount, 1);
    expect(terminal[EventCategory.yellow]?.verified.state,
        MeasurementState.pending);
    final none = records.take(1).toList();
    expect(
        projectEventEvidence(none, state(none, proven: false),
                ended: true)[EventCategory.goal]
            ?.verified
            .amount,
        isNull);
    expect(
        projectEventEvidence(none, state(none), ended: true)[EventCategory.goal]
            ?.verified
            .amount,
        0);

    final yellow = record(
        3,
        core.RecordKind.humanDetermination,
        core.YellowCardPayload(
          participantId: core.MatchParticipantId('participant'),
          accountingScope: core.DisciplinaryAccountingScope.match,
          captureIntentId: _id(89),
        ));
    final substitution = record(
        4,
        core.RecordKind.action,
        core.SubstitutionPayload(
          outgoingParticipantId: core.MatchParticipantId('out'),
          incomingParticipantId: core.MatchParticipantId('in'),
          teamId: home,
          captureIntentId: _id(90),
        ));
    final extended = [...records, yellow, substitution];
    final counted =
        projectEventEvidence(extended, state(extended), ended: true);
    expect(counted[EventCategory.yellow]?.known.amount, 1);
    expect(counted[EventCategory.yellow]?.verified.amount, isNull);
    expect(counted[EventCategory.substitution]?.known.amount, 1);
    final knownHome = projectEventEvidence(extended, state(extended),
        ended: true, team: home, teamOfSubject: (_) => home.value);
    final knownAway = projectEventEvidence(extended, state(extended),
        ended: true, team: away);
    expect(knownHome[EventCategory.goal]?.known.amount, 1);
    expect(knownHome[EventCategory.yellow]?.known.amount, 1);
    expect(knownHome[EventCategory.substitution]?.known.amount, 1);
    expect(knownAway[EventCategory.goal]?.known.amount, isNull);
    expect(
        projectEventEvidence(records, state(records),
                ended: true, team: home)[EventCategory.goal]
            ?.verified
            .amount,
        1);
    expect(
        projectEventEvidence(records, state(records),
                ended: true, team: away)[EventCategory.goal]
            ?.verified
            .amount,
        0);
    expect(knownAway[EventCategory.yellow]?.known.amount, isNull);
    expect(knownAway[EventCategory.substitution]?.known.amount, isNull);
    expect(
        projectEventEvidence(extended, state(extended),
                ended: true, team: home)[EventCategory.yellow]
            ?.known
            .amount,
        isNull);
    final changed = [
      ...extended,
      record(5, core.RecordKind.legalSupersession,
          const core.LegalSupersessionPayload(), relations: [
        core.LegalSupersessionTarget(targetRecordId: yellow.recordId)
      ]),
      record(6, core.RecordKind.legalSupersession,
          const core.LegalSupersessionPayload(), relations: [
        core.LegalSupersessionTarget(targetRecordId: substitution.recordId)
      ]),
    ];
    final after = projectEventEvidence(changed, state(changed), ended: true);
    expect(after[EventCategory.goal]?.known.amount, 1);
    expect(after[EventCategory.yellow]?.known.amount, isNull);
    expect(after[EventCategory.substitution]?.known.amount, isNull);
    final afterHome = projectEventEvidence(changed, state(changed),
        ended: true, team: home, teamOfSubject: (_) => home.value);
    expect(afterHome[EventCategory.yellow]?.known.amount, isNull);
    expect(afterHome[EventCategory.substitution]?.known.amount, isNull);
    expect(changed.map((record) => record.recordId), contains(yellow.recordId));
  });
}
