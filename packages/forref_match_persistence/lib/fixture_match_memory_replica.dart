import 'dart:convert';
import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'record_storage_encoding.dart';

const fixtureMemoryReturnSchema = 'forref.fixture-memory-return.v1';
const fixtureMemoryManifestSchema = 'forref.fixture-memory-manifest.v1';
const fixtureMemoryReceiptSchema = 'forref.fixture-memory-receipt.v1';
const maxFixtureMemoryBytes = 12000;
const _fixtureClock = 'fixture-clock-v1';

/// Expected scope from the verified original issuance and its local issuer,
/// not from the upload. This fixture profile is not a sporting admission port.
typedef FixtureMemoryScope = ({
  MatchDocumentV1 document,
  String receiverInstallationId,
});

final class FixtureMemoryReport {
  const FixtureMemoryReport._({
    required this.matchId,
    required this.homeName,
    required this.awayName,
    required this.homeGoals,
    required this.awayGoals,
    required this.timeline,
  });

  final String matchId;
  final String homeName;
  final String awayName;
  final int homeGoals;
  final int awayGoals;
  final List<MatchRecord> timeline;
}

final class FixtureMemoryRefused implements Exception {
  const FixtureMemoryRefused(this.reason);
  final String reason;
}

/// Separate, insert-only SQLite replica for the controlled fixture workflow.
/// Never opens the sporting database or supplies a MatchCommit capability.
final class FixtureMatchMemoryReplica {
  FixtureMatchMemoryReplica._(this._db);

  factory FixtureMatchMemoryReplica.open(Directory fixtureDirectory) {
    final db = sqlite3.open(
      '${fixtureDirectory.path}/forref_fixture_memory_replica_v1.sqlite',
    );
    try {
      db.execute('''
        CREATE TABLE IF NOT EXISTS fixture_exports (
          match_id TEXT NOT NULL PRIMARY KEY,
          export_bytes TEXT NOT NULL,
          receipt_bytes TEXT NOT NULL
        )
      ''');
      return FixtureMatchMemoryReplica._(db);
    } on Object {
      db.close();
      rethrow;
    }
  }

  final Database _db;

  void close() => _db.close();

  /// New and repeated uploads both validate the complete sealed export.
  /// A receipt is returned only after a committed row is read back.
  String receive(String raw, FixtureMemoryScope scope) {
    final verified = _verify(raw, scope);
    final matchId = verified.report.matchId;
    _db.execute('BEGIN IMMEDIATE');
    try {
      final prior = _find(matchId);
      if (prior == null) {
        _db.execute(
          'INSERT INTO fixture_exports VALUES (?, ?, ?)',
          [matchId, raw, verified.receipt],
        );
      } else if (prior['export_bytes'] != raw ||
          prior['receipt_bytes'] != verified.receipt) {
        _refuse('replica-conflict');
      }
      _db.execute('COMMIT');
    } on Object {
      _db.execute('ROLLBACK');
      rethrow;
    }
    final committed = _find(matchId);
    if (committed == null ||
        committed['export_bytes'] != raw ||
        committed['receipt_bytes'] != verified.receipt) {
      _refuse('replica-readback');
    }
    return committed['receipt_bytes'] as String;
  }

  FixtureMemoryReport? readReport(FixtureMemoryScope scope) {
    final row = _find(scope.document.genesis.matchId);
    if (row == null) return null;
    final verified = _verify(row['export_bytes'] as String, scope);
    if (row['receipt_bytes'] != verified.receipt) _refuse('replica-readback');
    return verified.report;
  }

  Row? _find(String matchId) {
    final rows = _db.select(
      'SELECT export_bytes, receipt_bytes FROM fixture_exports WHERE match_id = ?',
      [matchId],
    );
    return rows.isEmpty ? null : rows.single;
  }
}

