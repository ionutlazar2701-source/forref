import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/infrastructure/match_memory/match_configuration_boundary.dart';
import 'package:referee_phone/match/new_match.dart';
import 'package:referee_phone/officiate/selected_match_activation.dart';
import 'package:referee_phone/officiate/verified_assignment_store.dart';
import 'package:referee_phone/officiate/watch_enroll_session.dart';
import 'package:referee_phone/officiate/watch_match_transfer.dart';
import 'package:referee_phone/officiate/watch_pairing_session.dart';
import 'package:referee_phone/officiate/watch_provision_debug_bridge.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';
import 'package:referee_phone/officiate/watch_transport_gateway.dart'
    show forrefWatchTransportPath;
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/officiate/watch_transfer_registry.dart';
import 'support/configuration_binding.dart';

const historicalInstallation = '11111111-1111-4111-8111-111111111111';
const watchInstallation = '22222222-2222-4222-8222-222222222222';
const otherInstallation = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
const watchRequest = '44444444-4444-4444-8444-444444444444';

Map<String, Object?> _assignmentReceipt(Directory root, String matchId) {
  final stored = VerifiedAssignmentStore(root).find(matchId);
  final assigned = parseAssignmentEnvelopeV2(stored!.canonical).document!;
  return {
    'assignmentHash': assigned.contentHash,
    'principalId': assigned.principalId,
    'recipientInstallationId': assigned.recipientInstallationId,
  };
}

const port = 47271;

