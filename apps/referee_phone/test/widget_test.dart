import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/app.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/competition_rules/phone_match_capture_context.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/temporal/phone_temporal_evidence_store.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'support/configuration_binding.dart';

void main() {
  late LocalMatchDatabase db;
  late Directory temp;
  late MatchApplicationComposition composition;
  late PhoneCaptureIdentity identity;
  late PhoneMatchCaptureContext matchCaptureContext;
  late PhoneTemporalEvidenceStore evidence;

  setUp(() async {
    db = LocalMatchDatabase.memory();
    temp = await Directory.systemTemp.createTemp('referee_widget_');
    composition = await MatchApplicationComposition.open(storageRoot: temp);
    identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
    final rulesStore = MatchCompetitionRulesStore(temp);
    matchCaptureContext = PhoneMatchCaptureContext(
      identity: identity,
      rulesStore: rulesStore,
    );
    bindAppConfiguration(
      database: db,
      store: composition.boundary.durableStore,
      rulesStore: rulesStore,
    );
    evidence = PhoneTemporalEvidenceStore(storageRoot: temp);
  });

  tearDown(() async {
    await composition.close();
    await db.close();
    if (temp.existsSync()) {
      try {
        temp.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows may still hold the sqlite handle briefly.
      }
    }
  });

  Future<void> pumpUntilFound(
    WidgetTester tester,
    Finder finder, {
    int maxPumps = 50,
  }) async {
    for (var i = 0; i < maxPumps; i++) {
      if (finder.evaluate().isNotEmpty) {
        return;
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    fail('Timed out waiting for $finder');
  }

  Future<void> pumpUntilAnyFound(
    WidgetTester tester,
    List<Finder> finders, {
    int maxPumps = 50,
  }) async {
    for (var i = 0; i < maxPumps; i++) {
      for (final finder in finders) {
        if (finder.evaluate().isNotEmpty) {
          return;
        }
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    fail('Timed out waiting for any of $finders');
  }

  Future<void> pumpMatchesLoaded(WidgetTester tester, RefereeApp app) async {
    await tester.pumpWidget(app);
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
    });
    await tester.tap(find.widgetWithText(NavigationDestination, 'Matches'));
    await tester.pump();
    await tester.runAsync(() => db.listNewestFirst());
    await pumpUntilFound(tester, find.byType(FloatingActionButton));
  }

  RefereeApp testApp() {
    return RefereeApp(
      database: db,
      matchApplication: composition.boundary,
      captureIdentity: identity,
      matchCaptureContext: matchCaptureContext,
      temporalEvidence: evidence,
    );
  }

  Future<void> startNewMatchSetup(WidgetTester tester) async {
    await tester.tap(find.text('New Match'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await pumpUntilFound(tester, find.text('Match setup'));
  }

  Future<void> openPreparedMatch(WidgetTester tester) async {
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Home team'), 'North');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Away team'), 'South');
    final save = find.widgetWithText(FilledButton, 'Save match');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();
    await tester.runAsync(() => db.listNewestFirst());
    final matchCard = find.widgetWithText(Card, 'North');
    await pumpUntilFound(tester, matchCard);
    await tester.pumpAndSettle();
    await tester.tap(matchCard);
    await tester.pump();
    await tester.runAsync(() => db.listNewestFirst());
    await pumpUntilAnyFound(tester, [
      find.text('Match details'),
    ]);
  }

  testWidgets('shell builds', (tester) async {
    await pumpMatchesLoaded(tester, testApp());
    expect(find.widgetWithText(AppBar, 'Matches'), findsOneWidget);
  });

  testWidgets('Live Match shows the watch sentence and no officiating controls',
      (
    tester,
  ) async {
    await pumpMatchesLoaded(tester, testApp());

    await startNewMatchSetup(tester);
    expect(find.text('Match setup'), findsOneWidget);

    await openPreparedMatch(tester);
    expect(find.text('Match details'), findsOneWidget);
    expect(find.text('Kick-off'), findsNothing);
    expect(find.text('Goal'), findsNothing);
    expect(find.text('Full time'), findsNothing);

    final stored = await db.listNewestFirst();
    expect(stored, hasLength(1));
    // Saving confirms preparation separately from the legacy lifecycle.
    expect(stored.single.status, MatchStatus.setup);
    expect(
        (await db.readPreparation(stored.single.matchId))?.confirmed, isTrue);
    expect(stored.single.events, isEmpty);
    final matchId = stored.single.matchId;
    await tester.runAsync(() async {
      final records = await composition.boundary.durableStore
          .readCommittedForMatch(matchId);
      expect(records, isEmpty);
    });
  });

  testWidgets('English fallback localizations load', (tester) async {
    await pumpMatchesLoaded(tester, testApp());
    final l10n = AppLocalizations.of(
      tester.element(find.widgetWithText(AppBar, 'Matches')),
    );
    expect(l10n.newMatch, 'New Match');
  });
}
