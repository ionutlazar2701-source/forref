import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('period_ended_');
  });

  tearDown(() async {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('FMobile cannot write PERIOD_ENDED', () async {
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

  test('end period action does not write legacy half-time', () {
    final page = File(
      'lib/features/live_match/live_match_page.dart',
    ).readAsStringSync();
    final end = RegExp(
      r'Future<void> _endPeriod[\s\S]*?\n  \}',
    ).firstMatch(page)!.group(0)!;
    expect(end, contains('commitPeriodEnded'));
    expect(end, isNot(contains('halfTime')));
    expect(end, isNot(contains('fullTime')));
    expect(end, isNot(contains('.pause')));
    expect(end, isNot(contains('elapsedSeconds')));
    expect(
      V1SemanticContract
          .byCode[V1SemanticTypeCode.periodEnded]!.isDurableMatchState,
      isFalse,
    );
    expect(
      V1SemanticTypeCode.values.map((code) => code.wireValue),
      isNot(contains('HALF_TIME')),
    );
  });
}
