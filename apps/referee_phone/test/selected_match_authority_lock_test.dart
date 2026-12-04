import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/infrastructure/match_memory/match_configuration_boundary.dart';
import 'package:referee_phone/match/new_match.dart';
import 'package:referee_phone/officiate/selected_match_activation.dart';
import 'package:referee_phone/officiate/selected_match_authority_lock.dart';
import 'package:referee_phone/officiate/watch_enroll_session.dart';
import 'package:referee_phone/officiate/watch_match_transfer.dart';
import 'package:referee_phone/officiate/watch_pairing_session.dart';
import 'package:referee_phone/officiate/watch_provision_debug_bridge.dart';
import 'package:referee_phone/officiate/watch_transfer_registry.dart';
import 'support/configuration_binding.dart';

const historicalInstallation = '11111111-1111-4111-8111-111111111111';
const watchInstallation = '22222222-2222-4222-8222-222222222222';
const otherInstallation = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
const requestA = '44444444-4444-4444-8444-444444444441';
const requestB = '44444444-4444-4444-8444-444444444442';
const requestC = '44444444-4444-4444-8444-444444444443';
const port = 47281;

const _explicitRules = CompetitionRulesContext(
  rulesetId: 'ifab',
  additionalPlayingPhase: AdditionalPlayingPhaseDisposition.noneRequired,
);

