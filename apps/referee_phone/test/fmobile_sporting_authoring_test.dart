import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/configuration_frozen.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/infrastructure/match_memory/uuid_record_identity_generator.dart';
import 'package:referee_phone/match/match_session.dart';
import 'package:referee_phone/match/new_match.dart';
import 'package:referee_phone/match_application/authoritative_capture_command.dart';
import 'package:referee_phone/match_application/kick_off_authority.dart';
import 'package:referee_phone/routing/app_router.dart';
import 'support/configuration_binding.dart';

void main() {
  const reason = SqliteDurableMatchStore.sportingAuthoringRefusedReason;

  late Directory temp;
  late MatchApplicationComposition composition;
  late PhoneCaptureIdentity identity;
  late LocalMatchDatabase database;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('fmobile_authoring_');
    composition = await MatchApplicationComposition.open(storageRoot: temp);
    identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
    database = LocalMatchDatabase.memory();
    bindStorageOnlyMatchWrites(database);
  });

  tearDown(() async {
    await composition.close();
    await database.close();
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('an unassigned match cannot be started or scored from FMobile',
      () async {
    final context = identity.contextFor('match-unassigned');
    final kickOff = await composition.boundary.commitKickOff(
      context,
      period: const PeriodIdentity(index: 1),
    );
    expect(kickOff, isA<KickOffAuthorityRejected>());
    expect((kickOff as KickOffAuthorityRejected).reason, reason);
    final goal = await composition.boundary.commitGoal(
      context,
      scoringTeamId: MatchTeamId('team-home-001'),
      captureIntentId: 'intent-1',
    );
    expect(goal, isA<DurableCommitFailure>());
    expect((goal as DurableCommitFailure).reason, reason);
    expect(
      await composition.boundary.durableStore.readCommittedForMatch(
        'match-unassigned',
      ),
      isEmpty,
    );
    expect(
      await composition.boundary.durableStore.readGenerationOneAuthorityRoot(
        'match-unassigned',
      ),
      isNull,
    );
  });

  test('a transferred match stays prepared when FMobile tries to officiate',
      () async {
    final fixture = jsonDecode(
      File('../../packages/forref_match_core/test/fixtures/watch_provision_v1.json')
          .readAsStringSync(),
    ) as Map<String, Object?>;
    composition.boundary.durableStore.observeConfiguration =
        (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: fixture['contentHash']! as String,
        rulesFingerprint: 'rules-unresolved',
      );
    };
    final prepared = await composition.boundary.prepareWatchOperatedMatch(
      canonicalMessage: fixture['canonical']! as String,
      phoneOriginDeviceId: identity.originDeviceId,
    );
    expect(prepared.state, WatchProvisionState.configPrepared);
    final context = identity.contextFor('match-watch-001');
    expect(
      await composition.boundary.commitMatchStarted(context),
      isA<DurableCommitFailure>(),
    );
    final stage = await composition.boundary.durableStore
        .readWatchProvisionStage('match-watch-001');
    expect(stage?.stage, 'CONFIG_PREPARED');
    expect(
      await composition.boundary.durableStore.readCommittedForMatch(
        'match-watch-001',
      ),
      isEmpty,
    );
  });

  test('a previously activated match keeps its root and gains no phone record',
      () async {
    final fixture = jsonDecode(
      File('../../packages/forref_match_core/test/fixtures/watch_provision_v1.json')
          .readAsStringSync(),
    ) as Map<String, Object?>;
    composition.boundary.durableStore.observeConfiguration =
        (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: fixture['contentHash']! as String,
        rulesFingerprint: 'rules-unresolved',
      );
    };
    final canonical = fixture['canonical']! as String;
    await composition.boundary.prepareWatchOperatedMatch(
      canonicalMessage: canonical,
      phoneOriginDeviceId: identity.originDeviceId,
    );
    final locked = await composition.boundary.lockWatchAuthority(
      canonicalMessage: canonical,
      phoneOriginDeviceId: identity.originDeviceId,
      receipt: WatchConfigVerifiedReceipt(
        contentHash: fixture['contentHash']! as String,
        writerDeviceId: fixture['localInstallationId']! as String,
        generation: 1,
        readBack: true,
      ),
      transportAvailable: true,
    );
    expect(locked.state, WatchProvisionState.phoneAuthorityLocked);
    final before = await composition.boundary.durableStore
        .readGenerationOneAuthorityRoot('match-watch-001');
    expect(before?.deviceId, fixture['localInstallationId']);
    final ended = await composition.boundary.commitMatchEnded(
      identity.contextFor('match-watch-001'),
      periodEndedRecordId: 'period-end',
    );
    expect((ended as DurableCommitFailure).reason, reason);
    final after = await composition.boundary.durableStore
        .readGenerationOneAuthorityRoot('match-watch-001');
    expect(after?.deviceId, before?.deviceId);
    expect(
      await composition.boundary.durableStore.readCommittedForMatch(
        'match-watch-001',
      ),
      isEmpty,
    );
  });

  test('historical records stay readable and FMobile cannot append', () async {
    await composition.close();
    final admitted = SqliteDurableMatchStore.open(composition.databaseFile);
    final historical = MatchRecord(
      recordId: 'hist-1',
      matchId: 'match-historical',
      recordKind: RecordKind.action,
      schemaVersion: 1,
      recordedAt: DateTime.utc(2026, 10, 2, 12),
      originDeviceId: 'watch-writer',
      originSequence: 1,
      payload: StructuredPayload(const {'kind': 'historical'}),
      integrity: const IntegrityMetadata(),
    );
    expect(await admitted.commit(historical), isA<DurableCommitSuccess>());
    await admitted.close();
    composition = await MatchApplicationComposition.open(storageRoot: temp);
    final stored = await composition.boundary.durableStore
        .readCommittedForMatch('match-historical');
    expect(stored.single.recordId, 'hist-1');
    final appended = await composition.boundary.commit(
      MatchRecord(
        recordId: 'hist-2',
        matchId: 'match-historical',
        recordKind: RecordKind.action,
        schemaVersion: 1,
        recordedAt: DateTime.utc(2026, 10, 2, 12, 1),
        originDeviceId: 'watch-writer',
        originSequence: 2,
        payload: StructuredPayload(const {'kind': 'append-boundary'}),
        integrity: const IntegrityMetadata(),
      ),
    );
    expect((appended as DurableCommitFailure).reason, reason);
    final direct =
        await composition.boundary.durableStore.commitAtNextOriginSequence(
      AuthoritativeRecordBuilder(
        identityGenerator: const UuidRecordIdentityGenerator(),
      ).build(
        context: identity.contextFor('match-historical'),
        recordKind: RecordKind.action,
        payload: StructuredPayload(const {'kind': 'append'}),
        integrity: const IntegrityMetadata(),
      ),
    );
    expect((direct as DurableCommitFailure).reason, reason);
    final root = await composition.boundary.durableStore
        .commitGenerationOneAuthorityRoot(
      GenerationOneAuthorityRoot(
        matchId: 'match-historical',
        principalId: identity.authorityPrincipalId,
        deviceId: identity.originDeviceId,
      ),
    );
    expect(root, isA<GenerationOneRootCommitFailure>());
    final reread = await composition.boundary.durableStore
        .readCommittedForMatch('match-historical');
    expect(reread.single.recordId, 'hist-1');
    expect(reread.single.originDeviceId, 'watch-writer');
    expect(reread.single.originSequence, 1);
  });

  test('the live route and legacy session cannot create a sporting event',
      () async {
    final route = AppRouter.onGenerateRoute(
      const RouteSettings(name: AppRouter.liveMatch, arguments: 'match-route'),
    );
    expect(route, isNotNull);

    final prepared = newLocalMatch(DateTime.utc(2026, 12, 3, 18));
    await database.upsertMatch(prepared);
    final session = MatchSession(database: database, match: prepared);
    await session.goReady();
    expect(session.match.status, MatchStatus.ready);
    await expectLater(session.kickOff(), throwsA(isA<ConfigurationFrozen>()));
    await expectLater(
      session.saveEvent(
        type: EventType.goal,
        data: const EventData(teamId: 'home'),
      ),
      throwsA(isA<ConfigurationFrozen>()),
    );
    final stored = await database.getMatch(prepared.matchId);
    expect(stored!.status, MatchStatus.ready);
    expect(stored.events, isEmpty);
    expect(stored.score.home, 0);
    session.dispose();
  });

  test(
      'reopening FMobile composition stays refused while an admitted store can commit',
      () async {
    await composition.close();
    final reopened = await MatchApplicationComposition.open(storageRoot: temp);
    addTearDown(reopened.close);
    final refused = await reopened.boundary.durableStore.commit(
      MatchRecord(
        recordId: 'phone-reopen',
        matchId: 'match-reopen',
        recordKind: RecordKind.action,
        schemaVersion: 1,
        recordedAt: DateTime.utc(2026, 12, 4),
        originDeviceId: identity.originDeviceId,
        originSequence: 1,
        payload: StructuredPayload(const {'kind': 'reopen'}),
        integrity: const IntegrityMetadata(),
      ),
    );
    expect((refused as DurableCommitFailure).reason, reason);
    expect(
      await reopened.boundary.durableStore
          .readCommittedForMatch('match-reopen'),
      isEmpty,
    );

    final admitted = SqliteDurableMatchStore.open(
      File('${temp.path}/shared-capability.sqlite'),
    );
    addTearDown(admitted.close);
    final committed = await admitted.commit(
      MatchRecord(
        recordId: 'shared-1',
        matchId: 'match-shared',
        recordKind: RecordKind.action,
        schemaVersion: 1,
        recordedAt: DateTime.utc(2026, 12, 4),
        originDeviceId: 'watch-writer',
        originSequence: 1,
        payload: StructuredPayload(const {'kind': 'shared'}),
        integrity: const IntegrityMetadata(),
      ),
    );
    expect(committed, isA<DurableCommitSuccess>());
    expect(
      (await admitted.readCommittedForMatch('match-shared')).single.recordId,
      'shared-1',
    );
  });

  test('captureAndCommit and projection read do not invent a record', () async {
    final context = identity.contextFor('match-read');
    final captured = await composition.boundary.captureAndCommit(
      AuthoritativeCaptureCommand(
        context: context,
        recordKind: RecordKind.action,
        payload: StructuredPayload(const {'kind': 'capture'}),
        integrity: const IntegrityMetadata(),
      ),
    );
    expect((captured as DurableCommitFailure).reason, reason);
    final projection = await composition.boundary.project(
      'match-read',
      evaluatedAuthorityGeneration: 1,
    );
    expect(projection.matchId, 'match-read');
    expect(
      await composition.boundary.durableStore.readCommittedForMatch(
        'match-read',
      ),
      isEmpty,
    );
  });
}
