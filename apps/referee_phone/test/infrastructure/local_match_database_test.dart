import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/match_memory/configuration_frozen.dart';
import '../support/configuration_binding.dart';

void main() {
  late LocalMatchDatabase db;
  const codec = MatchJson();
  const reducer = EventReducer();
  const factory = EventFactory();
  const lifecycle = MatchLifecycle();

  setUp(() {
    db = LocalMatchDatabase.memory();
    bindStorageOnlyMatchWrites(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('a prepared match round-trips and a sporting document is refused',
      () async {
    final prepared = _readyMatch(DateTime.utc(2026, 9, 4, 10));
    await db.upsertMatch(prepared);
    final loaded = await db.getMatch(prepared.matchId);
    expect(loaded!.status, MatchStatus.ready);
    expect(loaded.events, isEmpty);
    expect(loaded.score.home, 0);

    final sporting = codec.fromJson(_canonicalMap());
    await expectLater(
      db.upsertMatch(sporting),
      throwsA(isA<ConfigurationFrozen>()),
    );
    expect(await db.getMatch(sporting.matchId), isNull);
    expect((await db.getMatch(prepared.matchId))!.events, isEmpty);
  });

  test('a legacy event rewrite is refused', () async {
    final now = DateTime.utc(2026, 9, 4, 10);
    var match = lifecycle.applyKickOff(_readyMatch(now), now);
    final goal = factory.create(
      eventId: 'g1',
      matchId: match.matchId,
      type: EventType.goal,
      periodId: PeriodId.firstHalf,
      matchTime: 12,
      now: now,
      data: const EventData(
        teamId: 'h',
        player: PlayerRef(playerId: 'p', isUnknown: false),
      ),
    );
    match = reducer.applyNewEvent(match, goal);
    await expectLater(
      db.upsertMatch(match),
      throwsA(isA<ConfigurationFrozen>()),
    );
    expect(await db.getMatch(match.matchId), isNull);
  });

  test('list is newest first', () async {
    final older = _readyMatch(DateTime.utc(2026, 9, 4, 9), id: 'old');
    final newer = _readyMatch(DateTime.utc(2026, 9, 4, 10), id: 'new');
    await db.upsertMatch(older);
    await db.upsertMatch(newer);

    final list = await db.listNewestFirst();
    expect(list.map((m) => m.matchId).toList(), ['new', 'old']);
  });

  test('missing match is null', () async {
    expect(await db.getMatch('nope'), isNull);
  });
}

Map<String, dynamic> _canonicalMap() {
  final file = _canonicalFile();
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

File _canonicalFile() {
  final fromApp = File('../../docs/examples/match-canonical.json');
  if (fromApp.existsSync()) return fromApp;
  final fromRepo = File('docs/examples/match-canonical.json');
  if (fromRepo.existsSync()) return fromRepo;
  throw StateError('docs/examples/match-canonical.json not found');
}

Match _readyMatch(DateTime now, {String id = 'm'}) {
  return Match(
    matchId: id,
    status: MatchStatus.ready,
    createdAt: now,
    updatedAt: now,
    date: '2026-09-04',
    teams: const Teams(
      home: Team(teamId: 'h', name: 'Home'),
      away: Team(teamId: 'a', name: 'Away'),
    ),
    settings: const MatchSettings(halfDurationSeconds: 2700),
    currentState: const MatchState(
      periodId: PeriodId.firstHalf,
      clockRunning: false,
      elapsedSeconds: 0,
    ),
    score: const Score(home: 0, away: 0),
  );
}
