import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('period_two_end_');
  });

  tearDown(() async {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('FMobile cannot end period 2', () async {
    final composition =
        await MatchApplicationComposition.open(storageRoot: temp);
    addTearDown(composition.close);
    final identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
    final result = await composition.boundary.commitPeriodEnded(
      identity.contextFor('match-1'),
      period: const PeriodIdentity(index: 2),
      periodStartedRecordId: 'period-2',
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

  test('end period action does not write legacy full time', () {
    final page = File(
      'lib/features/live_match/live_match_page.dart',
    ).readAsStringSync();
    expect(page, contains('awaitingWatch'));
    expect(page, isNot(contains('commitPeriodEnded')));
    expect(page, isNot(contains('l10n.fullTime')));
    expect(page, isNot(contains('session.finish')));
    expect(page, isNot(contains('halfTime')));
    expect(page, isNot(contains('MatchLifecycle')));
    expect(page, isNot(contains('elapsedSeconds')));
    final ticker = RegExp(
      r'void _syncClockTicker[\s\S]*?\n  \}',
    ).firstMatch(page)!.group(0)!;
    expect(ticker, contains('_activePeriod != null'));
    expect(page, contains('bothOrdinaryPeriodsEnded'));
  });
}
