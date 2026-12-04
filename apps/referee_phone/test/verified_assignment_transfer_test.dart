import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:match_core/match_core.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/match/new_match.dart';
import 'package:referee_phone/match_application/authoritative_capture_command.dart';
import 'package:referee_phone/officiate/watch_enroll_session.dart';
import 'package:referee_phone/officiate/verified_assignment_store.dart';
import 'package:referee_phone/officiate/watch_match_transfer.dart';
import 'package:referee_phone/officiate/watch_pairing_session.dart';
import 'package:referee_phone/officiate/watch_provision_debug_bridge.dart';
import 'package:referee_phone/officiate/watch_transfer_registry.dart';
import 'support/configuration_binding.dart';

const historicalInstallation = '11111111-1111-4111-8111-111111111111';
const watchInstallation = '22222222-2222-4222-8222-222222222222';
const otherInstallation = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
const watchRequest = '44444444-4444-4444-8444-444444444444';
const port = 47321;

void main() {
  late Directory temp;
  late LocalMatchDatabase database;
  late MatchApplicationComposition composition;
  late PhoneCaptureIdentity identity;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('verified_assignment_');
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

  test(
      'three verified assignments open from the stored envelope without activation',
      () async {
    await _pair(temp, database, composition, identity);
    final bridge = _bridge(temp, composition, identity);
    final alpha = _match('Alpha', 'Beta', 45);
    final bravo = _match('East', 'West', 35);
    final charlie = _match('Red', 'Blue', 30);
    for (final match in [alpha, bravo, charlie]) {
      await database.upsertMatch(match);
      final opened = await sendMatchToWatch(
        storageRoot: temp,
        database: database,
        boundary: composition.boundary,
        phoneOriginDeviceId: identity.originDeviceId,
        principalId: identity.authorityPrincipalId,
        match: match,
        transferBridge: bridge,
      );
      expect(opened.status, 'waiting');
      final stage = await composition.boundary.durableStore
          .readWatchProvisionStage(match.matchId);
      expect(stage?.stage, 'CONFIG_PREPARED');
      expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(match.matchId),
        isNull,
      );
      final pending = await _post(bridge, {
        'operation': 'pending',
        'installationId': watchInstallation,
        'requestId': watchRequest,
        'generation': 1,
        'matchId': match.matchId,
        'witness': _witness(),
      });
      expect(pending['disposition'], 'prepared');
      final document =
          parseAssignmentEnvelopeV2(pending['assignment']! as String).document;
      expect(document, isNotNull);
      expect(document!.matchId, match.matchId);
      expect(document.recipientInstallationId, watchInstallation);
      expect(document.homeName, match.teams.home.name);
      expect(document.awayName, match.teams.away.name);
      expect(
          document.halfDurationMs, match.settings.halfDurationSeconds * 1000);
      expect(document.participants, isEmpty);
      expect(document.competitionRules, isNull);
      expect(pending['assignmentHash'], document.contentHash);
      expect(pending['principalId'], document.principalId);
      expect(pending['recipientInstallationId'], watchInstallation);
      expect(pending['generation'], 1);
      expect(pending['matchId'], match.matchId);
    }

    final store = VerifiedAssignmentStore(temp);
    expect(store.length, 3);

    final restarted = VerifiedAssignmentStore(temp);
    expect(restarted.length, 3);
    expect(restarted.find(alpha.matchId)?.canonical,
        store.find(alpha.matchId)?.canonical);

    await bridge.stop();
    final retryBridge = _bridge(temp, composition, identity);
    final retried = await sendMatchToWatch(
      storageRoot: temp,
      database: database,
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
      match: alpha,
      transferBridge: retryBridge,
    );
    expect(retried.status, anyOf('waiting', 'replay'));
    expect(restarted.length, 3);
    expect(
      WatchTransferRegistry(
              File('${temp.path}/${WatchTransferRegistry.fileName}'))
          .read()
          ?.length,
      3,
    );

    final changed = alpha.copyWith(
      teams: const Teams(
        home: Team(teamId: 'team-alpha', name: 'Changed'),
        away: Team(teamId: 'team-beta', name: 'Beta'),
      ),
    );
    final conflict = await sendMatchToWatch(
      storageRoot: temp,
      database: database,
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
      match: changed,
      transferBridge: retryBridge,
    );
    expect(conflict.status, 'conflict');
    expect(restarted.find(alpha.matchId)?.canonical.contains('Alpha'), isTrue);
    expect(restarted.length, 3);
    File('${temp.path}/${VerifiedAssignmentStore.fileNameFor(alpha.matchId)}')
        .writeAsStringSync('broken', flush: true);
    expect(restarted.find(alpha.matchId), isNull);
    expect(restarted.find(bravo.matchId)?.canonical.contains('East'), isTrue);
    expect(restarted.find(charlie.matchId)?.canonical.contains('Blue'), isTrue);

    final delta = _match('Odd', 'Even', 40);
    await database.upsertMatch(delta);
    final planted = assignmentEnvelopeForMatch(
      match: delta,
      principalId: identity.authorityPrincipalId,
      recipientInstallationId: otherInstallation,
      rules: const CompetitionRulesMissing(),
    ) as AssignmentSupplied;
    expect(
      VerifiedAssignmentStore(temp).commit(planted.envelope),
      isA<AssignmentCommitted>(),
    );
    final wrong = await sendMatchToWatch(
      storageRoot: temp,
      database: database,
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
      match: delta,
      transferBridge: retryBridge,
    );
    expect(wrong.status, 'recipient');
    expect(restarted.find(delta.matchId)?.recipientInstallationId,
        otherInstallation);
    expect(restarted.length, 4);

    final captured = await composition.boundary.captureAndCommit(
      AuthoritativeCaptureCommand(
        context: identity.contextFor(alpha.matchId),
        recordKind: RecordKind.action,
        payload: StructuredPayload(const {'kind': 'capture'}),
        integrity: const IntegrityMetadata(),
      ),
    );
    expect(
      (captured as DurableCommitFailure).reason,
      SqliteDurableMatchStore.sportingAuthoringRefusedReason,
    );
    final source =
        File('lib/officiate/watch_match_transfer.dart').readAsStringSync();
    expect(source.contains('lockSelectedMatchAuthority'), isFalse);
    expect(source.contains('lockWatchAuthority'), isFalse);
    expect(source.contains('VerifiedAssignmentStore'), isTrue);
  });

  test(
      'interrupted assignment persistence retries and a lost acknowledgement keeps the file',
      () async {
    await _pair(temp, database, composition, identity);
    final match = _match('North', 'South', 45);
    await database.upsertMatch(match);
    final rules =
        await MatchCompetitionRulesStore(temp).readEvidence(match.matchId);
    final supplied = assignmentEnvelopeForMatch(
      match: match,
      principalId: identity.authorityPrincipalId,
      recipientInstallationId: watchInstallation,
      rules: rules,
    );
    expect(supplied, isA<AssignmentSupplied>());
    final envelope = (supplied as AssignmentSupplied).envelope;
    final store = VerifiedAssignmentStore(temp);
    store.failBeforeRenameForTest = true;
    final interrupted = store.commit(envelope);
    expect(interrupted, isA<AssignmentRefused>());
    expect((interrupted as AssignmentRefused).reason, 'assignment-readback');
    expect(store.find(match.matchId), isNull);
    store.failBeforeRenameForTest = false;
    final published = store.commit(envelope);
    expect(published, isA<AssignmentCommitted>());
    final file = File(
        '${temp.path}/${VerifiedAssignmentStore.fileNameFor(match.matchId)}');
    final bytes = file.readAsStringSync();

    final bridge = _bridge(temp, composition, identity);
    final opened = await sendMatchToWatch(
      storageRoot: temp,
      database: database,
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
      match: match,
      transferBridge: bridge,
    );
    expect(opened.status, anyOf('waiting', 'replay', 'syncing'));
    expect(file.readAsStringSync(), bytes);
    final stage = await composition.boundary.durableStore
        .readWatchProvisionStage(match.matchId);
    final v1Hash = stage!.contentHash;
    final changed = AssignmentEnvelopeV2(
      matchId: envelope.matchId,
      recipientInstallationId: envelope.recipientInstallationId,
      principalId: 'other-principal',
      homeTeamId: envelope.homeTeamId,
      homeName: envelope.homeName,
      awayTeamId: envelope.awayTeamId,
      awayName: envelope.awayName,
      halfDurationMs: envelope.halfDurationMs,
      participants: envelope.participants,
      competitionRules: envelope.competitionRules,
    );
    final refused = store.commit(changed);
    expect(refused, isA<AssignmentRefused>());
    expect((refused as AssignmentRefused).reason, 'conflict');
    expect(file.readAsStringSync(), bytes);
    expect(
      (await composition.boundary.durableStore
              .readWatchProvisionStage(match.matchId))!
          .contentHash,
      v1Hash,
    );

    final pending = await _post(bridge, {
      'operation': 'pending',
      'installationId': watchInstallation,
      'requestId': watchRequest,
      'generation': 1,
      'witness': _witness(),
    });
    expect(pending['disposition'], 'prepared');
    expect(pending['assignmentHash'],
        parseAssignmentEnvelopeV2(bytes).document!.contentHash);
    expect(file.readAsStringSync(), bytes);
    final refusedReceipt = await _post(bridge, {
      'operation': 'verified',
      'type': 'WATCH_PROVISION_VERIFIED_V1',
      'readBack': true,
      'installationId': watchInstallation,
      'writerDeviceId': watchInstallation,
      'requestId': watchRequest,
      'matchId': match.matchId,
      'contentHash': v1Hash,
      'generation': 1,
      'assignmentHash': 'ab' * 32,
      'principalId': identity.authorityPrincipalId,
      'recipientInstallationId': watchInstallation,
    });
    expect(refusedReceipt['reason'], 'assignment');
    expect(file.readAsStringSync(), bytes);
    await bridge.stop();

    final quarantined = _match('East', 'West', 35);
    await database.upsertMatch(quarantined);
    final db =
        sqlite3.open('${temp.path}/forref_match_memory/match_memory.sqlite');
    db.execute(
      '''
      INSERT INTO committed_match_records (
        record_id, match_id, origin_device_id, origin_sequence, record_json
      ) VALUES (?, ?, 'phone', 1, '{}')
      ''',
      ['quarantine-${quarantined.matchId}', quarantined.matchId],
    );
    db.close();
    final blocked = await sendMatchToWatch(
      storageRoot: temp,
      database: database,
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
      match: quarantined,
      transferBridge: _bridge(temp, composition, identity),
    );
    expect(blocked.status, 'quarantine');
    expect(
      File('${temp.path}/${VerifiedAssignmentStore.fileNameFor(quarantined.matchId)}')
          .existsSync(),
      isFalse,
    );
  });

  test('the side receipt is bound and a changed configuration is not issued',
      () async {
    await _pair(temp, database, composition, identity);
    final bridge = _bridge(temp, composition, identity);
    final match = _match('North', 'South', 45);
    await database.upsertMatch(match);
    final opened = await sendMatchToWatch(
      storageRoot: temp,
      database: database,
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
      match: match,
      transferBridge: bridge,
    );
    expect(opened.status, anyOf('waiting', 'replay', 'syncing'));
    final file = File(
      '${temp.path}/${VerifiedAssignmentStore.fileNameFor(match.matchId)}',
    );
    final original = file.readAsStringSync();
    final document = parseAssignmentEnvelopeV2(original).document!;
    final registry = WatchTransferRegistry(
      File('${temp.path}/${WatchTransferRegistry.fileName}'),
    );
    expect(registry.find(match.matchId)!.assignmentHash, document.contentHash);
    final pending = await _post(bridge, {
      'operation': 'pending',
      'installationId': watchInstallation,
      'requestId': watchRequest,
      'generation': 1,
      'witness': _witness(),
    });
    expect(pending['disposition'], 'prepared');
    final accepted = await _post(bridge, {
      'operation': 'verified',
      'installationId': watchInstallation,
      'requestId': watchRequest,
      'generation': 1,
      'matchId': match.matchId,
      'contentHash': pending['contentHash'],
      'writerDeviceId': watchInstallation,
      'readBack': true,
      'type': 'WATCH_PROVISION_VERIFIED_V1',
      'assignmentHash': document.contentHash,
      'principalId': document.principalId,
      'recipientInstallationId': watchInstallation,
    });
    expect(accepted['disposition'], 'verified');
    expect(accepted['assignmentHash'], document.contentHash);
    expect(file.readAsStringSync(), original);

    final changed = AssignmentEnvelopeV2(
      matchId: document.matchId,
      recipientInstallationId: document.recipientInstallationId,
      principalId: document.principalId,
      homeTeamId: document.homeTeamId,
      homeName: document.homeName,
      awayTeamId: document.awayTeamId,
      awayName: document.awayName,
      halfDurationMs: document.halfDurationMs,
      participants: [
        AssignmentParticipantV2(
          participantId: 'p-9',
          teamId: document.homeTeamId,
          name: 'Nine',
        ),
      ],
      competitionRules: document.competitionRules,
    );
    file.writeAsStringSync(changed.canonical, flush: true);
    final shifted = await _post(bridge, {
      'operation': 'verified',
      'installationId': watchInstallation,
      'requestId': watchRequest,
      'generation': 1,
      'matchId': match.matchId,
      'contentHash': pending['contentHash'],
      'writerDeviceId': watchInstallation,
      'readBack': true,
      'type': 'WATCH_PROVISION_VERIFIED_V1',
      'assignmentHash': changed.contentHash,
      'principalId': document.principalId,
      'recipientInstallationId': watchInstallation,
    });
    expect(shifted['reason'], 'assignment');
    expect(file.readAsStringSync(), changed.canonical);
    expect(registry.find(match.matchId)!.assignmentHash, document.contentHash);

    file.deleteSync();
    final missing = await _post(bridge, {
      'operation': 'verified',
      'installationId': watchInstallation,
      'requestId': watchRequest,
      'generation': 1,
      'matchId': match.matchId,
      'contentHash': pending['contentHash'],
      'writerDeviceId': watchInstallation,
      'readBack': true,
      'type': 'WATCH_PROVISION_VERIFIED_V1',
    });
    expect(missing['disposition'], 'refused');
    expect(missing['reason'], 'assignment');
    expect(file.existsSync(), isFalse);
    await bridge.stop();

    final other = _match('East', 'West', 35);
    await database.upsertMatch(other);
    final moved = await sendMatchToWatch(
      storageRoot: temp,
      database: database,
      boundary: composition.boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
      match: other,
      transferBridge: _bridge(temp, composition, identity),
      beforeDurableAssignmentForTest: () async {
        await database.upsertMatch(
          other.copyWith(
            settings: const MatchSettings(halfDurationSeconds: 40 * 60),
          ),
        );
      },
    );
    expect(moved.status, 'conflict');
    expect(
      File('${temp.path}/${VerifiedAssignmentStore.fileNameFor(other.matchId)}')
          .existsSync(),
      isFalse,
    );
  });
}

