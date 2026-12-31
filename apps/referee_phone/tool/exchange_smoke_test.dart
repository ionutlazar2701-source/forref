// Opt-in: from apps/referee_phone, flutter test tool/exchange_smoke_test.dart.
// Uses Node and a real ephemeral HTTP server, not Zepp/Bluetooth hardware.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/infrastructure/match_memory/match_configuration_boundary.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';
import 'package:sqlite3/sqlite3.dart';

const _driver = '../forref_watch_zepp/test/exchange_smoke_driver.mjs';
const _phone = '11111111-1111-4111-8111-111111111111';
const _watch = '22222222-2222-4222-8222-222222222222';
const _principal = 'referee-Ș';

void main() {
  test('real Watch JS and Side Service packet adapter to Flutter HTTP',
      () async {
    final root = await Directory.systemTemp.createTemp('forref-smoke-');
    final watchDir = await root.createTemp('watch-');
    final db = LocalMatchDatabase(NativeDatabase(File('${root.path}/db')));
    final composition =
        await MatchApplicationComposition.open(storageRoot: root);
    var sync = WatchSyncCoordinator()..provisionPort = 0;
    Future<void> start() async {
      sync.bind(
        storageRoot: root,
        database: db,
        boundary: composition.boundary,
        phoneOriginDeviceId: _phone,
        principalId: _principal,
      );
      await sync.restore();
    }

    Process? child;
    StreamIterator<String>? output;
    try {
      MatchConfigurationBoundary(
        database: db,
        store: composition.boundary.durableStore,
        rulesStore: MatchCompetitionRulesStore(root),
        storageRoot: root,
        localIssuerInstallationId: _phone,
        localPrincipalId: _principal,
      ).bind();
      await start();
      expect(await sync.startVisualPairing(), isTrue);
      child = await Process.start('node', [
        _driver,
        sync.endpoint,
        watchDir.path,
        _watch,
      ]);
      final errors = child.stderr.transform(utf8.decoder).join();
      output = StreamIterator(
          child.stdout.transform(utf8.decoder).transform(const LineSplitter()));
      expect(await output.moveNext(), isTrue,
          reason: 'Watch ended before compare');
      final pairing = sync.visualPairing!;
      expect(output.current, 'COMPARE ${pairing.code}');
      expect(pairing.confirm(pairing.sessionId!), isTrue);
      child.stdin.writeln('approve');
      await child.stdin.flush();
      expect(await output.moveNext(), isTrue,
          reason: 'Watch ended before pairing');
      expect(output.current, 'PAIRED');

      final seed = await db.createMatchDraft(DateTime.utc(2026, 12, 6));
      final match = seed.copyWith(
        teams: Teams(
          home: seed.teams.home.copyWith(name: 'A45 Știința'),
          away: seed.teams.away.copyWith(name: 'A45 Oaspeți'),
        ),
        settings: MatchSettings(halfDurationSeconds: 45 * 60),
      );
      await db.upsertMatch(match);
      expect(await sync.offerMatchDocument(match.matchId), 'offered');
      child.stdin.writeln('offered');
      await child.stdin.close();
      var verified = false;
      while (await output.moveNext()) {
        if (output.current.startsWith('VERIFIED:')) {
          verified = true;
          stdout.writeln(output.current);
        }
      }
      expect(await child.exitCode, 0, reason: await errors);
      child = null;
      expect(verified, isTrue);
      final issued = await db.readIssuedMatchDocument(match.matchId);
      expect(issued, isNotNull);
      expect(sync.hasActiveDocumentOffer(match.matchId), isFalse);
      expect(
          sync.hasDocumentStorageReport(
              match.matchId, issued!.documentHash, _watch),
          isTrue);
      final training = sync.trainingStore!.readExecutions().single;
      expect(training['planName'], 'Ședință GPS');
      final track = training['track'] as List;
      expect(track, hasLength(1201));
      expect(track[42], isNull);
      expect(track.last, [3597000, 44.4268, 26.1025]);
      expect(
          await composition.boundary.durableStore
              .readCommittedForMatch(match.matchId),
          isEmpty);
      final association = pairing.activeSessionId;
      final port = Uri.parse('http://${sync.endpoint}').port;
      await sync.close();
      sync = WatchSyncCoordinator()..provisionPort = port;
      await start();
      expect(sync.visualPairing!.activeSessionId, association);
      expect(sync.visualPairing!.sessionId, isNull);
      expect(await sync.offerMatchDocument(match.matchId), 'offered');
      final hash = issued.documentHash;
      final replay = await Process.run('node', [
        _driver,
        sync.endpoint,
        watchDir.path,
        _watch,
        match.matchId,
        hash,
        'keep',
      ]);
      expect(replay.exitCode, 0, reason: replay.stderr.toString());
      stdout.writeln(replay.stdout.toString().trim());
      // Rehearsal needs neither the listener nor a live connection.
      await sync.close();
      final offline = await Process.run('node', [
        _driver,
        'offline',
        watchDir.path,
        _watch,
        match.matchId,
        hash,
        'keep',
      ]);
      expect(offline.exitCode, 0, reason: offline.stderr.toString());
      stdout.writeln(offline.stdout.toString().trim());

      Future<void> restart() async {
        await sync.close();
        sync = WatchSyncCoordinator()..provisionPort = port;
        await start();
        expect(sync.visualPairing!.activeSessionId, association);
      }

      Future<void> watch(String mode) async {
        final result = await Process.run('node', [
          _driver,
          sync.endpoint,
          watchDir.path,
          _watch,
          match.matchId,
          hash,
          mode,
        ]);
        expect(result.exitCode, 0, reason: result.stderr.toString());
        stdout.writeln(result.stdout.toString().trim());
      }

      final other = await db.createMatchDraft(DateTime.utc(2026, 12, 7));
      await restart();
      await watch('return-staged');
      expect(await sync.hasReceivedRehearsal(match.matchId), isFalse);
      await restart();
      final replicaPath = '${root.path}/forref_rehearsal_replica_v1.sqlite';
      final blocked = await Directory(replicaPath).create();
      await watch('return-storage-failure');
      expect(await sync.hasReceivedRehearsal(match.matchId), isFalse);
      await blocked.delete();
      await watch('return-drop-ack');
      expect(await sync.hasReceivedRehearsal(match.matchId), isTrue);
      expect(await sync.hasReceivedRehearsal(other.matchId), isFalse);
      expect(sync.rehearsalReceipts.value, 1);
      await restart();
      expect(await sync.hasReceivedRehearsal(match.matchId), isTrue);
      await watch('return-cleanup');
      expect(await sync.hasReceivedRehearsal(match.matchId), isTrue);
      expect(sync.rehearsalReceipts.value, 0, reason: 'duplicate insert');
      final replica = sqlite3.open(replicaPath);
      try {
        expect(
            replica
                .select('SELECT match_id FROM rehearsal_exports')
                .single['match_id'],
            match.matchId);
      } finally {
        replica.close();
      }
      await watch('revoke');
      expect(await sync.offerMatchDocument(match.matchId), 'association');
      expect(await sync.hasReceivedRehearsal(match.matchId), isTrue);
      expect((await db.getMatch(match.matchId))!.status, match.status);
      expect((await db.getMatch(match.matchId))!.events, isEmpty);
      expect((await db.readIssuedMatchDocument(match.matchId))!.canonical,
          issued.canonical);
      expect(
          await composition.boundary.durableStore
              .readCommittedForMatch(match.matchId),
          isEmpty);
      stdout.writeln(
          'VERIFIED: one exact rehearsal replica on FMobile after restart and cleanup; unrelated match, issued bytes, and sporting memory unchanged');
      final corrupted = sqlite3.open(replicaPath);
      try {
        corrupted.execute('UPDATE rehearsal_exports SET head = ?', ['0' * 64]);
      } finally {
        corrupted.close();
      }
      expect(await sync.hasReceivedRehearsal(match.matchId), isFalse);
      stdout.writeln('VERIFIED: invalid replica no longer shows a receipt');
    } finally {
      child?.kill();
      await output?.cancel();
      await sync.close();
      await db.close();
      await composition.close();
      await root.delete(recursive: true);
    }
  });
}
