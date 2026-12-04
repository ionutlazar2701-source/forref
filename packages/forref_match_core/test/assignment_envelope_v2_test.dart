import 'package:forref_match_core/forref_match_core.dart';
import 'package:test/test.dart';

void main() {
  const recipient = '22222222-2222-4222-8222-222222222222';

  AssignmentEnvelopeV2 envelope({
    List<AssignmentParticipantV2>? participants = const [],
    CompetitionRulesContext? rules,
  }) {
    return AssignmentEnvelopeV2(
      matchId: 'match-a',
      recipientInstallationId: recipient,
      principalId: 'principal-a',
      homeTeamId: 'team-north',
      homeName: 'North',
      awayTeamId: 'team-south',
      awayName: 'South',
      halfDurationMs: 45 * 60 * 1000,
      participants: participants,
      competitionRules: rules,
    );
  }

  test('an empty roster is not the same document as an unavailable roster', () {
    final supplied = envelope();
    final unavailable = envelope(participants: null);
    expect(supplied.participants, isEmpty);
    expect(unavailable.participants, isNull);
    expect(supplied.canonical.contains('"participants":[]'), isTrue);
    expect(unavailable.canonical.contains('"participants":null'), isTrue);
    expect(supplied.contentHash, isNot(unavailable.contentHash));
    expect(parseAssignmentEnvelopeV2(supplied.canonical).document?.participants, isEmpty);
    expect(parseAssignmentEnvelopeV2(unavailable.canonical).document?.participants, isNull);
  });

  test('unavailable competition rules stay null and the v1 reader rejects v2', () {
    final document = envelope(
      rules: const CompetitionRulesContext(rulesetId: 'ifab'),
    );
    final parsed = parseAssignmentEnvelopeV2(document.canonical).document;
    expect(parsed?.competitionRules?.rulesetId, 'ifab');
    expect(parsed?.competitionRules?.additionalPlayingPhase, AdditionalPlayingPhaseDisposition.unresolved);
    final missing = envelope();
    expect(parseAssignmentEnvelopeV2(missing.canonical).document?.competitionRules, isNull);
    expect(parseWatchProvisionV1(document.canonical).reason, 'schema');
    expect(parseAssignmentEnvelopeV2('{"schema":"forref.assignment.v2"}').reason, 'schema');
  });

  test('the same canonical is one assignment', () {
    final first = envelope();
    final second = envelope();
    expect(first.canonical, second.canonical);
    expect(first.contentHash, second.contentHash);
  });
}