({String receipt, FixtureMemoryReport report}) _verify(
  String raw,
  FixtureMemoryScope scope,
) {
  if (raw.length > maxFixtureMemoryBytes ||
      utf8.encode(raw).length > maxFixtureMemoryBytes) {
    _refuse('memory-size');
  }
  try {
    final envelope = _object(raw);
    final manifest = envelope['manifest'] as String;
    final originals = (envelope['records'] as List).cast<String>();
    final artifacts = (envelope['evidence'] as List).cast<String>();
    if (originals.length < 6 ||
        originals.length > 32 ||
        artifacts.length != originals.length ||
        raw !=
            jsonEncode({
              'schema': fixtureMemoryReturnSchema,
              'manifest': manifest,
              'records': originals,
              'evidence': artifacts,
            })) {
      _refuse('memory-envelope');
    }
    final document = scope.document;
    final genesis = document.genesis;
    final header =
        parseAssignmentEnvelopeV2(document.headerCanonical).document!;
    final records = <MatchRecord>[];
    final evidenceIndex = <String, String>{};
    final index = <Map<String, String>>[];
    final ids = <String>{};
    final intents = <String>{};
    String? domain;
    var lastMicros = -1;
    String? activeStart;
    final home = MatchTeamId(header.homeTeamId);
    final away = MatchTeamId(header.awayTeamId);
    for (var i = 0; i < originals.length; i++) {
      final record = decodeMatchRecordFromStorage(originals[i]);
      final authority = record.authorityContext;
      if (encodeMatchRecordJson(record) != originals[i] ||
          !_validId(record.recordId) ||
          ids.contains(record.recordId) ||
          record.matchId != genesis.matchId ||
          record.originSequence != i + 1 ||
          record.originDeviceId != genesis.writerInstallationId ||
          authority?.scope is! MainRefereeScope ||
          authority?.principal?.principalId != genesis.principalId ||
          authority?.activeCaptureDevice?.deviceId !=
              genesis.writerInstallationId ||
          authority?.generation?.value != genesis.generation ||
          record.relationships.any(
            (link) =>
                link is! CausalDependency || !ids.contains(link.targetRecordId),
          )) {
        _refuse('memory-record');
      }
      ids.add(record.recordId);
      final evidence = _object(artifacts[i]);
      final evidenceId = evidence['evidenceId'] as String;
      final continuity = evidence['continuityDomainId'] as String;
      final micros = evidence['monotonicMicros'] as int;
      domain ??= continuity;
      if (!_validId(evidenceId) ||
          !_validId(continuity) ||
          continuity != domain ||
          micros < 0 ||
          micros < lastMicros ||
          micros > 9007199254740991 ||
          evidenceIndex.containsKey(evidenceId) ||
          !_singleRef(record.temporalContext?.evidenceIds, evidenceId) ||
          !_singleRef(record.integrity.evidenceRefs, evidenceId) ||
          record.temporalContext?.domainClockPolicyVersion != _fixtureClock ||
          artifacts[i] !=
              jsonEncode({
                'schema': 'forref.fixture-temporal-evidence.v1',
                'evidenceId': evidenceId,
                'recordId': record.recordId,
                'capturedAt': record.recordedAt.toUtc().toIso8601String(),
                'continuityDomainId': continuity,
                'monotonicMicros': micros,
              })) {
        _refuse('memory-evidence');
      }
      lastMicros = micros;
      final payload = record.payload;
      if (record.schemaVersion != 1 ||
          payload is! V1SemanticPayload ||
          payload.domainContractVersion != null ||
          payload.competitionRulesContext != null) {
        _refuse('memory-profile');
      }
      if (payload is GoalPayload &&
          record.recordKind == RecordKind.humanDetermination) {
        if (activeStart == null ||
            !_targets(record, activeStart) ||
            (payload.scoringTeamId != home && payload.scoringTeamId != away) ||
            !_validId(payload.captureIntentId) ||
            !intents.add(payload.captureIntentId)) {
          _refuse('memory-goal');
        }
      } else if (payload is TemporalTransitionPayload &&
          record.recordKind == RecordKind.temporalFact) {
        switch (payload.semanticType) {
          case V1SemanticTypeCode.matchStarted:
            if (i != 0 || record.relationships.isNotEmpty) {
              _refuse('memory-lifecycle');
            }
          case V1SemanticTypeCode.periodStarted:
            if (activeStart != null) _refuse('memory-lifecycle');
            activeStart = record.recordId;
          case V1SemanticTypeCode.periodEnded:
            if (activeStart == null || !_targets(record, activeStart)) {
              _refuse('memory-lifecycle');
            }
            activeStart = null;
          case V1SemanticTypeCode.matchEnded:
            if (i != originals.length - 1 || activeStart != null) {
              _refuse('memory-lifecycle');
            }
          default:
            _refuse('memory-profile');
        }
      } else {
        _refuse('memory-profile');
      }
      records.add(record);
      evidenceIndex[evidenceId] = sha256Hex(artifacts[i]);
      index.add(
          {'recordId': record.recordId, 'sha256': sha256Hex(originals[i])});
    }
    final terminal = records.last;
    final scopeBindings = <String, Object>{
      'matchId': genesis.matchId,
      'assignmentHash': genesis.assignmentHash,
      'genesisHash': genesis.genesisHash,
      'documentHash': document.documentHash,
      'principalId': genesis.principalId,
      'writerInstallationId': genesis.writerInstallationId,
      'receiverInstallationId': scope.receiverInstallationId,
      'scope': 'MAIN_REFEREE',
      'generation': genesis.generation,
      'recordCount': records.length,
      'terminalSequence': terminal.originSequence,
      'terminalRecordId': terminal.recordId,
    };
    if (manifest !=
        jsonEncode({
          'schema': fixtureMemoryManifestSchema,
          ...scopeBindings,
          'records': index,
          'evidence': [
            for (final id in evidenceIndex.keys.toList()..sort())
              {
                'evidenceId': id,
                'type': 'temporal-fixture',
                'sha256': evidenceIndex[id],
              },
          ],
        })) {
      _refuse('memory-manifest');
    }
    final root = GenerationOneAuthorityRoot(
      matchId: genesis.matchId,
      principalId: genesis.principalId,
      deviceId: genesis.writerInstallationId,
    );
    final projection =
        DeterministicMatchProjector(ProductionSemanticsResolver())
            .projectRecords(
      matchId: genesis.matchId,
      records: records,
      context: ProjectionContext(
        evaluatedAuthorityGeneration: genesis.generation,
        scoreCompletenessProof: ScoreCompletenessProof(
          matchAuthorityMode: MatchAuthorityMode.matchMemory,
          teamBindings: [
            MatchTeamBinding(matchId: genesis.matchId, teamId: home),
            MatchTeamBinding(matchId: genesis.matchId, teamId: away),
          ],
          generationOneRoot: root,
        ),
      ),
    );
    final phases = TemporalMatchProjection.derive(
      projection: projection,
      records: records,
    );
    final rules = header.competitionRules;
    final score = projection.scoreProjection;
    if (!isTemporalTransition(terminal, V1SemanticTypeCode.matchEnded) ||
        !phases.bothOrdinaryPeriodsEnded ||
        !phases.matchNormallyEnded ||
        rules == null ||
        rules.penaltyShootOutAfterMatchEnd ||
        assessNormalMatchEnd(
              records: records.sublist(0, records.length - 1),
              disposition: rules.additionalPlayingPhase,
            ) !=
            NormalMatchEndEligibility.eligible ||
        score is! KnownScore) {
      _refuse('memory-incomplete');
    }
    return (
      receipt: jsonEncode({
        'schema': fixtureMemoryReceiptSchema,
        ...scopeBindings,
        'exportHash': sha256Hex(manifest),
      }),
      report: FixtureMemoryReport._(
        matchId: genesis.matchId,
        homeName: header.homeName,
        awayName: header.awayName,
        homeGoals: score.goalsByTeam[home]!,
        awayGoals: score.goalsByTeam[away]!,
        timeline: List.unmodifiable(records),
      ),
    );
  } on FormatException {
    _refuse('memory-format');
  } on TypeError {
    _refuse('memory-format');
  } on ArgumentError {
    _refuse('memory-format');
  }
}

Map<String, Object?> _object(String raw) =>
    (jsonDecode(raw) as Map).cast<String, Object?>();

final _id = RegExp(r'^[A-Za-z0-9._:-]{1,128}$');
bool _validId(String id) => _id.matchAsPrefix(id)?.end == id.length;
bool _singleRef(List<String>? refs, String id) =>
    refs?.length == 1 && refs!.single == id;
bool _targets(MatchRecord record, String id) =>
    record.relationships.length == 1 &&
    record.relationships.single.targetRecordId == id;
Never _refuse(String reason) => throw FixtureMemoryRefused(reason);
