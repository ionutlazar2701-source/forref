import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/features/performance/performance_page.dart';
import 'package:referee_phone/features/training/training_pages.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';
import 'package:referee_phone/training/training_session.dart';
import 'package:referee_phone/training/training_store.dart';

void main() {
  testWidgets(
      'recorded training supports period, methodology and source drill-down',
      (tester) async {
    final root =
        Directory.systemTemp.createTempSync('forref-performance-widget-');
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
      'name': 'Afternoon intervals',
      'blocks': [
        {
          'id': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
          'role': 'work',
          'name': 'Running',
          'durationMs': 60000
        },
      ],
    })!;
    final start =
        DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch;
    final execution = endTraining(
        startTraining(plan, 'cccccccc-cccc-4ccc-8ccc-cccccccccccc', start)!,
        start + 60000,
        'completed')!;
    expect(store.saveExecution(execution), 'received');

    await tester.runAsync(() async {
      await db.listNewestFirst();
      await tester.pumpWidget(AppScope(
        database: db,
        locale: locale,
        storageRoot: root,
        sync: sync,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PerformancePage(),
        ),
      ));
      await db.listNewestFirst();
    });
    await tester.pumpAndSettle();
    expect(
        find.text(
            PerformancePage.refinedOverview ? 'PERFORMANCE' : 'Performance'),
        findsOneWidget);
    sync.trainingReceipts.value++;
    await tester.runAsync(() => db.listNewestFirst());
    await tester.pumpAndSettle();
    if (PerformancePage.refinedOverview) {
      await tester.tap(find.byKey(const ValueKey('performance-period')));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Last 8 weeks'));
    await tester.pumpAndSettle();
    if (PerformancePage.refinedOverview) {
      expect(find.byTooltip('Devices & Sync'), findsOneWidget);
      expect(find.byTooltip('My Account'), findsOneWidget);
      final selected = find.ancestor(
        of: find.text('Last 8 weeks'),
        matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.selected == true),
      );
      expect(selected, findsOneWidget);
      await tester.tap(find.text('Physical'));
      await tester.pumpAndSettle();
      expect(find.text('1 min'), findsOneWidget);
      expect(find.text('— bpm'), findsOneWidget);
      sync.noteLink('offline');
      await tester.pumpAndSettle();
      expect(find.text('Offline · saved measurements'), findsOneWidget);
      expect(find.text('1 min'), findsOneWidget);
      final sources = find.text('View sources and coverage');
      await tester.ensureVisible(sources);
      await tester.pumpAndSettle();
      await tester.tap(sources);
      await tester.pumpAndSettle();
      expect(find.text('SOURCES AND COVERAGE'), findsOneWidget);
      expect(find.text('Measured duration, separate from planned duration'),
          findsOneWidget);
      Navigator.of(tester.element(find.text('SOURCES AND COVERAGE'))).pop();
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, 800));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Officiating'));
      await tester.pumpAndSettle();
      expect(find.text('No matches recorded in the selected period.'),
          findsOneWidget);
      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      expect(find.text('Last 8 weeks'), findsOneWidget);
    } else {
      expect(
          tester
              .widget<ChoiceChip>(
                  find.widgetWithText(ChoiceChip, 'Last 8 weeks'))
              .selected,
          isTrue);
    }
    final overview = find.byType(Scrollable).first;
    final training = PerformancePage.refinedOverview
        ? find.byKey(const ValueKey('metric-training'))
        : find.text('Training Performance');
    await tester.scrollUntilVisible(training, 260, scrollable: overview);
    await tester.pumpAndSettle();
    await tester.tap(training);
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Last 8 weeks'))
            .selected,
        isTrue);
    final recorded = find.text('Recorded training duration').first;
    await tester.ensureVisible(recorded);
    await tester.tap(recorded);
    await tester.pumpAndSettle();
    expect(find.text('Afternoon intervals'), findsOneWidget);
    await tester.ensureVisible(find.text('Afternoon intervals'));
    await tester.tap(find.text('Afternoon intervals'));
    await tester.pumpAndSettle();
    expect(find.byType(TrainingSessionPage), findsOneWidget);
    expect(find.text('RECORDED SESSION'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sources and coverage'));
    await tester.pumpAndSettle();
    expect(find.text('Session Details'), findsOneWidget);
    expect(store.readExecutions().length, 1);
  });
}
