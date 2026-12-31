import 'dart:io';
import 'package:flutter/services.dart';
import 'package:referee_phone/precision.dart' show precisionTheme;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';
import 'package:referee_phone/physical/metrics.dart';
import 'package:referee_phone/physical/notes.dart';
import 'package:referee_phone/physical/pages.dart';
import 'package:referee_phone/physical/series.dart';
import 'package:referee_phone/physical/session.dart';
import 'package:referee_phone/physical/timeline.dart';
import 'package:referee_phone/training/training_review.dart';
import 'package:referee_phone/training/training_session.dart';
import 'package:referee_phone/training/training_store.dart';

Session sample(
        {List<Beat> beats = const [],
        List<Edge> motion = const [],
        List<Phase> phases = const [],
        List<Window> stops = const []}) =>
    Session(
        id: '152',
        name: 'Intervale',
        start: DateTime(2026, 1, 1).millisecondsSinceEpoch,
        span: 180000,
        active: 180000,
        phases: phases,
        beats: beats,
        motion: motion,
        stops: stops,
        device: 'Amazfit Bip 6');
Edge edge(int i, int cm) => (from: i * 1000, to: (i + 1) * 1000, cm: cm);

void main() {
  test(
      'physical coverage never fills gaps and ignores unestablished references',
      () {
    final s = sample(beats: [
      (ms: 0, bpm: 100),
      (ms: 1000, bpm: 160),
      (ms: 5000, bpm: 190),
      (ms: 16000, bpm: 180)
    ]);
    final m = Metrics(s, reference: 200);
    expect(m.mean, 148);
    expect(m.relative, 74);
    expect(m.high, 190);
    expect(m.low, 100);
    expect(m.heart.validMs, 5000);
    expect(m.heart.gaps.single.from, 5000);
    expect(m.hrTime, [0, 1000, 0, 0, 4000, 0]);
    expect(m.distance, isNull);
    expect(m.fast, isNull);
    expect(Metrics(s, reference: 180).relative, isNull);
    expect(Metrics(sample()).low, isNull);
    expect(Metrics(sample()).avgSpeed, isNull);
    expect(observed([null, null]), isNull);
    expect(observed([null, 0]), 0);
  });
  test(
      'bounded movement edges, zones, minimum effort duration and gap-safe intervals',
      () {
    expect(movementEdges('0000rs0rs0dw').single, edge(0, 500));
    expect(() => movementEdges('0000rs0rszzz').toList(), throwsFormatException);
    final m = Metrics(sample(motion: [
      edge(0, 500),
      edge(1, 500),
      edge(2, 100),
      edge(3, 700),
      edge(4, 700),
      edge(6, 600),
      edge(7, 600),
      edge(9, 750)
    ]));
    expect(m.fast, hasLength(3));
    expect(m.sprints!.single.meters, 14);
    expect(m.interval, 1000);
    expect(m.fast!.last.interval, isNull);
    expect(m.fast!.first.to, 2000);
    expect(m.highDistance, 10);
    expect(m.sprintDistance, 21.5);
    expect(m.movement.validMs, 8000);
    expect(m.peak, 27);
    expect(m.perMinute, closeTo(m.distance! * 7.5, 0.01));
    expect(m.avgSpeed, closeTo(m.distance! * 3.6 / 8, 0.01));
    expect(m.speedTime.reduce((a, b) => a + b), 8000);
    expect(Metrics(sample(motion: [edge(0, 0), edge(1, 0)])).distance, 0);
    expect(Metrics(sample(motion: [edge(0, 700)])).fast, isNull);
  });
  test(
      'HRR uses observed times only, including incomplete transitions and pauses',
      () {
    const recovery = Phase('P', 10000, 70000, kind: 'recovery');
    const phases = [
      Phase('Work', 0, 10000),
      recovery,
      Phase('Work', 70000, 180000)
    ];
    const beats = [
      (ms: 10000, bpm: 180),
      (ms: 41000, bpm: 150),
      (ms: 70000, bpm: 145),
      (ms: 130000, bpm: 140)
    ];
    final r = Recovery(sample(phases: phases, beats: beats), recovery);
    expect(r.reduction(30), 30);
    expect(r.reduction(60), isNull);
    expect(r.reduction(120), isNull);
    final interrupted = Recovery(
        sample(phases: phases, beats: beats, stops: [(from: 13000, to: 15000)]),
        recovery);
    expect(interrupted.reduction(30), isNull);
    expect(interrupted.interrupted, isTrue);
    const long = Phase('P', 10000, 140000, kind: 'recovery');
    final full =
        Recovery(sample(phases: [phases.first, long], beats: beats), long);
    expect(full.reduction(120), 40);
    expect(full.reduction(60), 35);
  });
  test('per-interval recovery overrides survive offline restart', () {
    final dir = Directory.systemTemp.createTempSync('physical-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final n = Notebook(dir);
    final s = sample(phases: const [
      Phase('A', 0, 10000),
      Phase('R1', 10000, 50000, kind: 'recovery'),
      Phase('B', 50000, 60000),
      Phase('R2', 60000, 100000, kind: 'recovery')
    ], beats: [
      (ms: 10000, bpm: 165),
      (ms: 40000, bpm: 149),
      (ms: 60000, bpm: 160),
      (ms: 90000, bpm: 143)
    ]);
    expect(s.brand, 'Amazfit');
    expect(n.save('context/${s.key}', {'recovery': 'passive'}), isTrue);
    expect(
        n.save('recovery/60000-100000/${s.key}', {'recovery': 'interrupted'}),
        isTrue);
    final r = Review(s, Notebook(dir)..read());
    expect(r.recoveryContext(s.phases[1]), 'passive');
    expect(r.recoveries.first.reduction(30), 16);
    expect(r.recoveries.last.interrupted, isTrue);
    expect(r.recoveries.last.reduction(30), isNull);
  });
  test('profile revisions, dated protocol, zero RPE and note persistence', () {
    final dir = Directory.systemTemp.createTempSync('physical-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final n = Notebook(dir);
    final s = sample(beats: [(ms: 0, bpm: 120), (ms: 1000, bpm: 150)]);
    expect(n.latest('rpe/${s.key}'), isNull);
    expect(
        n.save('profile',
            {'date': '2025-12-01', 'hrMax': '180', 'hrMaxSource': 'estimated'}),
        isTrue);
    expect(Review(s, n).m.relative, isNull);
    expect(
        n.save('profile',
            {'date': '2025-12-31', 'hrMax': '200', 'hrMaxSource': 'measured'}),
        isTrue);
    expect(
        n.save('profile',
            {'date': '2026-03-01', 'hrMax': '190', 'hrMaxSource': 'measured'}),
        isTrue);
    expect(n.save('rpe/${s.key}', {'rpe': '0'}), isTrue);
    expect(Review(s, n).rpe!.load(s), 0);
    n.save('rpe/${s.key}', {'rpe': '5.5', 'breathing': '3'});
    n.save('test/${s.key}',
        {'protocol': 'external', 'version': '2', 'from': '0', 'to': '1'});
    final saved = Notebook(dir)..read();
    final r = Review(s, saved);
    expect(saved.refs, hasLength(3));
    expect(r.m.relative, 60);
    expect(r.rpe!.load(s), 16.5);
    expect(r.evaluation!.mean, 120);
    expect(r.protocol, 'external · v2');
  });
  test(
      'TRAIN transfer admits series exactly once, rejects overlap, invalid and out-of-session samples',
      () {
    final dir = Directory.systemTemp.createTempSync('physical-train-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = TrainingStore(dir);
    final plan = store.savePlan({
      'schema': trainingPlanSchema,
      'planId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'revision': 1,
      'name': 'Intervals',
      'blocks': [
        {
          'id': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
          'role': 'work',
          'name': 'Run',
          'durationMs': 60000
        }
      ]
    })!;
    final execution = endTraining(
        startTraining(plan, 'cccccccc-cccc-4ccc-8ccc-cccccccccccc', 1000)!,
        61000,
        'completed')!;
    execution.addAll({
      'pulseV1': '003a',
      'pulsePartial': false,
      'motionV1': '0000rs0rs0dw',
      'motionPartial': false,
      'deviceV1': 'Bip 6'
    });
    expect(store.saveExecution(execution), 'received');
    expect(store.saveExecution(execution), 'duplicate');
    final s = Session.training(
        TrainingRecording(TrainingStore(dir).readExecutions().single));
    expect(s.motion.single, edge(0, 500));
    expect(s.beats.single.bpm, 148);
    expect(s.phases.single.duration, 60000);
    for (final invalid in ['0000rs0rs0dw0000rs0rs0dw', 'zzzzzz0rs0dw', '?']) {
      expect(
          validRecordedTraining({...execution, 'motionV1': invalid}), isFalse);
    }
  });
  testWidgets('timeline inspection, subjective entry and compact session view',
      (t) async {
    final root = Directory.systemTemp.createTempSync('physical-ui-');
    final db = LocalMatchDatabase.memory();
    final sync = WatchSyncCoordinator();
    final locale = ValueNotifier<Locale?>(const Locale('en'));
    addTearDown(() async {
      await db.close();
      sync.dispose();
      locale.dispose();
      root.deleteSync(recursive: true);
    });
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final session = sample(beats: [
      for (var i = 0; i < 180; i++)
        if (i < 70 || i > 86)
          (ms: 1000 * i, bpm: i < 60 ? 100 + i : 160 - (i - 60) ~/ 3)
    ], motion: [
      for (var i = 0; i < 180; i++)
        if (i < 70 || i > 86) edge(i, i < 50 ? 400 + (i % 8) * 45 : 125)
    ], phases: const [
      Phase('Run', 0, 60000, kind: 'work'),
      Phase('Recovery', 60000, 180000, kind: 'recovery')
    ]);
    await t.runAsync(() async {
      final font = FontLoader('FORREFOverviewInter');
      for (final file in [
        'inter-regular.ttf',
        'inter-semibold.ttf',
        'inter-bold.ttf'
      ]) {
        font.addFont(rootBundle.load('assets/performance/$file'));
      }
      await font.load();
      await (FontLoader('BarlowCondensed')
            ..addFont(
                rootBundle.load('assets/performance/BarlowCondensed-Bold.ttf')))
          .load();
      await (FontLoader('MaterialIcons')
            ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
          .load();
    });
    final key = GlobalKey();
    await t.pumpWidget(AppScope(
        database: db,
        sync: sync,
        locale: locale,
        storageRoot: root,
        child: RepaintBoundary(
            key: key,
            child: MaterialApp(
                theme: precisionTheme(Brightness.light),
                debugShowCheckedModeBanner: false,
                home: PhysicalSession(session,
                    history: History([session], {}, false))))));
    await t.pumpAndSettle();
    Future<void> proof(String file) async {
      final dest = Platform.environment['PHYSICAL_PROOF'];
      if (dest == null) return;
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dest/$file.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await proof('overview');
    await t.ensureVisible(find.text('Perceived exertion'));
    await t.tap(find.text('Perceived exertion'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).first, '6');
    await t.tap(find.text('Save locally'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.textContaining('18.0 AU'), -160,
        scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await proof('load');
    expect(
        (Notebook(root)..read()).latest('rpe/${session.key}')?.value('rpe'), 6);
    expect(find.textContaining('18.0 AU'), findsOneWidget);
    await t.scrollUntilVisible(find.byType(Timeline), 180,
        scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await proof('timeline');
    await t.tap(find.byTooltip('Next').first);
    await t.pumpAndSettle();
    expect(find.textContaining('2 / 326'), findsOneWidget);
    t.view.physicalSize = const Size(320, 568);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Segment comparison'), 200,
        scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await proof('comparison');
    await t.scrollUntilVisible(find.text('Data quality'), 240,
        scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);

    // Independent OFFICIATE review. Check H1/H2 selection across a break
    // and drill into a linked recording without counting it as a new match.
    await t.pumpWidget(const SizedBox.shrink());
    t.view.physicalSize = const Size(390, 844);
    locale.value = const Locale('ro');
    final match = Session(
        train: false,
        id: '152-M',
        name: 'Gazde – Oaspeți',
        start: session.start,
        span: 6300000,
        active: 5400000,
        device: 'Amazfit Bip 6',
        phases: const [
          Phase('H1', 0, 2700000, kind: 'play', official: 2700000),
          Phase('HT', 2700000, 3600000, kind: 'interval'),
          Phase('H2', 3600000, 6300000, kind: 'play', official: 2700000)
        ],
        beats: [
          for (var i = 0; i <= 6300; i++)
            (
              ms: i * 1000,
              bpm: i < 2700
                  ? 150 + i % 6
                  : i < 3600
                      ? 112
                      : 148 + i % 8
            )
        ],
        motion: [
          for (var i = 0; i < 6300; i += 2)
            if (i < 2700 || i >= 3600 && i < 6150)
              (
                from: i * 1000,
                to: i * 1000 + 2000,
                cm: i % 120 < 4 ? 1000 : 405
              )
        ]);
    final history = History([match], {match.id: session}, false);
    await t.pumpWidget(AppScope(
        database: db,
        sync: sync,
        locale: locale,
        storageRoot: root,
        child: RepaintBoundary(
            key: key,
            child: MaterialApp(
                locale: locale.value,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                theme: precisionTheme(Brightness.dark),
                debugShowCheckedModeBanner: false,
                home: PhysicalSession(match, history: history)))));
    await t.pumpAndSettle();
    expect(find.text('Analiză fizică'), findsOneWidget);
    expect(find.textContaining('Oficial 5400.000 s'), findsOneWidget);
    await proof('officiate');
    await t.scrollUntilVisible(find.text('Comparație segmente'), 250,
        scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    expect(find.textContaining('B · H2'), findsOneWidget);
    await proof('halves');
    await t.scrollUntilVisible(find.text('Încălzire'), -150,
        scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Încălzire'));
    await t.pumpAndSettle();
    expect(find.text('TRAIN'), findsOneWidget);
    expect(find.text('Intervale'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
      'Evolution reads stored sessions, protocol and date filters independently',
      (t) async {
    final root = Directory.systemTemp.createTempSync('physical-history-');
    final db = LocalMatchDatabase.memory();
    final store = TrainingStore(root);
    final sync = WatchSyncCoordinator()..trainingStore = store;
    final locale = ValueNotifier<Locale?>(const Locale('en'));
    addTearDown(() async {
      await db.close();
      sync.dispose();
      locale.dispose();
      root.deleteSync(recursive: true);
    });
    final plan = store.savePlan({
      'schema': trainingPlanSchema,
      'planId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'revision': 1,
      'name': 'Intervals',
      'blocks': [
        {
          'id': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
          'role': 'work',
          'name': 'Run',
          'durationMs': 60000
        }
      ]
    })!;

    final notes = Notebook(root);
    for (final d in [1, 13]) {
      final start =
          DateTime.now().subtract(Duration(days: d)).millisecondsSinceEpoch;
      final id = 'cccccccc-cccc-4ccc-8ccc-${d.toString().padLeft(12, "0")}';
      final x = endTraining(
          startTraining(plan, id, start)!, start + 60000, 'completed')!;
      x.addAll({
        'pulseV1': '003a',
        'pulsePartial': false,
        'motionV1': '0000rs0rs0dw',
        'motionPartial': false,
        'deviceV1': 'Bip 6'
      });
      expect(store.saveExecution(x), 'received');
      expect(
          notes.save('test/TRAIN/$id', {
            'protocol': 'Example',
            'version': '1',
            'intensity': '10 km/h',
            'from': '0',
            'to': '40'
          }),
          isTrue);
      expect(notes.save('rpe/TRAIN/$id', {'rpe': '5'}), isTrue);
    }
    await t.runAsync(() async {
      await db.listNewestFirst();
      await t.pumpWidget(AppScope(
          database: db,
          sync: sync,
          locale: locale,
          storageRoot: root,
          child: const MaterialApp(home: EvolutionPage(null))));
      for (var i = 0;
          i < 80 &&
              find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
          i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await t.pump();
      }
    });
    await t.pumpAndSettle();
    expect(find.text('n = 2 · FORREF-PPI/1'), findsOneWidget);
    await t.tap(find.text('28 days'));
    await t.pumpAndSettle();
    await t.tap(find.text('7 days').last);
    await t.pumpAndSettle();
    expect(find.text('n = 1 · FORREF-PPI/1'), findsOneWidget);
    expect(find.text('Insufficient observations for a trend.'), findsOneWidget);
    await t.tap(find.text('OFFICIATE'));
    await t.pumpAndSettle();
    expect(find.text('n = 0 · FORREF-PPI/1'), findsOneWidget);
    await t.tap(find.text('TRAIN'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Tests · defined interval'), 200,
        scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    expect(find.text('10 km/h'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