void main() {
  test('the watch lock caller stays blocked', () {
    final bridge = File(
      'lib/officiate/watch_provision_debug_bridge.dart',
    ).readAsStringSync();
    final handler = bridge
        .split("if (operation == 'lock')")
        .last
        .split("if (operation == 'activation')")
        .first;
    expect(handler.contains('_lock('), isTrue);
    expect(handler.contains('lockSelectedMatchAuthority'), isFalse);
    final watch = File(
      '../forref_watch_zepp/utils/provision_bridge.js',
    ).readAsStringSync();
    expect(watch.contains('function blockedDuringPrepare'), isTrue);
    expect(
      watch.contains(
        'return method === SUBMIT_WATCH_LOCK_V1 || method === REPORT_WATCH_ACTIVATED_V1',
      ),
      isTrue,
    );
  });

  group('selected match authority lock', () {
    late Directory temp;
    late LocalMatchDatabase database;
    late MatchCompetitionRulesStore rulesStore;
    late MatchApplicationComposition composition;
    late PhoneCaptureIdentity identity;
    late Match matchA;
    late Match matchB;
    late Match matchC;
    late WatchProvisionDocument documentA;
    late WatchProvisionDocument documentB;
    late WatchProvisionDocument documentC;
    late WatchProvisionDebugBridge listener;

    Future<WatchProvisionPhoneStage?> readStage(String matchId) {
      return composition.boundary.durableStore.readWatchProvisionStage(matchId);
    }

    Future<void> expectPrepared(String matchId, String hash) async {
      final stage = await readStage(matchId);
      expect(stage?.stage, 'CONFIG_PREPARED');
      expect(stage?.contentHash, hash);
      expect(stage?.writerDeviceId, watchInstallation);
    }

    SelectedMatchLockRequest lockRequest(
      Match match,
      WatchProvisionDocument document,
      String requestId,
    ) {
      return SelectedMatchLockRequest(
        operation: 'lock',
        matchId: match.matchId,
        contentHash: document.contentHash,
        writerDeviceId: watchInstallation,
        principalId: identity.authorityPrincipalId,
        generation: 1,
        requestId: requestId,
      );
    }

    Future<WatchProvisionDocument> verifyMatch(
      Directory root,
      Match match,
      String requestId,
    ) async {
      await database.upsertMatch(match);
      await rulesStore.saveForMatch(match.matchId, _explicitRules);
      final opened = await _send(root, database, composition, identity, match);
      final pending = await _post(opened.bridge, {
        'operation': 'pending',
        'installationId': watchInstallation,
        'requestId': requestId,
        'generation': 1,
        'witness': _witness(),
      });
      expect(pending['disposition'], 'prepared');
      final verified = await _post(opened.bridge, {
        'operation': 'verified',
        'type': 'WATCH_PROVISION_VERIFIED_V1',
        'readBack': true,
        'installationId': watchInstallation,
        'writerDeviceId': watchInstallation,
        'requestId': requestId,
        'matchId': match.matchId,
        'contentHash': pending['contentHash'],
        'generation': 1,
        'assignmentHash': pending['assignmentHash'],
        'principalId': pending['principalId'],
        'recipientInstallationId': pending['recipientInstallationId'],
      });
      expect(verified['disposition'], 'verified');
      final stage = await composition.boundary.durableStore
          .readWatchProvisionStage(match.matchId);
      final document = parseWatchProvisionV1(stage!.canonical).document!;
      expect(document.contentHash, stage.contentHash);
      await opened.bridge.stop();
      return document;
    }

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('selected_lock_');
      database = LocalMatchDatabase(
        NativeDatabase(File('${temp.path}/matches.sqlite')),
      );
      composition = await MatchApplicationComposition.open(storageRoot: temp);
      identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
      rulesStore = MatchCompetitionRulesStore(temp);
      bindAppConfiguration(
        database: database,
        store: composition.boundary.durableStore,
        rulesStore: rulesStore,
      );
      await _pair(temp, database, composition, identity);
      matchA = _match('North', 'South', 45);
      matchB = _match('East', 'West', 35);
      matchC = _match('City', 'Town', 30);
      documentA = await verifyMatch(temp, matchA, requestA);
      documentB = await verifyMatch(temp, matchB, requestB);
      documentC = await verifyMatch(temp, matchC, requestC);
      listener = WatchProvisionDebugBridge(
        boundary: composition.boundary,
        phoneOriginDeviceId: identity.originDeviceId,
        port: port,
        correlationFile: File('${temp.path}/$transferWatchCorrelationName'),
      );
      addTearDown(listener.stop);
    });

    tearDown(() async {
      await composition.close();
      await database.close();
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });

    test('locking B leaves A and C prepared and replays after restart',
        () async {
      expect(listener.matchId, matchC.matchId);
      final ids = WatchTransferRegistry(
        File('${temp.path}/${WatchTransferRegistry.fileName}'),
      ).read()!.map((entry) => entry.matchId);
      expect(
          ids, containsAll([matchA.matchId, matchB.matchId, matchC.matchId]));
      final resolved = WatchTransferRegistry(
        File('${temp.path}/${WatchTransferRegistry.fileName}'),
      ).resolveUnique(matchB.matchId);
      expect(resolved, isA<WatchTransferUnique>());
      expect(
        (resolved as WatchTransferUnique).entry.contentHash,
        documentB.contentHash,
      );
      final request = lockRequest(matchB, documentB, requestB);
      final locked = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: request,
      );
      expect(locked.locked, isTrue);
      expect(locked.reason, 'lock');
      expect(locked.stage, 'PHONE_AUTHORITY_LOCKED');
      expect(locked.receipt!.contentHash, documentB.contentHash);
      expect(locked.receipt!.writerDeviceId, watchInstallation);
      expect(locked.receipt!.generation, 1);
      expect(locked.receipt!.durable, isTrue);
      expect(listener.lastActivation, isNull);
      await expectPrepared(matchA.matchId, documentA.contentHash);
      await expectPrepared(matchC.matchId, documentC.contentHash);
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(matchA.matchId),
        isNull,
      );
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(matchC.matchId),
        isNull,
      );

      await listener.stop();
      await composition.close();
      await database.close();
      database = LocalMatchDatabase(
        NativeDatabase(File('${temp.path}/matches.sqlite')),
      );
      composition = await MatchApplicationComposition.open(storageRoot: temp);
      rulesStore = MatchCompetitionRulesStore(temp);
      bindAppConfiguration(
        database: database,
        store: composition.boundary.durableStore,
        rulesStore: rulesStore,
      );
      final restarted = WatchProvisionDebugBridge(
        boundary: composition.boundary,
        phoneOriginDeviceId: identity.originDeviceId,
        port: port,
        correlationFile: File('${temp.path}/$transferWatchCorrelationName'),
      );
      addTearDown(restarted.stop);
      expect(restarted.matchId, matchC.matchId);
      final replay = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: request,
      );
      expect(replay.reason, 'replay');
      expect(replay.receipt!.contentHash, locked.receipt!.contentHash);
      expect(replay.receipt!.writerDeviceId, locked.receipt!.writerDeviceId);
      expect(replay.receipt!.generation, locked.receipt!.generation);
      expect(replay.receipt!.durable, isTrue);
      expect(
        (await composition.boundary.durableStore
                .readGenerationOneAuthorityRoot(matchB.matchId))
            ?.deviceId,
        watchInstallation,
      );
      expect(restarted.lastActivation, isNull);
    });

    test('the listener refuses B and does not create its root', () async {
      expect(
        await listener.listenForTransfer(matchC.matchId),
        WatchProvisionBridgeDisposition.listening,
      );
      expect(listener.matchId, matchC.matchId);
      final refused = await _post(listener, {
        'operation': 'lock',
        'matchId': matchB.matchId,
        'contentHash': documentB.contentHash,
        'installationId': watchInstallation,
        'requestId': requestB,
        'generation': 1,
        'readBack': true,
      });
      expect(refused['disposition'], 'refused');
      expect(refused['reason'], 'match');
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(matchB.matchId),
        isNull,
      );
      expect(
        (await readStage(matchC.matchId))?.stage,
        'CONFIG_PREPARED',
      );
    });

    test('unknown, unverified, and mismatched identities are refused',
        () async {
      final unknown = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(
          matchB,
          documentB,
          requestB,
        )._copy(matchId: 'match-missing'),
      );
      expect(unknown.reason, 'unknown-match');

      final generation = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(matchB, documentB, requestB)._copy(generation: 2),
      );
      expect(generation.reason, 'generation');

      final correlation = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(matchB, documentB, requestB)._copy(
          requestId: 'not-a-uuid',
        ),
      );
      expect(correlation.reason, 'request-correlation');
      final otherRequest = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(matchB, documentB, requestA),
      );
      expect(otherRequest.reason, 'request-correlation');

      final operation = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(matchB, documentB, requestB)
            ._copy(operation: 'activate'),
      );
      expect(operation.reason, 'operation');

      final writer = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(matchB, documentB, requestB)._copy(
          writerDeviceId: otherInstallation,
        ),
      );
      expect(writer.reason, 'pairing-mismatch');

      final hash = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(matchB, documentB, requestB)._copy(
          contentHash: 'a' * 64,
        ),
      );
      expect(hash.reason, 'content-hash');

      final principal = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(matchB, documentB, requestB)._copy(
          principalId: 'other-principal',
        ),
      );
      expect(
        principal.reason,
        'prepared watch provision does not match the lock',
      );
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(matchB.matchId),
        isNull,
      );
      expect((await readStage(matchA.matchId))?.contentHash,
          documentA.contentHash);
      expect((await readStage(matchC.matchId))?.contentHash,
          documentC.contentHash);
    });

    test('a missing stage, a stale match, and bad rules do not lock', () async {
      final removed =
          await composition.boundary.durableStore.cancelPreparedWatchProvision(
        matchId: matchA.matchId,
        contentHash: documentA.contentHash,
      );
      expect(removed, isA<WatchProvisionStageCancelled>());
      final missing = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(matchA, documentA, requestA),
      );
      expect(missing.reason, 'stage-missing');

      await expectLater(
        database.upsertMatch(
          matchB.copyWith(
            settings: const MatchSettings(halfDurationSeconds: 20 * 60),
            updatedAt: DateTime.utc(2026, 12, 2, 3),
          ),
        ),
        throwsA(
          isA<ConfigurationFrozen>().having(
            (error) => error.reason,
            'reason',
            'provision-mismatch',
          ),
        ),
      );
      expect(
        (await database.getMatch(matchB.matchId))!.settings.halfDurationSeconds,
        35 * 60,
      );
      expect((await readStage(matchB.matchId))?.stage, 'CONFIG_PREPARED');
      expect((await readStage(matchB.matchId))?.contentHash,
          documentB.contentHash);

      final file = File('${temp.path}/${MatchCompetitionRulesStore.fileName}');
      final decoded =
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      decoded.remove(matchB.matchId);
      final remaining = jsonEncode(decoded);
      file.writeAsStringSync(remaining);
      final absent = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(matchB, documentB, requestB),
      );
      expect(absent.reason, 'rules-not-explicit');
      expect(file.readAsStringSync(), remaining);

      file.writeAsStringSync('{"match":');
      final uncertain = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(matchC, documentC, requestC),
      );
      expect(uncertain.reason, 'rules-uncertain');
      expect(file.readAsStringSync(), '{"match":');
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(matchC.matchId),
        isNull,
      );
    });

    test(
        'a historical rules binding and an ambiguous lock do not fork authority',
        () async {
      final store = composition.boundary.durableStore;
      final productionObserver = store.observeConfiguration;
      store.observeConfiguration = (matchId, stage) async {
        return WatchConfigurationObservation(
          contentHash: stage.contentHash,
          rulesFingerprint: 'legacy',
        );
      };
      expect(
        await store.lockPreparedWatchAuthority(
          matchId: matchB.matchId,
          contentHash: documentB.contentHash,
          writerDeviceId: watchInstallation,
          principalId: identity.authorityPrincipalId,
        ),
        isA<GenerationOneRootCommitSuccess>(),
      );
      store.observeConfiguration = productionObserver;
      final historical = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(matchB, documentB, requestB),
      );
      expect(historical.reason, 'rules-not-explicit');
      expect(
        (await store.readWatchConfigurationBinding(matchB.matchId))
            ?.rulesExplicit,
        isFalse,
      );

      final fresh = _match('Alpha', 'Beta', 40);
      await database.upsertMatch(fresh);
      await rulesStore.saveForMatch(fresh.matchId, _explicitRules);
      final document = await verifyMatch(temp, fresh, requestA);
      store.abortWatchAuthorityCommitForTest = () {
        throw StateError('ambiguous');
      };
      final aborted = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(fresh, document, requestA),
      );
      expect(aborted.reason, contains('ambiguous'));
      expect(await store.readGenerationOneAuthorityRoot(fresh.matchId), isNull);
      store.abortWatchAuthorityCommitForTest = null;
      final recovered = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(fresh, document, requestA),
      );
      expect(recovered.locked, isTrue);
      final repeated = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(fresh, document, requestA),
      );
      expect(repeated.receipt!.contentHash, recovered.receipt!.contentHash);
      expect(
        (await store.readGenerationOneAuthorityRoot(fresh.matchId))?.deviceId,
        watchInstallation,
      );
    });

    test('a committed lock refuses a later configuration edit', () async {
      final request = lockRequest(matchB, documentB, requestB);
      final locked = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: request,
      );
      expect(locked.locked, isTrue);
      await expectLater(
        database.upsertMatch(
          matchB.copyWith(
            settings: const MatchSettings(halfDurationSeconds: 20 * 60),
            updatedAt: DateTime.utc(2026, 12, 2, 4),
          ),
        ),
        throwsA(isA<ConfigurationFrozen>()),
      );
      expect(
        (await database.getMatch(matchB.matchId))!.settings.halfDurationSeconds,
        35 * 60,
      );
      expect((await readStage(matchA.matchId))?.stage, 'CONFIG_PREPARED');
      expect((await readStage(matchC.matchId))?.stage, 'CONFIG_PREPARED');
      final concurrent = await Future.wait([
        lockSelectedMatchAuthority(
          storageRoot: temp,
          database: database,
          boundary: composition.boundary,
          request: request,
        ),
        lockSelectedMatchAuthority(
          storageRoot: temp,
          database: database,
          boundary: composition.boundary,
          request: lockRequest(matchB, documentB, requestB)._copy(
            contentHash: 'b' * 64,
          ),
        ),
      ]);
      expect(concurrent.where((result) => result.locked), isNotEmpty);
      expect(
        concurrent.where((result) => result.reason == 'content-hash'),
        isNotEmpty,
      );
      expect(
        (await composition.boundary.durableStore
                .readGenerationOneAuthorityRoot(matchB.matchId))
            ?.deviceId,
        watchInstallation,
      );
    });

    test('a stored root does not override an integrity refusal', () async {
      final store = composition.boundary.durableStore;
      final request = lockRequest(matchB, documentB, requestB);
      final locked = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: request,
      );
      expect(locked.locked, isTrue);
      final rulesFile =
          File('${temp.path}/${MatchCompetitionRulesStore.fileName}');
      final rulesBytes = rulesFile.readAsStringSync();
      final stage = (await readStage(matchB.matchId))!;
      final binding =
          (await store.readWatchConfigurationBinding(matchB.matchId))!;

      Future<void> expectRefusal(String reason) async {
        final result = await lockSelectedMatchAuthority(
          storageRoot: temp,
          database: database,
          boundary: composition.boundary,
          request: request,
        );
        expect(result.locked, isFalse);
        expect(result.receipt, isNull);
        expect(result.reason, reason);
        expect(
          (await store.readGenerationOneAuthorityRoot(matchB.matchId))
              ?.deviceId,
          watchInstallation,
        );
        expect(
          (await store.readWatchConfigurationBinding(matchB.matchId))
              ?.contentHash,
          binding.contentHash,
        );
        expect(
          (await store.readWatchConfigurationBinding(matchB.matchId))
              ?.rulesFingerprint,
          binding.rulesFingerprint,
        );
        await expectPrepared(matchA.matchId, documentA.contentHash);
        await expectPrepared(matchC.matchId, documentC.contentHash);
        expect(
          await store.readGenerationOneAuthorityRoot(matchA.matchId),
          isNull,
        );
        expect(
          await store.readGenerationOneAuthorityRoot(matchC.matchId),
          isNull,
        );
      }

      final rules = jsonDecode(rulesBytes) as Map<String, Object?>;
      rules.remove(matchB.matchId);
      rulesFile.writeAsStringSync(jsonEncode(rules));
      await expectRefusal('rules-uncertain');
      rulesFile.writeAsStringSync(rulesBytes);

      rulesFile.writeAsStringSync('{"match":');
      await expectRefusal('rules-uncertain');
      rulesFile.writeAsStringSync(rulesBytes);

      final changed = jsonDecode(rulesBytes) as Map<String, Object?>;
      final entry = Map<String, Object?>.from(
        changed[matchB.matchId]! as Map,
      );
      entry['rulesetId'] = 'cup';
      changed[matchB.matchId] = entry;
      rulesFile.writeAsStringSync(jsonEncode(changed));
      await expectRefusal('freeze-unproven');
      rulesFile.writeAsStringSync(rulesBytes);

      _memorySql(
        temp,
        'mismatch',
        matchB.matchId,
      );
      await expectRefusal('canonical');
      _memorySql(temp, 'restore', matchB.matchId, stage.canonical);

      _memorySql(temp, 'invalidate', matchB.matchId);
      await expectRefusal('canonical');
      _memorySql(temp, 'restore', matchB.matchId, stage.canonical);

      _memorySql(temp, 'history', matchB.matchId);
      await expectRefusal('existing phone-authoritative history');
      _memorySql(temp, 'clear-history', matchB.matchId);

      final lostHook = store.failAfterWatchAuthorityCommitForTest;
      var lost = false;
      store.failAfterWatchAuthorityCommitForTest = () {
        if (lost) return;
        lost = true;
        throw StateError('response-lost');
      };
      final recovered = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: request,
      );
      store.failAfterWatchAuthorityCommitForTest = lostHook;
      expect(recovered.locked, isTrue);
      expect(recovered.reason, 'replay');
      expect(recovered.receipt!.contentHash, locked.receipt!.contentHash);
      expect(recovered.receipt!.writerDeviceId, locked.receipt!.writerDeviceId);
      expect(recovered.receipt!.generation, locked.receipt!.generation);
      expect(recovered.receipt!.durable, isTrue);
      expect(
        (await store.readGenerationOneAuthorityRoot(matchB.matchId))?.deviceId,
        watchInstallation,
      );

      store.abortWatchAuthorityCommitForTest = () {
        throw StateError('before-commit');
      };
      final aborted = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: request,
      );
      store.abortWatchAuthorityCommitForTest = null;
      expect(aborted.locked, isFalse);
      expect(aborted.receipt, isNull);
      expect(aborted.reason, contains('aborted'));
      expect(aborted.reason, contains('before-commit'));
      expect(
        (await store.readGenerationOneAuthorityRoot(matchB.matchId))?.deviceId,
        watchInstallation,
      );
      expect(
          (await readStage(matchB.matchId))?.stage, 'PHONE_AUTHORITY_LOCKED');
    });

    test('the controlled transport locks and reports B while C is the listener',
        () async {
      final closed = WatchProvisionDebugBridge(
        boundary: composition.boundary,
        phoneOriginDeviceId: identity.originDeviceId,
        port: port + 1,
        storageRoot: temp,
        database: database,
        correlationFile: File('${temp.path}/$transferWatchCorrelationName'),
      );
      addTearDown(closed.stop);
      expect(
        await closed.start(matchC.matchId),
        WatchProvisionBridgeDisposition.listening,
      );
      expect(closed.matchId, matchC.matchId);
      final historical = await _post(closed, {
        'operation': 'lock',
        'installationId': watchInstallation,
        'writerDeviceId': watchInstallation,
        'requestId': requestB,
        'generation': 1,
        'matchId': matchB.matchId,
        'contentHash': documentB.contentHash,
        'principalId': identity.authorityPrincipalId,
        'readBack': true,
      });
      expect(historical['disposition'], 'refused');
      expect(historical['reason'], 'match');
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(matchB.matchId),
        isNull,
      );
      final blocked = await _post(closed, {
        'operation': 'selected-lock',
        'installationId': watchInstallation,
        'writerDeviceId': watchInstallation,
        'requestId': requestB,
        'generation': 1,
        'matchId': matchB.matchId,
        'contentHash': documentB.contentHash,
        'principalId': identity.authorityPrincipalId,
      });
      expect(blocked['reason'], 'prepare-only');
      await closed.stop();

      final bridge = WatchProvisionDebugBridge(
        boundary: composition.boundary,
        phoneOriginDeviceId: identity.originDeviceId,
        port: port + 1,
        storageRoot: temp,
        database: database,
        controlledSelectedActivation: true,
        correlationFile: File('${temp.path}/$transferWatchCorrelationName'),
      );
      addTearDown(bridge.stop);
      expect(
        await bridge.start(matchC.matchId),
        WatchProvisionBridgeDisposition.listening,
      );
      expect(bridge.matchId, matchC.matchId);
      final body = <String, Object?>{
        'operation': 'selected-lock',
        'installationId': watchInstallation,
        'writerDeviceId': watchInstallation,
        'requestId': requestB,
        'generation': 1,
        'matchId': matchB.matchId,
        'contentHash': documentB.contentHash,
        'principalId': identity.authorityPrincipalId,
        'readBack': true,
      };
      final locked = await _post(bridge, body);
      expect(locked['disposition'], 'locked');
      expect(locked['durable'], isTrue);
      expect(locked['authority'], 'admitted');
      expect(locked['matchId'], matchB.matchId);
      expect(locked['contentHash'], documentB.contentHash);
      expect(
          (await readStage(matchB.matchId))?.stage, 'PHONE_AUTHORITY_LOCKED');
      await expectPrepared(matchA.matchId, documentA.contentHash);
      await expectPrepared(matchC.matchId, documentC.contentHash);
      final replay = await _post(bridge, body);
      expect(replay['disposition'], 'locked');
      expect(replay['reason'], 'replay');
      expect(
        (await composition.boundary.durableStore
                .readGenerationOneAuthorityRoot(matchB.matchId))
            ?.deviceId,
        watchInstallation,
      );

      final report = Map<String, Object?>.from(body);
      report['operation'] = 'selected-activation';
      report['type'] = 'WATCH_ACTIVATED_V1';
      report['readBack'] = true;
      final recorded = await _post(bridge, report);
      expect(recorded['disposition'], 'recorded');
      expect(recorded['matchId'], matchB.matchId);
      final duplicate = await _post(bridge, report);
      expect(duplicate['disposition'], 'recorded');
      final reports = WatchActivationReportStore(
        File('${temp.path}/${WatchActivationReportStore.fileName}'),
      );
      expect(reports.read()!.length, 1);
      expect(reports.find(matchB.matchId)!.contentHash, documentB.contentHash);
      expect(reports.find(matchB.matchId)!.requestId, requestB);
      final otherRequest = Map<String, Object?>.from(report);
      otherRequest['requestId'] = requestA;
      final conflicted = await _post(bridge, otherRequest);
      expect(conflicted['reason'], 'conflicting-activation');
      expect(reports.find(matchB.matchId)!.requestId, requestB);
      final wrongHash = Map<String, Object?>.from(report);
      wrongHash['contentHash'] = 'c' * 64;
      final refused = await _post(bridge, wrongHash);
      expect(refused['reason'], 'conflicting-activation');
      final wrongPrincipal = Map<String, Object?>.from(report);
      wrongPrincipal['principalId'] = 'other-principal';
      expect(
        (await _post(bridge, wrongPrincipal))['reason'],
        'conflicting-activation',
      );
      final missing = Map<String, Object?>.from(report);
      missing['matchId'] = matchA.matchId;
      missing['contentHash'] = documentA.contentHash;
      missing['requestId'] = requestA;
      expect((await _post(bridge, missing))['reason'], 'missing-authority');
      expect(reports.find(matchB.matchId)!.contentHash, documentB.contentHash);
      expect((await readStage(matchA.matchId))?.stage, 'CONFIG_PREPARED');
      expect((await readStage(matchC.matchId))?.stage, 'CONFIG_PREPARED');
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(matchA.matchId),
        isNull,
      );
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(matchC.matchId),
        isNull,
      );
      await bridge.stop();

      final restarted = WatchProvisionDebugBridge(
        boundary: composition.boundary,
        phoneOriginDeviceId: identity.originDeviceId,
        port: port + 1,
        storageRoot: temp,
        database: database,
        controlledSelectedActivation: true,
        correlationFile: File('${temp.path}/$transferWatchCorrelationName'),
      );
      addTearDown(restarted.stop);
      expect(
        await restarted.start(matchC.matchId),
        WatchProvisionBridgeDisposition.listening,
      );
      expect(restarted.matchId, matchC.matchId);
      final replayed = await _post(restarted, report);
      expect(replayed['disposition'], 'recorded');
      expect(
        WatchActivationReportStore(
          File('${temp.path}/${WatchActivationReportStore.fileName}'),
        ).read()!.length,
        1,
      );
      expect(
          (await readStage(matchB.matchId))?.stage, 'PHONE_AUTHORITY_LOCKED');
      final file = File('${temp.path}/${WatchActivationReportStore.fileName}');
      final saved = file.readAsStringSync();
      file.writeAsStringSync('{', flush: true);
      final broken = await _post(restarted, report);
      expect(broken['reason'], 'report-unreadable');
      expect(file.readAsStringSync(), '{');
      file.writeAsStringSync(saved, flush: true);
      expect(reports.find(matchB.matchId)!.contentHash, documentB.contentHash);
      expect(
          (await readStage(matchB.matchId))?.stage, 'PHONE_AUTHORITY_LOCKED');
    });

    test('historical lock and activation cannot admit a transferred match',
        () async {
      final bridge = WatchProvisionDebugBridge(
        boundary: composition.boundary,
        phoneOriginDeviceId: identity.originDeviceId,
        port: port + 3,
        storageRoot: temp,
        database: database,
        controlledSelectedActivation: true,
        correlationFile: File('${temp.path}/$transferWatchCorrelationName'),
      );
      addTearDown(bridge.stop);
      expect(
        await bridge.start(matchC.matchId),
        WatchProvisionBridgeDisposition.listening,
      );
      Future<Map<String, Object?>> historicalLock(String matchId, String hash) {
        return _post(bridge, {
          'operation': 'lock',
          'installationId': watchInstallation,
          'writerDeviceId': watchInstallation,
          'requestId': requestC,
          'generation': 1,
          'matchId': matchId,
          'contentHash': hash,
          'principalId': identity.authorityPrincipalId,
          'readBack': true,
        });
      }

      final listener =
          await historicalLock(matchC.matchId, documentC.contentHash);
      expect(listener['reason'], 'historical-authority');
      final other = await historicalLock(matchB.matchId, documentB.contentHash);
      expect(other['reason'], 'match');
      final rules = File('${temp.path}/forref_match_competition_rules.json');
      final rulesText = rules.readAsStringSync();
      rules.writeAsStringSync('{', flush: true);
      final missingRules =
          await historicalLock(matchC.matchId, documentC.contentHash);
      expect(missingRules['reason'], 'historical-authority');
      rules.writeAsStringSync(rulesText, flush: true);
      final registry = File('${temp.path}/${WatchTransferRegistry.fileName}');
      final registryText = registry.readAsStringSync();
      final decoded = jsonDecode(registryText) as Map<String, Object?>;
      final matches = [
        for (final item in decoded['matches']! as List)
          Map<String, Object?>.from(item as Map),
      ];
      decoded['matches'] = [...matches, ...matches];
      registry.writeAsStringSync(jsonEncode(decoded), flush: true);
      final ambiguous =
          await historicalLock(matchC.matchId, documentC.contentHash);
      expect(ambiguous['reason'], 'transfer-ambiguous');
      registry.writeAsStringSync(registryText, flush: true);
      final selected = await _post(bridge, {
        'operation': 'selected-lock',
        'installationId': watchInstallation,
        'writerDeviceId': watchInstallation,
        'requestId': requestB,
        'generation': 1,
        'matchId': matchB.matchId,
        'contentHash': 'ab' * 32,
        'principalId': identity.authorityPrincipalId,
      });
      expect(selected['disposition'], 'refused');
      expect(selected['reason'], 'content-hash');
      final fallback =
          await historicalLock(matchC.matchId, documentC.contentHash);
      expect(fallback['reason'], 'historical-authority');
      final activation = await _post(bridge, {
        'operation': 'activation',
        'type': 'WATCH_ACTIVATED_V1',
        'installationId': watchInstallation,
        'writerDeviceId': watchInstallation,
        'requestId': requestC,
        'generation': 1,
        'matchId': matchC.matchId,
        'contentHash': documentC.contentHash,
        'principalId': identity.authorityPrincipalId,
        'readBack': true,
      });
      expect(activation['reason'], 'historical-authority');
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(matchB.matchId),
        isNull,
      );
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(matchC.matchId),
        isNull,
      );
      expect(
        File('${temp.path}/${WatchActivationReportStore.fileName}')
            .existsSync(),
        isFalse,
      );
      expect((await readStage(matchA.matchId))?.stage, 'CONFIG_PREPARED');
      expect((await readStage(matchB.matchId))?.stage, 'CONFIG_PREPARED');
      expect((await readStage(matchC.matchId))?.stage, 'CONFIG_PREPARED');
    });

    test('the first activation report requires the persistent identity',
        () async {
      final bridge = WatchProvisionDebugBridge(
        boundary: composition.boundary,
        phoneOriginDeviceId: identity.originDeviceId,
        port: port + 4,
        storageRoot: temp,
        database: database,
        controlledSelectedActivation: true,
        correlationFile: File('${temp.path}/$transferWatchCorrelationName'),
      );
      addTearDown(bridge.stop);
      expect(
        await bridge.start(matchC.matchId),
        WatchProvisionBridgeDisposition.listening,
      );
      final lockBody = <String, Object?>{
        'operation': 'selected-lock',
        'installationId': watchInstallation,
        'writerDeviceId': watchInstallation,
        'requestId': requestB,
        'generation': 1,
        'matchId': matchB.matchId,
        'contentHash': documentB.contentHash,
        'principalId': identity.authorityPrincipalId,
        'readBack': true,
      };
      expect((await _post(bridge, lockBody))['disposition'], 'locked');
      final report = Map<String, Object?>.from(lockBody);
      report['operation'] = 'selected-activation';
      report['type'] = 'WATCH_ACTIVATED_V1';
      report['readBack'] = true;
      final wrongRequest = Map<String, Object?>.from(report);
      wrongRequest['requestId'] = requestA;
      expect(
          (await _post(bridge, wrongRequest))['reason'], 'request-correlation');
      final wrongWatch = Map<String, Object?>.from(report);
      wrongWatch['installationId'] = otherInstallation;
      wrongWatch['writerDeviceId'] = otherInstallation;
      expect((await _post(bridge, wrongWatch))['reason'], 'pairing-mismatch');
      final generation = await admitSelectedActivationReport(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        body: report,
        installationId: watchInstallation,
        requestId: requestB,
        generation: 2,
      );
      expect(generation['reason'], 'generation');
      final registry = File('${temp.path}/${WatchTransferRegistry.fileName}');
      final registryText = registry.readAsStringSync();
      final unstable = await admitSelectedActivationReport(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        body: report,
        installationId: watchInstallation,
        requestId: requestB,
        generation: 1,
        beforeRecheck: () {
          final decoded = jsonDecode(registryText) as Map<String, Object?>;
          final matches = [
            for (final item in decoded['matches']! as List)
              Map<String, Object?>.from(item as Map),
          ];
          for (final item in matches) {
            if (item['matchId'] == matchB.matchId) item['requestId'] = requestA;
          }
          decoded['matches'] = matches;
          registry.writeAsStringSync(jsonEncode(decoded), flush: true);
        },
      );
      expect(unstable['reason'], 'evidence-unstable');
      registry.writeAsStringSync(registryText, flush: true);
      final pair = File('${temp.path}/$pairWatchCorrelationName');
      final pairText = pair.readAsStringSync();
      final pairing = await admitSelectedActivationReport(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        body: report,
        installationId: watchInstallation,
        requestId: requestB,
        generation: 1,
        beforeRecheck: () {
          pair.writeAsStringSync(
            jsonEncode({
              'v': 1,
              'generation': 1,
              'phase': 'verified',
              'requestId': requestA,
              'installationId': watchInstallation,
              'matchId': matchA.matchId,
              'contentHash': documentA.contentHash,
            }),
            flush: true,
          );
        },
      );
      expect(pairing['reason'], 'evidence-unstable');
      pair.writeAsStringSync(pairText, flush: true);
      expect(
        File('${temp.path}/${WatchActivationReportStore.fileName}')
            .existsSync(),
        isFalse,
      );
      final recorded = await _post(bridge, report);
      expect(recorded['disposition'], 'recorded');
      expect(recorded['requestId'], requestB);
      expect(recorded['principalId'], identity.authorityPrincipalId);
      final duplicate = await _post(bridge, report);
      expect(duplicate['disposition'], 'recorded');
      final reports = WatchActivationReportStore(
        File('${temp.path}/${WatchActivationReportStore.fileName}'),
      );
      expect(reports.read()!.length, 1);
      reports.failBeforeReplaceForTest = true;
      expect(
        reports.record(
          WatchActivationAcknowledgement(
            matchId: matchA.matchId,
            contentHash: documentA.contentHash,
            installationId: watchInstallation,
            requestId: requestA,
            principalId: identity.authorityPrincipalId,
            generation: 1,
          ),
        ),
        'report-unconfirmed',
      );
      expect(reports.read()!.length, 1);
      expect(reports.find(matchB.matchId)!.requestId, requestB);
      expect(
        File('${temp.path}/${WatchActivationReportStore.fileName}.tmp')
            .existsSync(),
        isFalse,
      );
      reports.failBeforeReplaceForTest = false;
      reports.failPrimaryReadBackForTest = true;
      expect(
        reports.record(
          WatchActivationAcknowledgement(
            matchId: matchA.matchId,
            contentHash: documentA.contentHash,
            installationId: watchInstallation,
            requestId: requestA,
            principalId: identity.authorityPrincipalId,
            generation: 1,
          ),
        ),
        'report-unconfirmed',
      );
      reports.failPrimaryReadBackForTest = false;
      expect(
        reports.record(
          WatchActivationAcknowledgement(
            matchId: matchA.matchId,
            contentHash: documentA.contentHash,
            installationId: watchInstallation,
            requestId: requestA,
            principalId: identity.authorityPrincipalId,
            generation: 1,
          ),
        ),
        'recorded',
      );
      expect(reports.find(matchB.matchId)!.contentHash, documentB.contentHash);
      expect(reports.find(matchA.matchId)!.requestId, requestA);
      final saved = File('${temp.path}/${WatchActivationReportStore.fileName}')
          .readAsStringSync();
      final restarted = WatchActivationReportStore(
        File('${temp.path}/${WatchActivationReportStore.fileName}'),
      );
      expect(restarted.read()!.length, 2);
      restarted.failBeforeReplaceForTest = false;
      File('${temp.path}/${WatchActivationReportStore.fileName}')
          .writeAsStringSync('{', flush: true);
      expect(
        restarted.record(
          WatchActivationAcknowledgement(
            matchId: matchC.matchId,
            contentHash: documentC.contentHash,
            installationId: watchInstallation,
            requestId: requestC,
            principalId: identity.authorityPrincipalId,
            generation: 1,
          ),
        ),
        'report-unreadable',
      );
      expect(
        File('${temp.path}/${WatchActivationReportStore.fileName}')
            .readAsStringSync(),
        '{',
      );
      File('${temp.path}/${WatchActivationReportStore.fileName}')
          .writeAsStringSync(saved, flush: true);
      expect(
          (await readStage(matchB.matchId))?.stage, 'PHONE_AUTHORITY_LOCKED');
      expect((await readStage(matchA.matchId))?.stage, 'CONFIG_PREPARED');
      expect((await readStage(matchC.matchId))?.stage, 'CONFIG_PREPARED');
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(matchA.matchId),
        isNull,
      );
    });

    test('the watch activation function exchanges messages with the phone',
        () async {
      final watch = Directory('${temp.path}/watch')..createSync();
      File('${watch.path}/installation.txt')
          .writeAsStringSync(watchInstallation);
      for (final item in [documentA, documentB, documentC]) {
        File('${watch.path}/forref_watch_transfer_v1.${item.matchId}.root')
            .writeAsStringSync(item.canonical);
        File('${watch.path}/forref_watch_transfer_v1.${item.matchId}.admission')
            .writeAsStringSync(
          'v=1\nhash=${item.contentHash}\nstate=WATCH_CONFIG_VERIFIED\n',
        );
      }
      File('${watch.path}/forref_watch_transfer_correlation_v1.txt')
          .writeAsStringSync(
        '{"installationId":"$watchInstallation","requestId":"$requestC","matchId":"${matchC.matchId}","contentHash":"${documentC.contentHash}","generation":1,"phase":"verified"}',
      );
      final requests = {
        matchA.matchId: requestA,
        matchB.matchId: requestB,
        matchC.matchId: requestC,
      };
      final manifest = File('${watch.path}/manifest.json');
      manifest.writeAsStringSync(jsonEncode({
        'bridge': 'http://127.0.0.1:${port + 5}$forrefWatchProvisionPath',
        'select': matchB.matchId,
        'latest': matchC.matchId,
        'matches': [
          for (final item in [documentA, documentB, documentC])
            {
              'matchId': item.matchId,
              'homeTeamId': item.homeTeamId,
              'homeName': item.homeName,
              'awayTeamId': item.awayTeamId,
              'awayName': item.awayName,
              'halfDurationMs': item.halfDurationMs,
              'contentHash': item.contentHash,
              'writerDeviceId': item.writerDeviceId,
              'requestId': requests[item.matchId],
            },
        ],
      }));
      final bridge = WatchProvisionDebugBridge(
        boundary: composition.boundary,
        phoneOriginDeviceId: identity.originDeviceId,
        port: port + 5,
        storageRoot: temp,
        database: database,
        controlledSelectedActivation: true,
        correlationFile: File('${temp.path}/$transferWatchCorrelationName'),
      );
      addTearDown(bridge.stop);
      expect(
        await bridge.start(matchC.matchId),
        WatchProvisionBridgeDisposition.listening,
      );
      Future<Map<String, Object?>> runFlow({required bool offline}) async {
        final env = Map<String, String>.from(Platform.environment);
        env['FORREF_WATCH_DIR'] = watch.path;
        env['FORREF_ACTIVATION_MANIFEST'] = manifest.path;
        if (offline) {
          env['FORREF_ACTIVATION_OFFLINE'] = '1';
        } else {
          env.remove('FORREF_ACTIVATION_OFFLINE');
        }
        final result = await Process.run(
          'node',
          ['test/selected_activation_flow.mjs'],
          workingDirectory: '../forref_watch_zepp',
          environment: env,
        );
        expect(result.exitCode, 0,
            reason: '${result.stdout}\n${result.stderr}');
        final lines = (result.stdout as String)
            .trim()
            .split('\n')
            .where((line) => line.startsWith('{'))
            .toList();
        return (jsonDecode(lines.last) as Map).cast<String, Object?>();
      }

      final activated = await runFlow(offline: false);
      expect(activated['ok'], isTrue);
      expect(activated['activated'], isTrue);
      expect(activated['reported'], isTrue);
      expect(activated['matchId'], matchB.matchId);
      expect(activated['requestId'], requestB);
      expect(activated['contentHash'], documentB.contentHash);
      expect(
          (await readStage(matchB.matchId))?.stage, 'PHONE_AUTHORITY_LOCKED');
      expect((await readStage(matchA.matchId))?.stage, 'CONFIG_PREPARED');
      expect((await readStage(matchC.matchId))?.stage, 'CONFIG_PREPARED');
      expect(
        (await composition.boundary.durableStore
                .readGenerationOneAuthorityRoot(matchB.matchId))
            ?.deviceId,
        watchInstallation,
      );
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(matchA.matchId),
        isNull,
      );
      final reports = WatchActivationReportStore(
        File('${temp.path}/${WatchActivationReportStore.fileName}'),
      );
      expect(reports.read()!.length, 1);
      expect(reports.find(matchB.matchId)!.requestId, requestB);
      final marker = File(
        '${watch.path}/forref_watch_transfer_v1.${matchB.matchId}.admission',
      ).readAsStringSync();
      expect(marker.contains('WATCH_ACTIVATED'), isTrue);
      expect(
        File('${watch.path}/forref_watch_transfer_v1.${matchA.matchId}.admission')
            .readAsStringSync()
            .contains('WATCH_ACTIVATED'),
        isFalse,
      );
      expect(
        File('${watch.path}/forref_watch_transfer_v1.${matchC.matchId}.admission')
            .readAsStringSync()
            .contains('WATCH_ACTIVATED'),
        isFalse,
      );
      await bridge.stop();
      final offline = await runFlow(offline: true);
      expect(offline['activated'], isTrue);
      expect(offline['reported'], isFalse);
      expect(offline['matchId'], matchB.matchId);
      expect(
        File('${watch.path}/forref_watch_transfer_correlation_v1.txt')
            .readAsStringSync()
            .contains(requestC),
        isTrue,
      );
      expect(
        await bridge.start(matchC.matchId),
        WatchProvisionBridgeDisposition.listening,
      );
      final replayed = await runFlow(offline: false);
      expect(replayed['reported'], isTrue);
      expect(replayed['requestId'], requestB);
      expect(reports.read()!.length, 1);
      final phoneCorrelation = jsonDecode(
        File('${temp.path}/$transferWatchCorrelationName').readAsStringSync(),
      ) as Map<String, Object?>;
      expect(phoneCorrelation['matchId'], matchC.matchId);
    });

    test('ambiguous transfer evidence does not start a lock transaction',
        () async {
      final file = File('${temp.path}/${WatchTransferRegistry.fileName}');
      final original = file.readAsStringSync();
      final store = composition.boundary.durableStore;
      var started = false;
      store.abortWatchAuthorityCommitForTest = () {
        started = true;
        throw StateError('transaction-started');
      };

      Future<void> expectAmbiguous(
        void Function(List<Map<String, Object?>> matches) plant,
      ) async {
        final decoded = jsonDecode(original) as Map<String, Object?>;
        final matches = [
          for (final item in decoded['matches']! as List)
            Map<String, Object?>.from(item as Map),
        ];
        plant(matches);
        decoded['matches'] = matches;
        file.writeAsStringSync(jsonEncode(decoded));
        started = false;
        final result = await lockSelectedMatchAuthority(
          storageRoot: temp,
          database: database,
          boundary: composition.boundary,
          request: lockRequest(matchB, documentB, requestB),
        );
        expect(result.reason, 'transfer-ambiguous');
        expect(result.locked, isFalse);
        expect(result.receipt, isNull);
        expect(started, isFalse);
        expect((await readStage(matchB.matchId))?.stage, 'CONFIG_PREPARED');
        expect(
          await store.readGenerationOneAuthorityRoot(matchB.matchId),
          isNull,
        );
        await expectPrepared(matchA.matchId, documentA.contentHash);
        await expectPrepared(matchC.matchId, documentC.contentHash);
      }

      Map<String, Object?> copyOfB(List<Map<String, Object?>> matches) {
        return Map<String, Object?>.from(
          matches.singleWhere((item) => item['matchId'] == matchB.matchId),
        );
      }

      await expectAmbiguous((matches) => matches.add(copyOfB(matches)));
      await expectAmbiguous((matches) {
        final copy = copyOfB(matches);
        copy['contentHash'] = 'c' * 64;
        matches.add(copy);
      });
      await expectAmbiguous((matches) {
        final copy = copyOfB(matches);
        copy['installationId'] = otherInstallation;
        matches.add(copy);
      });
      await expectAmbiguous((matches) {
        final copy = copyOfB(matches);
        copy['requestId'] = requestA;
        matches.add(copy);
      });

      file.writeAsStringSync('{');
      started = false;
      final unreadable = await lockSelectedMatchAuthority(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        request: lockRequest(matchB, documentB, requestB),
      );
      expect(unreadable.reason, 'registry-unreadable');
      expect(started, isFalse);
      expect(
        await store.readGenerationOneAuthorityRoot(matchB.matchId),
        isNull,
      );
      file.writeAsStringSync(original);
      final unique = WatchTransferRegistry(file).resolveUnique(matchB.matchId);
      expect(
        (unique as WatchTransferUnique).entry.contentHash,
        documentB.contentHash,
      );
      store.abortWatchAuthorityCommitForTest = null;
    });
  });
}

