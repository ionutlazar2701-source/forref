import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/fixture_match_memory_replica.dart';
import 'package:match_core/match_core.dart' show MatchSettings, Teams;
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/officiate/fixture_match_memory_receiver.dart';
import 'package:referee_phone/officiate/minimal_watch_association.dart';
import 'package:referee_phone/officiate/watch_transport_gateway.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

const phone = '11111111-1111-4111-8111-111111111111';
const watch = '22222222-2222-4222-8222-222222222222';
const other = '33333333-3333-4333-8333-333333333333';
const pairId = '44444444-4444-4444-8444-444444444444';
const staleId = '55555555-5555-4555-8555-555555555555';
const principal = 'referee-Ș\uFFFD';

void main() {
  late Directory root;
  late LocalMatchDatabase db;
  late MinimalWatchAssociation pairing;
  late FixtureMatchMemoryReplica replica;
  late WatchTransportGateway gateway;

  Future<void> start({bool registerFixture = true}) async {
    db = LocalMatchDatabase(NativeDatabase(File('${root.path}/setup.sqlite')));
    // Use real local issuance, with an explicit fixture-only consent boundary.
    db.bindConfigurationCommit((_, persist) => persist());
    db.bindMatchDocumentIssuance(({
      required matchId,
      required recipientInstallationId,
      required principalId,
      required issuerInstallationId,
      required associationId,
      required seal,
    }) =>
        seal());
    pairing = MinimalWatchAssociation(
      phoneInstallationId: phone,
      store: DeviceAssociationStore(root),
    );
    replica = FixtureMatchMemoryReplica.open(root);
    gateway = WatchTransportGateway(port: 0);
    if (registerFixture) {
      gateway.register(
        WatchTransportRoute.fixtureMemoryReturn,
        FixtureMatchMemoryReceiver(
          database: db,
          pairing: pairing,
          replica: replica,
        ).handle,
      );
    }
    expect(await gateway.start(), isTrue);
  }

  Future<void> close() async {
    await gateway.close();
    replica.close();
    pairing.dispose();
    await db.close();
  }

  setUp(() async {
    root = Directory.systemTemp.createTempSync('forref-memory-return-');
    expect(
      DeviceAssociationStore(root).commit(const DeviceAssociationRecord(
        associationId: pairId,
        phoneInstallationId: phone,
        watchInstallationId: watch,
        paired: true,
      )),
      isTrue,
    );
    await start();
  });

  tearDown(() async {
    await close();
    root.deleteSync(recursive: true);
  });

  Future<MatchDocumentV1> issue(
    int minutes, {
    String writer = watch,
    String issuer = phone,
  }) async {
    final seed = await db.createMatchDraft(DateTime.utc(2026, 12, 6));
    await db.upsertMatch(seed.copyWith(
      settings: MatchSettings(halfDurationSeconds: minutes * 60),
      teams: Teams(
        home: seed.teams.home.copyWith(name: 'Știința ⚽'),
        away: seed.teams.away.copyWith(name: 'Oaspeți'),
      ),
    ));
    await db.updateDocumentRules(
      seed.matchId,
      const CompetitionRulesContext(
        rulesetId: 'regulation',
        additionalPlayingPhase: AdditionalPlayingPhaseDisposition.noneRequired,
      ),
      ensureOnly: false,
    );
    return db.issueMatchDocument(
      matchId: seed.matchId,
      recipientInstallationId: writer,
      principalId: principal,
      issuerInstallationId: issuer,
      associationId: pairId,
    );
  }

  Future<Map<String, Object?>> exchange(
    MatchDocumentV1 document, {
    String? variant,
    String association = pairId,
    String writer = watch,
    String? targetMatchId,
    bool dropAck = false,
    bool officialOperation = false,
    bool textOnly = false,
  }) async {
    // Fresh JS runtime each time, including on retry.
    final process = await Process.start('node', [
      '../forref_watch_zepp/test/fixtures/memory_return_client.mjs',
    ]);
    final stdout = process.stdout.transform(utf8.decoder).join();
    final stderr = process.stderr.transform(utf8.decoder).join();
    process.stdin
      ..encoding = utf8
      ..write(jsonEncode({
        'url': 'http://${gateway.endpoint}$forrefWatchTransportPath',
        'canonical': document.canonical,
        'requestId': const Uuid().v4(),
        'association': {
          'associationId': association,
          'phoneInstallationId': phone,
          'watchInstallationId': writer,
        },
        'variant': variant,
        'dropAck': dropAck,
        'officialOperation': officialOperation,
        'textOnly': textOnly,
        'targetMatchId': targetMatchId,
      }));
    await process.stdin.close();
    expect(await process.exitCode, 0, reason: await stderr);
    return (jsonDecode(await stdout) as Map).cast<String, Object?>();
  }

  FixtureMemoryScope scope(MatchDocumentV1 document) =>
      (document: document, receiverInstallationId: phone);

  T sql<T>(T Function(Database db) run) {
    final raw =
        sqlite3.open('${root.path}/forref_fixture_memory_replica_v1.sqlite');
    try {
      return run(raw);
    } finally {
      raw.close();
    }
  }

  test('commit, lose ACK, reopen, replay exact bytes, and reject a new seal',
      () async {
    final document = await issue(30);
    expect(replica.readReport(scope(document)), isNull);
    final lost = await exchange(document, dropAck: true);
    expect(lost['reason'], 'memory-link');
    final committed = sql((db) => db.select('SELECT * FROM fixture_exports'));
    expect(committed.single['export_bytes'], lost['export']);
    await close();
    await start();

    final retries = await Future.wait([
      exchange(document),
      exchange(document, textOnly: true),
    ]);
    for (final retry in retries) {
      expect(retry['ok'], isTrue, reason: retry['reason']?.toString());
      expect(retry['receipt'], committed.single['receipt_bytes']);
      expect(retry['export'], lost['export']);
    }
    final refused = await exchange(document, variant: 'conflict');
    expect(refused['reason'], 'replica-conflict');
    expect(refused.containsKey('receipt'), isFalse);
    final report = replica.readReport(scope(document))!;
    expect((report.homeName, report.awayName), ('Știința ⚽', 'Oaspeți'));
    expect((report.homeGoals, report.awayGoals), (1, 1));
    expect(
        report.timeline.map((r) => r.originSequence),
        orderedEquals(
          [1, 2, 3, 4, 5, 6, 7, 8],
        ));
    expect(report.timeline.where((r) => r.payload is GoalPayload).length, 2);
    expect(sql((db) => db.select('SELECT * FROM fixture_exports').length), 1);
    final setup = (await db.getMatch(document.genesis.matchId))!;
    expect(setup.events, isEmpty);
    expect(setup.score.home, 0);
    expect(
      (await db.readIssuedMatchDocument(document.genesis.matchId))!.canonical,
      document.canonical,
    );
    // Compact evidence for the technical report.
    debugPrint(
        'C30: exact 8-record export committed before ACK; two restart retries '
        'replayed one receipt; divergent export refused; 1–1');
  });

  test('A45/B35/C30 remain isolated; a completed goalless match reports 0–0',
      () async {
    for (final minutes in [45, 35, 30]) {
      final document = await issue(minutes);
      expect((await exchange(document, variant: 'goalless'))['ok'], isTrue);
      final report = replica.readReport(scope(document))!;
      expect(report.matchId, document.genesis.matchId);
      expect(report.timeline, hasLength(6));
      expect((report.homeGoals, report.awayGoals), (0, 0));
    }
    expect(sql((db) => db.select('SELECT * FROM fixture_exports').length), 3);
  });

  test('wrong scope, incomplete or corrupted exports never publish', () async {
    final document = await issue(35);
    final second = await issue(45);
    final otherWatch = await issue(30, writer: other);
    final otherPhone = await issue(30, issuer: other);
    expect((await exchange(document, association: staleId))['reason'],
        'association');
    expect(
        (await exchange(otherWatch, writer: other))['reason'], 'association');
    expect((await exchange(otherPhone))['reason'], 'memory-issuance');
    expect(
        (await exchange(document,
            targetMatchId: second.genesis.matchId))['reason'],
        'memory-record');
    for (final (variant, reason) in [
      ('full-time', 'memory-seal'),
      ('not-complete', 'memory-incomplete'),
      ('gap', 'memory-record'),
      ('wrong-record-match', 'memory-record'),
      ('wrong-record-writer', 'memory-record'),
      ('bad-evidence', 'memory-evidence'),
      ('absent-evidence', 'memory-evidence'),
      ('tampered-hash', 'memory-manifest'),
      ('duplicate-intent', 'memory-goal'),
      ('unknown-team', 'memory-goal'),
      ('duplicate-record', 'memory-record'),
    ]) {
      final result = await exchange(document, variant: variant);
      expect(result['reason'], reason, reason: variant);
      expect(result.containsKey('receipt'), isFalse, reason: variant);
    }
    expect(replica.readReport(scope(document)), isNull);
    expect(replica.readReport(scope(second)), isNull);
    expect(sql((db) => db.select('SELECT * FROM fixture_exports')), isEmpty);
  });

  test(
      'storage failure does not ACK, retry succeeds, corrupt row never replays',
      () async {
    final document = await issue(30);
    sql((db) => db.execute('''
      CREATE TRIGGER injected_failure BEFORE INSERT ON fixture_exports
        BEGIN SELECT RAISE(ABORT, 'fixture write failure'); END
      '''));
    final failed = await exchange(document);
    expect(failed['reason'], 'memory-storage');
    expect(failed.containsKey('receipt'), isFalse);
    expect(replica.readReport(scope(document)), isNull);
    sql((db) => db.execute('DROP TRIGGER injected_failure'));
    expect((await exchange(document))['ok'], isTrue);
    sql((db) =>
        db.execute("UPDATE fixture_exports SET receipt_bytes = 'torn'"));
    expect((await exchange(document))['reason'], 'replica-conflict');
    expect(() => replica.readReport(scope(document)),
        throwsA(isA<FixtureMemoryRefused>()));
  });

  test('official return stays disabled, and default gateway has no fixture',
      () async {
    final document = await issue(30);
    final official = await exchange(document, officialOperation: true);
    expect(official['gatewayReason'], 'disabled');
    expect(official.containsKey('receipt'), isFalse);
    await close();
    await start(registerFixture: false);
    final unregistered = await exchange(document);
    expect(unregistered['gatewayReason'], 'missing');
    expect(unregistered.containsKey('receipt'), isFalse);
    expect(replica.readReport(scope(document)), isNull);
  });
}
