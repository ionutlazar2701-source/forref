import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('formal_suspension_');
  });

  tearDown(() async {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('FMobile cannot start a formal suspension', () async {
    final composition =
        await MatchApplicationComposition.open(storageRoot: temp);
    addTearDown(composition.close);
    final identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
    final result = await composition.boundary.commitTemporarySuspensionStarted(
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

  test('suspend action source does not write legacy pause', () {
    final page = File(
      'lib/features/live_match/live_match_page.dart',
    ).readAsStringSync();
    final suspend = RegExp(
      r'Future<void> _suspendMatch[\s\S]*?\n  \}',
    ).firstMatch(page)!.group(0)!;

    expect(suspend, contains('commitTemporarySuspensionStarted'));
    expect(suspend, isNot(contains('.pause')));
    expect(suspend, isNot(contains('clockRunning')));
    expect(suspend, isNot(contains('elapsedSeconds')));
    expect(page, isNot(contains('currentState.elapsedSeconds')));
  });
}
