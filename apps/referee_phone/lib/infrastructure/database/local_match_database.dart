import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:forref_match_core/forref_match_core.dart' as core;
import 'package:match_core/match_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/match_memory/configuration_frozen.dart';
import 'package:referee_phone/infrastructure/match_preparation/match_preparation.dart';
import 'package:referee_phone/match/new_match.dart';
import 'package:referee_phone/officiate/verified_assignment_store.dart';

part 'local_match_database.g.dart';
part 'match_document_storage.dart';

/// Read-only input to a list. Editors and transfers re-read their own evidence.
final class MatchListEntry {
  MatchListEntry._(this.match, this._document, this._origin, this._payload,
      this._canPrepare);

  final Match match;
  final Map<String, dynamic> _document;
  final StoredDocumentOrigin? _origin;
  final StoredIssuedDocument? _payload;
  final bool _canPrepare;

  MatchPreparation? get preparation => _decodePreparation(_document);
  bool get hasDocumentScope => _origin != null || _payload != null;
  late final issuance = _readSeal(match.matchId, _origin, _payload);
  CompetitionRulesEvidence? get rules => _rulesEvidence(_origin, _payload);
  bool get canEdit =>
      _canPrepare &&
      LocalMatchDatabase._editableOrigin(match, _origin) &&
      _payload == null;
}

MatchPreparation? _decodePreparation(Map<String, dynamic> document) {
  final raw = document['mobilePreparation'];
  return raw == null
      ? null
      : MatchPreparation.fromJson(raw as Map<String, dynamic>);
}

/// Configuration shown by an editor, read with one database snapshot.
final class MatchPreparationSnapshot {
  const MatchPreparationSnapshot._(
    this.match,
    this.preparation,
    this.rules,
    this._document,
    this._origin,
  );

  final Match match;
  final MatchPreparation? preparation;
  final CompetitionRulesEvidence? rules;
  final String _document;
  final StoredDocumentOrigin? _origin;
}

/// Zone value for one database's current permission. The value is that
/// database's configuration token or its schema token, never a shared depth.
final Object _fmobilePermitKey = Object();

/// Refuses every Drift mutation channel unless the calling zone holds this
/// database's configuration token. Schema SQL is a separate token used only
/// while opening the database. Reads through the typed query API stay open.
/// The SQL text is not inspected.
final class _FMobileSportingWriteGuard extends QueryInterceptor {
  _FMobileSportingWriteGuard(this._configurationWrite, this._schemaWrite);

  final Object _configurationWrite;
  final Object _schemaWrite;

  bool get _configuration =>
      identical(Zone.current[_fmobilePermitKey], _configurationWrite);

  bool get _schema => identical(Zone.current[_fmobilePermitKey], _schemaWrite);

  void _requireConfiguration() {
    if (_configuration) return;
    throw ConfigurationFrozen('sporting-authoring-refused');
  }

  void _requireSchemaOrConfiguration() {
    if (_schema || _configuration) return;
    throw ConfigurationFrozen('sporting-authoring-refused');
  }

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    _requireConfiguration();
    return super.runInsert(executor, statement, args);
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    _requireConfiguration();
    return super.runUpdate(executor, statement, args);
  }

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    _requireConfiguration();
    return super.runDelete(executor, statement, args);
  }

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    _requireSchemaOrConfiguration();
    return super.runCustom(executor, statement, args);
  }

  @override
  Future<void> runBatched(
    QueryExecutor executor,
    BatchedStatements statements,
  ) {
    _requireConfiguration();
    return super.runBatched(executor, statements);
  }
}

/// Custom SQL is not a granted read or write channel.
final class _RefusedCustomQuery extends Selectable<QueryRow> {
  @override
  Future<List<QueryRow>> get() {
    return Future<List<QueryRow>>.error(
      ConfigurationFrozen('sporting-authoring-refused'),
    );
  }

  @override
  Stream<List<QueryRow>> watch() {
    return Stream<List<QueryRow>>.error(
      ConfigurationFrozen('sporting-authoring-refused'),
    );
  }
}

@DataClassName('StoredMatch')
class Matches extends Table {
  TextColumn get matchId => text()();
  TextColumn get status => text()();
  TextColumn get date => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  IntColumn get scoreHome => integer()();
  IntColumn get scoreAway => integer()();
  TextColumn get homeName => text().nullable()();
  TextColumn get awayName => text().nullable()();
  TextColumn get syncState => text()();
  TextColumn get documentJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {matchId};
}

