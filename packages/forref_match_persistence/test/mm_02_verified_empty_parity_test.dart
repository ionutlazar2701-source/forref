import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';

Future<void> main() async {
  final package = (await Isolate.resolvePackageUri(
    Uri.parse('package:forref_match_persistence/forref_match_persistence.dart'),
  ))!;
  Map<String, dynamic> fixture(String name) => jsonDecode(
    File.fromUri(
      package.resolve(
        '../../../apps/forref_watch_zepp/test/fixtures/$name.json',
      ),
    ).readAsStringSync(),
  ) as Map<String, dynamic>;

  final initial = fixture('mm_02_verified_empty_score');
  final assignment = initial['assignmentCanonical'] as String;
  final assignmentHash = initial['assignmentHash'] as String;
  final frontier = initial['emptyFrontier'] as String;
  final witness = initial['memoryWitness'] as String;
  final expectedGoals = (initial['expectedGoalsByTeam'] as Map)
      .cast<String, int>();
  final expectedScore = KnownScore({
    for (final entry in expectedGoals.entries)
      MatchTeamId(entry.key): entry.value,
  });

  VerifiedEmptyScoreEvidence? readEvidence({
    String? canonical,
    String? verifiedHash,
    String? frontierText,
    String? witnessText,
  }) => VerifiedEmptyScoreEvidence.verify(
    assignmentCanonical: canonical ?? assignment,
    verifiedAssignmentHash: verifiedHash ?? assignmentHash,
    memoryWitness: witnessText ?? witness,
    emptyFrontier: frontierText ?? frontier,
  );

  final empty = readEvidence();
  final matchId = parseAssignmentEnvelopeV2(assignment).document!.matchId;
  final projector = DeterministicMatchProjector(ProductionSemanticsResolver());

  MatchProjectionState project({
    String? selectedMatchId,
    int generation = 1,
    List<MatchRecord> records = const [],
    VerifiedEmptyScoreEvidence? verifiedEmpty,
    ScoreCompletenessProof? proof,
  }) => projector.projectRecords(
    matchId: selectedMatchId ?? matchId,
    records: records,
    context: ProjectionContext(
      evaluatedAuthorityGeneration: generation,
      scoreCompletenessProof: proof,
      verifiedEmptyScoreEvidence: verifiedEmpty,
    ),
  );

  test('the same Watch bytes prove initial 0–0 without temporal truth', () {
    expect(empty, isNotNull);
    final state = project(verifiedEmpty: empty);
    expect(state.scoreProjection, expectedScore);
    expect(state.committedRecordIds, isEmpty);
    expect(state.trustFor(ProjectionFacet.score), ProjectionTrust.trusted);
    expect(state.trustFor(ProjectionFacet.temporal), ProjectionTrust.untrusted);
    expect(
      state.trustFor(ProjectionFacet.disciplinary),
      project().trustFor(ProjectionFacet.disciplinary),
    );
    expect(
      TemporalMatchProjection.derive(
        projection: state,
        records: const [],
      ).matchStarted,
      isFalse,
    );

    // A rebuild consumes freshly verified bytes and preserves the same result.
    expect(project(verifiedEmpty: readEvidence()), state);
  });

  test('missing, incomplete or changed frontier bytes cannot prove zero', () {
    expect(project().scoreProjection, const ScoreUnavailable());
    for (final evidence in [
      readEvidence(witnessText: ''),
      readEvidence(frontierText: ''),
      readEvidence(frontierText: '$frontier\u0000'),
      readEvidence(
        frontierText: frontier.replaceFirst(
          '"recordCount":0',
          '"recordCount":1',
        ),
      ),
    ]) {
      expect(evidence, isNull);
      expect(
        project(verifiedEmpty: evidence).scoreProjection,
        const ScoreUnavailable(),
      );
    }
  });

  test('wrong assignment, selected match, generation or team is refused', () {
    final changedAssignment = assignment.replaceFirst('"away-a"', '"away-b"');
    expect(readEvidence(canonical: changedAssignment), isNull);
    final changedHash = parseAssignmentEnvelopeV2(changedAssignment)
        .document!
        .contentHash;
    expect(
      readEvidence(canonical: changedAssignment, verifiedHash: changedHash),
      isNull,
    );
    expect(
      project(
        selectedMatchId: 'other-match',
        verifiedEmpty: empty,
      ).scoreProjection,
      const ScoreUnavailable(),
    );
    expect(
      project(generation: 2, verifiedEmpty: empty).scoreProjection,
      const ScoreUnavailable(),
    );
    final evidence = empty!;
    final wrongTeams = ScoreCompletenessProof(
      matchAuthorityMode: MatchAuthorityMode.matchMemory,
      teamBindings: [
        MatchTeamBinding(matchId: matchId, teamId: evidence.homeTeamId),
        MatchTeamBinding(matchId: matchId, teamId: MatchTeamId('other-away')),
      ],
      generationOneRoot: evidence.root,
    );
    expect(
      project(verifiedEmpty: evidence, proof: wrongTeams).scoreProjection,
      const ScoreUnavailable(),
    );
  });

  final controlled = fixture('controlled_match_records');
  final root = (controlled['root'] as Map).cast<String, Object?>();
  final utc = fixture('controlled_utc_score_records');
  final records = [
    for (final entry in utc['entries'] as List)
      decodeMatchRecordFromStorage(jsonEncode((entry as Map)['record'])),
  ];
  final scoredAtKickoff = records.take(3).toList();
  final home = MatchTeamId(root['homeTeamId'] as String);
  final away = MatchTeamId(root['awayTeamId'] as String);
  final standardProof = ScoreCompletenessProof(
    matchAuthorityMode: MatchAuthorityMode.matchMemory,
    teamBindings: [
      MatchTeamBinding(matchId: matchId, teamId: home),
      MatchTeamBinding(matchId: matchId, teamId: away),
    ],
    generationOneRoot: GenerationOneAuthorityRoot(
      matchId: matchId,
      principalId: root['principalId'] as String,
      deviceId: root['writerDeviceId'] as String,
    ),
  );

  test('stale empty evidence cannot change a proven nonempty score', () {
    final normal = project(records: scoredAtKickoff, proof: standardProof);
    expect(normal.scoreProjection, KnownScore({home: 1, away: 0}));
    expect(
      project(
        records: scoredAtKickoff,
        proof: standardProof,
        verifiedEmpty: empty,
      ),
      normal,
    );
    expect(
      project(records: scoredAtKickoff, verifiedEmpty: empty).scoreProjection,
      const ScoreUnavailable(),
    );
  });

  test('stale empty evidence cannot mask conflicting goal corrections', () {
    final goal = scoredAtKickoff.last;
    MatchRecord correct(int sequence, MatchTeamId team) => MatchRecord(
      recordId: 'goal-correction-$sequence',
      matchId: goal.matchId,
      recordKind: RecordKind.correction,
      schemaVersion: goal.schemaVersion,
      recordedAt: goal.recordedAt,
      originDeviceId: goal.originDeviceId,
      originSequence: sequence,
      relationships: [CorrectionTarget(targetRecordId: goal.recordId)],
      payload: CorrectionPayload(repairedScoringTeamId: team),
      authorityContext: goal.authorityContext,
      integrity: goal.integrity,
    );
    final history = [...scoredAtKickoff, correct(4, home), correct(5, away)];
    final normal = project(records: history, proof: standardProof);
    expect(normal.scoreProjection, const ScoreConflicted());
    expect(
      project(records: history, proof: standardProof, verifiedEmpty: empty),
      normal,
    );
  });
}
