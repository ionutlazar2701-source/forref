import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/features/training/training_pages.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';
import 'package:referee_phone/training/training_session.dart';
import 'package:referee_phone/training/training_store.dart';

class _MeasuredStore extends TrainingStore {
  _MeasuredStore(super.root);
  int catalogs = 0;
  int histories = 0;

  @override
  List<SavedTraining> readCatalog() {
    catalogs++;
    return super.readCatalog();
  }

  @override
  List<TrainingJson> readExecutions() {
    histories++;
    return super.readExecutions();
  }
}

void main() {
  late TrainingStore store;
  late WatchSyncCoordinator sync;
  late LocalMatchDatabase database;
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('forref-train-widget-');
    store = TrainingStore(root);
    sync = WatchSyncCoordinator()..trainingStore = store;
    database = LocalMatchDatabase.memory();
    addTearDown(() async {
      sync.dispose();
      await database.close();
      root.deleteSync(recursive: true);
    });
  });

  Widget application(Widget home) => AppScope(
        database: database,
        locale: ValueNotifier(const Locale('en')),
        sync: sync,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      );

  testWidgets('typing and returning from a training plan reuse the same reads',
      (tester) async {
    final measured = _MeasuredStore(root);
    sync.trainingStore = measured;
    measured.savePlan({
      'schema': trainingPlanSchema,
      'planId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'revision': 1,
      'name': 'Running plan',
      'blocks': [
        {
          'id': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
          'role': 'work',
          'name': 'Run',
          'durationMs': 60000
        },
      ],
    });
    await tester.pumpWidget(application(const TrainingPlansPage()));
    final field = find.byType(TextField).first;
    for (final query in ['X', 'Run', 'Running']) {
      await tester.enterText(field, query);
      await tester.pumpAndSettle();
      expect(find.text('Running plan'),
          query == 'X' ? findsNothing : findsOneWidget);
    }
    await tester.tap(find.text('Running plan'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(measured.catalogs, 1);
    expect(measured.histories, 1);
  });

  testWidgets('Train saves a plan from the real builder without a watch',
      (tester) async {
    await tester.pumpWidget(application(const TrainingPage()));
    await tester.tap(find.text('New Training'));
    await tester.pumpAndSettle();
    expect(find.text('Training Builder'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Plan name'), 'Offline intervals');
    await tester.tap(find.text('Category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Intervals').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add block'));
    await tester.tap(find.text('Add block'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('00:30'));
    await tester.tap(find.text('00:30'));
    final submitBlock = find.widgetWithText(FilledButton, 'Add block');
    await tester.scrollUntilVisible(submitBlock, 120,
        scrollable: find
            .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down)
            .first);
    await tester.tap(submitBlock);
    await tester.pumpAndSettle();
    expect(find.text('Planned 00:30'), findsOneWidget);
    await tester.ensureVisible(find.text('Save Draft'));
    await tester.tap(find.text('Save Draft'));
    await tester.pumpAndSettle();
    expect(store.readDrafts().single['name'], 'Offline intervals');
    await tester.tap(find.text('Save Session'));
    await tester.pumpAndSettle();
    expect(find.text('Training Plan Details'), findsOneWidget);
    expect(store.readDrafts(), isEmpty);
    expect(store.readCatalog().single.name, 'Offline intervals');
    expect(store.readExecutions(), isEmpty);
  });

  testWidgets('history shows two recordings and opens a descriptive comparison',
      (tester) async {
    final plan = store.savePlan({
      'schema': trainingPlanSchema,
      'planId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'revision': 1,
      'name': 'Recorded intervals',
      'blocks': [
        {
          'id': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
          'role': 'work',
          'name': 'Running',
          'durationMs': 60000,
        },
      ],
    })!;
    const start = 1730000000000;
    for (final (id, offset, duration) in [
      ('cccccccc-cccc-4ccc-8ccc-cccccccccccc', 0, 60000),
      ('dddddddd-dddd-4ddd-8ddd-dddddddddddd', 100000, 30000),
    ]) {
      final recording = endTraining(
          startTraining(plan, id, start + offset)!,
          start + offset + duration,
          duration == 60000 ? 'completed' : 'ended-early')!;
      expect(store.saveExecution(recording), 'received');
    }
    await tester.pumpWidget(application(const TrainingHistoryPage()));
    expect(find.text('Recorded intervals'), findsNWidgets(2));
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(Checkbox).last);
    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Compare Sessions (2/2)'));
    await tester.tap(find.text('Compare Sessions (2/2)'));
    await tester.pumpAndSettle();
    expect(find.text('Reference Session'), findsWidgets);
    expect(find.text('Comparison Session'), findsWidgets);
    await tester.scrollUntilVisible(
        find.text('Difference +30.0 s · +100.0%'), 180);
    expect(find.text('Difference +30.0 s · +100.0%'), findsOneWidget);
  });
}