@DataClassName('StoredEvent')
class MatchEvents extends Table {
  TextColumn get eventId => text()();
  TextColumn get matchId => text().references(
        Matches,
        #matchId,
        onDelete: KeyAction.cascade,
      )();
  IntColumn get sortOrder => integer()();
  TextColumn get eventJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {eventId};
}

@DataClassName('StoredHistory')
class MatchHistory extends Table {
  TextColumn get historyId => text()();
  TextColumn get matchId => text().references(
        Matches,
        #matchId,
        onDelete: KeyAction.cascade,
      )();
  TextColumn get eventId => text().nullable()();
  IntColumn get sortOrder => integer()();
  TextColumn get historyJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {historyId};
}

/// Drift + SQLite. One transaction writes match + events + history.
@DriftDatabase(tables: [
  Matches,
  MatchEvents,
  MatchHistory,
  MatchDocumentOrigins,
  IssuedMatchDocuments,
])
class LocalMatchDatabase extends _$LocalMatchDatabase {
  LocalMatchDatabase([QueryExecutor? executor])
      : this._(executor ?? _openConnection(), Object(), Object());

  LocalMatchDatabase._(
    QueryExecutor executor,
    this._configurationWrite,
    this._schemaWrite,
  ) : super(
          executor.interceptWith(
            _FMobileSportingWriteGuard(_configurationWrite, _schemaWrite),
          ),
        );

  factory LocalMatchDatabase.memory() =>
      LocalMatchDatabase(NativeDatabase.memory());

