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
}
