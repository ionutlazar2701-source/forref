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
