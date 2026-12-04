import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('interval_');
  });

  tearDown(() async {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('FMobile cannot end a period into an interval', () async {
    final composition =
        await MatchApplicationComposition.open(storageRoot: temp);
    addTearDown(composition.close);
    final identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
    final result = await composition.boundary.commitPeriodEnded(
      identity.contextFor('match-1'),
      period: const PeriodIdentity(index: 1),
      periodStartedRecordId: 'period-1',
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

  test('interval UI source does not call legacy half-time', () {
    final page = File(
      'lib/features/live_match/live_match_page.dart',
    ).readAsStringSync();
    expect(page, contains('intervalActive'));
    expect(page, contains('l10n.interval'));
    expect(page, contains('noActivePlayingPeriod'));
    final endPeriod = RegExp(
      r'Future<void> _endPeriod[\s\S]*?\n  \}',
    ).firstMatch(page)!.group(0)!;
    expect(endPeriod, isNot(contains('halfTime')));
    expect(endPeriod, isNot(contains('session.halfTime')));
  });
}