void main() {
  late Directory temp;
  late LocalMatchDatabase database;
  late MatchApplicationComposition composition;
  late PhoneCaptureIdentity identity;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('watch_transfer_');
    database = LocalMatchDatabase.memory();
    composition = await MatchApplicationComposition.open(storageRoot: temp);
    identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
    bindAppConfiguration(
      database: database,
      store: composition.boundary.durableStore,
      rulesStore: MatchCompetitionRulesStore(temp),
    );
  });

  tearDown(() async {
    await composition.close();
    await database.close();
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('HW-001 control: two standalone listeners compete for the same port',
      () async {
    final paired = await _pair(temp, database, composition, identity);
    final a = _officiating();
    await database.upsertMatch(a);
    final pair = WatchProvisionDebugBridge(
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      port: 0,
      correlationFile: File('${temp.path}/$pairWatchCorrelationName'),
    );
    addTearDown(pair.stop);
    final principal = identity.authorityPrincipalId;
    expect(
      await pair.listenForPairing(
        match: (await database.getMatch(paired.pairMatchId))!,
        principalId: principal,
      ),
      WatchProvisionBridgeDisposition.listening,
    );
    final endpoint = pair.loopbackEndpoint;
    final transfer = WatchProvisionDebugBridge(
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      port: int.parse(endpoint.split(':').last),
      correlationFile: File('${temp.path}/$transferWatchCorrelationName'),
    );
    addTearDown(transfer.stop);
    expect(
      (await transfer.prepareSavedMatch(
        match: a,
        installationId: watchInstallation,
        principalId: principal,
      ))
          .state,
      WatchProvisionState.configPrepared,
    );
    expect(await transfer.listenForTransfer(a.matchId),
        WatchProvisionBridgeDisposition.failed);
    expect(
        (await _postEndpoint(endpoint, {
          'protocolVersion': 1,
          'operation': 'configuration.pending',
          'installationId': watchInstallation,
          'requestId': watchRequest,
          'generation': 1,
        }))['reason'],
        'path');
    final genericPending = await _postEndpoint(
        endpoint,
        {
          'operation': 'pending',
          'installationId': watchInstallation,
          'requestId': watchRequest,
          'generation': 1,
          'witness': _witness(),
        },
        path: forrefWatchProvisionPath);
    expect(genericPending['matchId'], paired.pairMatchId);
    expect(genericPending['assignment'], isNull);
    stdout.writeln('HW-001 control: 2 socket owners, second bind refused; '
        'ambiguous pending answered by pairing');
    await pair.stop();
    expect(await transfer.listenForTransfer(a.matchId),
        WatchProvisionBridgeDisposition.listening);
    expect(transfer.loopbackEndpoint, endpoint);
    stdout.writeln(
        'HW-001 control: switching to transfer required stop and rebind');
  });

  test('one gateway routes pairing and A45, refuses crossings and stale IDs',
      () async {
    final sync = WatchSyncCoordinator()..provisionPort = 0;
    addTearDown(sync.close);
    final principal = identity.authorityPrincipalId;
    sync.bind(
      storageRoot: temp,
      boundary: composition.boundary,
      database: database,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: principal,
    );
    final pair = sync.requirePairBridge();
    Future<WatchPairingOpen> armPair() => openWatchPairing(
          storageRoot: temp,
          database: database,
          boundary: composition.boundary,
          phoneOriginDeviceId: identity.originDeviceId,
          principalId: principal,
          pairBridge: pair,
        );
    final pairing = await armPair();
    expect(pairing.status, 'waiting');
    var endpoint = sync.endpoint;
    const configRequest = '55555555-5555-4555-8555-555555555555';
    const stale = '66666666-6666-4666-8666-666666666666';
    final base = {
      'installationId': watchInstallation,
      'generation': 1,
      'witness': _witness(),
    };
    Future<Map<String, Object?>> post(String operation, String requestId,
            [Map<String, Object?> extras = const {}]) =>
        _postEndpoint(endpoint, {
          ...base,
          'protocolVersion': 1,
          'operation': operation,
          'requestId': requestId,
          ...extras,
        });

    expect((await post('configuration.pending', configRequest))['reason'],
        'missing');
    expect(await _stage(composition, pairing.matchId), isNull);
    final first = await post('pair.pending', watchRequest);
    expect(first['matchId'], pairing.matchId);
    expect(first['assignment'], isNull);
    final savedPair = File('${temp.path}/$pairWatchCorrelationName');
    final pairEvidence = savedPair.readAsStringSync();

    final a = _officiating();
    await database.upsertMatch(a);
    final bridge = sync.requireTransferBridge();
    final opened = await sendMatchToWatch(
      storageRoot: temp,
      database: database,
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: principal,
      match: a,
      transferBridge: bridge,
      pairBridge: pair,
    );
    expect(opened.status, 'waiting');
    expect((await armPair()).matchId, pairing.matchId);
    await Future.wait([sync.restore(), sync.restore()]);
    expect(pair.loopbackEndpoint, endpoint);
    expect(bridge.loopbackEndpoint, endpoint);
    expect(sync.listenerBinds, 1);
    expect(
        (await post(
            'pair.pending', configRequest, {'matchId': a.matchId}))['reason'],
        'match');
    expect(
        (await post('configuration.pending', watchRequest,
            {'matchId': pairing.matchId}))['reason'],
        'match');
    expect((await post('pair.verified', watchRequest))['reason'], 'operation');
    expect(
        (await post('pair.pending', watchRequest, {
          'type': 'WATCH_PROVISION_VERIFIED_V1',
          'readBack': true,
        }))['reason'],
        'message');
    expect((await post('configuration.lock', configRequest))['reason'],
        'operation');
    expect(await sync.diagnosticBridge.start(a.matchId),
        WatchProvisionBridgeDisposition.listening);
    expect((await post('diagnostic.pending', configRequest))['reason'],
        'historical-authority');
    expect((await post('memory.return', configRequest))['reason'], 'disabled');
    expect(
        (await post('configuration.pending', configRequest,
            {'protocolVersion': 2}))['reason'],
        'protocol-version');
    expect(
        (await _postEndpoint(endpoint, {
          ...base,
          'operation': 'pending',
          'requestId': configRequest,
        }))['reason'],
        'protocol-version');
    expect(
        (await _postEndpoint(
            endpoint,
            {
              ...base,
              'operation': 'pending',
              'requestId': configRequest,
            },
            path: forrefWatchProvisionPath))['reason'],
        'path');
    expect(bridge.boundRequestId, isNull);
    expect(savedPair.readAsStringSync(), pairEvidence);

    final replies = await Future.wait([
      post('pair.pending', watchRequest),
      post('configuration.pending', configRequest),
    ]);
    expect(replies[0]['matchId'], pairing.matchId);
    expect(replies[0]['assignment'], isNull);
    final offer = replies[1];
    expect(offer['matchId'], a.matchId);
    expect(offer['assignment'], isNotNull);
    expect(offer['genesis'], isNull);
    expect(
        (await post('configuration.pending', stale))['reason'], 'correlation');
    expect((await post('pair.pending', stale))['reason'], 'correlation');
    final receipt = {
      'matchId': a.matchId,
      'contentHash': offer['contentHash'],
      'readBack': true,
      'type': 'WATCH_PROVISION_VERIFIED_V1',
      ..._assignmentReceipt(temp, a.matchId),
    };
    expect((await post('configuration.verified', stale, receipt))['reason'],
        'correlation');
    expect(sync.listenerBinds, 1);
    stdout.writeln('Unified gateway: 1 socket bind, 0 rebinds; '
        'concurrent pairing + A45 delivery, crosses and stale ACK refused');

    await sync.close();
    final restarted = WatchSyncCoordinator()..provisionPort = 0;
    addTearDown(restarted.close);
    restarted.bind(
      storageRoot: temp,
      boundary: composition.boundary,
      database: database,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: principal,
    );
    await restarted.restore();
    expect(restarted.link, 'ready');
    expect(restarted.listenerBinds, 1);
    endpoint = restarted.endpoint;
    expect(
        (await post('pair.pending', watchRequest))['matchId'], pairing.matchId);
    expect((await post('configuration.verified', stale, receipt))['reason'],
        'correlation');
    expect(
        (await post(
            'configuration.verified', configRequest, receipt))['disposition'],
        'verified');
    final stageBeforeReplacement = await _stage(composition, a.matchId);
    final visual = restarted.visualPairing!;
    expect(visual.associatedWatch, isNull);
    expect(await restarted.startVisualPairing(), isTrue);
    expect(visual.cancel(visual.sessionId!), isTrue);
    expect(await restarted.startVisualPairing(), isTrue);
    const newWatch = '77777777-7777-4777-8777-777777777777';
    final preview = await _postEndpoint(endpoint, {
      'protocolVersion': 2,
      'operation': 'pair.visual.poll',
      'watchInstallationId': newWatch,
    });
    final approval =
        Map<String, Object?>.of(preview['visual']! as Map<String, Object?>);
    expect(approval.containsKey('mode'), isFalse);
    expect(visual.confirm(visual.sessionId!), isTrue);
    expect(
        (await _postEndpoint(endpoint, {
          'protocolVersion': 2,
          'operation': 'pair.visual.ack',
          'sessionId': approval['sessionId'],
          'phoneInstallationId': approval['phoneInstallationId'],
          'watchInstallationId': approval['watchInstallationId'],
        }))['disposition'],
        'verified');
    expect(visual.associatedWatch, newWatch);
    final stageAfterReplacement = await _stage(composition, a.matchId);
    expect(stageAfterReplacement?.writerDeviceId, watchInstallation);
    expect(stageAfterReplacement?.contentHash,
        stageBeforeReplacement?.contentHash);
    expect(stageAfterReplacement?.canonical, stageBeforeReplacement?.canonical);
    expect(savedPair.readAsStringSync(), pairEvidence);
    expect(restarted.phaseFor(a.matchId), 'verified');
    expect(
        await composition.boundary.durableStore
            .readCommittedForMatch(a.matchId),
        isEmpty);
    expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(a.matchId),
        isNull);
    expect(restarted.listenerBinds, 1);
    stdout.writeln('Unified gateway restart: pairing retained and '
        'only the exact in-flight A45 receipt accepted');
  });

  test('a saved 45-minute match is verified only after the watch read-back',
      () async {
    final paired = await _pair(temp, database, composition, identity);
    final historicalBefore =
        await _stage(composition, paired.historicalMatchId);
    final match = _officiating();
    await database.upsertMatch(match);
    final document = documentForSavedMatch(
      match: match,
      principalId: identity.authorityPrincipalId,
      installationId: watchInstallation,
    );
    expect(document, isNotNull);
    expect(document!.halfDurationMs, 45 * 60 * 1000);
    expect(document.homeName, 'North');
    expect(document.awayName, 'South');

    final opened = await _send(temp, database, composition, identity, match);
    expect(opened.open.status, 'waiting');
    expect(opened.open.historicalUnchanged, isTrue);
    final stage = await _stage(composition, match.matchId);
    expect(stage?.writerDeviceId, watchInstallation);
    expect(stage?.stage, 'CONFIG_PREPARED');
    expect(stage?.contentHash, document.contentHash);
    expect(stage?.canonical, contains(match.matchId));
    expect(
      await composition.boundary.durableStore
          .readGenerationOneAuthorityRoot(match.matchId),
      isNull,
    );

    final pending = await _post(opened.bridge, {
      'operation': 'pending',
      'installationId': watchInstallation,
      'requestId': watchRequest,
      'generation': 1,
      'witness': _witness(),
    });
    expect(pending['disposition'], 'prepared');
    expect(pending['matchId'], match.matchId);
    expect(pending['contentHash'], document.contentHash);
    expect(pending['canonical'], document.canonical);
    expect(opened.bridge.transferResult?.code, 'syncing');

    final verified = await _post(opened.bridge, {
      'operation': 'verified',
      'type': 'WATCH_PROVISION_VERIFIED_V1',
      'readBack': true,
      'installationId': watchInstallation,
      'writerDeviceId': watchInstallation,
      'requestId': watchRequest,
      'matchId': match.matchId,
      'contentHash': document.contentHash,
      'generation': 1,
      ..._assignmentReceipt(temp, match.matchId),
    });
    expect(verified['disposition'], 'verified');
    expect(verified['homeName'], 'North');
    expect(verified['awayName'], 'South');
    expect(verified['halfDurationMs'], 45 * 60 * 1000);
    expect(verified['durable'], isFalse);
    expect(opened.bridge.transferResult?.code, 'verified');
    expect(
      (await composition.boundary.durableStore
              .readCommittedForMatchWithQuarantine(match.matchId))
          .records,
      isEmpty,
    );

    final replay = await _post(opened.bridge, {
      'operation': 'verified',
      'type': 'WATCH_PROVISION_VERIFIED_V1',
      'readBack': true,
      'installationId': watchInstallation,
      'writerDeviceId': watchInstallation,
      'requestId': watchRequest,
      'matchId': match.matchId,
      'contentHash': document.contentHash,
      'generation': 1,
      ..._assignmentReceipt(temp, match.matchId),
    });
    expect(replay['reason'], 'replay');
    expect(opened.bridge.transferResult?.code, 'replay');
    expect(
      (await composition.boundary.durableStore
              .readWatchIdentityEvents(match.matchId))
          .where((event) => event.eventKind == 'watch_witness_observed'),
      hasLength(1),
    );
    final keptAfterReplay = await _stage(composition, match.matchId);
    expect(keptAfterReplay?.writerDeviceId, stage?.writerDeviceId);
    expect(keptAfterReplay?.contentHash, stage?.contentHash);
    expect(
      await composition.boundary.durableStore
          .readGenerationOneAuthorityRoot(match.matchId),
      isNull,
    );

    final other = await _post(opened.bridge, {
      'operation': 'pending',
      'installationId': otherInstallation,
      'requestId': '55555555-5555-4555-8555-555555555555',
      'generation': 1,
      'witness': _witness(),
    });
    expect(other['disposition'], 'refused');
    expect(opened.bridge.transferResult?.code, 'writer-kept');
    expect((await _stage(composition, match.matchId))?.writerDeviceId,
        watchInstallation);

    final historicalAfter = await _stage(composition, paired.historicalMatchId);
    expect(historicalAfter?.writerDeviceId, historicalBefore?.writerDeviceId);
    expect(historicalAfter?.contentHash, historicalBefore?.contentHash);
    expect((await _stage(composition, paired.pairMatchId))?.writerDeviceId,
        watchInstallation);

    await opened.bridge.stop();
    final restarted = WatchProvisionDebugBridge(
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      port: port,
      correlationFile: File('${temp.path}/$transferWatchCorrelationName'),
    );
    addTearDown(restarted.stop);
    final again = await sendMatchToWatch(
      storageRoot: temp,
      database: database,
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
      match: match,
      transferBridge: restarted,
    );
    expect(again.status, 'replay');
    expect(again.historicalUnchanged, isTrue);
    final restartedStage = await _stage(composition, match.matchId);
    expect(restartedStage?.contentHash, stage?.contentHash);
    expect(restartedStage?.writerDeviceId, watchInstallation);
  });

  test('a different configuration, a live match, and the pairing fixture stop',
      () async {
    await _pair(temp, database, composition, identity);
    final match = _officiating();
    await database.upsertMatch(match);
    final otherDocument = documentForSavedMatch(
      match: match.copyWith(
        teams: const Teams(
          home: Team(teamId: 'team-north-001', name: 'North'),
          away: Team(teamId: 'team-south-001', name: 'Other'),
        ),
      ),
      principalId: identity.authorityPrincipalId,
      installationId: watchInstallation,
    );
    await composition.boundary.prepareWatchOperatedMatch(
      canonicalMessage: otherDocument!.canonical,
      phoneOriginDeviceId: identity.originDeviceId,
    );
    final stored = await _stage(composition, match.matchId);
    final conflict = await _send(temp, database, composition, identity, match);
    expect(conflict.open.status, 'conflict');
    final afterConflict = await _stage(composition, match.matchId);
    expect(afterConflict?.contentHash, stored?.contentHash);
    expect(afterConflict?.writerDeviceId, stored?.writerDeviceId);

    final live = await _send(
      temp,
      database,
      composition,
      identity,
      match.copyWith(status: MatchStatus.live),
    );
    expect(live.open.status, 'started');

    final pairs = await database.listNewestFirst();
    final fixture = pairs.firstWhere(
      (item) => item.teams.home.teamId == pairHomeTeamId,
    );
    final refused = await _send(temp, database, composition, identity, fixture);
    expect(refused.open.status, 'fixture');

    final section = File(
      'lib/features/settings/watch_provision_debug_section.dart',
    ).readAsStringSync();
    final send = section.substring(
      section.indexOf('Future<void> _sendToWatch()'),
      section.indexOf('void _onTransfer()'),
    );
    expect(send.contains('_installation'), isFalse);
    expect(send.contains('sendMatchToWatch'), isTrue);
    final app = File('lib/app.dart').readAsStringSync();
    expect(app.contains('sync.restore()'), isTrue);
    expect(section.contains('SUBMIT_WATCH_LOCK_V1'), isFalse);
    expect(section.contains('_pairBridge?.stop()'), isFalse);
    expect(section.contains('_transferBridge?.stop()'), isFalse);
    expect(section.contains('detachUi()'), isTrue);
  });

  test('three saved matches stay verified and the listener survives navigation',
      () async {
    await _pair(temp, database, composition, identity);
    final sync = WatchSyncCoordinator();
    addTearDown(sync.close);
    sync.bind(
      storageRoot: temp,
      boundary: composition.boundary,
      database: database,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
    );
    final bridge = sync.requireTransferBridge();
    final matches = [
      _named(DateTime.utc(2026, 11, 28, 13), 'Alpha', 'Red'),
      _named(DateTime.utc(2026, 11, 28, 14), 'Beta', 'Blue'),
      _named(DateTime.utc(2026, 11, 28, 15), 'Gamma', 'Gold'),
    ];
    for (final match in matches) {
      await database.upsertMatch(match);
      final opened = await sendMatchToWatch(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        phoneOriginDeviceId: identity.originDeviceId,
        principalId: identity.authorityPrincipalId,
        match: match,
        transferBridge: bridge,
        pairBridge: sync.pairBridge,
      );
      expect(opened.status, 'waiting');
      final document = documentForSavedMatch(
        match: match,
        principalId: identity.authorityPrincipalId,
        installationId: watchInstallation,
      )!;
      final hinted = await _post(bridge, {
        'operation': 'pending',
        'installationId': watchInstallation,
        'requestId': watchRequest,
        'matchId': 'previous-match',
        'generation': 1,
        'witness': _witness(),
      });
      expect(hinted['successor'], isTrue);
      expect(hinted['matchId'], match.matchId);
      final pending = await _post(bridge, {
        'operation': 'pending',
        'installationId': watchInstallation,
        'requestId': '55555555-5555-4555-8555-555555555555',
        'generation': 1,
        'witness': _witness(),
      });
      expect(pending['disposition'], 'prepared');
      expect(pending['contentHash'], document.contentHash);
      expect(bridge.transferResult?.code, 'syncing');
      final verified = await _post(bridge, {
        'operation': 'verified',
        'type': 'WATCH_PROVISION_VERIFIED_V1',
        'readBack': true,
        'installationId': watchInstallation,
        'writerDeviceId': watchInstallation,
        'requestId': '55555555-5555-4555-8555-555555555555',
        'matchId': match.matchId,
        'contentHash': document.contentHash,
        'generation': 1,
        ..._assignmentReceipt(temp, match.matchId),
      });
      expect(verified['disposition'], 'verified');
      expect(verified['homeName'], match.teams.home.name);
      expect(verified['durable'], isFalse);
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(match.matchId),
        isNull,
      );
    }
    sync.detachUi();
    final registry = WatchTransferRegistry(
      File('${temp.path}/${WatchTransferRegistry.fileName}'),
    ).read();
    expect(registry, isNotNull);
    expect(registry!.map((entry) => entry.homeName).toSet(), {
      'Alpha',
      'Beta',
      'Gamma',
    });
    final again = await sendMatchToWatch(
      storageRoot: temp,
      database: database,
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
      match: matches.first,
      transferBridge: bridge,
      pairBridge: sync.pairBridge,
    );
    expect(again.status, 'replay');
    final replay = await _post(bridge, {
      'operation': 'verified',
      'type': 'WATCH_PROVISION_VERIFIED_V1',
      'readBack': true,
      'installationId': watchInstallation,
      'writerDeviceId': watchInstallation,
      'requestId': '55555555-5555-4555-8555-555555555555',
      'matchId': matches.first.matchId,
      'contentHash': documentForSavedMatch(
        match: matches.first,
        principalId: identity.authorityPrincipalId,
        installationId: watchInstallation,
      )!
          .contentHash,
      'generation': 1,
      ..._assignmentReceipt(temp, matches.first.matchId),
    });
    expect(replay['reason'], 'replay');
    expect(
      WatchTransferRegistry(
        File('${temp.path}/${WatchTransferRegistry.fileName}'),
      ).read(),
      hasLength(3),
    );
    final changed = matches.first.copyWith(
      teams: const Teams(
        home: Team(teamId: 'team-north-001', name: 'Alpha'),
        away: Team(teamId: 'team-other-001', name: 'Other'),
      ),
    );
    await expectLater(
      database.upsertMatch(changed),
      throwsA(
        isA<ConfigurationFrozen>().having(
          (error) => error.reason,
          'reason',
          'provision-mismatch',
        ),
      ),
    );
    final stored = await database.getMatch(matches.first.matchId);
    expect(stored!.teams.away.teamId, matches.first.teams.away.teamId);
    final conflicted = await sendMatchToWatch(
      storageRoot: temp,
      database: database,
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
      match: changed,
      transferBridge: bridge,
      pairBridge: sync.pairBridge,
    );
    expect(conflicted.status, 'conflict');
    expect(
      WatchTransferRegistry(
        File('${temp.path}/${WatchTransferRegistry.fileName}'),
      )
          .read()!
          .singleWhere((entry) => entry.matchId == changed.matchId)
          .homeName,
      'Alpha',
    );
    final still = await _post(bridge, {
      'operation': 'pending',
      'installationId': watchInstallation,
      'requestId': '66666666-6666-4666-8666-666666666666',
      'generation': 1,
      'witness': _witness(),
    });
    expect(still['disposition'], 'prepared');
    await sync.close();
  });

  test('verified matches keep the activation listener after restart', () async {
    await _pair(temp, database, composition, identity);
    final match = _officiating();
    await database.upsertMatch(match);
    final opened = await _send(temp, database, composition, identity, match);
    final document = documentForSavedMatch(
      match: match,
      principalId: identity.authorityPrincipalId,
      installationId: watchInstallation,
    )!;
    expect(
      (await _post(opened.bridge, {
        'operation': 'pending',
        'installationId': watchInstallation,
        'requestId': watchRequest,
        'generation': 1,
        'witness': _witness(),
      }))['disposition'],
      'prepared',
    );
    expect(
      (await _post(opened.bridge, {
        'operation': 'verified',
        'type': 'WATCH_PROVISION_VERIFIED_V1',
        'readBack': true,
        'installationId': watchInstallation,
        'writerDeviceId': watchInstallation,
        'requestId': watchRequest,
        'matchId': match.matchId,
        'contentHash': document.contentHash,
        'generation': 1,
        ..._assignmentReceipt(temp, match.matchId),
      }))['disposition'],
      'verified',
    );
    await opened.bridge.stop();

    final sync = WatchSyncCoordinator();
    addTearDown(sync.close);
    sync.provisionPort = 47331;
    sync.bind(
      storageRoot: temp,
      boundary: composition.boundary,
      database: database,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
    );
    final pairFile = File('${temp.path}/$pairWatchCorrelationName');
    expect(pairFile.existsSync(), isTrue);
    await sync.restore();
    expect(sync.link, 'ready');
    expect(sync.transferBridge, isNull);
    expect(
      sync.pairBridge?.disposition,
      WatchProvisionBridgeDisposition.listening,
    );
    expect(
      (await _post(sync.pairBridge!, {
        'operation': 'selected-lock',
        'installationId': watchInstallation,
        'requestId': watchRequest,
        'generation': 1,
        'matchId': match.matchId,
      }))['reason'],
      'prepare-only',
    );

    expect(await sync.openControlledActivation(), 'controlled');
    expect(sync.transferBridge?.disposition,
        WatchProvisionBridgeDisposition.listening);
    expect(sync.pairBridge?.disposition,
        WatchProvisionBridgeDisposition.listening);
    expect(sync.listenerBinds, 1);
    final answer = await _post(sync.transferBridge!, {
      'operation': 'selected-lock',
      'installationId': watchInstallation,
      'requestId': watchRequest,
      'generation': 1,
      'matchId': match.matchId,
    });
    expect(answer['reason'], isNot('prepare-only'));
    final registry = WatchTransferRegistry(
      File('${temp.path}/${WatchTransferRegistry.fileName}'),
    ).read();
    expect(registry, isNotNull);
    expect(
      registry!.singleWhere((entry) => entry.matchId == match.matchId).phase,
      'verified',
    );
    expect(pairFile.readAsStringSync(), isNotEmpty);
    expect(
      File('${temp.path}/$controlledActivationGateName')
          .readAsStringSync()
          .trim(),
      'controlled',
    );
  });
}

