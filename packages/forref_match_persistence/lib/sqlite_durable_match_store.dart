import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:forref_match_core/canonical_record_form.dart';
import 'package:forref_match_core/forref_match_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'record_storage_encoding.dart';
import 'watch_identity.dart';

/// Decoded committed records plus any rows that could not be decoded.
final class CommittedMatchMemorySnapshot {
  const CommittedMatchMemorySnapshot({
    required this.records,
    required this.quarantinedRecordIds,
  });

  final List<MatchRecord> records;
  final List<String> quarantinedRecordIds;

  bool get hasQuarantine => quarantinedRecordIds.isNotEmpty;
}

/// Read failed because at least one committed row could not be decoded.
final class CommittedRecordQuarantineException implements Exception {
  CommittedRecordQuarantineException({
    required this.matchId,
    required this.quarantinedRecordIds,
    required this.decodedRecordCount,
  });

  final String matchId;
  final List<String> quarantinedRecordIds;
  final int decodedRecordCount;

  @override
  String toString() => 'CommittedRecordQuarantineException(matchId=$matchId, '
      'quarantinedRecordIds=$quarantinedRecordIds, '
      'decodedRecordCount=$decodedRecordCount)';
}

enum _SelectedLockShape { first, replay, inconsistent }

/// Outcome of persisting a generation-1 authority root.
sealed class GenerationOneRootCommitResult {
  const GenerationOneRootCommitResult();
}

final class GenerationOneRootCommitSuccess
    extends GenerationOneRootCommitResult {
  const GenerationOneRootCommitSuccess({this.diagnostics});

  final String? diagnostics;
}

final class GenerationOneRootCommitFailure
    extends GenerationOneRootCommitResult {
  const GenerationOneRootCommitFailure({required this.reason});

  final String reason;
}

/// Phone-side watch provision stage. Not a sporting record and not Saved.
final class WatchProvisionPhoneStage {
  const WatchProvisionPhoneStage({
    required this.matchId,
    required this.canonical,
    required this.contentHash,
    required this.stage,
    required this.writerDeviceId,
    required this.principalId,
  });

  final String matchId;
  final String canonical;
  final String contentHash;
  final String stage;
  final String writerDeviceId;
  final String principalId;
}

/// Current teams, half length, and competition-rules fingerprint.
///
/// [contentHash] is null when the match cannot form a provision document.
final class WatchConfigurationObservation {
  const WatchConfigurationObservation({
    required this.contentHash,
    required this.rulesFingerprint,
    this.rulesEvidenceAvailable = true,
    this.rulesExplicit = false,
  });

  final String? contentHash;
  final String rulesFingerprint;

  /// False when the competition-rules file cannot be validated.
  ///
  /// A fingerprint is not evidence in that case.
  final bool rulesEvidenceAvailable;

  /// True when [rulesFingerprint] was read from a stored rules entry.
  ///
  /// False when the fingerprint is the unresolved default inferred because
  /// the file is valid and this match has no entry.
  final bool rulesExplicit;
}

/// One read of the authority rows for a match. The four fields were observed
/// before the queue ran another operation.
final class SelectedAuthoritySnapshot {
  const SelectedAuthoritySnapshot({
    required this.stage,
    required this.root,
    required this.binding,
    required this.sportingRecords,
  });

  final WatchProvisionPhoneStage? stage;
  final GenerationOneAuthorityRoot? root;
  final WatchConfigurationBinding? binding;
  final bool sportingRecords;
}

/// Hash pair committed in the same transaction as a watch authority root.
final class WatchConfigurationBinding {
  const WatchConfigurationBinding({
    required this.matchId,
    required this.contentHash,
    required this.rulesFingerprint,
    this.rulesExplicit = false,
  });

  final String matchId;
  final String contentHash;
  final String rulesFingerprint;

  /// The fingerprint was taken from a stored rules entry, not from absence.
  final bool rulesExplicit;
}

sealed class ConfigurationChangeResult {
  const ConfigurationChangeResult();
}

final class ConfigurationChangeApplied extends ConfigurationChangeResult {
  const ConfigurationChangeApplied();
}

final class ConfigurationChangeRefused extends ConfigurationChangeResult {
  const ConfigurationChangeRefused(this.reason);

  final String reason;
}

sealed class WatchProvisionStageWrite {
  const WatchProvisionStageWrite();
}

final class WatchProvisionStageSaved extends WatchProvisionStageWrite {
  const WatchProvisionStageSaved(this.stage);

  final WatchProvisionPhoneStage stage;
}

final class WatchProvisionStageRefused extends WatchProvisionStageWrite {
  const WatchProvisionStageRefused(this.reason,
      {this.changed = const <String>[]});

  final String reason;

  /// Identity fields that differ. Empty when the refusal is not a conflict.
  ///
  /// Values are `content-hash`, `writer-device`, and `principal`. The stored
  /// row is left unchanged.
  final List<String> changed;
}

/// Debug comparison of a stored provision stage. It has no canonical document.
final class WatchProvisionInspection {
  const WatchProvisionInspection({
    required this.matchId,
    required this.present,
    required this.stage,
    required this.contentHash,
    required this.writerDeviceId,
    required this.principalId,
    required this.rootPresent,
    required this.sportingRecords,
    required this.changed,
  });

  const WatchProvisionInspection.absent(String matchId)
      : this(
          matchId: matchId,
          present: false,
          stage: '',
          contentHash: '',
          writerDeviceId: '',
          principalId: '',
          rootPresent: false,
          sportingRecords: false,
          changed: const <String>[],
        );

  final String matchId;
  final bool present;
  final String stage;
  final String contentHash;
  final String writerDeviceId;
  final String principalId;
  final bool rootPresent;
  final bool sportingRecords;
  final List<String> changed;

  String get line {
    if (!present) return 'stage=absent';
    final fields = changed.isEmpty ? 'none' : changed.join(',');
    final root = rootPresent ? 'present' : 'absent';
    final records = sportingRecords ? 'present' : 'absent';
    return 'stage=$stage changed=$fields root=$root records=$records '
        'stored-hash=$contentHash stored-writer=$writerDeviceId '
        'stored-principal=$principalId';
  }
}

/// Names which stored identity fields differ from a new preparation request.
List<String> watchProvisionChangedFields({
  required String storedContentHash,
  required String storedWriterDeviceId,
  required String storedPrincipalId,
  required String requestedContentHash,
  required String requestedWriterDeviceId,
  required String requestedPrincipalId,
}) {
  return [
    if (storedContentHash != requestedContentHash) 'content-hash',
    if (storedWriterDeviceId != requestedWriterDeviceId) 'writer-device',
    if (storedPrincipalId != requestedPrincipalId) 'principal',
  ];
}

/// CONFIG_PREPARED was removed. No authority root was created or restored.
final class WatchProvisionStageCancelled extends WatchProvisionStageWrite {
  const WatchProvisionStageCancelled(this.stage);

  final WatchProvisionPhoneStage stage;
}

/// Whether this opener may append sporting records and phone authority roots.
///
/// [admitted] is the shared Match Core adapter. [refused] is the FMobile
/// opener: reads, configuration, transfer, and watch-lock transactions stay
/// available, and authoring commits return without writing.
enum SportingAuthoringAdmission {
  admitted,
  refused,
}

