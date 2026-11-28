import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/app.dart';
import 'package:referee_phone/features/live_match/live_match_page.dart';
import 'package:referee_phone/features/match_setup/match_setup_page.dart';
import 'package:referee_phone/features/match_summary/match_summary_page.dart';
import 'package:referee_phone/features/matches/matches_page.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/competition_rules/phone_competition_format_choice.dart';
import 'package:referee_phone/infrastructure/competition_rules/phone_match_capture_context.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/infrastructure/temporal/phone_temporal_evidence_store.dart';
import 'package:referee_phone/match/new_match.dart';
import 'package:referee_phone/routing/app_router.dart';

void main() {
  late LocalMatchDatabase db;
  late Directory temp;
  late MatchApplicationComposition composition;
  late PhoneCaptureIdentity identity;
  late PhoneMatchCaptureContext matchCaptureContext;
  late PhoneTemporalEvidenceStore evidence;

  setUp(() async {
    db = LocalMatchDatabase.memory();
    temp = await Directory.systemTemp.createTemp('referee_hold_');
    composition = await MatchApplicationComposition.open(storageRoot: temp);
    identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
    matchCaptureContext = PhoneMatchCaptureContext(
      identity: identity,
      rulesStore: MatchCompetitionRulesStore(temp),
    );
    evidence = PhoneTemporalEvidenceStore(storageRoot: temp);
  });

  tearDown(() async {
    await composition.close();
    await db.close();
    if (temp.existsSync()) {
      temp.deleteSync(recursive: true);
    }
  });

  File rulesFile() => File('${temp.path}/forref_match_competition_rules.json');

  List<int>? rulesBytes() {
    final file = rulesFile();
    if (!file.existsSync()) return null;
    return file.readAsBytesSync();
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

  Future<void> pumpUntil(
    WidgetTester tester,
    bool Function() ready, {
    int maxPumps = 50,
  }) async {
    for (var i = 0; i < maxPumps; i++) {
      if (ready()) return;
      await tester.pump(const Duration(milliseconds: 50));
    }
    fail('Timed out waiting for the match list');
  }

  bool matchesIsCurrent(WidgetTester tester) {
    final matches = find.byType(MatchesPage);
    if (matches.evaluate().isEmpty) return false;
    final route = ModalRoute.of(tester.element(matches));
    return route?.isCurrent == true &&
        route?.settings.name == AppRouter.matches;
  }

  Future<void> waitUntilList(WidgetTester tester) async {
    await pumpUntil(tester, () => matchesIsCurrent(tester), maxPumps: 40);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
    });
  }

  Future<void> pumpMatches(WidgetTester tester) async {
    await tester.pumpWidget(testApp());
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
    });
    await pumpUntil(tester, () => find.text('Matches').evaluate().isNotEmpty);
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
  }

  Future<Match> storeMatch({
    required MatchStatus status,
    String home = 'Home FC',
    String away = 'Away FC',
    DateTime? updatedAt,
  }) async {
    final created = newLocalMatch(DateTime.utc(2026, 11, 28, 12));
    final match = created.copyWith(
      status: status,
      updatedAt: updatedAt ?? created.updatedAt,
      score: const Score(home: 1, away: 2),
      teams: Teams(
        home: created.teams.home.copyWith(name: home),
        away: created.teams.away.copyWith(name: away),
      ),
    );
    await db.upsertMatch(match);
    return (await db.getMatch(match.matchId))!;
  }

  List<String> squadIds(Match match) => [
        for (final player in match.squads.home.players) player.playerId,
        for (final player in match.squads.away.players) player.playerId,
      ];

  void expectUnchanged(Match before, Match after) {
    expect(after.status, before.status);
    expect(after.updatedAt, before.updatedAt);
    expect(after.score.home, before.score.home);
    expect(after.score.away, before.score.away);
    expect(after.teams.home.name, before.teams.home.name);
    expect(after.teams.away.name, before.teams.away.name);
    expect(squadIds(after), squadIds(before));
  }

  Future<void> openEditor(WidgetTester tester) async {
    await tester.tap(find.text('Setup'));
    await settle(tester);
    await pumpUntil(
      tester,
      () => find.text('Match setup').evaluate().isNotEmpty,
    );
    await tester.runAsync(() async {
      for (var i = 0; i < 40; i++) {
        if (rulesFile().existsSync()) return;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    expect(rulesFile().existsSync(), isTrue);
  }

  Future<Match> flipStatus(Match match, MatchStatus status) async {
    await db.upsertMatch(
      match.copyWith(
        status: status,
        updatedAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
        teams: Teams(
          home: match.teams.home.copyWith(name: 'SENTINEL'),
          away: match.teams.away,
        ),
      ),
    );
    return (await db.getMatch(match.matchId))!;
  }

  Future<void> expectRefused(Match sentinel, List<int>? rulesBefore) async {
    final after = (await db.getMatch(sentinel.matchId))!;
    expect(after.status, sentinel.status);
    expect(after.teams.home.name, 'SENTINEL');
    expect(after.updatedAt, sentinel.updatedAt);
    expect(squadIds(after), squadIds(sentinel));
    expect(rulesBytes(), rulesBefore);
  }

  String statusLabel(MatchStatus status) {
    return switch (status) {
      MatchStatus.ready => 'Ready',
      MatchStatus.live => 'Live',
      MatchStatus.paused => 'Paused',
      MatchStatus.halfTime => 'Half-time',
      MatchStatus.fullTime => 'Full time',
      MatchStatus.setup => 'Setup',
      MatchStatus.completed => 'Completed',
    };
  }

  for (final status in const [
    MatchStatus.ready,
    MatchStatus.live,
    MatchStatus.paused,
    MatchStatus.halfTime,
    MatchStatus.fullTime,
  ]) {
    testWidgets('$status row stays on the match list', (tester) async {
      final before = await storeMatch(status: status);
      await pumpMatches(tester);
      final rulesBefore = rulesBytes();

      await tester.tap(find.text(statusLabel(status)));
      await settle(tester);

      expect(matchesIsCurrent(tester), isTrue);
      expect(find.text('Match setup'), findsNothing);
      expect(find.text('Kick-off'), findsNothing);
      expect(find.byType(LiveMatchPage), findsNothing);
      expect(find.byType(MatchSetupPage), findsNothing);
      final after = (await db.getMatch(before.matchId))!;
      expectUnchanged(before, after);
      expect(rulesBytes(), rulesBefore);
    });
  }

  testWidgets('setup row still opens the editor', (tester) async {
    await storeMatch(status: MatchStatus.setup);
    await pumpMatches(tester);
    await tester.tap(find.text('Setup'));
    await settle(tester);
    await pumpUntil(
      tester,
      () => find.byType(MatchSetupPage).evaluate().isNotEmpty,
    );
    expect(find.text('Match setup'), findsOneWidget);
    expect(find.byType(LiveMatchPage), findsNothing);
  });

  testWidgets('completed row opens summary and back stays off live', (
    tester,
  ) async {
    await storeMatch(status: MatchStatus.completed);
    await pumpMatches(tester);
    await tester.tap(find.text('Completed'));
    await settle(tester);
    await pumpUntil(
      tester,
      () => find.byType(MatchSummaryPage).evaluate().isNotEmpty,
    );
    expect(find.text('Back to match'), findsOneWidget);
    expect(find.byType(LiveMatchPage), findsNothing);

    await tester.tap(find.text('Back to match'));
    await settle(tester);
    await waitUntilList(tester);
    expect(find.byType(LiveMatchPage), findsNothing);
    expect(find.byType(MatchSummaryPage), findsNothing);
    expect(find.text('Kick-off'), findsNothing);
  });

  testWidgets('save returns to the list and keeps setup status',
      (tester) async {
    await pumpMatches(tester);
    await tester.tap(find.text('New Match'));
    await settle(tester);
    await pumpUntil(
      tester,
      () => find.text('Match setup').evaluate().isNotEmpty,
    );
    await tester.enterText(find.byType(TextField).first, 'North');
    await tester.tap(find.text('Save match'));
    await settle(tester);
    await waitUntilList(tester);

    expect(find.text('Kick-off'), findsNothing);
    expect(find.text('Match setup'), findsNothing);
    expect(find.byType(LiveMatchPage), findsNothing);
    final stored = (await db.listNewestFirst()).single;
    expect(stored.status, MatchStatus.setup);
    expect(stored.teams.home.name, 'North');
  });

  Future<void> openSetupDirect(WidgetTester tester, String matchId) async {
    Navigator.of(tester.element(find.byType(MatchesPage))).pushNamed(
      AppRouter.matchSetup,
      arguments: matchId,
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('direct /setup for a live match writes nothing', (tester) async {
    final before = await storeMatch(status: MatchStatus.live, home: 'Side');
    final rulesBefore = rulesBytes();
    await pumpMatches(tester);
    await openSetupDirect(tester, before.matchId);
    final after = await tester.runAsync(() => db.getMatch(before.matchId));

    expect(matchesIsCurrent(tester), isTrue);
    expect(find.byType(MatchSetupPage), findsNothing);
    expect(find.text('Match setup'), findsNothing);
    expect(find.text('Kick-off'), findsNothing);
    expect(find.byType(LiveMatchPage), findsNothing);
    expectUnchanged(before, after!);
    expect(rulesBytes(), rulesBefore);
    expect(rulesFile().existsSync(), isFalse);
  });

  testWidgets('direct /setup for a completed match writes nothing', (
    tester,
  ) async {
    final before =
        await storeMatch(status: MatchStatus.completed, home: 'Side');
    await tester.runAsync(
      () => matchCaptureContext.rulesStore.saveForMatch(
        before.matchId,
        PhoneCompetitionFormatChoice.noAdditionalPlayingPeriods.toRulesContext(
          penaltyShootOutAfterMatchEnd: false,
        ),
      ),
    );
    final rulesBefore = rulesBytes();
    await pumpMatches(tester);
    await openSetupDirect(tester, before.matchId);
    final after = await tester.runAsync(() => db.getMatch(before.matchId));

    expect(matchesIsCurrent(tester), isTrue);
    expect(find.byType(MatchSetupPage), findsNothing);
    expect(find.text('Match setup'), findsNothing);
    expect(find.text('Kick-off'), findsNothing);
    expect(find.byType(LiveMatchPage), findsNothing);
    expectUnchanged(before, after!);
    expect(rulesBytes(), rulesBefore);
    final decoded =
        jsonDecode(utf8.decode(rulesBytes()!)) as Map<String, Object?>;
    expect(decoded.containsKey(before.matchId), isTrue);
  });

  for (final status in [MatchStatus.live, MatchStatus.completed]) {
    testWidgets('save after status becomes $status does not write', (
      tester,
    ) async {
      final opened = await storeMatch(
        status: MatchStatus.setup,
        home: 'Original',
      );
      await pumpMatches(tester);
      await openEditor(tester);
      final rulesBefore = rulesBytes();
      final sentinel = await flipStatus(opened, status);

      await tester.enterText(find.byType(TextField).first, 'Typed');
      await tester.tap(find.text('Save match'));
      await settle(tester);
      await waitUntilList(tester);

      await expectRefused(sentinel, rulesBefore);
      expect(find.text('Kick-off'), findsNothing);
      expect(find.byType(LiveMatchPage), findsNothing);
    });
  }

  testWidgets('add player after status leaves setup does not write', (
    tester,
  ) async {
    final opened = await storeMatch(status: MatchStatus.setup);
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpMatches(tester);
    await openEditor(tester);
    final rulesBefore = rulesBytes();
    final sentinel = await flipStatus(opened, MatchStatus.live);

    await tester.tap(find.widgetWithText(TextButton, 'Add player').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(FilledButton, 'Add player'));
    await settle(tester);
    await waitUntilList(tester);

    await expectRefused(sentinel, rulesBefore);
    expect(find.byType(LiveMatchPage), findsNothing);
  });

  testWidgets('format change after status leaves setup does not write', (
    tester,
  ) async {
    final opened = await storeMatch(status: MatchStatus.setup);
    await pumpMatches(tester);
    await openEditor(tester);
    final rulesBefore = rulesBytes();
    final sentinel = await flipStatus(opened, MatchStatus.live);

    await tester.tap(
      find.text('Standard — no additional playing periods'),
    );
    await settle(tester);
    await waitUntilList(tester);

    await expectRefused(sentinel, rulesBefore);
    expect(find.byType(LiveMatchPage), findsNothing);
  });

  testWidgets('production routes do not build the live page', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (builderContext) {
            context = builderContext;
            return const SizedBox();
          },
        ),
      ),
    );
    final cases = [
      const RouteSettings(name: AppRouter.liveMatch, arguments: 'match-1'),
      const RouteSettings(name: AppRouter.liveMatch),
      const RouteSettings(name: '/not-a-production-route'),
    ];
    for (final settings in cases) {
      final route =
          AppRouter.onGenerateRoute(settings)! as MaterialPageRoute<void>;
      final page = route.builder(context);
      expect(page, isA<MatchesPage>());
      expect(page.runtimeType, isNot(LiveMatchPage));
    }
  });

  test('only the dormant page constructs LiveMatchPage', () {
    final hits = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      const pageType = 'LiveMatchPage';
      if (!entity.readAsStringSync().contains('$pageType(')) continue;
      final slash = entity.path.replaceAll('\\', '/');
      const marker = 'lib/';
      final index = slash.lastIndexOf(marker);
      hits.add(index == -1 ? slash : slash.substring(index));
    }
    expect(
      hits,
      ['lib/features/live_match/live_match_page.dart'],
    );
  });
}
