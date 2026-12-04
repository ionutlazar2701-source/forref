import 'dart:io';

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
    await pumpUntilFound(tester, find.text('Matches'));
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

  Future<void> enterLiveMatch(WidgetTester tester) async {
    await tester.tap(find.text('Live Match'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await pumpUntilAnyFound(tester, [
      find.text('Kick-off'),
      find.text('Complete period start'),
      find.text('Match started'),
      find.text('Suspend match'),
    ]);
  }

  testWidgets('shell builds', (tester) async {
    await pumpMatchesLoaded(tester, testApp());
    expect(find.text('Matches'), findsOneWidget);
  });

  testWidgets('Live Match kick-off does not author a sporting record', (
    tester,
  ) async {
    await pumpMatchesLoaded(tester, testApp());

    await startNewMatchSetup(tester);
    expect(find.text('Match setup'), findsOneWidget);

    await enterLiveMatch(tester);
    expect(find.text('Kick-off'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Kick-off'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();
    expect(find.text('Kick-off was not saved'), findsWidgets);
    expect(find.text('Match started'), findsNothing);
    expect(find.text('Kick-off'), findsOneWidget);

    final stored = await db.listNewestFirst();
    expect(stored, hasLength(1));
    expect(stored.single.status, MatchStatus.ready);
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
      tester.element(find.text('Matches')),
    );
    expect(l10n.newMatch, 'New Match');
  });
}
