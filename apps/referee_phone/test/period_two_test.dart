import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('period_two_');
  });

  tearDown(() async {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('FMobile cannot start period 2', () async {
    final composition =
        await MatchApplicationComposition.open(storageRoot: temp);
    addTearDown(composition.close);
    final identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
    final result = await composition.boundary.commitNextPeriodStarted(
      identity.contextFor('match-1'),
      period: const PeriodIdentity(index: 2),
      periodEndedRecordId: 'period-end-1',
      temporalContext: TemporalContext(
        evidenceIds: const ['evidence-1'],
        domainClockPolicyVersion:
            PhoneCaptureIdentity.domainClockContract.value,
      ),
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

  test('start period 2 action does not call legacy second half', () {
    final page = File(
      'lib/features/live_match/live_match_page.dart',
    ).readAsStringSync();
    final start = RegExp(
      r'Future<void> _startPeriod2[\s\S]*?\n  \}',
    ).firstMatch(page)!.group(0)!;
    expect(start, contains('commitNextPeriodStarted'));
    expect(start, isNot(contains('startSecondHalf')));
    expect(start, isNot(contains('halfTime')));
    expect(start, isNot(contains('elapsedSeconds')));
    final ticker = RegExp(
      r'void _syncClockTicker[\s\S]*?\n  \}',
    ).firstMatch(page)!.group(0)!;
    expect(ticker, contains('_activePeriod != null'));
  });
}
