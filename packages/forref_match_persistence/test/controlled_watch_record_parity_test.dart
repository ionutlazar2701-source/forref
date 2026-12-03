import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';

Future<void> main() async {
  final package = await Isolate.resolvePackageUri(
    Uri.parse('package:forref_match_persistence/forref_match_persistence.dart'),
  );
  final fixture = jsonDecode(
    File.fromUri(
      package!.resolve(
        '../../../apps/forref_watch_zepp/test/fixtures/controlled_match_records.json',
      ),
    ).readAsStringSync(),
  ) as Map<String, dynamic>;
  final root = fixture['root'] as Map<String, dynamic>;
  final entries = (fixture['entries'] as List).cast<Map<String, dynamic>>();
  final records = [
    for (final entry in entries)
      decodeMatchRecordFromStorage(jsonEncode(entry['record'])),
  ];
  final matchId = root['matchId'] as String;
  final home = MatchTeamId(root['homeTeamId'] as String);
  final away = MatchTeamId(root['awayTeamId'] as String);
  final proof = ScoreCompletenessProof(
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

  ScoreProjection project(
    Iterable<MatchRecord> history, {
    ScoreCompletenessProof? evidence,
  }) {
    return DeterministicMatchProjector(ProductionSemanticsResolver())
        .projectRecords(
          matchId: matchId,
          records: history.toList(),
          context: ProjectionContext(
            evaluatedAuthorityGeneration: 1,
            scoreCompletenessProof: evidence,
          ),
        )
        .scoreProjection;
  }

  test('anchored watch kickoff round-trips and proves score and time independently', () {
    final startFixture = jsonDecode(
      File.fromUri(
        package.resolve(
          '../../../apps/forref_watch_zepp/test/fixtures/controlled_start_pair.json',
        ),
      ).readAsStringSync(),
    ) as Map<String, dynamic>;
    final rows = (startFixture['entries'] as List).cast<Map<String, dynamic>>();
    final pair = [
      for (final row in rows)
        decodeMatchRecordFromStorage(jsonEncode(row['record'])),
    ];
    for (var index = 0; index < pair.length; index++) {
      expect(encodeMatchRecordForStorage(pair[index]), rows[index]['record']);
    }
    expect(project(pair, evidence: proof), KnownScore({home: 0, away: 0}));
    expect(project(pair), const ScoreUnavailable());
    expect(project([pair.last], evidence: proof), const ScoreUnavailable());

    final attachment = startFixture['attachment'] as Map<String, dynamic>;
    final sample = attachment['anchor'] as Map<String, dynamic>;
    final anchor = TemporalEvidence(
      evidenceId: sample['evidenceId'] as String,
      capturedAt: DateTime.parse(sample['capturedAt'] as String),
      continuityDomainId: sample['continuityDomainId'] as String,
      monotonicElapsed: Duration(
        milliseconds: sample['monotonicElapsedMs'] as int,
      ),
    );
    expect(pair.last.temporalContext!.evidenceIds, [anchor.evidenceId]);
    expect(
      pair.last.temporalContext!.domainClockPolicyVersion,
      'domain-clock-v1',
    );
    final projection =
        DeterministicMatchProjector(ProductionSemanticsResolver())
            .projectRecords(
              matchId: matchId,
              records: pair,
              context: const ProjectionContext(evaluatedAuthorityGeneration: 1),
            );
    final temporal = TemporalMatchProjection.derive(
      projection: projection,
      records: pair,
    );
    expect(temporal.activePeriod, const PeriodIdentity(index: 1));
    ActivePeriodElapsedProjection elapsed(
      TemporalEvidence? origin,
      String? domain,
    ) => deriveActivePeriodElapsed(
      temporal: temporal,
      projection: projection,
      records: pair,
      anchor: origin,
      current: TemporalEvidence(
        evidenceId: 'live',
        capturedAt: anchor.capturedAt,
        continuityDomainId: domain,
        monotonicElapsed: anchor.monotonicElapsed! + const Duration(seconds: 3),
      ),
    );
    expect(
      elapsed(anchor, anchor.continuityDomainId).exactElapsed,
      const Duration(seconds: 3),
    );
    expect(elapsed(anchor, 'other-boot').precisionSafeToShow, isFalse);
    expect(
      elapsed(null, anchor.continuityDomainId).precisionSafeToShow,
      isFalse,
    );
  });

  test(
    'unified kickoff and goal bytes prove one deterministic score history',
    () {
      final fixtureRows = jsonDecode(
        File.fromUri(
          package.resolve(
            '../../../apps/forref_watch_zepp/test/fixtures/controlled_unified_records.json',
          ),
        ).readAsStringSync(),
      ) as List;
      final unified = [
        for (final row in fixtureRows)
          decodeMatchRecordFromStorage(jsonEncode(row['record'])),
      ];
      for (var index = 0; index < unified.length; index++) {
        expect(
          encodeMatchRecordForStorage(unified[index]),
          fixtureRows[index]['record'],
        );
      }
      expect(unified.map((record) => record.originSequence), [1, 2, 3, 4]);
      expect(
        project(unified.take(2), evidence: proof),
        KnownScore({home: 0, away: 0}),
      );
      expect(
        project(unified.take(3), evidence: proof),
        KnownScore({home: 1, away: 0}),
      );
      expect(
        project(unified.reversed, evidence: proof),
        KnownScore({home: 1, away: 1}),
      );
      expect(project(unified), const ScoreUnavailable());
      expect(
        project([unified.first, unified.last], evidence: proof),
        const ScoreUnavailable(),
      );
    },
  );

  test(
    'UTC-only watch evidence proves score with elapsed explicitly unresolved',
    () {
      final fixture = jsonDecode(
        File.fromUri(
          package.resolve(
            '../../../apps/forref_watch_zepp/test/fixtures/controlled_utc_score_records.json',
          ),
        ).readAsStringSync(),
      ) as Map<String, dynamic>;
      final rows = (fixture['entries'] as List).cast<Map<String, dynamic>>();
      final history = [
        for (final row in rows)
          decodeMatchRecordFromStorage(jsonEncode(row['record'])),
      ];
      for (var index = 0; index < history.length; index++) {
        expect(
          encodeMatchRecordForStorage(history[index]),
          rows[index]['record'],
        );
      }
      expect(history.map((record) => record.originSequence), [1, 2, 3, 4]);
      expect(
        project(history.take(2), evidence: proof),
        KnownScore({home: 0, away: 0}),
      );
      expect(
        project(history.take(3), evidence: proof),
        KnownScore({home: 1, away: 0}),
      );
      expect(project(history, evidence: proof), KnownScore({home: 1, away: 1}));
      expect(project(history), const ScoreUnavailable());

      final declaration =
          fixture['declarationEvidence'] as Map<String, dynamic>;
      final chronology = TemporalEvidence(
        evidenceId: declaration['evidenceId'] as String,
        capturedAt: DateTime.parse(declaration['capturedAtUtc'] as String),
      );
      expect(history[1].temporalContext!.evidenceIds, [chronology.evidenceId]);
      final projection =
          DeterministicMatchProjector(
            ProductionSemanticsResolver(),
          ).projectRecords(
            matchId: matchId,
            records: history,
            context: const ProjectionContext(evaluatedAuthorityGeneration: 1),
          );
      final temporal = TemporalMatchProjection.derive(
        projection: projection,
        records: history,
      );
      final elapsed = deriveActivePeriodElapsed(
        temporal: temporal,
        projection: projection,
        records: history,
        anchor: chronology,
        current: TemporalEvidence(
          evidenceId: 'live',
          capturedAt: chronology.capturedAt.add(const Duration(seconds: 30)),
          continuityDomainId: 'later-boot',
          monotonicElapsed: const Duration(seconds: 30),
        ),
      );
      expect(temporal.activePeriod, const PeriodIdentity(index: 1));
      expect(elapsed.continuity, TemporalContinuityStatus.continuityUnresolved);
      expect(elapsed.exactElapsed, isNull);
      expect(elapsed.elapsedLowerBound, isNull);
      expect(elapsed.elapsedUpperBound, isNull);
      expect(elapsed.precisionSafeToShow, isFalse);
      expect(elapsed.certified, isFalse);
    },
  );

  test('watch records round-trip through the Dart storage codec', () {
    for (var index = 0; index < records.length; index++) {
      expect(
        encodeMatchRecordForStorage(records[index]),
        entries[index]['record'],
      );
    }
  });

  test('the complete watch fixture prefixes match Dart score expectations', () {
    expect(project([], evidence: proof), const ScoreUnavailable());
    expect(
      project(records.take(2), evidence: proof),
      KnownScore({home: 0, away: 0}),
    );
    expect(
      project(records.take(3), evidence: proof),
      KnownScore({home: 1, away: 0}),
    );
    expect(
      project(records.take(4), evidence: proof),
      KnownScore({home: 1, away: 1}),
    );
    expect(
      project(records.reversed, evidence: proof),
      KnownScore({home: 1, away: 1}),
    );
    expect(project(records), const ScoreUnavailable());
    expect(
      project([records[0], records[1], records[3]], evidence: proof),
      const ScoreUnavailable(),
    );
    expect(
      project([records[1], records[2]], evidence: proof),
      const ScoreUnavailable(),
    );

    final competing = Map<String, dynamic>.from(entries[3]['record'] as Map);
    competing['authorityContext'] = {
      ...competing['authorityContext'] as Map,
      'principalId': 'other-principal',
    };
    expect(
      project([
        ...records.take(3),
        decodeMatchRecordFromStorage(jsonEncode(competing)),
      ], evidence: proof),
      const ScoreConflicted(),
    );
  });

  test('Dart resolves explicit send-off pathways from the same records', () {
    final result = resolveEffectiveSendOffs(
      recordsById: {for (final record in records) record.recordId: record},
    ) as EffectiveSendOffSet;
    expect(result.sendOffs.map((sendOff) => sendOff.pathway), [
      SendOffPathway.secondCaution,
      SendOffPathway.direct,
    ]);
    expect(
      result.sendOffs.map((sendOff) => sendOff.dependencyStatus),
      everyElement(SendOffDependencyStatus.ready),
    );
    expect(result.sendOffs[0].subject, isA<ParticipantDisciplinarySubject>());
    expect(result.sendOffs[1].subject, isA<TeamOfficialDisciplinarySubject>());
    expect(records.last.payload, isA<SubstitutionPayload>());
  });

  test(
    'Dart caution awareness agrees before and after explicit confirmation',
    () {
      CautionAwareness assess(DisciplinarySubjectRef subject, int count) =>
          assessDisciplinaryAwareness(
            matchId: matchId,
            subject: subject,
            accountingScope: DisciplinaryAccountingScope.match,
            records: records.take(count).toList(),
            proof: proof,
            authorityConflict: false,
            correctionConflict: false,
            missingDependency: false,
            unsupportedSemanticRecordIds: const [],
            missingDependencyTargets: const [],
          );

      final participant = ParticipantDisciplinarySubject(
        MatchParticipantId('participant-a'),
      );
      final official = TeamOfficialDisciplinarySubject(
        MatchTeamOfficialId('official-a'),
      );
      final pending = assess(participant, 6) as KnownStandingCaution;
      expect(pending.standingYellowRecordIds, ['record-5', 'record-6']);
      expect(pending.secondCautionSituation, isTrue);
      expect(pending.activeCautionSurface, isTrue);
      final before = resolveEffectiveSendOffs(
        recordsById: {
          for (final record in records.take(6)) record.recordId: record,
        },
      ) as EffectiveSendOffSet;
      expect(before.sendOffs, isEmpty);

      final completed = assess(participant, 7) as KnownStandingCaution;
      expect(
        completed.standingYellowRecordIds,
        pending.standingYellowRecordIds,
      );
      expect(completed.activeCautionSurface, isFalse);
      final direct = assess(official, 9) as KnownStandingCaution;
      expect(direct.standingYellowRecordIds, ['record-8']);
      expect(direct.activeCautionSurface, isFalse);
    },
  );
}
