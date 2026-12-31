import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/account/account_store.dart';
import 'package:referee_phone/app.dart';
import 'package:referee_phone/features/home/home_page.dart';
import 'package:referee_phone/features/home/home_dashboard.dart';
import 'package:referee_phone/features/matches/matches_page.dart';
import 'package:referee_phone/features/performance/performance_page.dart';
import 'package:referee_phone/features/training/training_pages.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';

void main() {
  testWidgets(
      'A, I, J · offline Home exposes the four tabs and an optional profile',
      (tester) async {
    final root = Directory.systemTemp.createTempSync('forref-home-widget-');
    final db = LocalMatchDatabase.memory();
    addTearDown(() async {
      await db.close();
      root.deleteSync(recursive: true);
    });
    await tester.runAsync(() async {
      await db.listNewestFirst();
      await tester.pumpWidget(RefereeApp(database: db, storageRoot: root));
      await db.listNewestFirst();
    });
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(tester.widget<HomeDashboard>(find.byType(HomeDashboard)).watchLabel,
        'No Watch Configured');
    expect(find.text('No watch paired · Pair a watch'), findsOneWidget);
    expect(find.text('New Match'), findsNWidgets(2));
    expect(find.byTooltip('My Account'), findsOneWidget);
    expect(find.byTooltip('Devices & Sync'), findsOneWidget);
    Future<void> select(String name) async {
      final overviewNav = find.byWidgetPredicate(
          (w) => w is PerformanceOverviewNavigation || w is HomeNavigation);
      await tester.tap(overviewNav.evaluate().isNotEmpty
          ? find.descendant(of: overviewNav, matching: find.text(name))
          : find.widgetWithText(NavigationDestination, name));
      await tester.pump();
      await tester.runAsync(() => db.listNewestFirst());
      await tester.pumpAndSettle();
    }

    // Search is available once the library contains a match.
    expect(await tester.runAsync(() => db.listNewestFirst()), isEmpty);
    final draft =
        await tester.runAsync(() => db.createMatchDraft(DateTime.now()));
    await select('Matches');
    expect(find.byType(MatchesPage), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey("match-search")));
    await tester.pumpAndSettle();
    final search = find.descendant(
        of: find.byType(MatchesPage), matching: find.byType(TextField));
    await tester.enterText(search, 'North');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await select('Training');
    expect(find.byType(TrainingPage), findsOneWidget);
    await select('Performance');
    expect(find.byType(PerformancePage), findsOneWidget);
    expect(
        AccountStore(root).saveProfile(
            const RefereeProfile(firstName: 'Ana', lastName: 'Pop'),
            year: DateTime.now().year),
        isTrue);
    await select('Home');
    expect(tester.widget<HomeDashboard>(find.byType(HomeDashboard)).profile,
        'Ana Pop');
    await select('Matches');
    expect(tester.widget<TextField>(search).controller!.text, 'North');
    await select('Home');
    final matches = await tester.runAsync(() => db.listNewestFirst());
    expect(matches!.single.matchId, draft!.matchId);
    expect(matches.single.events, isEmpty);
  });
}