Match _match(String home, String away, int minutes) {
  return newLocalMatch(DateTime.utc(2026, 12, 4, 12, minutes)).copyWith(
    teams: Teams(
      home: Team(teamId: 'team-${home.toLowerCase()}', name: home),
      away: Team(teamId: 'team-${away.toLowerCase()}', name: away),
    ),
    settings: MatchSettings(halfDurationSeconds: minutes * 60),
  );
}

WatchProvisionDebugBridge _bridge(
  Directory temp,
  MatchApplicationComposition composition,
  PhoneCaptureIdentity identity,
) {
  final bridge = WatchProvisionDebugBridge(
    boundary: composition.boundary,
    phoneOriginDeviceId: identity.originDeviceId,
    port: port,
    correlationFile: File('${temp.path}/$transferWatchCorrelationName'),
  );
  addTearDown(bridge.stop);
  return bridge;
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
  expect(await historicalBridge.start(historical.matchId),
      WatchProvisionBridgeDisposition.listening);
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
  await historicalBridge.stop();
}

Map<String, Object?> _witness() {
  final bytes = platformBytesV2('00112233445566778899aabbccddeeff')!;
  return {
    'schema': watchWitnessSchema,
    'candidateKind': 'platform_uuid',
    'candidateDigest': encodeDigestHex(candidateDigestV2Bytes(bytes)),
    'digestVersion': watchCandidateDigestVersionV2,
    'evidenceGrade': watchEvidenceUnverifiedDevice,
    'sourceBuilds': 'ssr-001b',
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
