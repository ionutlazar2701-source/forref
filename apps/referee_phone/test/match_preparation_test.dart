import 'dart:io';

import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/match_preparation/match_preparation.dart';
import 'package:referee_phone/match/new_match.dart';
import 'package:test/test.dart';

void main() {
  test('a valid fixture can omit crew, kit, squads and officials', () {
    final draft = newLocalMatch(DateTime(2026, 12, 8));
    const prepared = MatchPreparation(confirmed: true);
    expect(const MatchPreparation().accepts(draft), isTrue);
    expect(prepared.accepts(draft), isFalse);
    final fixture = draft.copyWith(
        teams: Teams(
      home: draft.teams.home.copyWith(name: 'North'),
      away: draft.teams.away.copyWith(name: 'South'),
    ));
    expect(prepared.accepts(fixture), isTrue);
    expect(
        prepared.accepts(fixture.copyWith(
          teams: Teams(
              home: fixture.teams.home,
              away: fixture.teams.away.copyWith(name: 'north')),
        )),
        isFalse);
  });

  test(
      'shirt numbers are unique inside their squad and independent across teams',
      () {
    final match = newLocalMatch(DateTime(2026, 12, 8));
    const one = Player(playerId: 'player-a', shirtNumber: 8, name: 'Alina');
    const two = Player(playerId: 'player-b', shirtNumber: 8, name: 'Ioana');
    const draft = MatchPreparation();
    expect(
        draft.accepts(match.copyWith(
            squads: const Squads(
          home: TeamSquad(players: [one]),
          away: TeamSquad(players: [two]),
        ))),
        isTrue);
    expect(
        draft.accepts(match.copyWith(
            squads: const Squads(
          home: TeamSquad(players: [one, two]),
        ))),
        isFalse);
    expect(
        draft.accepts(match.copyWith(
            squads: const Squads(
          home: TeamSquad(players: [one]),
          away: TeamSquad(players: [one]),
        ))),
        isFalse);
  });

  test('fixture metadata and roster templates survive reopening independently',
      () {
    final root = Directory.systemTemp.createTempSync('forref-prep-');
    addTearDown(() => root.deleteSync(recursive: true));
    final library = PreparationLibrary(root);
    const kit = (abbreviation: 'NTH', primary: '006633', secondary: 'FFFFFF');
    const original = LibraryTeam(
      id: 'template-1',
      name: 'North',
      kit: kit,
      players: [Player(playerId: 'player', shirtNumber: 8, name: 'Alina')],
      officials: [TeamOfficial('official', 'Ioana', 'Coach')],
    );
    library.saveTeam(original);
    library.saveProfile('Referee A');
    final reopened = PreparationLibrary(root);
    final selected = reopened.readTeams().single;
    expect(selected.players.single.name, 'Alina');
    expect(selected.officials.single.name, 'Ioana');
    expect(reopened.readProfile(), 'Referee A');
    final snapshot = MatchPreparation(
      confirmed: true,
      kickoffMinutes: 18 * 60 + 15,
      role: RefereeRole.assistant2,
      homeKit: selected.kit,
      homeOfficials: List.of(selected.officials),
    );
    reopened.saveTeam(const LibraryTeam(
      id: 'template-1',
      name: 'North',
      kit: emptyKit,
      players: [],
      officials: [],
    ));
    reopened.saveProfile('Referee B');
    final retained = MatchPreparation.fromJson(snapshot.toJson().map(
          (key, value) => MapEntry(key, value),
        ));
    expect(retained.homeKit, kit);
    expect(retained.homeOfficials.single.name, 'Ioana');
    expect(retained.kickoffMinutes, 1095);
    expect(retained.role, RefereeRole.assistant2);
    expect(reopened.readTeams().single.officials, isEmpty);
  });
}