extension on SelectedMatchLockRequest {
  SelectedMatchLockRequest _copy({
    String? operation,
    String? matchId,
    String? contentHash,
    String? writerDeviceId,
    String? principalId,
    int? generation,
    String? requestId,
  }) {
    return SelectedMatchLockRequest(
      operation: operation ?? this.operation,
      matchId: matchId ?? this.matchId,
      contentHash: contentHash ?? this.contentHash,
      writerDeviceId: writerDeviceId ?? this.writerDeviceId,
      principalId: principalId ?? this.principalId,
      generation: generation ?? this.generation,
      requestId: requestId ?? this.requestId,
    );
  }
}

void _memorySql(
  Directory temp,
  String mode,
  String matchId, [
  String? canonical,
]) {
  final result = Process.runSync('python3', [
    '-c',
    r'''
import json, sqlite3, sys
path, mode, match_id = sys.argv[1], sys.argv[2], sys.argv[3]
canonical = sys.argv[4] if len(sys.argv) > 4 else None
con = sqlite3.connect(path, timeout=5)
if mode == 'mismatch':
    row = con.execute(
        'SELECT canonical FROM watch_provision_stages WHERE match_id = ?',
        (match_id,),
    ).fetchone()
    doc = json.loads(row[0])
    doc['clock']['halfDurationMs'] = 20 * 60 * 1000
    con.execute(
        'UPDATE watch_provision_stages SET canonical = ? WHERE match_id = ?',
        (json.dumps(doc, separators=(',', ':')), match_id),
    )
elif mode == 'invalidate':
    con.execute(
        'UPDATE watch_provision_stages SET canonical = ? WHERE match_id = ?',
        ('{}', match_id),
    )
elif mode == 'restore':
    con.execute(
        'UPDATE watch_provision_stages SET canonical = ? WHERE match_id = ?',
        (canonical, match_id),
    )
elif mode == 'history':
    con.execute(
        """
        INSERT INTO committed_match_records (
          record_id, match_id, origin_device_id, origin_sequence, record_json
        ) VALUES (?, ?, 'phone', 1, '{}')
        """,
        ('record-ar11-' + match_id, match_id),
    )
elif mode == 'clear-history':
    con.execute(
        'DELETE FROM committed_match_records WHERE match_id = ?',
        (match_id,),
    )
else:
    raise SystemExit('unknown mode')
con.commit()
''',
    '${temp.path}/forref_match_memory/match_memory.sqlite',
    mode,
    matchId,
    if (canonical != null) canonical,
  ]);
  if (result.exitCode != 0) {
    throw StateError('${result.stdout}${result.stderr}');
  }
}

