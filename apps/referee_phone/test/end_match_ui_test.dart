import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('end_match_ui_');
  });

  tearDown(() async {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('ending the match from FMobile writes nothing', () async {
    final composition =
        await MatchApplicationComposition.open(storageRoot: temp);
    addTearDown(composition.close);
    final identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
    final result = await composition.boundary.commitMatchEnded(
      identity.contextFor('match-1'),
      periodEndedRecordId: 'period-end-1',
    );
    expect(
      (result as DurableCommitFailure).reason,
      SqliteDurableMatchStore.sportingAuthoringRefusedReason,
    );
    expect(
      await composition.boundary.durableStore.readCommittedForMatch('match-1'),
      isEmpty,
    );
  });

  test('live match UI uses commitMatchEnded and not generic capture', () {
    final page = File(
      'lib/features/live_match/live_match_page.dart',
    ).readAsStringSync();
    final endMatch = RegExp(
      r'Future<void> _endMatch[\s\S]*?\n  \}\r?\n',
    ).firstMatch(page)!.group(0)!;
    expect(endMatch, contains('commitMatchEnded'));
    expect(endMatch, isNot(contains('captureAndCommit')));
    expect(endMatch, isNot(contains('TemporalTransitionPayload')));
    expect(endMatch, isNot(contains('fullTime')));
    expect(endMatch, isNot(contains('finish')));
    expect(endMatch, isNot(contains('MatchLifecycle')));
    expect(page, contains('assessStoredNormalMatchEndEligibility'));
    expect(page, isNot(contains('fixtureValidated')));
    expect(page, isNot(contains('resultFinal')));
    expect(page, isNot(contains('organizerApproved')));
    expect(page, isNot(contains('shootoutCompleted')));
    expect(page, isNot(contains('statusCompleted')));
  });
}
