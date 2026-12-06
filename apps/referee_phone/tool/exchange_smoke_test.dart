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
      final hash = issued!.documentHash;
      final replay = await Process.run('node', [
        _driver,
        sync.endpoint,
        watchDir.path,
        _watch,
        match.matchId,
        hash,
      ]);
      expect(replay.exitCode, 0, reason: replay.stderr.toString());
      stdout.writeln(replay.stdout.toString().trim());
      expect(await sync.offerMatchDocument(match.matchId), 'association');
      // Rehearsal needs neither the listener nor a valid association.
      await sync.close();
      final offline = await Process.run('node', [
        _driver,
        'offline',
        watchDir.path,
        _watch,
        match.matchId,
        hash,
      ]);
      expect(offline.exitCode, 0, reason: offline.stderr.toString());
      stdout.writeln(offline.stdout.toString().trim());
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