Match _match(String home, String away, int minutes) {
  return newLocalMatch(DateTime.utc(2026, 12, 2, minutes)).copyWith(
    teams: Teams(
      home: Team(teamId: 'team-$home', name: home),
      away: Team(teamId: 'team-$away', name: away),
    ),
    settings: MatchSettings(halfDurationSeconds: minutes * 60),
  );
}

Future<void> _pair(
  Directory temp,
  LocalMatchDatabase database,
  MatchApplicationComposition composition,
  PhoneCaptureIdentity identity,
) async {
  final historical = newLocalMatch(DateTime.utc(2026, 11, 28)).copyWith(
    teams: const Teams(
      home: Team(teamId: 'team-hist-001', name: 'Hist Home'),
      away: Team(teamId: 'team-hist-002', name: 'Hist Away'),
    ),
  );
  await database.upsertMatch(historical);
  final document = documentForSavedMatch(
    match: historical,
    principalId: identity.authorityPrincipalId,
    installationId: historicalInstallation,
  );
  await composition.boundary.prepareWatchOperatedMatch(
    canonicalMessage: document!.canonical,
    phoneOriginDeviceId: identity.originDeviceId,
  );
  final stage = await composition.boundary.durableStore
      .readWatchProvisionStage(historical.matchId);
  File('${temp.path}/$historicalWatchCorrelationName').writeAsStringSync(
    jsonEncode({
      'v': 1,
      'generation': 1,
      'phase': 'pending',
      'requestId': '33333333-3333-4333-8333-333333333333',
      'installationId': historicalInstallation,
      'matchId': historical.matchId,
      'contentHash': stage!.contentHash,
    }),
    flush: true,
  );
  final historicalBridge = WatchProvisionDebugBridge(
    boundary: composition.boundary,
    phoneOriginDeviceId: identity.originDeviceId,
    port: port,
    correlationFile: File('${temp.path}/$historicalWatchCorrelationName'),
  );
  addTearDown(historicalBridge.stop);
  expect(
    await historicalBridge.start(historical.matchId),
    WatchProvisionBridgeDisposition.listening,
  );
  final pairBridge = WatchProvisionDebugBridge(
    boundary: composition.boundary,
    phoneOriginDeviceId: identity.originDeviceId,
    port: port,
    correlationFile: File('${temp.path}/$pairWatchCorrelationName'),
  );
  addTearDown(pairBridge.stop);
  final opened = await openWatchPairing(
    storageRoot: temp,
    database: database,
    boundary: composition.boundary,
    phoneOriginDeviceId: identity.originDeviceId,
    principalId: identity.authorityPrincipalId,
    pairBridge: pairBridge,
    historicalBridge: historicalBridge,
  );
  expect(opened.status, 'waiting');
  final posted = await _post(pairBridge, {
    'operation': 'pending',
    'installationId': watchInstallation,
    'requestId': '44444444-4444-4444-8444-444444444440',
    'generation': 1,
    'witness': _witness(),
  });
  expect(posted['disposition'], 'prepared');
  await pairBridge.stop();
  await historicalBridge.stop();
}

