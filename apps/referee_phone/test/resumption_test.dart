import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('resumption_');
  });

  tearDown(() async {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('FMobile cannot resume a suspension', () async {
    final composition =
        await MatchApplicationComposition.open(storageRoot: temp);
    addTearDown(composition.close);
    final identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
    final result = await composition.boundary.commitTemporarySuspensionEnded(
      identity.contextFor('match-1'),
      period: const PeriodIdentity(index: 1),
      suspensionStartedRecordId: 'suspension-1',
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

  test('resume action source does not write legacy resume', () {
    final page = File(
      'lib/features/live_match/live_match_page.dart',
    ).readAsStringSync();
    final resume = RegExp(
      r'Future<void> _resumeMatch[\s\S]*?\n  \}',
    ).firstMatch(page)!.group(0)!;

    expect(resume, contains('commitTemporarySuspensionEnded'));
    expect(resume, isNot(contains('session.resume')));
    expect(resume, isNot(contains('.pause')));
    expect(resume, isNot(contains('elapsedSeconds')));
    expect(resume, isNot(contains('addedTime')));
    expect(page, isNot(contains("'RESUMED'")));
  });
}