  final Object _configurationWrite;
  final Object _schemaWrite;

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'ref_app_matches',
      native: const DriftNativeOptions(
        databaseDirectory: getApplicationSupportDirectory,
      ),
    );
  }

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => _runSchema(() => m.createAll()),
        onUpgrade: (m, from, to) => _runSchema(() => transaction(() async {
              if (from < 2) {
                await m.createTable(matchDocumentOrigins);
                await m.createTable(issuedMatchDocuments);
              }
            })),
        beforeOpen: (details) => _runSchema(
          () => customStatement('PRAGMA foreign_keys = ON'),
        ),
      );

  Future<T> _runSchema<T>(Future<T> Function() body) {
    return runZoned(body, zoneValues: {_fmobilePermitKey: _schemaWrite});
  }

  Future<T> _runConfiguration<T>(Future<T> Function() body) {
    return runZoned(
      body,
      zoneValues: {_fmobilePermitKey: _configurationWrite},
    );
  }

  final MatchJson codec = const MatchJson();
  Future<void> Function(Match match, Future<void> Function() persist)?
      _configurationCommit;
  Future<void> Function(
    Match,
    core.CompetitionRulesContext,
    Future<void> Function(),
  )? _preparationCommit;
  MatchDocumentIssuanceGate? _documentIssuance;

  /// Runs at the start of an authorized match write. Tests use it as a barrier.
  Future<void> Function(Match match)? beforeMatchWriteForTest;

  /// Runs after the sporting check, while this write's zone is current.
  ///
  /// A caller outside that zone still has no write permission.
  Future<void> Function()? duringAuthorizedWriteForTest;

  /// Both seal writes have been read back, but the transaction has not committed.
  Future<void> Function()? beforeDocumentSealCommitForTest;

  /// Installs the only authorization gate for [upsertMatch].
  ///
  /// The gate receives a one-shot [persist] that writes this call's match and
  /// no other. A second bind is refused. An unbound database refuses writes.
  void bindConfigurationCommit(
    Future<void> Function(Match match, Future<void> Function() persist)
        commit, {
    Future<void> Function(
      Match,
      core.CompetitionRulesContext,
      Future<void> Function(),
    )? preparation,
  }) {
    if (_configurationCommit != null) {
      throw StateError('configuration boundary already bound');
    }
    _configurationCommit = commit;
    _preparationCommit = preparation;
  }

  Future<void> savePreparation(
    Match match,
    MatchPreparation preparation,
    core.CompetitionRulesContext rules, {
    required MatchPreparationSnapshot expected,
  }) async {
    final commit = _preparationCommit;
    if (commit == null) throw ConfigurationFrozen('boundary-unavailable');
    if (!preparation.accepts(match)) {
      throw ConfigurationFrozen('preparation-invalid');
    }
    var open = true;
    try {
      await commit(match, rules, () async {
        if (!open) throw ConfigurationFrozen('authorization-expired');
        open = false;
        await _writeMatch(match,
            preparation: preparation, rules: rules, expected: expected);
      });
    } finally {
      open = false;
    }
  }

  Future<MatchPreparationSnapshot?> readPreparationSnapshot(String matchId) =>
      transaction(() async {
        final row = await (select(matches)
              ..where((t) => t.matchId.equals(matchId)))
            .getSingleOrNull();
        if (row == null) return null;
        final origin = await _documentOrigin(matchId);
        return MatchPreparationSnapshot._(
          await _assemble(row),
          _preparationFromRow(row),
          await readDocumentRules(matchId),
          row.documentJson,
          origin,
        );
      });

  Future<MatchPreparation?> readPreparation(String matchId) async {
    final row = await (select(
      matches,
    )..where((t) => t.matchId.equals(matchId)))
        .getSingleOrNull();
    return row == null ? null : _preparationFromRow(row);
  }

  MatchPreparation? _preparationFromRow(StoredMatch row) {
    final document = jsonDecode(row.documentJson) as Map<String, dynamic>;
    return _decodePreparation(document);
  }

  Future<bool> canEditPreparation(Match match) async {
    final origin = await _documentOrigin(match.matchId);
    return _preparationCommit != null &&
        _editableOrigin(match, origin) &&
        await _issuedPayload(match.matchId) == null;
  }

  static bool _editableOrigin(Match match, StoredDocumentOrigin? origin) =>
      _preparedSportingBaseline(match) &&
      origin != null &&
      _hasEmptyOrigin(origin) &&
      _documentRules(origin) != null &&
      origin.issuanceBinding == null;

  /// Persist the whole aggregate. No network.
  ///
  /// The bound gate decides whether this match may change. [persist] is the
  /// private write for this call only. It expires when the gate finishes, when
  /// it is used, and when it fails.
  Future<void> upsertMatch(Match match) async {
    final commit = _configurationCommit;
    if (commit == null) {
      throw ConfigurationFrozen('boundary-unavailable');
    }
    var open = true;
    Future<void> persist() async {
      if (!open) {
        throw ConfigurationFrozen('authorization-expired');
      }
      open = false;
      await _writeMatch(match);
    }

    try {
      await commit(match, persist);
    } finally {
      open = false;
    }
  }

  Future<void> _writeMatch(
    Match match, {
    MatchPreparation? preparation,
    core.CompetitionRulesContext? rules,
    MatchPreparationSnapshot? expected,
  }) async {
    final hook = beforeMatchWriteForTest;
    if (hook != null) await hook(match);
    return _runConfiguration(() {
      return transaction(() async {
        final row = await (select(
          matches,
        )..where((t) => t.matchId.equals(match.matchId)))
            .getSingleOrNull();
        final existing = row == null ? null : await _assemble(row);
        final origin = await _documentOrigin(match.matchId);
        if (expected != null &&
            (expected.match.matchId != match.matchId ||
                expected._document != row?.documentJson ||
                expected._origin != origin)) {
          throw ConfigurationFrozen('preparation-stale');
        }
        if (preparation != null &&
            (existing == null ||
                !_preparedSportingBaseline(existing) ||
                origin == null ||
                _documentRules(origin) == null)) {
          throw ConfigurationFrozen('document-origin');
        }
        if (origin != null || await _issuedPayload(match.matchId) != null) {
          if (existing == null) throw ConfigurationFrozen('document-origin');
          await _requireEditableDocument(match.matchId, origin);
        }
        if (!_legacySportingWriteAllowed(existing, match)) {
          throw ConfigurationFrozen('sporting-authoring-refused');
        }
        final during = duringAuthorizedWriteForTest;
        if (during != null) await during();
        if (rules != null &&
            !await updateDocumentRules(
              match.matchId,
              rules,
              ensureOnly: false,
            )) {
          throw ConfigurationFrozen('document-rules');
        }
        final mobile =
            preparation ?? (row == null ? null : _preparationFromRow(row));
        await into(matches).insertOnConflictUpdate(
          MatchesCompanion(
            matchId: Value(match.matchId),
            status: Value(match.status.jsonValue),
            date: Value(match.date),
            createdAt: Value(match.createdAt.toUtc()),
            updatedAt: Value(match.updatedAt.toUtc()),
            scoreHome: Value(match.score.home),
            scoreAway: Value(match.score.away),
            homeName: Value(match.teams.home.name),
            awayName: Value(match.teams.away.name),
            syncState: Value(match.sync.syncState.jsonValue),
            documentJson: Value(
              jsonEncode({
                ...codec.documentToJson(match),
                if (mobile != null) 'mobilePreparation': mobile.toJson(),
              }),
            ),
          ),
        );

        await (delete(matchEvents)
              ..where((row) => row.matchId.equals(match.matchId)))
            .go();
        await (delete(matchHistory)
              ..where((row) => row.matchId.equals(match.matchId)))
            .go();

        for (var i = 0; i < match.events.length; i++) {
          final event = match.events[i];
          await into(matchEvents).insert(
            MatchEventsCompanion.insert(
              eventId: event.eventId,
              matchId: match.matchId,
              sortOrder: i,
              eventJson: jsonEncode(codec.eventToJson(event)),
            ),
          );
        }

        for (var i = 0; i < match.history.length; i++) {
          final entry = match.history[i];
          await into(matchHistory).insert(
            MatchHistoryCompanion.insert(
              historyId: entry.historyId,
              matchId: match.matchId,
              eventId: Value(entry.eventId),
              sortOrder: i,
              historyJson: jsonEncode(codec.historyToJson(entry)),
            ),
          );
        }
      });
    });
  }

  /// New referee-created matches use the document route. Legacy pairing and
  /// enrollment fixtures still use their original write path.
  Future<Match> createMatchDraft(DateTime now) {
    final match = newLocalMatch(now);
    return _runConfiguration(() => transaction(() async {
          if (!isMatchDocumentUuid(match.matchId) ||
              await getMatch(match.matchId) != null ||
              await hasMatchDocumentScope(match.matchId)) {
            throw ConfigurationFrozen('document-match-id');
          }
          // Both writes join this Drift transaction; neither uses a separate
          // rules file or the Match Memory database.
          await _writeMatch(match);
          const rules = MatchCompetitionRulesStore.unresolvedDefault;
          await into(matchDocumentOrigins).insert(
            MatchDocumentOriginsCompanion.insert(
              matchId: match.matchId,
              originSequence: 0,
              sportingRecordCount: 0,
              rulesetId: rules.rulesetId,
              additionalPlayingPhase: rules.additionalPlayingPhase.wireValue,
              penaltyShootOutAfterMatchEnd: rules.penaltyShootOutAfterMatchEnd,
            ),
          );
          final origin = await _documentOrigin(match.matchId);
          if (origin == null ||
              !_hasEmptyOrigin(origin) ||
              _documentRules(origin) != rules) {
            throw ConfigurationFrozen('document-origin-readback');
          }
          return match;
        }));
  }

  @override
  Selectable<QueryRow> customSelect(
    String query, {
    List<Variable> variables = const [],
    Set<ResultSetImplementation> readsFrom = const {},
  }) {
    return _RefusedCustomQuery();
  }

  @override
  Future<List<QueryRow>> customWriteReturning(
    String query, {
    List<Variable> variables = const [],
    Set<ResultSetImplementation>? updates,
    UpdateKind? updateKind,
  }) {
    return Future<List<QueryRow>>.error(
      ConfigurationFrozen('sporting-authoring-refused'),
    );
  }

  bool _legacySportingWriteAllowed(Match? existing, Match match) {
    if (existing == null) return _preparedSportingBaseline(match);
    if (_sportingKey(existing) == _sportingKey(match)) return true;
    return _preparedSportingBaseline(existing) &&
        _preparedSportingBaseline(match);
  }

  static bool _preparedSportingBaseline(Match match) {
    if (match.status != MatchStatus.setup &&
        match.status != MatchStatus.ready) {
      return false;
    }
    if (match.score.home != 0 || match.score.away != 0) return false;
    if (match.events.isNotEmpty || match.history.isNotEmpty) return false;
    final state = match.currentState;
    if (state.clockRunning ||
        state.elapsedSeconds != 0 ||
        state.addedTimeSeconds != 0 ||
        state.runningSince != null) {
      return false;
    }
    for (final period in match.periods) {
      if (period.status != PeriodStatus.pending ||
          period.startedAt != null ||
          period.endedAt != null ||
          period.addedTimeSeconds != 0) {
        return false;
      }
    }
    return true;
  }

  String _sportingKey(Match match) {
    final state = match.currentState;
    return jsonEncode({
      'status': match.status.jsonValue,
      'score': [match.score.home, match.score.away],
      'period': state.periodId.jsonValue,
      'running': state.clockRunning,
      'elapsed': state.elapsedSeconds,
      'added': state.addedTimeSeconds,
      'since': state.runningSince?.toUtc().toIso8601String(),
      'periods': [
        for (final period in match.periods)
          {
            'id': period.id.jsonValue,
            'status': period.status.jsonValue,
            'started': period.startedAt?.toUtc().toIso8601String(),
            'ended': period.endedAt?.toUtc().toIso8601String(),
            'added': period.addedTimeSeconds,
          },
      ],
      'events': [for (final event in match.events) codec.eventToJson(event)],
      'history': [
        for (final entry in match.history) codec.historyToJson(entry)
      ],
    });
  }

  Future<Match?> getMatch(String matchId) async {
    final row = await (select(matches)..where((t) => t.matchId.equals(matchId)))
        .getSingleOrNull();
    if (row == null) return null;
    return _assemble(row);
  }

  Future<List<Match>> listNewestFirst() async =>
      [for (final entry in await _list(includeDocuments: false)) entry.match];

  Future<List<MatchListEntry>> listForReview() => _list(includeDocuments: true);

  Future<MatchListEntry?> readForReview(String matchId) =>
      transaction(() async {
        final row = await (select(matches)
              ..where((t) => t.matchId.equals(matchId)))
            .getSingleOrNull();
        if (row == null) return null;
        final document = jsonDecode(row.documentJson) as Map<String, dynamic>;
        return MatchListEntry._(
          await _assemble(row, document),
          document,
          await _documentOrigin(matchId),
          await _issuedPayload(matchId),
          _preparationCommit != null,
        );
      });

  // One SQLite snapshot. Separate ordered queries avoid multiplying events by
  // history entries, and keep the query count independent of the list length.
  Future<List<MatchListEntry>> _list({required bool includeDocuments}) =>
      transaction(() async {
        final rows = await (select(matches)
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
            .get();
        if (rows.isEmpty) return <MatchListEntry>[];
        final events = <String, List<StoredEvent>>{};
        for (final event in await (select(matchEvents)
              ..orderBy([
                (t) => OrderingTerm.asc(t.matchId),
                (t) => OrderingTerm.asc(t.sortOrder)
              ]))
            .get()) {
          (events[event.matchId] ??= []).add(event);
        }
        final history = <String, List<StoredHistory>>{};
        for (final item in await (select(matchHistory)
              ..orderBy([
                (t) => OrderingTerm.asc(t.matchId),
                (t) => OrderingTerm.asc(t.sortOrder)
              ]))
            .get()) {
          (history[item.matchId] ??= []).add(item);
        }
        final origins = {
          if (includeDocuments)
            for (final row in await select(matchDocumentOrigins).get())
              row.matchId: row
        };
        final issued = {
          if (includeDocuments)
            for (final row in await select(issuedMatchDocuments).get())
              row.matchId: row
        };
        return rows.map((row) {
          final id = row.matchId;
          final document = jsonDecode(row.documentJson) as Map<String, dynamic>;
          return MatchListEntry._(
              _combine(
                  document, events[id] ?? const [], history[id] ?? const []),
              document,
              origins[id],
              issued[id],
              _preparationCommit != null);
        }).toList();
      });

  Future<Match> _assemble(StoredMatch row,
      [Map<String, dynamic>? document]) async {
    final eventRows = await (select(matchEvents)
          ..where((t) => t.matchId.equals(row.matchId))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
    final historyRows = await (select(matchHistory)
          ..where((t) => t.matchId.equals(row.matchId))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();

    return _combine(document ?? jsonDecode(row.documentJson) as Map, eventRows,
        historyRows);
  }

  Match _combine(Map document, List<StoredEvent> eventRows,
      List<StoredHistory> historyRows) {
    return codec.fromJson(document).copyWith(
      events: [
        for (final eventRow in eventRows)
          codec.eventFromJson(jsonDecode(eventRow.eventJson) as Map),
      ],
      history: [
        for (final historyRow in historyRows)
          codec.historyFromJson(jsonDecode(historyRow.historyJson) as Map),
      ],
    );
  }
}
