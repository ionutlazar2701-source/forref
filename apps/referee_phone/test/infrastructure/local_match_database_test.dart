import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:sqlite3/sqlite3.dart';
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

  test('direct table writes leave a historical legacy match unchanged',
      () async {
    final dir = await Directory.systemTemp.createTemp('legacy_direct_');
    addTearDown(() async {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final file = File('${dir.path}/legacy.sqlite');
    final created = LocalMatchDatabase(NativeDatabase(file));
    bindStorageOnlyMatchWrites(created);
    final now = DateTime.utc(2026, 9, 4, 10);
    final prepared = _readyMatch(now, id: 'hist');
    await created.upsertMatch(prepared);
    await created.close();

    var sporting = lifecycle.applyKickOff(prepared, now);
    sporting = reducer.applyNewEvent(
      sporting,
      factory.create(
        eventId: 'g1',
        matchId: sporting.matchId,
        type: EventType.goal,
        periodId: PeriodId.firstHalf,
        matchTime: 12,
        now: now,
        data: const EventData(
          teamId: 'h',
          player: PlayerRef(playerId: 'p', isUnknown: false),
        ),
      ),
    );
    final raw = sqlite3.open(file.path);
    raw.execute(
      'UPDATE matches SET status = ?, score_home = ?, score_away = ?, document_json = ? WHERE match_id = ?',
      [
        sporting.status.jsonValue,
        sporting.score.home,
        sporting.score.away,
        jsonEncode(codec.documentToJson(sporting)),
        sporting.matchId,
      ],
    );
    raw.execute(
      'INSERT INTO match_events (event_id, match_id, sort_order, event_json) VALUES (?, ?, ?, ?)',
      [
        sporting.events.single.eventId,
        sporting.matchId,
        0,
        jsonEncode(codec.eventToJson(sporting.events.single)),
      ],
    );
    raw.close();

    final historical = LocalMatchDatabase(NativeDatabase(file));
    addTearDown(historical.close);
    bindStorageOnlyMatchWrites(historical);
    final before = await historical.getMatch('hist');
    expect(before!.status, MatchStatus.live);
    expect(before.events, hasLength(1));
    expect(before.score.home, sporting.score.home);

    final companion = MatchesCompanion.insert(
      matchId: 'other',
      status: 'live',
      date: '2026-09-04',
      createdAt: now,
      updatedAt: now,
      scoreHome: 3,
      scoreAway: 0,
      syncState: 'local',
      documentJson: '{}',
    );
    await expectLater(
      historical.into(historical.matches).insert(companion),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await expectLater(
      (historical.update(historical.matches)
            ..where((row) => row.matchId.equals('hist')))
          .write(const MatchesCompanion(scoreHome: Value(9))),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await expectLater(
      (historical.delete(historical.matchEvents)
            ..where((row) => row.matchId.equals('hist')))
          .go(),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await expectLater(
      historical.customInsert(
        'INSERT INTO matches (match_id, status, date, created_at, updated_at, score_home, score_away, sync_state, document_json) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        variables: [
          Variable<String>('bypass'),
          Variable<String>('live'),
          Variable<String>('2026-09-04'),
          Variable<int>(0),
          Variable<int>(0),
          Variable<int>(1),
          Variable<int>(0),
          Variable<String>('local'),
          Variable<String>('{}'),
        ],
      ),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await expectLater(
      historical.customUpdate(
        'UPDATE matches SET score_home = 9 WHERE match_id = ?',
        variables: [Variable<String>('hist')],
      ),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await expectLater(
      historical.customStatement(
        "DELETE FROM match_events WHERE match_id = 'hist'",
      ),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await expectLater(
      historical.batch((batch) {
        batch.insert(historical.matches, companion);
      }),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await expectLater(
      historical.customStatement(
        "/* note */ UPDATE matches SET score_home = 7 WHERE match_id = 'hist'",
      ),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await expectLater(
      historical.customInsert(
        "/* note */ INSERT INTO matches (match_id, status, date, created_at, updated_at, score_home, score_away, sync_state, document_json) VALUES ('cmt', 'live', '2026-09-04', 0, 0, 4, 0, 'local', '{}')",
      ),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await expectLater(
      historical.customUpdate(
        "WITH noop(x) AS (SELECT 1) UPDATE matches SET score_home = 8 WHERE match_id = 'hist'",
      ),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await expectLater(
      historical
          .customSelect(
            "/* read */ DELETE FROM match_events WHERE match_id = 'hist'",
          )
          .get(),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await expectLater(
      historical.customWriteReturning(
        "WITH removed AS (DELETE FROM match_events WHERE match_id = 'hist' RETURNING event_id) SELECT event_id FROM removed",
      ),
      throwsA(isA<ConfigurationFrozen>()),
    );

    final entered = Completer<void>();
    final release = Completer<void>();
    historical.duringAuthorizedWriteForTest = () async {
      entered.complete();
      await release.future;
    };
    final preparedWrite = historical.upsertMatch(_readyMatch(now, id: 'prep'));
    await entered.future;
    await expectLater(
      historical.customStatement(
        "/* during */ DELETE FROM match_events WHERE match_id = 'hist'",
      ),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await expectLater(
      historical.into(historical.matches).insert(companion),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await expectLater(
      historical.customSelect('WITH x AS (SELECT 1) DELETE FROM matches').get(),
      throwsA(isA<ConfigurationFrozen>()),
    );
    release.complete();
    await preparedWrite;
    historical.duringAuthorizedWriteForTest = null;

    final storedPrepared = await historical.getMatch('prep');
    expect(storedPrepared!.status, MatchStatus.ready);
    expect(storedPrepared.events, isEmpty);
    final after = await historical.getMatch('hist');
    expect(after!.status, before.status);
    expect(after.score.home, before.score.home);
    expect(after.score.away, before.score.away);
    expect(after.events.single.eventId, before.events.single.eventId);
    expect(await historical.getMatch('other'), isNull);
    expect(await historical.getMatch('bypass'), isNull);
    expect(await historical.getMatch('cmt'), isNull);
  });

  test('application code does not open a sporting writer beside the guards',
      () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .where((file) => !file.path.endsWith('.g.dart'));
    for (final file in files) {
      final text = file.readAsStringSync();
      final normalized = file.path.replaceAll('\\', '/');
      if (normalized.endsWith('local_match_database.dart')) {
        expect(text, contains('_FMobileSportingWriteGuard'));
        expect(text, contains('_fmobilePermitKey'));
        expect(text, isNot(contains("startsWith('insert'")));
        continue;
      }
      expect(text, isNot(contains('.into(')), reason: normalized);
      expect(text, isNot(contains('customInsert')), reason: normalized);
      expect(text, isNot(contains('customUpdate')), reason: normalized);
      expect(text, isNot(contains('customStatement')), reason: normalized);
      expect(text, isNot(contains('customSelect')), reason: normalized);
      expect(text, isNot(contains('customWriteReturning')), reason: normalized);
      expect(text, isNot(contains('.batch(')), reason: normalized);
      if (normalized.endsWith('match_application_composition.dart')) {
        expect(text, contains('SportingAuthoringAdmission.refused'));
        continue;
      }
      expect(text, isNot(contains('SqliteDurableMatchStore.open')),
          reason: normalized);
    }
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