Match _named(DateTime kickoff, String home, String away) {
  return newLocalMatch(kickoff).copyWith(
    teams: Teams(
      home: Team(teamId: 'team-${home.toLowerCase()}', name: home),
      away: Team(teamId: 'team-${away.toLowerCase()}', name: away),
    ),
  );
}

Match _officiating() {
  return newLocalMatch(DateTime.utc(2026, 11, 28, 12)).copyWith(
    teams: const Teams(
      home: Team(teamId: 'team-north-001', name: 'North'),
      away: Team(teamId: 'team-south-001', name: 'South'),
    ),
  );
}

Future<WatchProvisionPhoneStage?> _stage(
  MatchApplicationComposition composition,
  String matchId,
) {
  return composition.boundary.durableStore.readWatchProvisionStage(matchId);
}

class _Paired {
  const _Paired(this.historicalMatchId, this.pairMatchId);
  final String historicalMatchId;
  final String pairMatchId;
}

Future<_Paired> _pair(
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
  final stage = await _stage(composition, historical.matchId);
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
    'requestId': watchRequest,
    'generation': 1,
    'witness': _witness(),
  });
  expect(posted['disposition'], 'prepared');
  await pairBridge.stop();
  return _Paired(historical.matchId, opened.matchId);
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
) {
  if (bridge.gateway != null) {
    final operation = body['operation'] as String;
    final family = operation.startsWith('selected-')
        ? 'diagnostic'
        : bridge.correlationNamespace == 'pair'
            ? 'pair'
            : 'configuration';
    body = {...body, 'protocolVersion': 1, 'operation': '$family.$operation'};
  }
  return _postEndpoint(
    bridge.loopbackEndpoint,
    body,
    path: bridge.gateway != null
        ? forrefWatchTransportPath
        : forrefWatchProvisionPath,
  );
}

Future<Map<String, Object?>> _postEndpoint(
  String endpoint,
  Map<String, Object?> body, {
  String path = forrefWatchTransportPath,
}) async {
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse('http://$endpoint$path'),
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
