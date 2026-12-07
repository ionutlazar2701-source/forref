import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/match_application/kick_off_authority.dart';
import 'package:referee_phone/match_application/match_started_read_model.dart';
import 'package:referee_phone/officiate/minimal_watch_association.dart'
    show deviceAssociationFileName;

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('match_started_cutover_');
  });

  tearDown(() async {
    if (temp.existsSync()) {
      temp.deleteSync(recursive: true);
    }
  });

  test('kick-off from FMobile writes no MATCH_STARTED', () async {
    final composition =
        await MatchApplicationComposition.open(storageRoot: temp);
    addTearDown(composition.close);
    final identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();

    final result = await composition.boundary.commitKickOff(
      identity.contextFor('match-1'),
      period: const PeriodIdentity(index: 1),
    );

    expect(result, isA<KickOffAuthorityRejected>());
    expect(
      (result as KickOffAuthorityRejected).reason,
      SqliteDurableMatchStore.sportingAuthoringRefusedReason,
    );
    expect(
      await composition.boundary.durableStore.readCommittedForMatch('match-1'),
      isEmpty,
    );
    final projection = await composition.boundary.project(
      'match-1',
      evaluatedAuthorityGeneration:
          PhoneCaptureIdentity.initialAuthorityGeneration,
    );
    expect(
      MatchStartedReadModel.from(projection: projection, records: const [])
          .authoritativelyStarted,
      isFalse,
    );
  });

  test('failed kick-off leaves no started projection', () async {
    final composition =
        await MatchApplicationComposition.open(storageRoot: temp);
    addTearDown(composition.close);
    final identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
    composition.boundary.durableStore.abortBeforeCommitForTest = () {
      throw StateError('abort before commit');
    };

    final result = await composition.boundary.commitMatchStarted(
      identity.contextFor('match-1'),
    );

    expect(result, isA<DurableCommitFailure>());
    final records =
        await composition.boundary.durableStore.readCommittedForMatch(
      'match-1',
    );
    final projection = await composition.boundary.project(
      'match-1',
      evaluatedAuthorityGeneration:
          PhoneCaptureIdentity.initialAuthorityGeneration,
    );
    expect(
      MatchStartedReadModel.from(projection: projection, records: records)
          .authoritativelyStarted,
      isFalse,
    );
  });

  test('phone capture identity is stable and not a display name', () async {
    final store = PhoneCaptureIdentityStore(temp);
    final first = await store.loadOrCreate();
    final second = await store.loadOrCreate();

    expect(second.originDeviceId, first.originDeviceId);
    expect(second.authorityPrincipalId, first.authorityPrincipalId);
    expect(first.authorityPrincipalId, isNot(contains(' ')));
  });

  test('retained association does not authorize a replacement phone identity',
      () async {
    final store = PhoneCaptureIdentityStore(temp);
    final first = await store.loadOrCreate();
    final retained = File('${temp.path}/$deviceAssociationFileName');
    retained.writeAsStringSync('retained association evidence');
    expect((await store.loadOrCreate()).originDeviceId, first.originDeviceId);

    final identityFile = File('${temp.path}/forref_capture_identity.json');
    identityFile.deleteSync();
    await expectLater(store.loadOrCreate(), throwsFormatException);
    expect(identityFile.existsSync(), isFalse);
    expect(retained.readAsStringSync(), 'retained association evidence');

    final unfinished = retained.renameSync('${retained.path}.tmp');
    await expectLater(store.loadOrCreate(), throwsFormatException);
    expect(identityFile.existsSync(), isFalse);
    expect(unfinished.readAsStringSync(), 'retained association evidence');
  });

  test('kick-off UI path does not call legacy kickOff', () {
    final page =
        File('lib/features/live_match/live_match_page.dart').readAsStringSync();
    expect(page, contains('awaitingWatch'));
    expect(page, isNot(contains('commitKickOff')));
    expect(page, isNot(contains('commitMatchStarted')));
    expect(page, isNot(contains('session.kickOff')));
    expect(page, isNot(contains('.kickOff(')));
    final session = File('lib/match/match_session.dart').readAsStringSync();
    expect(session, contains('applyKickOff'));
  });
}
