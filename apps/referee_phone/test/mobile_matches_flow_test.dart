import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/app.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/infrastructure/match_memory/match_configuration_boundary.dart';
import 'package:referee_phone/routing/app_router.dart';

void main() {
  testWidgets('save and reopen a prepared fixture without starting it',
      (tester) async {
    final root = Directory.systemTemp.createTempSync('forref-matches-widget-');
    final db = LocalMatchDatabase.memory();
    final composition =
        await MatchApplicationComposition.open(storageRoot: root);
    MatchConfigurationBoundary(
      database: db,
      store: composition.boundary.durableStore,
      rulesStore: MatchCompetitionRulesStore(root),
    ).bind();
    addTearDown(() async {
      await db.close();
      await composition.close();
      root.deleteSync(recursive: true);
    });

    await tester.pumpWidget(RefereeApp(database: db, storageRoot: root));
    await tester.runAsync(() async {
      await db.listNewestFirst();
    });
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-tab-1')));
    await tester.runAsync(() => db.listNewestFirst());
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Match'));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.text('MATCH PREPARATION'), findsOneWidget);
    await tester.tap(find.text('Save match'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a team name of up to 80 characters'), findsWidgets);
    Future<void> team(String side, String name) async {
      await tester.tap(find.text(side));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add team'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('team-name')), name);
      await tester.tap(find.text('Add and select'));
      await tester.pumpAndSettle();
    }

    await team('Home team', 'North');
    await team('Away team', 'South');
    await tester.tap(find.text('Save match'));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    final stored = await tester.runAsync(() => db.listNewestFirst());
    final match = stored!.single;
    expect(match.events, isEmpty);
    expect(match.teams.home.name, 'North');
    expect(find.text('Scheduled'), findsWidgets);
    await tester.tap(find.text('Completed'));
    await tester.pumpAndSettle();
    expect(find.text('North'), findsNothing);
    expect(find.text('No finished matches'), findsOneWidget);
    expect(find.text('New Match'), findsNothing);
    await tester.tap(find.text('Scheduled'));
    await tester.pumpAndSettle();
    expect(find.text('North'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('match-search')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Unknown team');
    await tester.pumpAndSettle();
    expect(find.text('North'), findsNothing);
    await tester.enterText(find.byType(TextField), 'south');
    await tester.pumpAndSettle();
    expect(find.text('North'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.text('North'));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.text('MATCH DETAILS'), findsWidgets);
    expect(find.text('Kick-off'), findsNothing);
    expect(find.text('Start match'), findsNothing);
    final context = tester.element(find.byType(Scaffold));
    await tester.runAsync(() async {
      AppScope.of(context).sync.rehearsalReceipts.value++;
      await db.listNewestFirst();
    });
    await tester.pumpAndSettle();
    final overview = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    await tester.scrollUntilVisible(find.text('Edit match'), 250,
        scrollable: overview.first);
    expect(find.text('Send to watch'), findsOneWidget);

    Navigator.of(context)
        .pushNamed(AppRouter.liveMatch, arguments: match.matchId);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.text('MATCH DETAILS'), findsWidgets);
    expect(find.text('Kick-off'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
