import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/match_application/authoritative_capture_command.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('referee_capture_');
  });

  tearDown(() async {
    if (temp.existsSync()) {
      temp.deleteSync(recursive: true);
    }
  });

  group('Authoritative capture', () {
    test('captureAndCommit from FMobile writes nothing', () async {
      final composition = await MatchApplicationComposition.open(
        storageRoot: temp,
      );
      addTearDown(composition.close);

      final result = await composition.boundary.captureAndCommit(
        AuthoritativeCaptureCommand(
          context: CaptureContext(
            matchId: 'match-1',
            originDeviceId: 'dev-a',
            authorityScope: v1AuthorityScope,
            authorityPrincipalId: 'ref-1',
            authorityGeneration: 1,
            projectionAuthorityGeneration: 1,
            activeCaptureDeviceId: 'phone-a',
          ),
          recordKind: RecordKind.temporalFact,
          payload: TemporalTransitionPayload(
            semanticType: V1SemanticTypeCode.matchStarted,
          ),
          integrity: const IntegrityMetadata(),
        ),
      );

      expect(result, isA<DurableCommitFailure>());
      expect(
        (result as DurableCommitFailure).reason,
        SqliteDurableMatchStore.sportingAuthoringRefusedReason,
      );
      expect(
        await composition.boundary.durableStore
            .readCommittedForMatch('match-1'),
        isEmpty,
      );
    });

    test('feature pages do not activate captureAndCommit', () {
      final featureFiles = Directory('lib/features')
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'));

      for (final file in featureFiles) {
        final text = file.readAsStringSync();
        expect(text, isNot(contains('captureAndCommit')));
        expect(text, isNot(contains('AuthoritativeCaptureCommand')));
      }
    });

    test('legacy MatchSession remains untouched', () {
      final sessionSource =
          File('lib/match/match_session.dart').readAsStringSync();
      expect(sessionSource, isNot(contains('captureAndCommit')));
      expect(sessionSource, isNot(contains('CaptureContext')));
      expect(sessionSource, contains('upsertMatch'));
    });
  });
}
