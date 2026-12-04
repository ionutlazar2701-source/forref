import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('match_ended_');
  });

  tearDown(() async {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('FMobile cannot commit MATCH_ENDED', () async {
    final composition =
        await MatchApplicationComposition.open(storageRoot: temp);
    addTearDown(composition.close);
    final identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();

    final result = await composition.boundary.commitMatchEnded(
      identity.contextFor('match-1'),
      periodEndedRecordId: 'period-end-1',
    );

    expect(result, isA<DurableCommitFailure>());
    expect(
      (result as DurableCommitFailure).reason,
      SqliteDurableMatchStore.sportingAuthoringRefusedReason,
    );
    expect(
      await composition.boundary.durableStore.readCommittedForMatch('match-1'),
      isEmpty,
    );
  });

  test('command path derives no fixture finality and writes no legacy terminal',
      () {
    final boundary = File(
      'lib/match_application/match_application_boundary.dart',
    ).readAsStringSync();
    final command = RegExp(
      r'Future<DurableCommitResult> commitMatchEnded[\s\S]*?\n  \}\r?\n',
    ).firstMatch(boundary)!.group(0)!;
    final page = File(
      'lib/features/live_match/live_match_page.dart',
    ).readAsStringSync();
    final legacy = File('lib/match/match_session.dart').readAsStringSync();
    final projection = File(
      '../../packages/forref_match_core/lib/projection/temporal_match_projection.dart',
    ).readAsStringSync();

    expect(command, contains('_refuseCommit'));
    expect(boundary, contains('sportingAuthoringRefusedReason'));
    expect(command, isNot(contains('assessNormalMatchEnd')));
    expect(command, isNot(contains('fullTime')));
    expect(command, isNot(contains('finish')));
    expect(command, isNot(contains('halfTime')));
    expect(command, isNot(contains('elapsedSeconds')));
    expect(command, isNot(contains('score')));
    expect(command, isNot(contains('required CompetitionRulesContext rules')));
    expect(command, isNot(contains('MatchLifecycle')));
    expect(page, contains('awaitingWatch'));
    expect(page, isNot(contains('commitMatchEnded')));
    expect(page, isNot(contains('captureAndCommit')));
    expect(legacy, isNot(contains('MATCH_ENDED')));
    expect(legacy, isNot(contains('commitMatchEnded')));
    expect(projection, isNot(contains('fixtureValidated')));
    expect(projection, isNot(contains('resultFinal')));
    expect(projection, isNot(contains('organizerApproved')));
    expect(projection, isNot(contains('shootoutCompleted')));
  });
}
