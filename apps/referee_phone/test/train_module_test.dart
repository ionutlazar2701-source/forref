import 'dart:io';

import 'package:referee_phone/training/training_review.dart';
import 'package:referee_phone/training/training_library.dart';
import 'package:referee_phone/training/training_session.dart';
import 'package:referee_phone/training/training_store.dart';
import 'package:test/test.dart';

String id(int value) =>
    'abcd0000-0000-4000-8000-${value.toString().padLeft(12, '0')}';
const start = 1730000000000;
const watchA = (association: 'pair-a', installation: 'watch-a');
const watchB = (association: 'pair-b', installation: 'watch-b');
const reassociated = (association: 'pair-c', installation: 'watch-a');

TrainingJson timed(int key, String role, String name, int seconds) =>
    {'id': id(key), 'role': role, 'name': name, 'durationMs': seconds * 1000};

TrainingJson group(int key, int repeats, List<TrainingJson> blocks) => {
      'id': id(key),
      'role': 'repeat',
      'name': 'Intervals',
      'repetitions': repeats,
      'blocks': blocks
    };

TrainingJson plan([List<TrainingJson>? blocks, int planId = 1]) => {
      'schema': trainingPlanSchema,
      'planId': id(planId),
      'revision': 1,
      'name': 'Test training',
      'blocks': blocks ??
          [
            timed(2, 'warmup', 'Easy running', 360),
            group(3, 6, [
              timed(4, 'work', 'Running', 180),
              timed(5, 'recovery', 'Walking', 60)
            ]),
            timed(6, 'cooldown', 'Walking', 360),
          ],
    };

TrainingJson completed(TrainingJson plan, int key, {int at = start}) =>
    endTraining(startTraining(plan, id(key), at)!, at + plannedDurationMs(plan),
        'completed')!;

