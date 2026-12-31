import 'dart:io';

import 'package:drift/native.dart';
import 'package:forref_match_core/forref_match_core.dart' as core;
import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/match_memory/configuration_frozen.dart';
import 'package:referee_phone/infrastructure/match_preparation/match_preparation.dart';
import 'package:test/test.dart';

const phone = '11111111-1111-4111-8111-111111111111';
const watch = '22222222-2222-4222-8222-222222222222';
const association = '33333333-3333-4333-8333-333333333333';

void main() {
  test('an editor cannot replace a newer match or rules snapshot', () async {
    final database = LocalMatchDatabase.memory()
      ..bindConfigurationCommit(
        (_, save) => save(),
        preparation: (_, __, save) => save(),
      );
    addTearDown(database.close);
    final draft = await database.createMatchDraft(DateTime(2026, 12, 8));
    final id = draft.matchId;
    final opened = (await database.readPreparationSnapshot(id))!;
    const rules = core.CompetitionRulesContext(
      rulesetId: 'ifab',
      additionalPlayingPhase: core.AdditionalPlayingPhaseDisposition.unresolved,
    );
    const updatedRules = core.CompetitionRulesContext(
      rulesetId: 'ifab',
      additionalPlayingPhase:
          core.AdditionalPlayingPhaseDisposition.additionalPlayingPhaseRequired,
      penaltyShootOutAfterMatchEnd: true,
    );
    const prep = MatchPreparation(kickoffMinutes: 600);
    const newer = MatchPreparation(kickoffMinutes: 660);
    await database.savePreparation(opened.match, prep, rules, expected: opened);
    final first = (await database.readPreparationSnapshot(id))!;
    await database.savePreparation(first.match, newer, updatedRules,
        expected: first);
    await expectLater(
        database.savePreparation(
            first.match.copyWith(venue: 'Stale'), prep, rules, expected: first),
        throwsA(isA<ConfigurationFrozen>()
            .having((error) => error.reason, 'reason', 'preparation-stale')));
    final current = (await database.readPreparationSnapshot(id))!;
    expect(current.match.venue, isNull);
    expect(current.match.events, isEmpty);
    expect(current.preparation?.kickoffMinutes, 660);
    expect((await database.readMatchDocumentOrigin(id))?.additionalPlayingPhase,
        'ADDITIONAL_PLAYING_PHASE_REQUIRED');
  });

  test(
      'configuration and copied metadata reopen offline and an issued document freezes them',
      () async {
    final directory =
        Directory.systemTemp.createTempSync('forref-mobile-match-');
    final file = File('${directory.path}/matches.sqlite');
    LocalMatchDatabase open() => LocalMatchDatabase(NativeDatabase(file))
      ..bindConfigurationCommit(
        (_, save) => save(),
        preparation: (_, __, save) => save(),
      )
      ..bindMatchDocumentIssuance(({
        required matchId,
        required recipientInstallationId,
        required principalId,
        required issuerInstallationId,
        required associationId,
        required seal,
      }) =>
          seal());
    var database = open();
    addTearDown(() async {
      await database.close();
      directory.deleteSync(recursive: true);
    });
    final draft = await database.createMatchDraft(DateTime(2026, 12, 8));
    final fixture = draft.copyWith(
      competition: 'League',
      date: '2026-12-10',
      teams: Teams(
        home: draft.teams.home.copyWith(name: 'North'),
        away: draft.teams.away.copyWith(name: 'South'),
      ),
      squads: const Squads(
          home: TeamSquad(players: [
        Player(playerId: 'player-1', shirtNumber: 8, name: 'Alina'),
      ])),
      crew: const Crew(assistant1: CrewMember(name: 'Ioana')),
    );
    const rules = core.CompetitionRulesContext(
      rulesetId: 'ifab',
      additionalPlayingPhase:
          core.AdditionalPlayingPhaseDisposition.additionalPlayingPhaseRequired,
      penaltyShootOutAfterMatchEnd: true,
    );
    const prepared = MatchPreparation(
      confirmed: true,
      kickoffMinutes: 1095,
      role: RefereeRole.assistant1,
      homeKit: (abbreviation: 'NTH', primary: '006633', secondary: 'FFFFFF'),
      homeOfficials: [TeamOfficial('official-1', 'Coach A', 'Coach')],
    );
    Future<core.MatchDocumentV1> issue() => database.issueMatchDocument(
          matchId: draft.matchId,
          recipientInstallationId: watch,
          issuerInstallationId: phone,
          associationId: association,
          principalId: 'referee',
        );

    await database.savePreparation(fixture, const MatchPreparation(), rules,
        expected: (await database.readPreparationSnapshot(fixture.matchId))!);
    await expectLater(issue(), throwsA(isA<ConfigurationFrozen>()));
    await database.savePreparation(fixture, prepared, rules,
        expected: (await database.readPreparationSnapshot(fixture.matchId))!);
    await database.close();
    database = open();

    final restored = (await database.getMatch(fixture.matchId))!;
    expect(restored.matchId, fixture.matchId);
    expect(restored.date, '2026-12-10');
    expect(restored.squads.home.players.single.name, 'Alina');
    expect(restored.crew.assistant1?.name, 'Ioana');
    expect(restored.events, isEmpty);
    expect(await database.canEditPreparation(restored), isTrue);
    expect((await database.readPreparation(fixture.matchId))?.toJson(),
        prepared.toJson());
    expect(
        (await database.readMatchDocumentOrigin(fixture.matchId))
            ?.additionalPlayingPhase,
        'ADDITIONAL_PLAYING_PHASE_REQUIRED');
    final document = await issue();
    final issued = (await database.readPreparationSnapshot(fixture.matchId))!;
    expect(await database.canEditPreparation(restored), isFalse);
    await expectLater(
      database.savePreparation(
          restored.copyWith(venue: 'Changed'), prepared, rules,
          expected: issued),
      throwsA(isA<ConfigurationFrozen>()),
    );
    expect((await database.getMatch(fixture.matchId))?.venue, isNull);
    expect((await issue()).canonical, document.canonical);
  });
}