Future<({WatchTransferOpen open, WatchProvisionDebugBridge bridge})> _send(
  Directory temp,
  LocalMatchDatabase database,
  MatchApplicationComposition composition,
  PhoneCaptureIdentity identity,
  Match match,
) async {
  final bridge = WatchProvisionDebugBridge(
    boundary: composition.boundary,
    phoneOriginDeviceId: identity.originDeviceId,
    port: port,
    correlationFile: File('${temp.path}/$transferWatchCorrelationName'),
  );
  addTearDown(bridge.stop);
  final opened = await sendMatchToWatch(
    storageRoot: temp,
    database: database,
    boundary: composition.boundary,
    phoneOriginDeviceId: identity.originDeviceId,
    principalId: identity.authorityPrincipalId,
    match: match,
    transferBridge: bridge,
  );
  expect(opened.status, anyOf('waiting', 'replay'));
  return (open: opened, bridge: bridge);
}

Map<String, Object?> _witness() {
  final bytes = platformBytesV2('00112233445566778899aabbccddeeff')!;
  return {
    'schema': watchWitnessSchema,
    'candidateKind': 'platform_uuid',
    'candidateDigest': encodeDigestHex(candidateDigestV2Bytes(bytes)),
    'digestVersion': watchCandidateDigestVersionV2,
    'evidenceGrade': watchEvidenceUnverifiedDevice,
    'sourceBuilds': 'watch-pair-034',
  };
}

Future<Map<String, Object?>> _post(
  WatchProvisionDebugBridge bridge,
  Map<String, Object?> body,
) async {
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse('http://${bridge.loopbackEndpoint}$forrefWatchProvisionPath'),
    );
    request.headers.contentType = ContentType.json;
    request.add(utf8.encode(jsonEncode(body)));
    final response = await request.close();
    final text = await utf8.decodeStream(response);
    return (jsonDecode(text) as Map).cast<String, Object?>();
  } finally {
    client.close(force: true);
  }
}
