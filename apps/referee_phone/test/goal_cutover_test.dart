import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('goal_cutover_');
  });

  tearDown(() async {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('FMobile goal commit writes no sporting record', () async {
    final composition =
        await MatchApplicationComposition.open(storageRoot: temp);
    addTearDown(composition.close);
    final identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();

    final saved = await composition.boundary.commitGoal(
      identity.contextFor('match-1'),
      scoringTeamId: MatchTeamId('team-home-001'),
      captureIntentId: 'intent-1',
    );

    expect(saved, isA<DurableCommitFailure>());
    expect(
      (saved as DurableCommitFailure).reason,
      SqliteDurableMatchStore.sportingAuthoringRefusedReason,
    );
    expect(
      await composition.boundary.durableStore.readCommittedForMatch('match-1'),
      isEmpty,
    );
  });

  test('live match page fails closed if legacy 0-0 scoreLine returns', () {
    final page =
        File('lib/features/live_match/live_match_page.dart').readAsStringSync();
    expect(page, contains('readScoreProjection'));
    expect(page, contains('awaitingWatch'));
    expect(page, isNot(contains('commitGoal')));
    expect(page, contains('projection is! KnownScore'));
    expect(page, contains('_scoreProjection = const ScoreUnavailable()'));
    expect(
      page,
      isNot(
        contains(
          'l10n.scoreLine(\n                  homeLabel(match, l10n),\n                  match.score.home',
        ),
      ),
    );
  });
}