/// File-backed append-only Match Memory.
///
/// **D1 boundary used by this adapter**
///
/// Successful [DurableCommitSuccess] is returned only after SQLite `COMMIT`
/// returns on a file-backed database whose connection has been verified as:
///
/// - `PRAGMA journal_mode = DELETE` (rollback journal)
/// - `PRAGMA synchronous = FULL` (2) or `EXTRA` (3)
///
/// `BEGIN IMMEDIATE` is used so the write lock is held before the insert.
/// SQLite, under `synchronous=FULL` and a rollback journal, calls the VFS
/// `xSync` before `COMMIT` returns. On Windows that is `FlushFileBuffers`.
///
/// This is the same SQLite engine family Drift uses (`package:sqlite3`). Drift
/// itself does not set these pragmas; this adapter sets and re-checks them
/// immediately before `COMMIT`.
///
/// Assumption, not a certification: the operating system and storage honor
/// that sync. Power-loss survival is not claimed. `:memory:` databases are
/// refused. A returned transaction API future is not treated as durability
/// unless `COMMIT` itself returned under the pragmas above.
///
/// Opening the file lets SQLite roll back a hot journal, so a torn transaction
/// is not visible as a committed record. There is no projection table.
final class SqliteDurableMatchStore
    implements MatchMemory, DurableCommitPort, AuthoritativeOriginCommitPort {
  SqliteDurableMatchStore._(this._db, this._sportingAuthoring);

  static const sportingAuthoringRefusedReason = 'sporting-authoring-refused';

  final Database _db;
  final SportingAuthoringAdmission _sportingAuthoring;
  final List<void Function()> _pending = [];
  var _busy = false;

  /// Test-only abort injected after insert and before `COMMIT`.
  ///
  /// A throw rolls the transaction back. It does not simulate power loss.
  void Function()? abortBeforeCommitForTest;

  /// Test-only abort for identity-event commits. Match-record tests do not
  /// set this, so a sporting abort cannot roll back a provision stage.
  void Function()? abortIdentityCommitForTest;

  /// Reads the live configuration while a watch-authority transaction is open.
  ///
  /// The callback receives the stage already read in that transaction. It must
  /// not call back into this store. A missing callback refuses the lock.
  Future<WatchConfigurationObservation> Function(
    String matchId,
    WatchProvisionPhoneStage stage,
  )? observeConfiguration;

  /// Test-only abort after the watch-authority rows are inserted and before
  /// `COMMIT`. A throw rolls those rows back and does not delete a root that
  /// an earlier transaction already committed.
  void Function()? abortWatchAuthorityCommitForTest;

  /// Test-only failure after `COMMIT` has returned. The rows stay. The result
  /// is unconfirmed, not a successful admission.
  void Function()? failAfterWatchAuthorityCommitForTest;

  final Random _identityRandom = Random.secure();

  /// Opens [file], applies the D1 pragmas, and creates the append-only table.
  ///
  /// SQLite replays or rolls back a hot rollback journal during open.
  factory SqliteDurableMatchStore.open(
    File file, {
    SportingAuthoringAdmission sportingAuthoring =
        SportingAuthoringAdmission.admitted,
  }) {
    if (_isMemoryPath(file.path)) {
      throw ArgumentError.value(
        file.path,
        'file',
        'In-memory SQLite cannot satisfy D1',
      );
    }
    final db = sqlite3.open(file.path);
    final store = SqliteDurableMatchStore._(db, sportingAuthoring);
    store._configureDurability();
    store._createSchema();
    store._requireIntegrity();
    return store;
  }

  static bool _isMemoryPath(String path) {
    final normalized = path.replaceAll('\\', '/').toLowerCase();
    return normalized == ':memory:' || normalized.endsWith('/:memory:');
  }

  void _configureDurability() {
    _db.select('PRAGMA journal_mode = DELETE');
    _db.execute('PRAGMA synchronous = FULL');
    _requireDurabilityConfiguration();
  }

  void _requireDurabilityConfiguration() {
    final journal = _pragmaText('journal_mode').toLowerCase();
    final synchronous = _pragmaInt('synchronous');
    if (journal != 'delete' || synchronous < 2) {
      throw StateError(
        'D1 configuration refused: journal_mode=$journal synchronous=$synchronous',
      );
    }
  }

  void _createSchema() {
    _db.execute('''
      CREATE TABLE IF NOT EXISTS committed_match_records (
        record_id TEXT PRIMARY KEY,
        match_id TEXT NOT NULL,
        origin_device_id TEXT NOT NULL,
        origin_sequence INTEGER NOT NULL,
        record_json TEXT NOT NULL
      )
    ''');
    _db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS ux_origin_slot
      ON committed_match_records(match_id, origin_device_id, origin_sequence)
    ''');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS capture_intent_admissions (
        match_id TEXT NOT NULL,
        authority_scope TEXT NOT NULL,
        capture_intent_id TEXT NOT NULL,
        committed_record_id TEXT NOT NULL,
        semantic_type_wire TEXT NOT NULL,
        authority_principal_id TEXT NOT NULL,
        authority_generation INTEGER NOT NULL,
        scoring_team_id TEXT,
        participant_id TEXT,
        accounting_scope TEXT,
        subject_kind TEXT,
        subject_id TEXT,
        pathway TEXT,
        first_caution_record_id TEXT,
        second_caution_record_id TEXT,
        outgoing_participant_id TEXT,
        incoming_participant_id TEXT,
        substitution_team_id TEXT,
        PRIMARY KEY (match_id, authority_scope, capture_intent_id)
      )
    ''');
    _ensureCaptureIntentSubjectColumns();
    _db.execute('''
      CREATE TABLE IF NOT EXISTS team_official_team_bindings (
        match_id TEXT NOT NULL,
        team_official_id TEXT NOT NULL,
        team_id TEXT NOT NULL,
        PRIMARY KEY (match_id, team_official_id)
      )
    ''');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS participant_team_bindings (
        match_id TEXT NOT NULL,
        participant_id TEXT NOT NULL,
        team_id TEXT NOT NULL,
        PRIMARY KEY (match_id, participant_id)
      )
    ''');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS generation_one_authority_roots (
        match_id TEXT PRIMARY KEY,
        principal_id TEXT NOT NULL,
        device_id TEXT NOT NULL,
        generation INTEGER NOT NULL CHECK (generation = 1)
      )
    ''');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS watch_provision_stages (
        match_id TEXT PRIMARY KEY,
        canonical TEXT NOT NULL,
        content_hash TEXT NOT NULL,
        stage TEXT NOT NULL,
        writer_device_id TEXT NOT NULL,
        principal_id TEXT NOT NULL
      )
    ''');
    _db.execute('''
      CREATE TABLE IF NOT EXISTS watch_configuration_bindings (
        match_id TEXT PRIMARY KEY,
        content_hash TEXT NOT NULL,
        rules_fingerprint TEXT NOT NULL,
        rules_explicit INTEGER NOT NULL DEFAULT 0
      )
    ''');
    _ensureRulesExplicitColumn();
    _db.execute('''
      CREATE TABLE IF NOT EXISTS watch_identity_events (
        event_sequence INTEGER PRIMARY KEY AUTOINCREMENT,
        event_id TEXT NOT NULL UNIQUE,
        event_schema_version INTEGER NOT NULL CHECK (event_schema_version = 1),
        event_kind TEXT NOT NULL CHECK (event_kind IN (
          'prepare_intent',
          'watch_witness_observed',
          'candidate_seen'
        )),
        match_id TEXT NOT NULL,
        principal_id TEXT NOT NULL,
        prior_installation_id TEXT NULL,
        observed_installation_id TEXT NOT NULL,
        candidate_kind TEXT NOT NULL CHECK (candidate_kind IN (
          'platform_uuid', 'model_only', 'absent'
        )),
        candidate_digest BLOB NULL CHECK (
          candidate_digest IS NULL OR length(candidate_digest) = 32
        ),
        digest_version INTEGER NOT NULL CHECK (digest_version IN (1, 2)),
        evidence_grade TEXT NOT NULL CHECK (evidence_grade IN (
          'typed-installation',
          'watch-message-observed/unverified-device-identity'
        )),
        channel_trace_id TEXT NULL,
        protocol_request_id TEXT NOT NULL,
        prior_event_id TEXT NULL,
        authorization_event_id TEXT NULL CHECK (authorization_event_id IS NULL),
        created_at_ms INTEGER NOT NULL,
        source_builds TEXT NOT NULL CHECK (length(source_builds) <= 160),
        CHECK (
          (event_kind = 'prepare_intent'
            AND candidate_kind = 'absent'
            AND candidate_digest IS NULL
            AND evidence_grade = 'typed-installation'
            AND prior_installation_id IS NULL)
          OR
          (event_kind = 'watch_witness_observed'
            AND candidate_kind = 'platform_uuid'
            AND length(candidate_digest) = 32
            AND evidence_grade = 'watch-message-observed/unverified-device-identity'
            AND prior_installation_id IS NULL)
          OR
          (event_kind = 'candidate_seen'
            AND candidate_kind = 'platform_uuid'
            AND length(candidate_digest) = 32
            AND evidence_grade = 'watch-message-observed/unverified-device-identity'
            AND prior_installation_id IS NOT NULL)
        )
      )
    ''');
    _db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS watch_identity_events_request
      ON watch_identity_events (match_id, protocol_request_id, event_kind)
    ''');
    _db.execute('''
      CREATE INDEX IF NOT EXISTS watch_identity_events_match
      ON watch_identity_events (match_id, observed_installation_id)
    ''');
    _db.execute('''
      CREATE INDEX IF NOT EXISTS watch_identity_events_digest
      ON watch_identity_events (match_id, candidate_digest)
    ''');
    _db.execute('''
      CREATE TRIGGER IF NOT EXISTS watch_identity_events_no_update
      BEFORE UPDATE ON watch_identity_events
      BEGIN
        SELECT RAISE(ABORT, 'watch_identity_events is append-only');
      END
    ''');
    _db.execute('''
      CREATE TRIGGER IF NOT EXISTS watch_identity_events_no_delete
      BEFORE DELETE ON watch_identity_events
      BEGIN
        SELECT RAISE(ABORT, 'watch_identity_events is append-only');
      END
    ''');
    _migrateWatchIdentityDigestVersions();
  }

  /// Copies an existing registry so version-2 digests can be appended.
  ///
  /// The copy keeps every column value. It does not rewrite a version-1
  /// digest. `DROP TABLE` is the schema change; row `DELETE` stays aborted.
  void _migrateWatchIdentityDigestVersions() {
    final rows = _db.select(
      "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'watch_identity_events'",
    );
    if (rows.isEmpty) return;
    final sql = rows.first.columnAt(0) as String? ?? '';
    if (sql.contains('digest_version IN (1, 2)')) return;
    _db.execute('BEGIN IMMEDIATE');
    try {
      _db.execute('''
        CREATE TABLE watch_identity_events_next (
          event_sequence INTEGER PRIMARY KEY AUTOINCREMENT,
          event_id TEXT NOT NULL UNIQUE,
          event_schema_version INTEGER NOT NULL CHECK (event_schema_version = 1),
          event_kind TEXT NOT NULL CHECK (event_kind IN (
            'prepare_intent',
            'watch_witness_observed',
            'candidate_seen'
          )),
          match_id TEXT NOT NULL,
          principal_id TEXT NOT NULL,
          prior_installation_id TEXT NULL,
          observed_installation_id TEXT NOT NULL,
          candidate_kind TEXT NOT NULL CHECK (candidate_kind IN (
            'platform_uuid', 'model_only', 'absent'
          )),
          candidate_digest BLOB NULL CHECK (
            candidate_digest IS NULL OR length(candidate_digest) = 32
          ),
          digest_version INTEGER NOT NULL CHECK (digest_version IN (1, 2)),
          evidence_grade TEXT NOT NULL CHECK (evidence_grade IN (
            'typed-installation',
            'watch-message-observed/unverified-device-identity'
          )),
          channel_trace_id TEXT NULL,
          protocol_request_id TEXT NOT NULL,
          prior_event_id TEXT NULL,
          authorization_event_id TEXT NULL CHECK (authorization_event_id IS NULL),
          created_at_ms INTEGER NOT NULL,
          source_builds TEXT NOT NULL CHECK (length(source_builds) <= 160),
          CHECK (
            (event_kind = 'prepare_intent'
              AND candidate_kind = 'absent'
              AND candidate_digest IS NULL
              AND evidence_grade = 'typed-installation'
              AND prior_installation_id IS NULL)
            OR
            (event_kind = 'watch_witness_observed'
              AND candidate_kind = 'platform_uuid'
              AND length(candidate_digest) = 32
              AND evidence_grade = 'watch-message-observed/unverified-device-identity'
              AND prior_installation_id IS NULL)
            OR
            (event_kind = 'candidate_seen'
              AND candidate_kind = 'platform_uuid'
              AND length(candidate_digest) = 32
              AND evidence_grade = 'watch-message-observed/unverified-device-identity'
              AND prior_installation_id IS NOT NULL)
          )
        )
      ''');
      _db.execute('''
        INSERT INTO watch_identity_events_next (
          event_sequence, event_id, event_schema_version, event_kind, match_id,
          principal_id, prior_installation_id, observed_installation_id,
          candidate_kind, candidate_digest, digest_version, evidence_grade,
          channel_trace_id, protocol_request_id, prior_event_id,
          authorization_event_id, created_at_ms, source_builds
        )
        SELECT
          event_sequence, event_id, event_schema_version, event_kind, match_id,
          principal_id, prior_installation_id, observed_installation_id,
          candidate_kind, candidate_digest, digest_version, evidence_grade,
          channel_trace_id, protocol_request_id, prior_event_id,
          authorization_event_id, created_at_ms, source_builds
        FROM watch_identity_events
      ''');
      _db.execute('DROP TRIGGER IF EXISTS watch_identity_events_no_update');
      _db.execute('DROP TRIGGER IF EXISTS watch_identity_events_no_delete');
      _db.execute('DROP TABLE watch_identity_events');
      _db.execute(
        'ALTER TABLE watch_identity_events_next RENAME TO watch_identity_events',
      );
      _db.execute('''
        CREATE UNIQUE INDEX IF NOT EXISTS watch_identity_events_request
        ON watch_identity_events (match_id, protocol_request_id, event_kind)
      ''');
      _db.execute('''
        CREATE INDEX IF NOT EXISTS watch_identity_events_match
        ON watch_identity_events (match_id, observed_installation_id)
      ''');
      _db.execute('''
        CREATE INDEX IF NOT EXISTS watch_identity_events_digest
        ON watch_identity_events (match_id, candidate_digest)
      ''');
      _db.execute('''
        CREATE TRIGGER IF NOT EXISTS watch_identity_events_no_update
        BEFORE UPDATE ON watch_identity_events
        BEGIN
          SELECT RAISE(ABORT, 'watch_identity_events is append-only');
        END
      ''');
      _db.execute('''
        CREATE TRIGGER IF NOT EXISTS watch_identity_events_no_delete
        BEFORE DELETE ON watch_identity_events
        BEGIN
          SELECT RAISE(ABORT, 'watch_identity_events is append-only');
        END
      ''');
      _db.execute('COMMIT');
    } catch (error) {
      _rollbackIfNeeded();
      rethrow;
    }
  }

  static const _mainRefereeScopeWire = 'MAIN_REFEREE';

  void _ensureCaptureIntentSubjectColumns() {
    final rows = _db.select('PRAGMA table_info(capture_intent_admissions)');
    final names = <String>{
      for (final row in rows) row.columnAt(1) as String,
    };
    if (!names.contains('participant_id')) {
      _db.execute(
        'ALTER TABLE capture_intent_admissions ADD COLUMN participant_id TEXT',
      );
    }
    if (!names.contains('accounting_scope')) {
      _db.execute(
        'ALTER TABLE capture_intent_admissions ADD COLUMN accounting_scope TEXT',
      );
    }
    if (!names.contains('subject_kind')) {
      _db.execute(
        'ALTER TABLE capture_intent_admissions ADD COLUMN subject_kind TEXT',
      );
    }
    if (!names.contains('subject_id')) {
      _db.execute(
        'ALTER TABLE capture_intent_admissions ADD COLUMN subject_id TEXT',
      );
    }
    if (!names.contains('pathway')) {
      _db.execute(
        'ALTER TABLE capture_intent_admissions ADD COLUMN pathway TEXT',
      );
    }
    if (!names.contains('first_caution_record_id')) {
      _db.execute(
        'ALTER TABLE capture_intent_admissions ADD COLUMN first_caution_record_id TEXT',
      );
    }
    if (!names.contains('second_caution_record_id')) {
      _db.execute(
        'ALTER TABLE capture_intent_admissions ADD COLUMN second_caution_record_id TEXT',
      );
    }
    if (!names.contains('outgoing_participant_id')) {
      _db.execute(
        'ALTER TABLE capture_intent_admissions ADD COLUMN outgoing_participant_id TEXT',
      );
    }
    if (!names.contains('incoming_participant_id')) {
      _db.execute(
        'ALTER TABLE capture_intent_admissions ADD COLUMN incoming_participant_id TEXT',
      );
    }
    if (!names.contains('substitution_team_id')) {
      _db.execute(
        'ALTER TABLE capture_intent_admissions ADD COLUMN substitution_team_id TEXT',
      );
    }
  }

  /// Durable participant-team association used to admit a completed substitution.
  Future<TeamBindingCommitResult> commitParticipantTeamBinding(
    MatchParticipantTeamBinding binding,
  ) {
    return _serialized(() async {
      if (binding.matchId.isEmpty) {
        return const TeamBindingCommitConflict('match id is empty');
      }
      _db.execute('BEGIN IMMEDIATE');
      try {
        final rows = _db.select(
          '''
          SELECT team_id FROM participant_team_bindings
          WHERE match_id = ? AND participant_id = ?
          ''',
          [binding.matchId, binding.participantId.value],
        );
        if (rows.isNotEmpty) {
          final stored = rows.first.columnAt(0) as String;
          if (stored == binding.teamId.value) {
            _commitTransaction();
            return const TeamBindingCommitSuccess(idempotent: true);
          }
          _db.execute('ROLLBACK');
          return const TeamBindingCommitConflict(
            'participant team binding conflicts',
          );
        }
        _db.execute(
          '''
          INSERT INTO participant_team_bindings (
            match_id, participant_id, team_id
          ) VALUES (?, ?, ?)
          ''',
          [binding.matchId, binding.participantId.value, binding.teamId.value],
        );
        _commitTransaction();
        return const TeamBindingCommitSuccess(idempotent: false);
      } catch (error) {
        _rollbackIfNeeded();
        return TeamBindingCommitConflict('team binding aborted: $error');
      }
    });
  }

  /// Durable team-official association. A second team for the same official conflicts.
  Future<TeamBindingCommitResult> commitTeamOfficialTeamBinding(
    TeamOfficialTeamBinding binding,
  ) {
    return _serialized(() async {
      if (binding.matchId.isEmpty) {
        return const TeamBindingCommitConflict('match id is empty');
      }
      _db.execute('BEGIN IMMEDIATE');
      try {
        final rows = _db.select(
          '''
          SELECT team_id FROM team_official_team_bindings
          WHERE match_id = ? AND team_official_id = ?
          ''',
          [binding.matchId, binding.teamOfficialId.value],
        );
        if (rows.isNotEmpty) {
          final stored = rows.first.columnAt(0) as String;
          if (stored == binding.teamId.value) {
            _commitTransaction();
            return const TeamBindingCommitSuccess(idempotent: true);
          }
          _db.execute('ROLLBACK');
          return const TeamBindingCommitConflict(
            'team-official team binding conflicts',
          );
        }
        _db.execute(
          '''
          INSERT INTO team_official_team_bindings (
            match_id, team_official_id, team_id
          ) VALUES (?, ?, ?)
          ''',
          [
            binding.matchId,
            binding.teamOfficialId.value,
            binding.teamId.value,
          ],
        );
        _commitTransaction();
        return const TeamBindingCommitSuccess(idempotent: false);
      } catch (error) {
        _rollbackIfNeeded();
        return TeamBindingCommitConflict('team binding aborted: $error');
      }
    });
  }

  void _requireIntegrity() {
    final rows = _db.select('PRAGMA integrity_check');
    final messages = [
      for (final row in rows) row.columnAt(0).toString(),
    ];
    if (messages.length != 1 || messages.single != 'ok') {
      throw StateError('SQLite integrity_check failed: $messages');
    }
  }

  /// Table names in this file. Recovery reads only [committed_match_records].
  List<String> tableNames() {
    final rows = _db.select(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
    );
    return [for (final row in rows) row.columnAt(0) as String];
  }

  /// Commits a generation-1 authority root when none exists for [root.matchId].
  Future<GenerationOneRootCommitResult> commitGenerationOneAuthorityRoot(
    GenerationOneAuthorityRoot root,
  ) {
    if (_sportingAuthoring == SportingAuthoringAdmission.refused) {
      return Future<GenerationOneRootCommitResult>.value(
        const GenerationOneRootCommitFailure(
          reason: sportingAuthoringRefusedReason,
        ),
      );
    }
    return _serialized(() async => _commitGenerationOneAuthorityRoot(root));
  }

  /// Reads the persisted generation-1 root, if any.
  Future<GenerationOneAuthorityRoot?> readGenerationOneAuthorityRoot(
    String matchId,
  ) {
    return _serialized(() async => _readGenerationOneAuthorityRoot(matchId));
  }

  /// Prepared watch provision. This row is not an authority root.
  Future<WatchProvisionPhoneStage?> readWatchProvisionStage(String matchId) {
    return _serialized(() async => _readWatchProvisionStageLocked(matchId));
  }

  /// Compares a stored stage with a requested identity. Does not write.
  Future<WatchProvisionInspection> inspectWatchProvision({
    required String matchId,
    required String requestedContentHash,
    required String requestedWriterDeviceId,
    required String requestedPrincipalId,
  }) {
    return _serialized(() async {
      final existing = _readWatchProvisionStageLocked(matchId);
      if (existing == null) return WatchProvisionInspection.absent(matchId);
      return WatchProvisionInspection(
        matchId: matchId,
        present: true,
        stage: existing.stage,
        contentHash: existing.contentHash,
        writerDeviceId: existing.writerDeviceId,
        principalId: existing.principalId,
        rootPresent: _readGenerationOneAuthorityRootLocked(matchId) != null,
        sportingRecords: _matchHasCommittedRecordsLocked(matchId),
        changed: watchProvisionChangedFields(
          storedContentHash: existing.contentHash,
          storedWriterDeviceId: existing.writerDeviceId,
          storedPrincipalId: existing.principalId,
          requestedContentHash: requestedContentHash,
          requestedWriterDeviceId: requestedWriterDeviceId,
          requestedPrincipalId: requestedPrincipalId,
        ),
      );
    });
  }

  /// Stores CONFIG_PREPARED. Does not insert a generation-1 root.
  Future<WatchProvisionStageWrite> saveWatchProvisionPrepared(
    WatchProvisionPhoneStage stage,
  ) {
    return _serialized(() async {
      if (!await allowsLegacyWatchProvision(stage.matchId)) {
        return const WatchProvisionStageRefused('match-document-local');
      }
      return _saveWatchProvisionPrepared(stage);
    });
  }

  Future<bool> Function(String)? _legacyWatchProvisionAllowed;

  /// The phone's setup store owns the issuance mode. Keep legacy preparation
  /// and replay away from document scopes without changing the legacy wire.
  void bindLegacyWatchProvisionGate(Future<bool> Function(String) allows) {
    if (_legacyWatchProvisionAllowed != null) {
      throw StateError('legacy Watch provision gate already bound');
    }
    _legacyWatchProvisionAllowed = allows;
  }

  Future<bool> allowsLegacyWatchProvision(String matchId) async {
    final allows = _legacyWatchProvisionAllowed;
    return allows == null || await allows(matchId);
  }

  /// Fences the local seal against legacy provision/authority and rechecks the
  /// intended paired installation under the existing writer lock. This
  /// transaction does not write: the callback's setup DB owns the atomic seal.
  Future<String?> guardMatchDocumentIssuance({
    required String matchId,
    required String pairingMatchId,
    required String recipientInstallationId,
    required String principalId,
    required Future<void> Function() seal,
  }) {
    return _serialized(() async {
      _db.execute('BEGIN IMMEDIATE');
      try {
        if (_readWatchProvisionStageLocked(matchId) != null ||
            _readConfigurationBindingLocked(matchId) != null ||
            _readGenerationOneAuthorityRootLocked(matchId) != null ||
            _matchHasCommittedRecordsLocked(matchId) ||
            _readIdentityEventsLocked(matchId).isNotEmpty) {
          return 'document-legacy-evidence';
        }
        final pair = _readWatchProvisionStageLocked(pairingMatchId);
        if (pair == null ||
            pair.stage != 'CONFIG_PREPARED' ||
            pair.writerDeviceId != recipientInstallationId ||
            pair.principalId != principalId ||
            !_canonicalMatchesLock(
              stage: pair,
              matchId: pairingMatchId,
              contentHash: pair.contentHash,
              writerDeviceId: recipientInstallationId,
              principalId: principalId,
            ) ||
            projectIdentity(
                  stagePresent: true,
                  stageWriterId: pair.writerDeviceId,
                  events: _readIdentityEventsLocked(pairingMatchId),
                ).eligibleDigest ==
                null) {
          return 'document-pairing';
        }
        await seal();
        return null;
      } finally {
        _rollbackIfNeeded();
      }
    });
  }

  /// Removes CONFIG_PREPARED when no root and no sporting history exist.
  ///
  /// A locked stage is left in place. This does not create a phone root.
  Future<WatchProvisionStageWrite> cancelPreparedWatchProvision({
    required String matchId,
    required String contentHash,
  }) {
    return _serialized(
      () async => _cancelPreparedWatchProvision(
        matchId: matchId,
        contentHash: contentHash,
      ),
    );
  }

  /// Inserts the watch root, its configuration binding, and
  /// PHONE_AUTHORITY_LOCKED in one transaction.
  ///
  /// [observeConfiguration] runs inside that transaction. A hash that differs
  /// from the current observation is a stale lock and writes nothing.
  Future<GenerationOneRootCommitResult> lockPreparedWatchAuthority({
    required String matchId,
    required String contentHash,
    required String writerDeviceId,
    required String principalId,
  }) {
    return _serialized(
      () async => _lockPreparedWatchAuthority(
        matchId: matchId,
        contentHash: contentHash,
        writerDeviceId: writerDeviceId,
        principalId: principalId,
      ),
    );
  }

  /// Selected-match admission. A new lock requires CONFIG_PREPARED, no root,
  /// no binding, and explicit rules evidence. PHONE_AUTHORITY_LOCKED replays
  /// only when that same root and binding are already present and still valid.
  /// Any other combination is refused and is not repaired.
  Future<GenerationOneRootCommitResult> lockSelectedMatchAuthority({
    required String matchId,
    required String contentHash,
    required String writerDeviceId,
    required String principalId,
  }) {
    return _serialized(
      () async => _lockPreparedWatchAuthority(
        matchId: matchId,
        contentHash: contentHash,
        writerDeviceId: writerDeviceId,
        principalId: principalId,
        selectedMatchAdmission: true,
      ),
    );
  }

  /// Runs [apply] only while the proposed configuration matches the authority
  /// and provision rows. The immediate transaction is the concurrency boundary.
  Future<ConfigurationChangeResult> commitConfigurationChange({
    required String matchId,
    required Future<WatchConfigurationObservation> Function(
      WatchProvisionPhoneStage? stage,
    ) propose,
    required Future<void> Function() apply,
  }) {
    return _serialized(() async {
      _db.execute('BEGIN IMMEDIATE');
      try {
        final stage = _readWatchProvisionStageLocked(matchId);
        final proposed = await propose(stage);
        final refusal = _configurationRefusal(
          matchId: matchId,
          stage: stage,
          proposed: proposed,
        );
        if (refusal != null) {
          _db.execute('ROLLBACK');
          return ConfigurationChangeRefused(refusal);
        }
        await apply();
        _commitTransaction();
        return const ConfigurationChangeApplied();
      } catch (error) {
        _rollbackIfNeeded();
        return ConfigurationChangeRefused('configuration-aborted: $error');
      }
    });
  }

  Future<WatchConfigurationBinding?> readWatchConfigurationBinding(
    String matchId,
  ) {
    return _serialized(() async => _readConfigurationBindingLocked(matchId));
  }

  /// One serialized observation of the stage, the generation-1 root, the
  /// configuration binding, and whether sporting records exist.
  ///
  /// Callers use this instead of reading those rows as separate queue items.
  Future<SelectedAuthoritySnapshot> readSelectedAuthoritySnapshot(
    String matchId,
  ) {
    return _serialized(() async {
      return SelectedAuthoritySnapshot(
        stage: _readWatchProvisionStageLocked(matchId),
        root: _readGenerationOneAuthorityRootLocked(matchId),
        binding: _readConfigurationBindingLocked(matchId),
        sportingRecords: _matchHasCommittedRecordsLocked(matchId),
      );
    });
  }

  /// Committed records for [matchId], including quarantined row ids when present.
  Future<CommittedMatchMemorySnapshot> readCommittedForMatchWithQuarantine(
    String matchId,
  ) {
    return _serialized(() async => _readCommittedSnapshotLocked(matchId));
  }

  @override
  Future<DurableCommitResult> commit(MatchRecord record) {
    if (_sportingAuthoring == SportingAuthoringAdmission.refused) {
      return Future<DurableCommitResult>.value(
        DurableCommitFailure(
          recordId: record.recordId,
          reason: sportingAuthoringRefusedReason,
        ),
      );
    }
    return _serialized(() async => _commit(record));
  }

  @override
  Future<DurableCommitResult> commitAtNextOriginSequence(
    AuthoritativeRecordCommitRequest request, {
    String? Function(List<MatchRecord> committedForMatch)? rejectCommitted,
  }) {
    if (_sportingAuthoring == SportingAuthoringAdmission.refused) {
      return Future<DurableCommitResult>.value(
        DurableCommitFailure(
          recordId: request.recordId,
          reason: sportingAuthoringRefusedReason,
        ),
      );
    }
    return _serialized(
      () async => _commitAtNextOriginSequence(
        request,
        rejectCommitted: rejectCommitted,
      ),
    );
  }

  DurableCommitResult _commitAtNextOriginSequence(
    AuthoritativeRecordCommitRequest request, {
    String? Function(List<MatchRecord> committedForMatch)? rejectCommitted,
  }) {
    _db.execute('BEGIN IMMEDIATE');
    try {
      final reserved = _rejectReservedWatchProvision(
        matchId: request.matchId,
        failureRecordId: request.recordId,
      );
      if (reserved != null) return reserved;
      final admissionEarly = _captureIntentAdmissionBeforeInsert(
        matchId: request.matchId,
        originDeviceId: request.originDeviceId,
        authorityContext: request.authorityContext,
        payload: request.payload,
        failureRecordId: request.recordId,
      );
      if (admissionEarly != null) {
        return admissionEarly;
      }

      final existingById = _readById(request.recordId);
      if (existingById != null) {
        _db.execute('ROLLBACK');
        return DurableCommitFailure(
          recordId: request.recordId,
          reason: 'identity conflict: recordId already committed',
        );
      }

      if (rejectCommitted != null) {
        final reason = rejectCommitted(
          _readCommittedForMatchLocked(request.matchId),
        );
        if (reason != null) {
          _db.execute('ROLLBACK');
          return DurableCommitFailure(
            recordId: request.recordId,
            reason: reason,
          );
        }
      }

      final nextSequence = _nextOriginSequenceLocked(
        matchId: request.matchId,
        originDeviceId: request.originDeviceId,
      );
      final record = request.toMatchRecord(originSequence: nextSequence);
      return _insertCommittedRecord(record);
    } catch (error) {
      _rollbackIfNeeded();
      return DurableCommitFailure(
        recordId: request.recordId,
        reason: 'commit aborted: $error',
      );
    }
  }

  DurableCommitResult _commit(MatchRecord record) {
    if (record.originSequence < 1) {
      return DurableCommitFailure(
        recordId: record.recordId,
        reason: 'originSequence must be >= 1',
      );
    }

    _db.execute('BEGIN IMMEDIATE');
    try {
      final reserved = _rejectReservedWatchProvision(
        matchId: record.matchId,
        failureRecordId: record.recordId,
      );
      if (reserved != null) return reserved;
      return _insertCommittedRecord(record);
    } catch (error) {
      _rollbackIfNeeded();
      return DurableCommitFailure(
        recordId: record.recordId,
        reason: 'commit aborted: $error',
      );
    }
  }

  DurableCommitResult _insertCommittedRecord(MatchRecord record) {
    final String recordJson;
    try {
      recordJson = encodeMatchRecordJson(record);
    } catch (error) {
      _db.execute('ROLLBACK');
      return DurableCommitFailure(
        recordId: record.recordId,
        reason: 'cannot encode authoritative record: $error',
      );
    }

    final admissionEarly = _captureIntentAdmissionBeforeInsert(
      matchId: record.matchId,
      originDeviceId: record.originDeviceId,
      authorityContext: record.authorityContext,
      payload: record.payload,
      failureRecordId: record.recordId,
    );
    if (admissionEarly != null) {
      return admissionEarly;
    }

    final existingById = _readById(record.recordId);
    if (existingById != null) {
      if (identicalCanonicalRecordContent(existingById, record)) {
        _commitTransaction();
        return DurableCommitSuccess(
          committedRecordId: record.recordId,
          diagnostics: 'idempotent-no-op; already committed',
        );
      }
      _db.execute('ROLLBACK');
      return DurableCommitFailure(
        recordId: record.recordId,
        reason: 'identity conflict: same recordId, different canonical content',
      );
    }

    final existingAtSlot = _readByOriginSlot(
      matchId: record.matchId,
      originDeviceId: record.originDeviceId,
      originSequence: record.originSequence,
    );
    if (existingAtSlot != null) {
      _db.execute('ROLLBACK');
      return DurableCommitFailure(
        recordId: record.recordId,
        reason:
            'origin-sequence conflict: (matchId, originDeviceId, originSequence) already committed',
      );
    }

    _db.execute(
      '''
      INSERT INTO committed_match_records (
        record_id, match_id, origin_device_id, origin_sequence, record_json
      ) VALUES (?, ?, ?, ?, ?)
      ''',
      [
        record.recordId,
        record.matchId,
        record.originDeviceId,
        record.originSequence,
        recordJson,
      ],
    );

    _insertCaptureIntentAdmissionLocked(record);

    final abort = abortBeforeCommitForTest;
    if (abort != null) {
      abort();
    }

    _commitTransaction();
    return DurableCommitSuccess(
      committedRecordId: record.recordId,
      diagnostics:
          'd1-boundary: journal_mode=DELETE synchronous=FULL commit-returned',
    );
  }

  int _nextOriginSequenceLocked({
    required String matchId,
    required String originDeviceId,
  }) {
    final rows = _db.select(
      '''
      SELECT COALESCE(MAX(origin_sequence), 0) + 1 AS next_sequence
      FROM committed_match_records
      WHERE match_id = ? AND origin_device_id = ?
      ''',
      [matchId, originDeviceId],
    );
    return rows.first.columnAt(0) as int;
  }

  void _commitTransaction() {
    _requireDurabilityConfiguration();
    _db.execute('COMMIT');
  }

  void _rollbackIfNeeded() {
    try {
      _db.execute('ROLLBACK');
    } on SqliteException {
      // Already rolled back, or no transaction was open.
    }
  }

  @override
  Future<MatchRecord?> getById(String recordId) {
    return _serialized(() async => _readById(recordId));
  }

  @override
  Future<List<MatchRecord>> readCommittedForMatch(String matchId) async {
    final snapshot = await readCommittedForMatchWithQuarantine(matchId);
    if (snapshot.hasQuarantine) {
      throw CommittedRecordQuarantineException(
        matchId: matchId,
        quarantinedRecordIds: snapshot.quarantinedRecordIds,
        decodedRecordCount: snapshot.records.length,
      );
    }
    return snapshot.records;
  }

  /// Frontier reconstructed only from committed rows for one origin.
  Future<OriginSequenceFrontier> originSequenceFrontier({
    required String matchId,
    required String originDeviceId,
  }) {
    return _serialized(() async => _originSequenceFrontier(
          matchId: matchId,
          originDeviceId: originDeviceId,
        ));
  }

  OriginSequenceFrontier _originSequenceFrontier({
    required String matchId,
    required String originDeviceId,
  }) {
    final rows = _db.select(
      '''
      SELECT origin_sequence FROM committed_match_records
      WHERE match_id = ? AND origin_device_id = ?
      ORDER BY origin_sequence
      ''',
      [matchId, originDeviceId],
    );
    final sequences = <int>{
      for (final row in rows) row.columnAt(0) as int,
    };
    final sorted = sequences.toList()..sort();
    final highestObserved = sorted.isEmpty ? 0 : sorted.last;
    var highestContiguous = 0;
    for (var sequence = 1; sequence <= highestObserved; sequence++) {
      if (!sequences.contains(sequence)) break;
      highestContiguous = sequence;
    }
    final missing = <int>[
      for (var sequence = 1; sequence <= highestObserved; sequence++)
        if (!sequences.contains(sequence)) sequence,
    ];
    return OriginSequenceFrontier(
      matchId: matchId,
      originDeviceId: originDeviceId,
      committedSequences: sorted,
      highestContiguousCommitted: highestContiguous,
      highestObserved: highestObserved,
      missingSequences: missing,
    );
  }

  List<MatchRecord> _readCommittedForMatchLocked(String matchId) {
    return _readCommittedSnapshotLocked(matchId).records;
  }

  CommittedMatchMemorySnapshot _readCommittedSnapshotLocked(String matchId) {
    final rows = _db.select(
      '''
      SELECT record_id, record_json FROM committed_match_records
      WHERE match_id = ?
      ORDER BY rowid
      ''',
      [matchId],
    );
    final records = <MatchRecord>[];
    final quarantined = <String>[];
    for (final row in rows) {
      final recordId = row.columnAt(0) as String;
      final jsonText = row.columnAt(1) as String;
      try {
        records.add(decodeMatchRecordFromStorage(jsonText));
      } on Object {
        quarantined.add(recordId);
      }
    }
    return CommittedMatchMemorySnapshot(
      records: records,
      quarantinedRecordIds: quarantined,
    );
  }

  WatchProvisionPhoneStage? _readWatchProvisionStageLocked(String matchId) {
    final rows = _db.select(
      '''
      SELECT canonical, content_hash, stage, writer_device_id, principal_id
      FROM watch_provision_stages
      WHERE match_id = ?
      ''',
      [matchId],
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return WatchProvisionPhoneStage(
      matchId: matchId,
      canonical: row.columnAt(0) as String,
      contentHash: row.columnAt(1) as String,
      stage: row.columnAt(2) as String,
      writerDeviceId: row.columnAt(3) as String,
      principalId: row.columnAt(4) as String,
    );
  }

  WatchProvisionStageWrite _saveWatchProvisionPrepared(
    WatchProvisionPhoneStage stage,
  ) {
    if (stage.stage != 'CONFIG_PREPARED') {
      return const WatchProvisionStageRefused('stage');
    }
    _db.execute('BEGIN IMMEDIATE');
    try {
      final existing = _readWatchProvisionStageLocked(stage.matchId);
      if (existing != null) {
        if (existing.contentHash == stage.contentHash &&
            existing.writerDeviceId == stage.writerDeviceId &&
            existing.principalId == stage.principalId) {
          _ensurePrepareIntentLocked(existing);
          _commitIdentityOrRollback();
          return WatchProvisionStageSaved(existing);
        }
        _db.execute('ROLLBACK');
        return WatchProvisionStageRefused(
          'prepared-conflict',
          changed: watchProvisionChangedFields(
            storedContentHash: existing.contentHash,
            storedWriterDeviceId: existing.writerDeviceId,
            storedPrincipalId: existing.principalId,
            requestedContentHash: stage.contentHash,
            requestedWriterDeviceId: stage.writerDeviceId,
            requestedPrincipalId: stage.principalId,
          ),
        );
      }
      final root = _readGenerationOneAuthorityRootLocked(stage.matchId);
      if (root != null &&
          (root.deviceId != stage.writerDeviceId ||
              root.principalId != stage.principalId)) {
        _db.execute('ROLLBACK');
        return const WatchProvisionStageRefused('root-conflict');
      }
      if (_matchHasCommittedRecordsLocked(stage.matchId)) {
        _db.execute('ROLLBACK');
        return const WatchProvisionStageRefused(
          'existing phone-authoritative history',
        );
      }
      _db.execute(
        '''
        INSERT INTO watch_provision_stages (
          match_id, canonical, content_hash, stage, writer_device_id, principal_id
        ) VALUES (?, ?, ?, ?, ?, ?)
        ''',
        [
          stage.matchId,
          stage.canonical,
          stage.contentHash,
          'CONFIG_PREPARED',
          stage.writerDeviceId,
          stage.principalId,
        ],
      );
      _ensurePrepareIntentLocked(stage);
      _commitIdentityOrRollback();
      return WatchProvisionStageSaved(stage);
    } catch (error) {
      _rollbackIfNeeded();
      return WatchProvisionStageRefused('prepare aborted: $error');
    }
  }

  /// Production enrollment is closed. This method writes nothing.
  Future<WatchIdentityResult> authorizeInstallationEnrollment({
    required String matchId,
    required String principalId,
    required String previousInstallationId,
    required String installationId,
  }) {
    // The arguments name the future binding. This build does not read them
    // and does not write an enrollment event.
    return Future<WatchIdentityResult>.value(
      WatchIdentityRefused(
        matchId.isEmpty &&
                principalId.isEmpty &&
                previousInstallationId.isEmpty &&
                installationId.isEmpty
            ? 'authorization-unavailable'
            : 'authorization-unavailable',
      ),
    );
  }

  Future<List<WatchIdentityEvent>> readWatchIdentityEvents(String matchId) {
    return _serialized(() async => _readIdentityEventsLocked(matchId));
  }

  Future<WatchIdentityProjection> readWatchIdentityProjection(String matchId) {
    return _serialized(() async {
      final stage = _readWatchProvisionStageLocked(matchId);
      return projectIdentity(
        stagePresent: stage != null,
        stageWriterId: stage?.writerDeviceId,
        events: _readIdentityEventsLocked(matchId),
      );
    });
  }

  bool _knownDigestVersion(int digestVersion) {
    return digestVersion == watchCandidateDigestVersion ||
        digestVersion == watchCandidateDigestVersionV2;
  }

  /// Appends a witness for the current stage writer. A different installation
  /// is refused here and must go through [classifyWatchInstallation].
  Future<WatchIdentityResult> observeWatchWitness({
    required String matchId,
    required String principalId,
    required String installationId,
    required String requestId,
    required Uint8List digest,
    required int digestVersion,
    required String sourceBuilds,
  }) {
    return _serialized(
      () async => _observeWatchWitness(
        matchId: matchId,
        principalId: principalId,
        installationId: installationId,
        requestId: requestId,
        digest: digest,
        digestVersion: digestVersion,
        sourceBuilds: sourceBuilds,
      ),
    );
  }

  /// Recognizes a later installation. It does not change the stage or root.
  Future<WatchIdentityResult> classifyWatchInstallation({
    required String matchId,
    required String principalId,
    required String installationId,
    required String requestId,
    required String candidateKind,
    required Uint8List? digest,
    required int digestVersion,
    required bool witnessMalformed,
    required String sourceBuilds,
  }) {
    return _serialized(
      () async => _classifyWatchInstallation(
        matchId: matchId,
        principalId: principalId,
        installationId: installationId,
        requestId: requestId,
        candidateKind: candidateKind,
        digest: digest,
        digestVersion: digestVersion,
        witnessMalformed: witnessMalformed,
        sourceBuilds: sourceBuilds,
      ),
    );
  }

  WatchIdentityResult _observeWatchWitness({
    required String matchId,
    required String principalId,
    required String installationId,
    required String requestId,
    required Uint8List digest,
    required int digestVersion,
    required String sourceBuilds,
  }) {
    if (digest.length != 32 || !_knownDigestVersion(digestVersion)) {
      return const WatchIdentityRefused('identity-evidence-unavailable');
    }
    _db.execute('BEGIN IMMEDIATE');
    try {
      final stage = _readWatchProvisionStageLocked(matchId);
      if (stage == null) {
        _db.execute('ROLLBACK');
        return const WatchIdentityRefused('missing');
      }
      if (stage.principalId != principalId) {
        _db.execute('ROLLBACK');
        return const WatchIdentityRefused('principal');
      }
      if (stage.writerDeviceId != installationId) {
        _db.execute('ROLLBACK');
        return const WatchIdentityRefused('installation');
      }
      final existing = _readIdentityByRequestLocked(
        matchId: matchId,
        requestId: requestId,
        eventKind: 'watch_witness_observed',
      );
      if (existing != null) {
        _db.execute('ROLLBACK');
        if (existing.observedInstallationId == installationId &&
            existing.digestVersion == digestVersion &&
            sameDigest(existing.candidateDigest, digest)) {
          return WatchIdentityAppended(existing, reason: 'replay');
        }
        return const WatchIdentityRefused('replay-conflict');
      }
      final eventId = _insertIdentityEventLocked(
        eventKind: 'watch_witness_observed',
        matchId: matchId,
        principalId: principalId,
        observedInstallationId: installationId,
        priorInstallationId: null,
        candidateKind: 'platform_uuid',
        digest: digest,
        digestVersion: digestVersion,
        evidenceGrade: watchEvidenceUnverifiedDevice,
        requestId: requestId,
        priorEventId: null,
        sourceBuilds: sourceBuilds,
      );
      _commitIdentityOrRollback();
      final stored = _readIdentityByIdLocked(eventId);
      if (stored == null) {
        return const WatchIdentityRefused('identity-evidence-unavailable');
      }
      return WatchIdentityAppended(stored, reason: 'observed');
    } catch (error) {
      _rollbackIfNeeded();
      return WatchIdentityRefused('observe aborted: $error');
    }
  }

  WatchIdentityResult _classifyWatchInstallation({
    required String matchId,
    required String principalId,
    required String installationId,
    required String requestId,
    required String candidateKind,
    required Uint8List? digest,
    required int digestVersion,
    required bool witnessMalformed,
    required String sourceBuilds,
  }) {
    _db.execute('BEGIN IMMEDIATE');
    try {
      final stage = _readWatchProvisionStageLocked(matchId);
      if (stage == null) {
        _db.execute('ROLLBACK');
        return const WatchIdentityRefused('missing');
      }
      final beforeCanonical = stage.canonical;
      final beforeHash = stage.contentHash;
      final beforeWriter = stage.writerDeviceId;
      final beforePrincipal = stage.principalId;
      final beforeStage = stage.stage;
      if (stage.principalId != principalId) {
        _db.execute('ROLLBACK');
        return const WatchIdentityRefused('principal');
      }
      if (stage.writerDeviceId == installationId) {
        _db.execute('ROLLBACK');
        return const WatchIdentityRefused('current-writer');
      }
      if (witnessMalformed ||
          candidateKind != 'platform_uuid' ||
          digest == null ||
          digest.length != 32 ||
          !_knownDigestVersion(digestVersion)) {
        _db.execute('ROLLBACK');
        return const WatchIdentityRefused('identity-evidence-unavailable');
      }
      final projection = projectIdentity(
        stagePresent: true,
        stageWriterId: stage.writerDeviceId,
        events: _readIdentityEventsLocked(matchId),
      );
      if (projection.state == 'candidate-conflict') {
        _db.execute('ROLLBACK');
        return const WatchIdentityRefused('candidate-conflict');
      }
      final eligible = projection.eligibleDigest;
      if (eligible == null || projection.eligibleDigestVersion == null) {
        _db.execute('ROLLBACK');
        return const WatchIdentityRefused('installation');
      }
      if (projection.eligibleDigestVersion != digestVersion ||
          !sameDigest(eligible, digest)) {
        _db.execute('ROLLBACK');
        return const WatchIdentityRefused('installation-conflict');
      }
      final existing = _readIdentityByRequestLocked(
        matchId: matchId,
        requestId: requestId,
        eventKind: 'candidate_seen',
      );
      if (existing != null) {
        _db.execute('ROLLBACK');
        if (existing.observedInstallationId == installationId &&
            existing.digestVersion == digestVersion &&
            sameDigest(existing.candidateDigest, digest)) {
          return WatchIdentityAppended(existing, reason: 'recovery-required');
        }
        return const WatchIdentityRefused('replay-conflict');
      }
      final witness = _latestWitnessLocked(matchId, stage.writerDeviceId);
      final eventId = _insertIdentityEventLocked(
        eventKind: 'candidate_seen',
        matchId: matchId,
        principalId: principalId,
        observedInstallationId: installationId,
        priorInstallationId: stage.writerDeviceId,
        candidateKind: 'platform_uuid',
        digest: digest,
        digestVersion: digestVersion,
        evidenceGrade: watchEvidenceUnverifiedDevice,
        requestId: requestId,
        priorEventId: witness?.eventId,
        sourceBuilds: sourceBuilds,
      );
      _commitIdentityOrRollback();
      final after = _readWatchProvisionStageLocked(matchId);
      if (after == null ||
          after.canonical != beforeCanonical ||
          after.contentHash != beforeHash ||
          after.writerDeviceId != beforeWriter ||
          after.principalId != beforePrincipal ||
          after.stage != beforeStage) {
        return const WatchIdentityRefused('authority-conflict');
      }
      final stored = _readIdentityByIdLocked(eventId);
      if (stored == null) {
        return const WatchIdentityRefused('identity-evidence-unavailable');
      }
      return WatchIdentityAppended(stored, reason: 'recovery-required');
    } catch (error) {
      _rollbackIfNeeded();
      return WatchIdentityRefused('classify aborted: $error');
    }
  }

  void _ensurePrepareIntentLocked(WatchProvisionPhoneStage stage) {
    final requestId = 'prepare:${stage.contentHash}';
    final existing = _readIdentityByRequestLocked(
      matchId: stage.matchId,
      requestId: requestId,
      eventKind: 'prepare_intent',
    );
    if (existing != null) return;
    _insertIdentityEventLocked(
      eventKind: 'prepare_intent',
      matchId: stage.matchId,
      principalId: stage.principalId,
      observedInstallationId: stage.writerDeviceId,
      priorInstallationId: null,
      candidateKind: 'absent',
      digest: null,
      digestVersion: watchCandidateDigestVersion,
      evidenceGrade: watchEvidenceTypedInstallation,
      requestId: requestId,
      priorEventId: null,
      sourceBuilds: 'phone-prepare',
    );
  }

  String _insertIdentityEventLocked({
    required String eventKind,
    required String matchId,
    required String principalId,
    required String observedInstallationId,
    required String? priorInstallationId,
    required String candidateKind,
    required Uint8List? digest,
    required int digestVersion,
    required String evidenceGrade,
    required String requestId,
    required String? priorEventId,
    required String sourceBuilds,
  }) {
    final bounded = sourceBuilds.length <= 160
        ? sourceBuilds
        : sourceBuilds.substring(0, 160);
    final eventId = _newEventId();
    _db.execute(
      '''
      INSERT INTO watch_identity_events (
        event_id, event_schema_version, event_kind, match_id, principal_id,
        prior_installation_id, observed_installation_id, candidate_kind,
        candidate_digest, digest_version, evidence_grade, channel_trace_id,
        protocol_request_id, prior_event_id, authorization_event_id,
        created_at_ms, source_builds
      ) VALUES (?, 1, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?)
      ''',
      [
        eventId,
        eventKind,
        matchId,
        principalId,
        priorInstallationId,
        observedInstallationId,
        candidateKind,
        digest,
        digestVersion,
        evidenceGrade,
        requestId,
        requestId,
        priorEventId,
        DateTime.now().millisecondsSinceEpoch,
        bounded,
      ],
    );
    return eventId;
  }

  void _commitIdentityOrRollback() {
    final abort = abortIdentityCommitForTest;
    if (abort != null) abort();
    _commitTransaction();
  }

  WatchIdentityEvent? _latestWitnessLocked(String matchId, String writerId) {
    WatchIdentityEvent? latest;
    for (final event in _readIdentityEventsLocked(matchId)) {
      if (event.eventKind != 'watch_witness_observed') continue;
      if (event.observedInstallationId != writerId) continue;
      latest = event;
    }
    return latest;
  }

  WatchIdentityEvent? _readIdentityByRequestLocked({
    required String matchId,
    required String requestId,
    required String eventKind,
  }) {
    for (final event in _readIdentityEventsLocked(matchId)) {
      if (event.protocolRequestId == requestId &&
          event.eventKind == eventKind) {
        return event;
      }
    }
    return null;
  }

  WatchIdentityEvent? _readIdentityByIdLocked(String eventId) {
    final rows = _db.select(
      '''
      SELECT event_sequence, event_id, event_kind, match_id, principal_id,
             observed_installation_id, prior_installation_id, candidate_kind,
             candidate_digest, evidence_grade, protocol_request_id,
             prior_event_id, digest_version
      FROM watch_identity_events
      WHERE event_id = ?
      ''',
      [eventId],
    );
    if (rows.isEmpty) return null;
    return _identityFromRow(rows.first);
  }

  List<WatchIdentityEvent> _readIdentityEventsLocked(String matchId) {
    final rows = _db.select(
      '''
      SELECT event_sequence, event_id, event_kind, match_id, principal_id,
             observed_installation_id, prior_installation_id, candidate_kind,
             candidate_digest, evidence_grade, protocol_request_id,
             prior_event_id, digest_version
      FROM watch_identity_events
      WHERE match_id = ?
      ORDER BY event_sequence
      ''',
      [matchId],
    );
    return [for (final row in rows) _identityFromRow(row)];
  }

  WatchIdentityEvent _identityFromRow(Row row) {
    final digest = row.columnAt(8);
    Uint8List? bytes;
    if (digest is Uint8List) {
      bytes = digest;
    } else if (digest is List<int>) {
      bytes = Uint8List.fromList(digest);
    }
    return WatchIdentityEvent(
      eventSequence: row.columnAt(0) as int,
      eventId: row.columnAt(1) as String,
      eventKind: row.columnAt(2) as String,
      matchId: row.columnAt(3) as String,
      principalId: row.columnAt(4) as String,
      observedInstallationId: row.columnAt(5) as String,
      priorInstallationId: row.columnAt(6) as String?,
      candidateKind: row.columnAt(7) as String,
      candidateDigest: bytes,
      digestVersion: row.columnAt(12) as int,
      evidenceGrade: row.columnAt(9) as String,
      protocolRequestId: row.columnAt(10) as String,
      priorEventId: row.columnAt(11) as String?,
    );
  }

  String _newEventId() {
    final bytes = List<int>.generate(16, (_) => _identityRandom.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex =
        bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<GenerationOneRootCommitResult> _lockPreparedWatchAuthority({
    required String matchId,
    required String contentHash,
    required String writerDeviceId,
    required String principalId,
    bool selectedMatchAdmission = false,
  }) async {
    if (!await allowsLegacyWatchProvision(matchId)) {
      return const GenerationOneRootCommitFailure(
        reason: 'match-document-local',
      );
    }
    var committed = false;
    var selectedReplay = false;
    _db.execute('BEGIN IMMEDIATE');
    try {
      final stage = _readWatchProvisionStageLocked(matchId);
      if (stage == null) {
        _db.execute('ROLLBACK');
        return GenerationOneRootCommitFailure(
          reason: selectedMatchAdmission
              ? 'stage-missing'
              : 'prepared watch provision does not match the lock',
        );
      }
      if (stage.contentHash != contentHash ||
          stage.writerDeviceId != writerDeviceId ||
          stage.principalId != principalId) {
        _db.execute('ROLLBACK');
        return const GenerationOneRootCommitFailure(
          reason: 'prepared watch provision does not match the lock',
        );
      }
      if (selectedMatchAdmission &&
          stage.stage != 'CONFIG_PREPARED' &&
          stage.stage != 'PHONE_AUTHORITY_LOCKED') {
        _db.execute('ROLLBACK');
        return const GenerationOneRootCommitFailure(reason: 'stage');
      }
      final existingBinding = _readConfigurationBindingLocked(matchId);
      GenerationOneAuthorityRoot? selectedRoot;
      if (selectedMatchAdmission) {
        selectedRoot = _readGenerationOneAuthorityRootLocked(matchId);
        final shape = _selectedLockShape(
          stage: stage.stage,
          rootPresent: selectedRoot != null,
          bindingPresent: existingBinding != null,
        );
        if (shape == _SelectedLockShape.inconsistent) {
          _db.execute('ROLLBACK');
          return const GenerationOneRootCommitFailure(
            reason: 'authority-inconsistent',
          );
        }
        selectedReplay = shape == _SelectedLockShape.replay;
      }
      if (selectedMatchAdmission &&
          !_canonicalMatchesLock(
            stage: stage,
            matchId: matchId,
            contentHash: contentHash,
            writerDeviceId: writerDeviceId,
            principalId: principalId,
          )) {
        _db.execute('ROLLBACK');
        return const GenerationOneRootCommitFailure(reason: 'canonical');
      }
      final observer = observeConfiguration;
      if (observer == null) {
        _db.execute('ROLLBACK');
        return const GenerationOneRootCommitFailure(
          reason: 'configuration-unobserved',
        );
      }
      final observed = await observer(matchId, stage);
      if (!observed.rulesEvidenceAvailable) {
        _db.execute('ROLLBACK');
        return const GenerationOneRootCommitFailure(
          reason: 'rules-uncertain',
        );
      }
      if (existingBinding != null &&
          existingBinding.rulesExplicit &&
          !observed.rulesExplicit) {
        _db.execute('ROLLBACK');
        return const GenerationOneRootCommitFailure(
          reason: 'rules-uncertain',
        );
      }
      if (selectedMatchAdmission && !observed.rulesExplicit) {
        _db.execute('ROLLBACK');
        return const GenerationOneRootCommitFailure(
          reason: 'rules-not-explicit',
        );
      }
      if (selectedMatchAdmission &&
          existingBinding != null &&
          !existingBinding.rulesExplicit) {
        _db.execute('ROLLBACK');
        return const GenerationOneRootCommitFailure(
          reason: 'rules-not-explicit',
        );
      }
      if (observed.contentHash != contentHash ||
          observed.rulesFingerprint.isEmpty) {
        _db.execute('ROLLBACK');
        return const GenerationOneRootCommitFailure(
          reason: 'stale-configuration',
        );
      }
      if (selectedMatchAdmission) {
        if (_matchHasCommittedRecordsLocked(matchId)) {
          _db.execute('ROLLBACK');
          return const GenerationOneRootCommitFailure(
            reason: 'existing phone-authoritative history',
          );
        }
        if (selectedReplay) {
          final root = selectedRoot!;
          final binding = existingBinding!;
          if (root.deviceId != writerDeviceId ||
              root.principalId != principalId) {
            _db.execute('ROLLBACK');
            return const GenerationOneRootCommitFailure(
              reason:
                  'generation-1 root conflict: match already has a different root',
            );
          }
          if (binding.contentHash != contentHash ||
              binding.rulesFingerprint != observed.rulesFingerprint) {
            _db.execute('ROLLBACK');
            return const GenerationOneRootCommitFailure(
              reason: 'freeze-unproven',
            );
          }
        } else {
          _insertAuthorityRootAndBinding(
            matchId: matchId,
            contentHash: contentHash,
            writerDeviceId: writerDeviceId,
            principalId: principalId,
            rulesFingerprint: observed.rulesFingerprint,
            rulesExplicit: observed.rulesExplicit,
          );
          _db.execute(
            '''
            UPDATE watch_provision_stages
            SET stage = ?
            WHERE match_id = ?
            ''',
            ['PHONE_AUTHORITY_LOCKED', matchId],
          );
        }
      } else {
        final root = _readGenerationOneAuthorityRootLocked(matchId);
        if (root != null &&
            (root.deviceId != writerDeviceId ||
                root.principalId != principalId)) {
          _db.execute('ROLLBACK');
          return const GenerationOneRootCommitFailure(
            reason:
                'generation-1 root conflict: match already has a different root',
          );
        }
        if (_matchHasCommittedRecordsLocked(matchId)) {
          _db.execute('ROLLBACK');
          return const GenerationOneRootCommitFailure(
            reason: 'existing phone-authoritative history',
          );
        }
        final binding = existingBinding;
        if (root != null) {
          if (binding == null ||
              binding.contentHash != contentHash ||
              binding.rulesFingerprint != observed.rulesFingerprint) {
            _db.execute('ROLLBACK');
            return const GenerationOneRootCommitFailure(
              reason: 'freeze-unproven',
            );
          }
        } else if (binding != null) {
          _db.execute('ROLLBACK');
          return const GenerationOneRootCommitFailure(
            reason: 'freeze-unproven',
          );
        } else {
          _insertAuthorityRootAndBinding(
            matchId: matchId,
            contentHash: contentHash,
            writerDeviceId: writerDeviceId,
            principalId: principalId,
            rulesFingerprint: observed.rulesFingerprint,
            rulesExplicit: observed.rulesExplicit,
          );
        }
        _db.execute(
          '''
          UPDATE watch_provision_stages
          SET stage = ?
          WHERE match_id = ?
          ''',
          ['PHONE_AUTHORITY_LOCKED', matchId],
        );
      }
      final abort = abortWatchAuthorityCommitForTest;
      if (abort != null) abort();
      _commitTransaction();
      committed = true;
      final lost = failAfterWatchAuthorityCommitForTest;
      if (lost != null) lost();
      return GenerationOneRootCommitSuccess(
        diagnostics: selectedReplay
            ? 'selected-lock-replay'
            : 'phone authority locked for the watch writer',
      );
    } catch (error) {
      if (!committed) _rollbackIfNeeded();
      return GenerationOneRootCommitFailure(
        reason: committed
            ? 'phone authority lock unconfirmed: $error'
            : 'phone authority lock aborted: $error',
      );
    }
  }

  void _insertAuthorityRootAndBinding({
    required String matchId,
    required String contentHash,
    required String writerDeviceId,
    required String principalId,
    required String rulesFingerprint,
    required bool rulesExplicit,
  }) {
    _db.execute(
      '''
      INSERT INTO generation_one_authority_roots (
        match_id, principal_id, device_id, generation
      ) VALUES (?, ?, ?, 1)
      ''',
      [matchId, principalId, writerDeviceId],
    );
    _db.execute(
      '''
      INSERT INTO watch_configuration_bindings (
        match_id, content_hash, rules_fingerprint, rules_explicit
      ) VALUES (?, ?, ?, ?)
      ''',
      [
        matchId,
        contentHash,
        rulesFingerprint,
        if (rulesExplicit) 1 else 0,
      ],
    );
  }

  _SelectedLockShape _selectedLockShape({
    required String stage,
    required bool rootPresent,
    required bool bindingPresent,
  }) {
    if (stage == 'CONFIG_PREPARED' && !rootPresent && !bindingPresent) {
      return _SelectedLockShape.first;
    }
    if (stage == 'PHONE_AUTHORITY_LOCKED' && rootPresent && bindingPresent) {
      return _SelectedLockShape.replay;
    }
    return _SelectedLockShape.inconsistent;
  }

  bool _canonicalMatchesLock({
    required WatchProvisionPhoneStage stage,
    required String matchId,
    required String contentHash,
    required String writerDeviceId,
    required String principalId,
  }) {
    final document = parseWatchProvisionV1(stage.canonical).document;
    return document != null &&
        document.matchId == matchId &&
        document.contentHash == contentHash &&
        document.contentHash == stage.contentHash &&
        document.writerDeviceId == writerDeviceId &&
        document.principalId == principalId &&
        document.provisionVersion == 1;
  }

  String? _configurationRefusal({
    required String matchId,
    required WatchProvisionPhoneStage? stage,
    required WatchConfigurationObservation proposed,
  }) {
    if (!proposed.rulesEvidenceAvailable) return 'rules-uncertain';
    final root = _readGenerationOneAuthorityRootLocked(matchId);
    final binding = _readConfigurationBindingLocked(matchId);
    if (root != null) {
      if (binding == null) return 'freeze-unproven';
      if (binding.rulesExplicit && !proposed.rulesExplicit) {
        return 'rules-uncertain';
      }
      if (proposed.contentHash != binding.contentHash ||
          proposed.rulesFingerprint != binding.rulesFingerprint) {
        return 'authority-frozen';
      }
      return null;
    }
    if (binding != null) return 'freeze-unproven';
    if (stage != null && proposed.contentHash != stage.contentHash) {
      return 'provision-mismatch';
    }
    return null;
  }

  WatchConfigurationBinding? _readConfigurationBindingLocked(String matchId) {
    final rows = _db.select(
      '''
      SELECT content_hash, rules_fingerprint, rules_explicit
      FROM watch_configuration_bindings
      WHERE match_id = ?
      ''',
      [matchId],
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return WatchConfigurationBinding(
      matchId: matchId,
      contentHash: row.columnAt(0) as String,
      rulesFingerprint: row.columnAt(1) as String,
      rulesExplicit: row.columnAt(2) == 1,
    );
  }

  /// Stored rules entries that a later file rewrite must still contain.
  ///
  /// Propose callbacks run inside the open configuration transaction and call
  /// this directly. It does not enter the store queue.
  List<WatchConfigurationBinding> explicitConfigurationBindings() {
    final rows = _db.select(
      '''
      SELECT match_id, content_hash, rules_fingerprint
      FROM watch_configuration_bindings
      WHERE rules_explicit = 1
      ''',
    );
    return [
      for (final row in rows)
        WatchConfigurationBinding(
          matchId: row.columnAt(0) as String,
          contentHash: row.columnAt(1) as String,
          rulesFingerprint: row.columnAt(2) as String,
          rulesExplicit: true,
        ),
    ];
  }

  void _ensureRulesExplicitColumn() {
    final columns = _db.select(
      'PRAGMA table_info(watch_configuration_bindings)',
    );
    final names = <String>[
      for (final row in columns) row.columnAt(1).toString(),
    ];
    if (names.contains('rules_explicit')) return;
    _db.execute(
      '''
      ALTER TABLE watch_configuration_bindings
      ADD COLUMN rules_explicit INTEGER NOT NULL DEFAULT 0
      ''',
    );
  }

  GenerationOneRootCommitResult _commitGenerationOneAuthorityRoot(
    GenerationOneAuthorityRoot root,
  ) {
    if (root.generation != 1) {
      return const GenerationOneRootCommitFailure(
        reason: 'generation-1 root requires generation=1',
      );
    }
    _db.execute('BEGIN IMMEDIATE');
    try {
      final existing = _readGenerationOneAuthorityRootLocked(root.matchId);
      if (existing != null) {
        if (existing == root) {
          _commitTransaction();
          return const GenerationOneRootCommitSuccess(
            diagnostics:
                'idempotent-no-op; generation-1 root already committed',
          );
        }
        _db.execute('ROLLBACK');
        return const GenerationOneRootCommitFailure(
          reason:
              'generation-1 root conflict: match already has a different root',
        );
      }

      final hasRecords = _matchHasCommittedRecordsLocked(root.matchId);
      if (hasRecords) {
        _db.execute('ROLLBACK');
        return const GenerationOneRootCommitFailure(
          reason:
              'generation-1 root cannot be established after match records exist',
        );
      }
      final reserved = _readWatchProvisionStageLocked(root.matchId);
      if (reserved != null) {
        _db.execute('ROLLBACK');
        return const GenerationOneRootCommitFailure(
          reason:
              'watch provision reserves this match; phone is not the writer',
        );
      }

      _db.execute(
        '''
        INSERT INTO generation_one_authority_roots (
          match_id, principal_id, device_id, generation
        ) VALUES (?, ?, ?, ?)
        ''',
        [root.matchId, root.principalId, root.deviceId, root.generation],
      );
      _commitTransaction();
      return const GenerationOneRootCommitSuccess(
        diagnostics: 'generation-1 authority root committed',
      );
    } catch (error) {
      _rollbackIfNeeded();
      return GenerationOneRootCommitFailure(
        reason: 'generation-1 root commit aborted: $error',
      );
    }
  }

  GenerationOneAuthorityRoot? _readGenerationOneAuthorityRoot(String matchId) {
    return _readGenerationOneAuthorityRootLocked(matchId);
  }

  GenerationOneAuthorityRoot? _readGenerationOneAuthorityRootLocked(
    String matchId,
  ) {
    final rows = _db.select(
      '''
      SELECT principal_id, device_id, generation
      FROM generation_one_authority_roots
      WHERE match_id = ?
      ''',
      [matchId],
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return GenerationOneAuthorityRoot(
      matchId: matchId,
      principalId: row.columnAt(0) as String,
      deviceId: row.columnAt(1) as String,
    );
  }

  WatchProvisionStageWrite _cancelPreparedWatchProvision({
    required String matchId,
    required String contentHash,
  }) {
    _db.execute('BEGIN IMMEDIATE');
    try {
      final stage = _readWatchProvisionStageLocked(matchId);
      if (stage == null) {
        _db.execute('ROLLBACK');
        return const WatchProvisionStageRefused('not-prepared');
      }
      if (stage.stage != 'CONFIG_PREPARED') {
        _db.execute('ROLLBACK');
        return const WatchProvisionStageRefused('authority-locked');
      }
      if (stage.contentHash != contentHash) {
        _db.execute('ROLLBACK');
        return const WatchProvisionStageRefused('hash');
      }
      if (_readGenerationOneAuthorityRootLocked(matchId) != null) {
        _db.execute('ROLLBACK');
        return const WatchProvisionStageRefused('root-present');
      }
      if (_matchHasCommittedRecordsLocked(matchId)) {
        _db.execute('ROLLBACK');
        return const WatchProvisionStageRefused(
          'existing phone-authoritative history',
        );
      }
      _db.execute(
        '''
        DELETE FROM watch_provision_stages
        WHERE match_id = ? AND content_hash = ? AND stage = 'CONFIG_PREPARED'
        ''',
        [matchId, contentHash],
      );
      if (_readWatchProvisionStageLocked(matchId) != null) {
        _db.execute('ROLLBACK');
        return const WatchProvisionStageRefused('cancel-incomplete');
      }
      _commitTransaction();
      return WatchProvisionStageCancelled(stage);
    } catch (error) {
      _rollbackIfNeeded();
      return WatchProvisionStageRefused('cancel aborted: $error');
    }
  }

  DurableCommitResult? _rejectReservedWatchProvision({
    required String matchId,
    required String failureRecordId,
  }) {
    final stage = _readWatchProvisionStageLocked(matchId);
    if (stage == null) return null;
    _db.execute('ROLLBACK');
    return DurableCommitFailure(
      recordId: failureRecordId,
      reason: 'watch provision reserves this match; phone is not the writer',
    );
  }

  bool _matchHasCommittedRecordsLocked(String matchId) {
    final rows = _db.select(
      'SELECT 1 FROM committed_match_records WHERE match_id = ? LIMIT 1',
      [matchId],
    );
    return rows.isNotEmpty;
  }

  DurableCommitResult? _captureIntentAdmissionBeforeInsert({
    required String matchId,
    required String originDeviceId,
    required AuthorityContext? authorityContext,
    required MatchRecordPayload payload,
    required String failureRecordId,
  }) {
    final intent = _authoritativeCaptureIntent(payload, authorityContext);
    if (intent == null) {
      return null;
    }

    final scope = authorityContext?.scope;
    if (scope is! MainRefereeScope) {
      _db.execute('ROLLBACK');
      return DurableCommitFailure(
        recordId: failureRecordId,
        reason:
            'capture-intent admission requires MAIN_REFEREE authority scope',
      );
    }

    final existing = _readCaptureIntentAdmissionLocked(
      matchId: matchId,
      authorityScopeWire: _mainRefereeScopeWire,
      captureIntentId: intent.captureIntentId,
    );
    if (existing == null) {
      final rejected = _rejectNewGoalAdmission(
        matchId: matchId,
        originDeviceId: originDeviceId,
        authorityContext: authorityContext,
        failureRecordId: failureRecordId,
      );
      if (rejected != null) {
        return rejected;
      }
      final bindingRejected = _rejectTeamOfficialYellowWithoutBinding(
        payload: payload,
        matchId: matchId,
        failureRecordId: failureRecordId,
      );
      if (bindingRejected != null) return bindingRejected;
      final substitutionRejected = _rejectSubstitutionWithoutTeamProof(
        payload: payload,
        matchId: matchId,
        failureRecordId: failureRecordId,
      );
      if (substitutionRejected != null) return substitutionRejected;
      return null;
    }

    if (_admissionMeaningMatches(existing, intent)) {
      _commitTransaction();
      return DurableCommitSuccess(
        committedRecordId: existing.committedRecordId,
        diagnostics: 'capture-intent-idempotent; already committed',
      );
    }

    _db.execute('ROLLBACK');
    return DurableCommitFailure(
      recordId: failureRecordId,
      reason: 'idempotency conflict: capture intent ${intent.captureIntentId} '
          'already bound to a different goal meaning',
    );
  }

  _AuthoritativeCaptureIntent? _authoritativeCaptureIntent(
    MatchRecordPayload payload,
    AuthorityContext? authorityContext,
  ) {
    final principalId = authorityContext?.principal?.principalId ?? '';
    final generation = authorityContext?.generation?.value ?? 0;
    if (payload is GoalPayload) {
      return _AuthoritativeCaptureIntent(
        captureIntentId: payload.captureIntentId,
        semanticTypeWire: V1SemanticTypeCode.goal.wireValue,
        authorityPrincipalId: principalId,
        authorityGeneration: generation,
        scoringTeamId: payload.scoringTeamId.value,
      );
    }
    if (payload is YellowCardPayload) {
      return _AuthoritativeCaptureIntent(
        captureIntentId: payload.captureIntentId,
        semanticTypeWire: V1SemanticTypeCode.yellowCard.wireValue,
        authorityPrincipalId: principalId,
        authorityGeneration: generation,
        participantId: payload.participantId.value,
        accountingScope: payload.accountingScope.wireValue,
        subjectKind: DisciplinarySubjectKind.participant.wireValue,
        subjectId: payload.participantId.value,
      );
    }
    if (payload is YellowCardPayloadV2) {
      final subject = payload.disciplinarySubject;
      return _AuthoritativeCaptureIntent(
        captureIntentId: payload.captureIntentId,
        semanticTypeWire: V1SemanticTypeCode.yellowCard.wireValue,
        authorityPrincipalId: principalId,
        authorityGeneration: generation,
        participantId:
            subject is ParticipantDisciplinarySubject ? subject.rawId : null,
        accountingScope: payload.accountingScope.wireValue,
        subjectKind: subject.kind.wireValue,
        subjectId: subject.rawId,
      );
    }
    if (payload is SendOffPayload) {
      final subject = payload.disciplinarySubject;
      return _AuthoritativeCaptureIntent(
        captureIntentId: payload.captureIntentId,
        semanticTypeWire: V1SemanticTypeCode.sendOff.wireValue,
        authorityPrincipalId: principalId,
        authorityGeneration: generation,
        participantId:
            subject is ParticipantDisciplinarySubject ? subject.rawId : null,
        accountingScope: payload.disciplinaryScope.wireValue,
        subjectKind: subject.kind.wireValue,
        subjectId: subject.rawId,
        pathway: payload.pathway.wireValue,
        firstCautionRecordId: payload.firstStandingCautionRecordId,
        secondCautionRecordId: payload.secondCautionRecordId,
      );
    }
    if (payload is SubstitutionPayload) {
      return _AuthoritativeCaptureIntent(
        captureIntentId: payload.captureIntentId,
        semanticTypeWire: V1SemanticTypeCode.substitution.wireValue,
        authorityPrincipalId: principalId,
        authorityGeneration: generation,
        outgoingParticipantId: payload.outgoingParticipantId.value,
        incomingParticipantId: payload.incomingParticipantId.value,
        substitutionTeamId: payload.teamId.value,
      );
    }
    if (payload is RefereeEnteredFieldPayload) {
      return _AuthoritativeCaptureIntent(
        captureIntentId: payload.captureIntentId,
        semanticTypeWire:
            V1SemanticTypeCode.refereeEnteredFieldForMatchStart.wireValue,
        authorityPrincipalId: principalId,
        authorityGeneration: generation,
      );
    }
    return null;
  }

  /// WAVE 1 admits a new Goal only under the generation-1 root.
  ///
  /// An already-bound capture intent is handled by the caller before this
  /// check, so a same-command retry still returns the existing outcome.
  DurableCommitResult? _rejectNewGoalAdmission({
    required String matchId,
    required String originDeviceId,
    required AuthorityContext? authorityContext,
    required String failureRecordId,
  }) {
    if (authorityContext?.generation?.value != 1) {
      _db.execute('ROLLBACK');
      return DurableCommitFailure(
        recordId: failureRecordId,
        reason: 'WAVE 1 Goal requires generation-1 capture authority',
      );
    }
    final root = _readGenerationOneAuthorityRoot(matchId);
    if (root == null) {
      _db.execute('ROLLBACK');
      return DurableCommitFailure(
        recordId: failureRecordId,
        reason: 'generation-1 authority root required before Goal admission',
      );
    }
    if (authorityContext?.principal?.principalId != root.principalId) {
      _db.execute('ROLLBACK');
      return DurableCommitFailure(
        recordId: failureRecordId,
        reason: 'Goal principal does not match generation-1 authority root',
      );
    }
    if (originDeviceId != root.deviceId) {
      _db.execute('ROLLBACK');
      return DurableCommitFailure(
        recordId: failureRecordId,
        reason: 'Goal origin device does not match generation-1 authority root',
      );
    }
    return null;
  }

  DurableCommitResult? _rejectSubstitutionWithoutTeamProof({
    required MatchRecordPayload payload,
    required String matchId,
    required String failureRecordId,
  }) {
    if (payload is! SubstitutionPayload) return null;
    final bindings = _readParticipantTeamBindings(matchId);
    final admission = evaluateSubstitutionAdmission(
      matchId: matchId,
      payload: payload,
      bindings: bindings,
    );
    if (admission is SubstitutionAdmitted) return null;
    _db.execute('ROLLBACK');
    return DurableCommitFailure(
      recordId: failureRecordId,
      reason: admission is SubstitutionRejected
          ? admission.reason
          : 'substitution rejected',
    );
  }

  List<MatchParticipantTeamBinding> _readParticipantTeamBindings(
      String matchId) {
    final rows = _db.select(
      '''
      SELECT participant_id, team_id FROM participant_team_bindings
      WHERE match_id = ?
      ''',
      [matchId],
    );
    return [
      for (final row in rows)
        MatchParticipantTeamBinding(
          matchId: matchId,
          participantId: MatchParticipantId(row.columnAt(0) as String),
          teamId: MatchTeamId(row.columnAt(1) as String),
        ),
    ];
  }

  void _insertCaptureIntentAdmissionLocked(MatchRecord record) {
    final intent = _authoritativeCaptureIntent(
      record.payload,
      record.authorityContext,
    );
    if (intent == null) {
      return;
    }
    final scope = record.authorityContext?.scope;
    if (scope is! MainRefereeScope) {
      throw StateError(
        'capture-intent admission requires MAIN_REFEREE authority scope',
      );
    }
    _db.execute(
      '''
      INSERT INTO capture_intent_admissions (
        match_id,
        authority_scope,
        capture_intent_id,
        committed_record_id,
        semantic_type_wire,
        authority_principal_id,
        authority_generation,
        scoring_team_id,
        participant_id,
        accounting_scope,
        subject_kind,
        subject_id,
        pathway,
        first_caution_record_id,
        second_caution_record_id,
        outgoing_participant_id,
        incoming_participant_id,
        substitution_team_id
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        record.matchId,
        _mainRefereeScopeWire,
        intent.captureIntentId,
        record.recordId,
        intent.semanticTypeWire,
        intent.authorityPrincipalId,
        intent.authorityGeneration,
        intent.scoringTeamId,
        intent.participantId,
        intent.accountingScope,
        intent.subjectKind,
        intent.subjectId,
        intent.pathway,
        intent.firstCautionRecordId,
        intent.secondCautionRecordId,
        intent.outgoingParticipantId,
        intent.incomingParticipantId,
        intent.substitutionTeamId,
      ],
    );
  }

  _StoredCaptureIntentAdmission? _readCaptureIntentAdmissionLocked({
    required String matchId,
    required String authorityScopeWire,
    required String captureIntentId,
  }) {
    final rows = _db.select(
      '''
      SELECT
        committed_record_id,
        semantic_type_wire,
        authority_principal_id,
        authority_generation,
        scoring_team_id,
        participant_id,
        accounting_scope,
        subject_kind,
        subject_id,
        pathway,
        first_caution_record_id,
        second_caution_record_id,
        outgoing_participant_id,
        incoming_participant_id,
        substitution_team_id
      FROM capture_intent_admissions
      WHERE match_id = ? AND authority_scope = ? AND capture_intent_id = ?
      ''',
      [matchId, authorityScopeWire, captureIntentId],
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return _StoredCaptureIntentAdmission(
      committedRecordId: row.columnAt(0) as String,
      semanticTypeWire: row.columnAt(1) as String,
      authorityPrincipalId: row.columnAt(2) as String,
      authorityGeneration: row.columnAt(3) as int,
      scoringTeamId: row.columnAt(4) as String?,
      participantId: row.columnAt(5) as String?,
      accountingScope: row.columnAt(6) as String?,
      subjectKind: row.columnAt(7) as String?,
      subjectId: row.columnAt(8) as String?,
      pathway: row.columnAt(9) as String?,
      firstCautionRecordId: row.columnAt(10) as String?,
      secondCautionRecordId: row.columnAt(11) as String?,
      outgoingParticipantId: row.columnAt(12) as String?,
      incomingParticipantId: row.columnAt(13) as String?,
      substitutionTeamId: row.columnAt(14) as String?,
    );
  }

  bool _admissionMeaningMatches(
    _StoredCaptureIntentAdmission stored,
    _AuthoritativeCaptureIntent requested,
  ) {
    final storedSubject = _normalizedAdmissionSubject(
      semanticTypeWire: stored.semanticTypeWire,
      participantId: stored.participantId,
      subjectKind: stored.subjectKind,
      subjectId: stored.subjectId,
    );
    final requestedSubject = _normalizedAdmissionSubject(
      semanticTypeWire: requested.semanticTypeWire,
      participantId: requested.participantId,
      subjectKind: requested.subjectKind,
      subjectId: requested.subjectId,
    );
    return stored.semanticTypeWire == requested.semanticTypeWire &&
        stored.authorityPrincipalId == requested.authorityPrincipalId &&
        stored.authorityGeneration == requested.authorityGeneration &&
        stored.scoringTeamId == requested.scoringTeamId &&
        stored.accountingScope == requested.accountingScope &&
        storedSubject.kind == requestedSubject.kind &&
        storedSubject.id == requestedSubject.id &&
        stored.pathway == requested.pathway &&
        stored.firstCautionRecordId == requested.firstCautionRecordId &&
        stored.secondCautionRecordId == requested.secondCautionRecordId &&
        stored.outgoingParticipantId == requested.outgoingParticipantId &&
        stored.incomingParticipantId == requested.incomingParticipantId &&
        stored.substitutionTeamId == requested.substitutionTeamId;
  }

  ({String? kind, String? id}) _normalizedAdmissionSubject({
    required String semanticTypeWire,
    required String? participantId,
    required String? subjectKind,
    required String? subjectId,
  }) {
    if (subjectKind != null || subjectId != null) {
      return (kind: subjectKind, id: subjectId);
    }
    if (semanticTypeWire == V1SemanticTypeCode.yellowCard.wireValue &&
        participantId != null) {
      return (
        kind: DisciplinarySubjectKind.participant.wireValue,
        id: participantId,
      );
    }
    return (kind: null, id: null);
  }

  DurableCommitResult? _rejectTeamOfficialYellowWithoutBinding({
    required MatchRecordPayload payload,
    required String matchId,
    required String failureRecordId,
  }) {
    final DisciplinarySubjectRef? subject = switch (payload) {
      YellowCardPayloadV2() => payload.disciplinarySubject,
      SendOffPayload() => payload.disciplinarySubject,
      _ => null,
    };
    if (subject is! TeamOfficialDisciplinarySubject) return null;
    final rows = _db.select(
      '''
      SELECT team_id FROM team_official_team_bindings
      WHERE match_id = ? AND team_official_id = ?
      ''',
      [matchId, subject.teamOfficialId.value],
    );
    if (rows.length != 1) {
      _db.execute('ROLLBACK');
      return DurableCommitFailure(
        recordId: failureRecordId,
        reason: rows.isEmpty
            ? 'team-official team binding required'
            : 'team-official team binding is ambiguous',
      );
    }
    return null;
  }

  MatchRecord? _readById(String recordId) {
    final rows = _db.select(
      'SELECT record_json FROM committed_match_records WHERE record_id = ?',
      [recordId],
    );
    if (rows.isEmpty) return null;
    return decodeMatchRecordFromStorage(rows.first.columnAt(0) as String);
  }

  MatchRecord? _readByOriginSlot({
    required String matchId,
    required String originDeviceId,
    required int originSequence,
  }) {
    final rows = _db.select(
      '''
      SELECT record_json FROM committed_match_records
      WHERE match_id = ? AND origin_device_id = ? AND origin_sequence = ?
      ''',
      [matchId, originDeviceId, originSequence],
    );
    if (rows.isEmpty) return null;
    return decodeMatchRecordFromStorage(rows.first.columnAt(0) as String);
  }

  int _pragmaInt(String name) {
    final value = _db.select('PRAGMA $name').first.columnAt(0);
    if (value is int) return value;
    if (value is num) return value.toInt();
    throw StateError('Unexpected pragma $name value: $value');
  }

  String _pragmaText(String name) {
    return _db.select('PRAGMA $name').first.columnAt(0).toString();
  }

  /// Runs [action] after every earlier action, in the zone that submitted it.
  ///
  /// The queue is a list of closures, not a future chain. A future created
  /// when the store opened, or completed in a test zone that has stopped
  /// pumping, must not be what wakes the next caller.
  Future<T> _serialized<T>(Future<T> Function() action) {
    final caller = Zone.current;
    final result = Completer<T>();
    _pending.add(() {
      caller.scheduleMicrotask(() {
        caller.run(() async {
          try {
            result.complete(await action());
          } catch (error, stackTrace) {
            result.completeError(error, stackTrace);
          } finally {
            _busy = false;
            _drain();
          }
        });
      });
    });
    _drain();
    return result.future;
  }

  void _drain() {
    if (_busy || _pending.isEmpty) return;
    _busy = true;
    _pending.removeAt(0)();
  }

  Future<void> close() {
    return _serialized(() async {
      _db.close();
    });
  }

  /// Rows in [capture_intent_admissions] for tests and recovery checks.
  int captureIntentAdmissionCount({String? matchId}) {
    if (matchId == null) {
      final rows = _db.select('SELECT COUNT(*) FROM capture_intent_admissions');
      return rows.first.columnAt(0) as int;
    }
    final rows = _db.select(
      'SELECT COUNT(*) FROM capture_intent_admissions WHERE match_id = ?',
      [matchId],
    );
    return rows.first.columnAt(0) as int;
  }
}

final class _StoredCaptureIntentAdmission {
  const _StoredCaptureIntentAdmission({
    required this.committedRecordId,
    required this.semanticTypeWire,
    required this.authorityPrincipalId,
    required this.authorityGeneration,
    required this.scoringTeamId,
    required this.participantId,
    required this.accountingScope,
    required this.subjectKind,
    required this.subjectId,
    required this.pathway,
    required this.firstCautionRecordId,
    required this.secondCautionRecordId,
    required this.outgoingParticipantId,
    required this.incomingParticipantId,
    required this.substitutionTeamId,
  });

  final String committedRecordId;
  final String semanticTypeWire;
  final String authorityPrincipalId;
  final int authorityGeneration;
  final String? scoringTeamId;
  final String? participantId;
  final String? accountingScope;
  final String? subjectKind;
  final String? subjectId;
  final String? pathway;
  final String? firstCautionRecordId;
  final String? secondCautionRecordId;
  final String? outgoingParticipantId;
  final String? incomingParticipantId;
  final String? substitutionTeamId;
}

final class _AuthoritativeCaptureIntent {
  const _AuthoritativeCaptureIntent({
    required this.captureIntentId,
    required this.semanticTypeWire,
    required this.authorityPrincipalId,
    required this.authorityGeneration,
    this.scoringTeamId,
    this.participantId,
    this.accountingScope,
    this.subjectKind,
    this.subjectId,
    this.pathway,
    this.firstCautionRecordId,
    this.secondCautionRecordId,
    this.outgoingParticipantId,
    this.incomingParticipantId,
    this.substitutionTeamId,
  });

  final String captureIntentId;
  final String semanticTypeWire;
  final String authorityPrincipalId;
  final int authorityGeneration;
  final String? scoringTeamId;
  final String? participantId;
  final String? accountingScope;
  final String? subjectKind;
  final String? subjectId;
  final String? pathway;
  final String? firstCautionRecordId;
  final String? secondCautionRecordId;
  final String? outgoingParticipantId;
  final String? incomingParticipantId;
  final String? substitutionTeamId;
}

sealed class TeamBindingCommitResult {
  const TeamBindingCommitResult();
}

final class TeamBindingCommitSuccess extends TeamBindingCommitResult {
  const TeamBindingCommitSuccess({required this.idempotent});

  final bool idempotent;
}

final class TeamBindingCommitConflict extends TeamBindingCommitResult {
  const TeamBindingCommitConflict(this.reason);

  final String reason;
}