void main() {
  late Directory root;
  late TrainingStore store;
  setUp(() {
    root = Directory.systemTemp.createTempSync('forref-train-module-');
    store = TrainingStore(root);
    addTearDown(() => root.deleteSync(recursive: true));
  });

  test(
      'display indexes track each collection and never authorize a stale write',
      () {
    final saved = store.savePlan(plan())!;
    expect(store.saveExecution(completed(saved, 20)), 'received');
    final original = TrainingLibrary.forStore(store);
    final record = original.byId[id(20)];
    expect(original.byPlan[id(1)]!.single, same(record));
    expect(original.catalog.single.preparationState(watchA), 'local');
    expect(store.offer(id(1), target: watchA), 'offered');
    final updated = TrainingLibrary.forStore(store);
    expect(updated, isNot(same(original)));
    expect(updated.byId[id(20)], same(record));
    expect(updated.catalog.single.preparationState(watchA), 'offered');
    expect(updated.catalog.single.preparationState(watchB), 'local');
    final version = updated.catalog.single.editVersion;
    store.savePlan({...saved, 'name': 'Different'});
    expect(() => store.savePlan(saved, expected: (version: version)),
        throwsA(isA<StaleTrainingPlan>()));
    expect(
        store.saveExecution(completed(saved, 21, at: start + 500)), 'received');
    expect(TrainingLibrary.forStore(store).recordings.first.id, id(21));
    File('${root.path}/forref_training_executions_v1.json')
        .writeAsStringSync('broken');
    store.invalidate();
    expect(() => TrainingLibrary.forStore(store).recordings,
        throwsFormatException);
  });

  test(
      'large histories share a worker and discard a read superseded by a receipt',
      () async {
    final saved = store.savePlan(plan())!;
    for (var n = 0; n < 6; n++) {
      expect(
          store.saveExecution({
            ...completed(saved, 30 + n, at: start + n * 1000),
            'metrics': {'trackPoints': 1200, 'trackTruncated': true},
            'track': [
              for (var i = 0; i < 1200; i++) [i * 1000, 44.4268, 26.1025]
            ],
          }),
          'received');
    }
    final first = TrainingLibrary.forStore(store);
    final pending = first.prepareHistory();
    expect(pending, isNotNull);
    expect(first.prepareHistory(), same(pending));
    expect(store.saveExecution(completed(saved, 40)), 'received');
    await pending;
    expect(() => first.recordings, throwsStateError);
    final second = TrainingLibrary.forStore(store);
    await second.prepareHistory();
    expect(second.byId, hasLength(7));
    expect(second.byId[id(40)], isNotNull);
    expect(second.prepareHistory(), isNull);
  });

  test('interval movement excludes both boundary crossings and segment gaps',
      () {
    final data = completed(plan(), 91);
    final track = TrainingTrack.read({
      ...data,
      'track': [
        for (var i = 0; i < 1200; i++)
          i == 600 ? null : [i * 1000, 44.4268, 26.1025],
      ],
    });
    expect(track.movement(598000, 602000)?.observedMs, 2000);
    expect(track.movement(598001, 601999), isNull);
    expect(track.movement(1179999, 1199000)?.observedMs, 19000);
    expect(track.movement(1200000, 1210000), isNull);
  });

  test('stale plan and draft cannot overwrite newer preparation after restart',
      () {
    final original = store.savePlan(plan())!;
    final version = store.savedPlan(id(1))!.editVersion;
    final draft = {
      'draftKey': id(1),
      'name': 'Unfinished',
      'blocks': original['blocks'],
      'baseVersion': version,
    };
    expect(store.saveDraft(draft, expected: (version: null)), isTrue);
    final receiptHash = trainingHash(original);
    expect(store.offer(id(1), target: watchA), 'offered');
    expect(store.markStored(id(1), 1, receiptHash, target: watchA), isTrue);
    expect(store.savedPlan(id(1))!.editVersion, version);
    final attended = store.savePlan(original,
        scheduledDay: '2027-01-03',
        updateMetadata: true,
        expected: (version: version));
    expect(attended, isNotNull);
    expect(trainingHash(attended), receiptHash);

    final restarted = TrainingStore(root);
    final retained = restarted.readDrafts().single;
    expect(retained['baseVersion'], version);
    expect(
        () => restarted.savePlan({...original, 'name': 'Stale'},
            expected: (version: retained['baseVersion'] as String)),
        throwsA(isA<StaleTrainingPlan>()));
    expect(restarted.savedPlan(id(1))!.scheduledDay, '2027-01-03');
    expect(restarted.savedPlan(id(1))!.name, original['name']);
    expect(restarted.preparationState(id(1), target: watchA), 'stored');

    expect(
        store.saveDraft({...draft, 'name': 'Newer'},
            expected: (version: trainingHash(retained))),
        isTrue);
    expect(
        restarted
            .discardDraft(id(1), expected: (version: trainingHash(retained))),
        isFalse);
    expect(
        restarted.saveDraft(draft, expected: (version: trainingHash(retained))),
        isFalse);
    expect(restarted.readDrafts().single['name'], 'Newer');
  });

  test('an interrupted initial save cannot read or save as an empty catalog',
      () {
    expect(store.readCatalog(), isEmpty);
    final staging = File('${root.path}/forref_training_plans_v1.json.tmp');
    staging.writeAsStringSync('partial');
    final restarted = TrainingStore(root);
    expect(restarted.readCatalog, throwsFormatException);
    expect(() => restarted.savePlan(plan()), throwsFormatException);
    expect(staging.readAsStringSync(), 'partial');
  });

  test('the complete ordered sequence includes the final recovery', () {
    final raw = plan();
    expect(knownTrainingDuration(raw['blocks'] as List), 36 * 60000);
    final original = parseTrainingPlan(raw)!;
    final result = TrainingRecording(completed(original, 11));
    expect(result.recorded, 36 * 60000);
    expect(result.planned, 36 * 60000);
    expect(result.recordedRepetitions, 6);
    final steps = expandTrainingPlan(original);
    expect(steps[12]['role'], 'recovery');
    expect(steps[12]['repeatIndex'], 6);
    expect(steps.last['role'], 'cooldown');
  });

  test('explicit manual completion keeps planned duration unbounded', () {
    final raw = plan([
      {'id': id(9), 'role': 'warmup', 'name': 'Dynamic mobility'},
      timed(10, 'work', 'Running', 10),
    ]);
    final original = parseTrainingPlan(raw)!;
    expect(knownTrainingDuration(original['blocks'] as List), isNull);
    final session = startTraining(original, id(11), start)!;
    final observed = endTraining({
      ...session,
      'confirms': <TrainingJson>[
        {'key': id(9), 'atUtc': start + 3000}
      ],
    }, start + 13000, 'completed')!;
    expect(store.saveExecution(observed), 'received');
    final recording = TrainingRecording(observed);
    expect(recording.planned, isNull);
    expect(recording.recorded, 13000);
    expect(recording.blocks.first.activeMs, 3000);
    expect(recording.blocks.first.completed, isTrue);
  });

  test('caps and invalid values come from the existing Watch contracts', () {
    final many = plan([
      for (var i = 0; i < 3; i++)
        group(20 + i, 30, [
          for (var n = 0; n < 6; n++)
            timed(100 + i * 6 + n, 'work', 'Running', 1),
        ]),
    ]);
    final large = plan([
      group(70, 28, [
        for (var n = 0; n < 6; n++) timed(300 + n, 'work', 'Running', 20),
      ]),
    ]);
    expect(watchCompatibility(large), 'storage');
    expect(store.savePlan(large), isNotNull);
    expect(store.offer(id(1), target: watchA), 'incompatible');
    expect(store.offeredPlans(target: watchA), isEmpty);
    expect(parseTrainingPlan(many), isNotNull);
    expect(watchCompatibility(many), 'steps');
    expect(parseTrainingPlan(plan([timed(7, 'work', 'Running', 0)])), isNull);
    expect(
        parseTrainingPlan(plan([
          group(7, 1, [timed(8, 'work', 'Running', 1)])
        ])),
        isNull);
    expect(
        parseTrainingPlan(plan([
          group(7, 2, [
            group(8, 2, [timed(9, 'work', 'Running', 1)])
          ])
        ])),
        isNull);
  });

  test('reopen drafts and plans offline; duplicate and archive independently',
      () {
    expect(
        store.saveDraft({'draftKey': id(1), 'name': '', 'blocks': []}), isTrue);
    final restarted = TrainingStore(root);
    expect(restarted.readDrafts().single['name'], '');
    expect(restarted.readCatalog(), isEmpty);
    final saved = restarted.savePlan(plan(),
        category: TrainingCategory.intervals,
        scheduledDay: '2027-01-03',
        updateMetadata: true)!;
    expect(restarted.discardDraft(id(1)), isTrue);
    expect(store.readDrafts(), isEmpty);
    expect(store.savedPlan(id(1))?.scheduledDay, '2027-01-03');
    final scheduleOnly = store.savePlan(saved,
        category: TrainingCategory.intervals,
        scheduledDay: '2027-01-07',
        updateMetadata: true)!;
    expect(trainingHash(scheduleOnly), trainingHash(saved));
    final duplicate = store.savePlan({...saved, 'planId': id(8)})!;
    expect(store.savedPlan(id(8))?.scheduledDay, isNull);
    expect(store.saveExecution(completed(saved, 12)), 'received');
    expect(duplicate['planId'], isNot(saved['planId']));
    expect(store.archive(id(1)), isTrue);
    expect(store.savedPlan(id(1))?.archived, isTrue);
    expect(store.savedPlan(id(8))?.archived, isFalse);
    expect(store.readExecutions().single['planId'], id(1));
  });

  test('Watch receipts are exact, target-bound, and replayable after restart',
      () {
    final first = store.savePlan(plan())!;
    final hash = trainingHash(first);
    expect(
        store.offer(id(1), target: watchA, expectedHash: 'wrong'), 'changed');
    expect(store.offeredPlans(target: watchA), isEmpty);
    expect(store.offer(id(1), target: watchA, expectedHash: hash), 'offered');
    expect(store.preparationState(id(1), target: watchA), 'offered');
    expect(store.offeredPlans(target: watchB), isEmpty);
    expect(store.offeredPlans(target: reassociated), isEmpty);
    expect(store.markStored(id(1), 1, hash, target: watchB), isFalse);
    expect(store.markStored(id(1), 1, 'wrong', target: watchA), isFalse);
    expect(
        TrainingStore(root).markStored(id(1), 1, hash, target: watchA), isTrue);
    expect(store.markStored(id(1), 1, hash, target: watchA), isTrue);
    expect(store.preparationState(id(1), target: watchA), 'stored');
    expect(store.preparationState(id(1), target: reassociated), 'local');
    expect(store.offer(id(1), target: watchA), 'stored');
    final second = store.savePlan({...first, 'name': 'Updated'})!;
    expect(second['revision'], 2);
    expect(store.preparationState(id(1), target: watchA), 'outdated');
    expect(store.markStored(id(1), 1, hash, target: watchA), isFalse);
    expect(store.offer(id(1), target: watchA), 'offered');
    expect(store.markStored(id(1), 2, trainingHash(second), target: watchA),
        isTrue);
  });

  test(
      'synced executions retain their original category and body after plan edits',
      () {
    final first = store.savePlan(plan(),
        category: TrainingCategory.intervals, updateMetadata: true)!;
    final original = completed(first, 11);
    expect(store.saveExecution(original), 'received');
    expect(store.saveExecution(original), 'duplicate');
    expect(store.saveExecution({...original, 'planName': 'Conflicting'}),
        'conflict');
    final second = store.savePlan(first,
        category: TrainingCategory.speed, updateMetadata: true)!;
    expect(second['revision'], 2);
    final newer = completed(second, 12);
    expect(store.saveExecution(newer), 'received');
    expect(store.executionCategory(original), TrainingCategory.intervals);
    expect(store.executionCategory(newer), TrainingCategory.speed);
    expect(store.readExecutions().map(canonicalJson),
        [canonicalJson(original), canonicalJson(newer)]);
  });

  test(
      'corrupt local catalog and recording files are not treated as fresh writable storage',
      () {
    final first = store.savePlan(plan())!;
    final plansFile = File('${root.path}/forref_training_plans_v1.json')
      ..writeAsStringSync('{');
    final resultsFile = File('${root.path}/forref_training_executions_v1.json')
      ..writeAsStringSync('[]]');
    expect(store.readCatalog, throwsFormatException);
    expect(() => store.savePlan(plan(null, 9)), throwsFormatException);
    expect(store.readExecutions, throwsFormatException);
    expect(store.saveExecution(completed(first, 11)), 'storage');
    expect(plansFile.readAsStringSync(), '{');
    expect(resultsFile.readAsStringSync(), '[]]');
  });

  test(
      'an interrupted group excludes incomplete repetitions and unobserved segments',
      () {
    final original = parseTrainingPlan(plan())!;
    var running = startTraining(original, id(11), start)!;
    running = pauseTraining(running, start + 100000)!;
    running = resumeTraining(running, start + 140000)!;
    final ended = endTraining(running, start + 40000 + 660000, 'ended-early')!;
    final review = TrainingRecording(ended);
    expect(review.completed, isFalse);
    expect(review.recorded, 660000);
    expect(review.recordedRepetitions, 1);
    expect(review.blocks[3].activeMs, 60000);
    expect(review.blocks[3].completed, isFalse);
    expect(review.blocks[4].activeMs, isNull);
    expect(review.measures.hrAvg, isNull);
    expect(review.track.hasFixes, isFalse);
    expect(store.saveExecution(ended), 'received');
    expect(
        store.saveExecution({
          ...ended,
          'end': {'atUtc': start + 700000, 'reason': 'completed'}
        }),
        'invalid');
  });

  test('GPS keeps recorded gaps, and sampled speed never uses unavailable time',
      () {
    final ended = completed(
        parseTrainingPlan(plan([timed(4, 'work', 'Running', 60)]))!, 11);
    final record = TrainingRecording({
      ...ended,
      'metrics': {
        'trackPoints': 4,
        'trackTruncated': true,
        'hrSamples': 2,
        'hrSum': 10,
        'hrMax': 180
      },
      'track': [
        [0, 0.0, 0.0],
        [2000, 0.0, 0.00005],
        null,
        [20000, 0.0, 0.00015],
        [24000, 0.0, 0.00025],
      ],
    });
    final sampled = record.movementFor(record.blocks.single)!;
    expect(record.track.segments.map((line) => line.length), [2, 2]);
    expect(record.track.partial, isTrue);
    expect(sampled.observedMs, 6000);
    expect(sampled.meters, closeTo(16.68, 0.1));
    expect(sampled.speedKmh, closeTo(10, 0.1));
    expect(record.track.movement(1000, 22000), isNull);
    expect(record.measures.hrAvg, isNull);
    expect(record.measures.hrMax, isNull);
  });

  test('comparison matches snapshots and refuses a percentage over zero', () {
    final saved = parseTrainingPlan(plan())!;
    final a = TrainingRecording(completed(saved, 11));
    final b = TrainingRecording(completed(saved, 12, at: start + 6000000));
    final c = TrainingRecording(
        completed(parseTrainingPlan(plan([timed(7, 'work', 'Run', 60)]))!, 13));
    expect(a.hasSameStructure(b), isTrue);
    expect(a.hasSameStructure(c), isFalse);
    expect(trainingDifference(120, 150), (absolute: 30, percent: 25));
    expect(trainingDifference(150, 120), (absolute: -30, percent: -20));
    expect(trainingDifference(0, 2), (absolute: 2, percent: null));
    expect(trainingDifference(null, 5), isNull);
  });

  test(
      'warm-ups link an exact immutable revision to one match without copying history',
      () {
    final saved = store.savePlan(plan())!;
    expect(store.assignWarmup('match-a', id(1)), isTrue);
    expect(store.assignWarmup('match-b', id(1)), isTrue);
    final revised = store.savePlan({...saved, 'name': 'New version'})!;
    expect(
        store.assignWarmup('match-c', id(1),
            expectedPlanHash: trainingHash(saved)),
        isFalse);
    final wrong = completed(revised, 12);
    final right = completed(saved, 13);
    expect(store.saveExecution(wrong), 'received');
    expect(store.saveExecution(right), 'received');
    expect(store.linkWarmupExecution('match-a', id(12)), isFalse);
    expect(store.linkWarmupExecution('match-a', id(13)), isTrue);
    expect(store.linkWarmupExecution('match-a', id(13)), isTrue);
    expect(store.linkWarmupExecution('match-b', id(13)), isFalse);
    expect(store.removeWarmup('match-a'), isFalse);
    expect(store.removeWarmup('match-b'), isTrue);
    final restarted = TrainingStore(root);
    expect(restarted.warmup('match-a')?.executionId, id(13));
    expect(restarted.warmup('match-a')?.planHash, trainingHash(saved));
    expect(restarted.warmup('match-b'), isNull);
    expect(restarted.readExecutions().length, 2);
    expect(restarted.readWarmupLinks(), {'match-a': id(13)});
    expect(restarted.readWarmupLinks(executions: []), {'match-a': id(13)});
    expect(
        () => restarted.readWarmupLinks(executions: [
              {...wrong, 'executionId': id(13)}
            ]),
        throwsFormatException);
  });
}
