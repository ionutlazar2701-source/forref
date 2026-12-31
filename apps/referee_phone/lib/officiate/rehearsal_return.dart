import 'dart:convert';
import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart' as core;
import 'package:sqlite3/sqlite3.dart';

import '../infrastructure/database/local_match_database.dart';
import 'minimal_watch_association.dart';
import 'watch_match_report.dart';

typedef _Seal = ({String matchId, String documentHash, String head, int count});
typedef _Issuance = ({
  core.MatchDocumentV1 document,
  String issuerInstallationId,
});

const _ids = {
  'requestId',
  'associationId',
  'phoneInstallationId',
  'watchInstallationId',
  'matchId',
};
const _keys = {
  ..._ids,
  'protocolVersion',
  'operation',
  'documentHash',
  'head',
  'count',
  'offset',
  'steps',
};
final _hash = RegExp(r'^[a-f0-9]{64}$');
final _ascii = RegExp(r'^[\x20-\x7f]+$');
final _nonAscii = RegExp(r'[^\x00-\x7f]');
final _reasonCode = RegExp(r'^[A-Z_]{1,64}$');
const _maxSteps = 256;
const _maxStepBytes = 2304;
const _maxBatch = 6000;

/// One ephemeral upload at a time; the only persisted data is a complete,
/// independently scoped rehearsal replica. Nothing here writes Match Records
/// or changes the legacy match, its official result, clock, or assignment.
final class RehearsalReturn {
  RehearsalReturn({
    required this.root,
    required this.database,
    required this.pairing,
  });

  final Directory root;
  final LocalMatchDatabase database;
  final ActiveWatchAssociation pairing;
  final _clock = Stopwatch()..start();
  _Upload? _stage;
  final _physical = PhysicalUpload();
  int _admitted = 0;

  String get _file => '${root.path}/forref_rehearsal_replica_v1.sqlite';

  Future<Map<String, Object?>> handle(
    Map<String, Object?>? body,
    Future<Map<String, Object?>> Function(
      Future<Map<String, Object?>> Function(),
    ) serialize,
    void Function() onReceived,
  ) async {
    final hasActivity = body?.containsKey('activity') == true;
    if (body == null ||
        body.length != _keys.length + (hasActivity ? 2 : 0) ||
        !_keys.every(body.containsKey) ||
        body['protocolVersion'] != 1 ||
        body['operation'] != 'rehearsal.return' ||
        !_ids.every((key) {
          final value = body[key];
          return value is String && isMatchDocumentUuid(value);
        })) {
      return _refused('message');
    }
    final hash = body['documentHash'];
    final head = body['head'];
    final count = body['count'];
    final offset = body['offset'];
    final raw = body['steps'];
    if (hash is! String ||
        !_hash.hasMatch(hash) ||
        head is! String ||
        !_hash.hasMatch(head) ||
        count is! int ||
        count < 2 ||
        count > _maxSteps ||
        offset is! int ||
        offset < 0 ||
        raw is! List ||
        offset + raw.length > count ||
        (raw.isEmpty && offset != 0) ||
        !raw.every(_isStep) ||
        jsonEncode(raw).length > _maxBatch) {
      return _refused('message');
    }
    final activity = body['activity'];
    if (hasActivity &&
        (offset != 0 ||
            raw.isNotEmpty ||
            activity is! String ||
            activity.length > 13000 ||
            !_ascii.hasMatch(activity) ||
            body['activityHash'] != core.sha256Hex(activity))) {
      return _refused('activity');
    }
    final steps = raw.cast<String>();
    final peer = VerifiedWatchAssociation(
      associationId: body['associationId'] as String,
      phoneInstallationId: body['phoneInstallationId'] as String,
      watchInstallationId: body['watchInstallationId'] as String,
    );
    if (peer.phoneInstallationId == peer.watchInstallationId ||
        pairing.readVerifiedAssociation() != peer) {
      return _refused('association');
    }
    final seal = (
      matchId: body['matchId'] as String,
      documentHash: hash,
      head: head,
      count: count,
    );
    if (_admitted >= 4) return _refused('busy');
    _admitted++;
    try {
      return await serialize(() async {
        if (pairing.readVerifiedAssociation() != peer) {
          return _refused('association');
        }
        final issuance = await database.readIssuedMatchDocumentBinding(
          seal.matchId,
        );
        if (issuance == null ||
            issuance.document.documentHash != seal.documentHash ||
            issuance.issuerInstallationId != peer.phoneInstallationId ||
            issuance.document.genesis.writerInstallationId !=
                peer.watchInstallationId) {
          return _refused('issuance');
        }
        if (pairing.readVerifiedAssociation() != peer) {
          return _refused('association');
        }
        Map<String, Object?> reply(String state, int next) => {
              'ok': true,
              'disposition': state,
              for (final key in _ids) key: body[key],
              'head': head,
              'documentHash': hash,
              'count': count,
              'next': next,
              if (hasActivity) 'activityHash': body['activityHash'],
            };
        final committed = _read(seal.matchId, issuance);
        if (committed != null) {
          final (storedSeal, storedSteps) = committed;
          if (storedSeal != seal || !_matches(storedSteps, offset, steps)) {
            return _refused('replica-conflict');
          }
          if (hasActivity) {
            final report = WatchMatchReport.fromVerifiedSteps(
                issuance.document, storedSteps);
            String? assembled;
            try {
              assembled = _physical.accept((peer, seal), activity as String);
            } on FormatException {
              return _refused('activity');
            }
            if (assembled == null) return reply('staged', 0);
            if (WatchActivity.parse(assembled, report.periods) == null) {
              return _refused('activity');
            }
            if (_storeActivity(seal, assembled)) onReceived();
          }
          return reply('received', count);
        }
        if (steps.isEmpty) return _refused('replica-missing');
        var stage = _stage;
        if (stage == null ||
            stage.seal != seal ||
            stage.peer != peer ||
            _clock.elapsed >= stage.expires) {
          if (offset != 0) return _refused('restart-transfer');
          stage = _stage = _Upload(seal, peer);
        }
        final end = offset + steps.length;
        if (offset > stage.steps.length ||
            (offset < stage.steps.length &&
                !_matches(stage.steps, offset, steps))) {
          return _refused('batch-conflict');
        }
        if (offset == stage.steps.length) stage.steps.addAll(steps);
        stage.expires = _clock.elapsed + const Duration(minutes: 2);
        if (stage.steps.length < count) return reply('staged', end);
        _stage = null;
        if (!_verify(seal, issuance, stage.steps)) return _refused('chain');
        _insert(seal, issuance, stage.steps);
        onReceived();
        return reply('received', count);
      });
    } on Object {
      return _refused('storage');
    } finally {
      _admitted--;
    }
  }

  /// Read-back after reopening checks the original issuance and digest, not
  /// merely the presence of a row. No association is needed to view a receipt.
  Future<bool> hasReceived(String matchId) async {
    try {
      if (!File(_file).existsSync()) return false;
      final issuance = await database.readIssuedMatchDocumentBinding(matchId);
      return issuance != null && _read(matchId, issuance) != null;
    } on Object {
      return false;
    }
  }

  /// Reuse the issuance already checked for this list row or detail view.
  WatchMatchReport? report(MatchListEntry entry, {bool physical = true}) {
    final issuance = entry.issuance;
    if (issuance == null || !File(_file).existsSync()) return null;
    final db = sqlite3.open(_file, mode: OpenMode.readOnly);
    try {
      final result = _readRow(db, entry.match.matchId, issuance);
      if (result == null) return null;
      final (seal, steps) = result;
      final report =
          WatchMatchReport.fromVerifiedSteps(issuance.document, steps);
      if (!physical) return report;
      try {
        final data = _activity(db, seal);
        if (data == null) return report;
        final activity = WatchActivity.parse(data, report.periods);
        return report.withActivity(activity);
      } on Object {
        // A damaged sensor attachment must not obscure the verified journal.
        return report.withActivity(null);
      }
    } finally {
      db.close();
    }
  }

  String? _activity(Database db, _Seal seal) {
    if (db
        .select(
            "SELECT 1 FROM sqlite_schema WHERE name='watch_activity' AND type='table'")
        .isEmpty) {
      return null;
    }
    final rows = db.select('''
      SELECT head, digest, CASE WHEN length(payload) <= 240000 THEN payload END AS payload
      FROM watch_activity WHERE match_id = ?
    ''', [seal.matchId]);
    if (rows.isEmpty) return null;
    final row = rows.single;
    final data = row['payload'] as String;
    if (row['head'] != seal.head || row['digest'] != core.sha256Hex(data)) {
      throw const FormatException('activity');
    }
    return data;
  }

  // Optional, immutable attachment. A lost acknowledgement permits an
  // identical retry, never replacement of the original sensor observations.
  bool _storeActivity(_Seal seal, String data) {
    final db = sqlite3.open(_file);
    try {
      db.execute('''CREATE TABLE IF NOT EXISTS watch_activity (
        match_id TEXT NOT NULL PRIMARY KEY, head TEXT NOT NULL,
        digest TEXT NOT NULL, payload TEXT NOT NULL)''');
      final previous = _activity(db, seal);
      if (previous == data) return false;
      if (previous != null) throw StateError('activity-conflict');
      db.execute('INSERT INTO watch_activity VALUES (?, ?, ?, ?)',
          [seal.matchId, seal.head, core.sha256Hex(data), data]);
      if (_activity(db, seal) != data) throw StateError('activity-readback');
      return true;
    } finally {
      db.close();
    }
  }

  (_Seal, List<String>)? _read(String matchId, _Issuance issuance) {
    if (!File(_file).existsSync()) return null;
    final db = sqlite3.open(_file, mode: OpenMode.readOnly);
    try {
      return _readRow(db, matchId, issuance);
    } finally {
      db.close();
    }
  }

  void _insert(_Seal seal, _Issuance issuance, List<String> steps) {
    final db = sqlite3.open(_file);
    try {
      db.execute('''
        CREATE TABLE IF NOT EXISTS rehearsal_exports (
          match_id TEXT NOT NULL PRIMARY KEY,
          phone_id TEXT NOT NULL,
          watch_id TEXT NOT NULL,
          document_hash TEXT NOT NULL,
          head TEXT NOT NULL,
          step_count INTEGER NOT NULL,
          steps TEXT NOT NULL
        )
      ''');
      db.execute('''
        INSERT INTO rehearsal_exports VALUES (?, ?, ?, ?, ?, ?, ?)
      ''', [
        seal.matchId,
        issuance.issuerInstallationId,
        issuance.document.genesis.writerInstallationId,
        seal.documentHash,
        seal.head,
        seal.count,
        jsonEncode(steps),
      ]);
    } finally {
      db.close();
    }
    final readBack = _read(seal.matchId, issuance);
    if (readBack == null ||
        readBack.$1 != seal ||
        !_matches(readBack.$2, 0, steps)) {
      throw StateError('rehearsal-readback');
    }
  }

  (_Seal, List<String>)? _readRow(
    Database db,
    String matchId,
    _Issuance issuance,
  ) {
    final table = db.select(
      "SELECT 1 FROM sqlite_schema WHERE name = 'rehearsal_exports' AND type = 'table'",
    );
    // A process may have stopped before CREATE TABLE committed. No receipt
    // could have been issued at that point.
    if (table.isEmpty) return null;
    final rows = db.select('''
      SELECT phone_id, watch_id, document_hash, head, step_count,
             CASE WHEN length(steps) <= ? THEN steps END AS steps
      FROM rehearsal_exports WHERE match_id = ?
    ''', [_maxSteps * (2 * _maxStepBytes + 3) + 1, matchId]);
    if (rows.isEmpty) return null;
    final row = rows.single;
    final seal = (
      matchId: matchId,
      documentHash: row['document_hash'] as String,
      head: row['head'] as String,
      count: row['step_count'] as int,
    );
    final list = jsonDecode(row['steps'] as String) as List;
    if (row['phone_id'] != issuance.issuerInstallationId ||
        row['watch_id'] != issuance.document.genesis.writerInstallationId ||
        seal.documentHash != issuance.document.documentHash ||
        !_hash.hasMatch(seal.head) ||
        seal.count < 2 ||
        seal.count > _maxSteps ||
        list.length != seal.count ||
        !list.every(_isStep) ||
        !_verify(seal, issuance, list.cast<String>())) {
      throw StateError('rehearsal-corrupt');
    }
    return (seal, list.cast<String>());
  }
}

class _Upload {
  _Upload(this.seal, this.peer);
  final _Seal seal;
  final VerifiedWatchAssociation peer;
  final steps = <String>[];
  Duration expires = Duration.zero;
}

bool _isStep(Object? raw) =>
    raw is String && raw.length <= _maxStepBytes && _ascii.hasMatch(raw);

bool _matches(List<String> stored, int offset, List<String> steps) =>
    offset + steps.length <= stored.length &&
    steps.indexed.every((step) => stored[step.$1 + offset] == step.$2);

String _asciiJson(Object value) =>
    jsonEncode(value).replaceAllMapped(_nonAscii, (match) {
      final hex = match[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, '0');
      return '\\u$hex';
    });

bool _verify(_Seal seal, _Issuance issuance, List<String> steps) {
  final document = issuance.document;
  final header = core
      .parseAssignmentEnvelopeV2(
        document.headerCanonical,
        requirePortableCanonical: true,
      )
      .document!;
  var previous = seal.documentHash;
  var lastAt = 0;
  var phase = 'ready';
  Object? kickoff;
  int? openSince;
  var elapsedClosed = 0;
  var extraTime = false;
  var halfDuration = header.halfDurationMs;
  const maxAdded = Duration(minutes: 30);
  for (final (index, raw) in steps.indexed) {
    final step = jsonDecode(raw) as Map<String, Object?>;
    final action = step['action'];
    final at = step['at'];
    final team = step['team'];
    final discipline = step['discipline'];
    if (action is! String ||
        (action == 'EMERGENCY_FINISH'
            ? at != null
            : at is! int || at < lastAt || at > 9007199254740991) ||
        (action != 'DISCIPLINE' && raw.length > 1280)) {
      return false;
    }
    final shirt = step['shirtNumber'];
    final incoming = step['incomingNumber'];
    final observation = step['observation'];
    bool validShirt(Object? n) => n is int && n >= 1 && n <= 99;
    if (step.containsKey('shirtNumber') &&
        (!validShirt(shirt) ||
            !const ['GOAL', 'DISCIPLINE', 'SUBSTITUTION'].contains(action))) {
      return false;
    }
    if (extraTime && action == 'GOAL' && !validShirt(shirt)) return false;
    if (action == 'SUBSTITUTION' &&
        (!validShirt(shirt) || !validShirt(incoming) || shirt == incoming)) {
      return false;
    }
    if (action == 'OBSERVATION' &&
        (observation is! String ||
            !RegExp(r'^(DISCIPLINE|SAFETY|ADMIN|OTHER)(/(SURFACE|EQUIPMENT|OTHER))?$')
                .hasMatch(observation))) {
      return false;
    }
    final teamAction = action == 'SELECT_KICKOFF' ||
        action == 'CHANGE_KICKOFF' ||
        action == 'SUBSTITUTION' ||
        (action == 'OBSERVATION' && team != null) ||
        action == 'GOAL' ||
        action == 'DISCIPLINE';
    if (teamAction
        ? team != header.homeTeamId && team != header.awayTeamId
        : team != null) {
      return false;
    }
    final next = switch ((phase, action)) {
      ('ready', 'SELECT_KICKOFF') => 'selected',
      ('selected', 'CHANGE_KICKOFF') when team != kickoff => 'selected',
      ('ready' || 'selected', 'OBSERVATION') => phase,
      ('ready', 'KICK_OFF') when index == 0 => 'first',
      ('selected', 'START_GAME') || ('firstPaused', 'RESUME') => 'first',
      ('first', 'PAUSE') => 'firstPaused',
      ('first' || 'firstPaused', 'END_FIRST_HALF') ||
      ('first', 'END_FIRST_HALF_AT_LIMIT') =>
        'break',
      ('first' || 'firstPaused', 'SUSPEND_GAME') => 'firstSuspended',
      ('firstSuspended', 'RESUME_GAME') => 'first',
      ('break', 'START_SECOND_HALF') || ('secondPaused', 'RESUME') => 'second',
      ('second', 'PAUSE') => 'secondPaused',
      ('second' || 'secondPaused', 'FULL_TIME') ||
      ('second', 'FULL_TIME_AT_LIMIT') =>
        'fullTime',
      ('second' || 'secondPaused', 'SUSPEND_GAME') => 'secondSuspended',
      ('secondSuspended', 'RESUME_GAME') => 'second',
      // A single marker opens a second pair of halves in the same journal.
      ('fullTime', 'START_EXTRA_TIME')
          when !extraTime &&
              header.halfDurationMs ==
                  const Duration(minutes: 45).inMilliseconds =>
        'first',
      ('fullTime', 'FINISH') => 'finished',
      (
        'first' ||
            'firstPaused' ||
            'firstSuspended' ||
            'break' ||
            'second' ||
            'secondPaused' ||
            'secondSuspended' ||
            'fullTime',
        'EMERGENCY_FINISH'
      ) =>
        'finished',
      (
        'first' ||
            'second' ||
            'firstPaused' ||
            'secondPaused' ||
            'firstSuspended' ||
            'secondSuspended',
        'GOAL' || 'SUBSTITUTION'
      ) =>
        phase,
      (
        'first' ||
            'second' ||
            'firstPaused' ||
            'secondPaused' ||
            'firstSuspended' ||
            'secondSuspended' ||
            'break' ||
            'fullTime',
        'DISCIPLINE'
      ) =>
        phase,
      _ => null,
    };
    if (next == null) return false;
    if (action == 'SELECT_KICKOFF' || action == 'CHANGE_KICKOFF') {
      kickoff = team;
    }
    if (action == 'START_EXTRA_TIME') {
      extraTime = true;
      halfDuration = const Duration(minutes: 15).inMilliseconds;
    }
    final periodLimit = halfDuration + maxAdded.inMilliseconds;
    final atLimit =
        action == 'END_FIRST_HALF_AT_LIMIT' || action == 'FULL_TIME_AT_LIMIT';
    if (extraTime &&
        openSince != null &&
        at is int &&
        !atLimit &&
        (at - openSince > const Duration(hours: 6).inMilliseconds ||
            elapsedClosed + at - openSince >= periodLimit)) {
      return false;
    }
    if (atLimit) {
      if (at is! int || openSince == null || elapsedClosed > periodLimit) {
        return false;
      }
      final elapsedOpen = at - openSince;
      if (elapsedOpen > const Duration(hours: 6).inMilliseconds ||
          elapsedClosed + elapsedOpen < periodLimit) {
        return false;
      }
    }
    if (at is int) {
      switch (action) {
        case 'KICK_OFF' ||
              'START_GAME' ||
              'START_SECOND_HALF' ||
              'START_EXTRA_TIME':
          elapsedClosed = 0;
          openSince = at;
        case 'RESUME' || 'RESUME_GAME':
          openSince = at;
        case 'END_FIRST_HALF' ||
              'FULL_TIME' ||
              'END_FIRST_HALF_AT_LIMIT' ||
              'FULL_TIME_AT_LIMIT':
          openSince = null;
        case 'PAUSE' || 'SUSPEND_GAME':
          if (openSince != null) elapsedClosed += at - openSince;
          openSince = null;
      }
    }
    if (action == 'DISCIPLINE' &&
        (discipline is! Map ||
            (shirt != null && discipline['kind'] != 'PARTICIPANT') ||
            (discipline['sanction'] != 'YELLOW_CARD' &&
                discipline['sanction'] != 'SEND_OFF') ||
            (discipline['kind'] != 'PARTICIPANT' &&
                discipline['kind'] != 'TEAM_OFFICIAL') ||
            discipline['code'] is! String ||
            !_reasonCode.hasMatch(discipline['code'] as String) ||
            discipline['catalogueVersion'] != 'forref.rehearsal-law12.v1' ||
            (discipline['participantId'] != null &&
                (discipline['kind'] != 'PARTICIPANT' ||
                    !(header.participants ?? const []).any((entry) =>
                        entry.teamId == team &&
                        (shirt == null || entry.shirtNumber == shirt) &&
                        entry.participantId ==
                            discipline['participantId']))))) {
      return false;
    }
    final canonical = _asciiJson({
      'schema': 'forref.rehearsal-step.v1',
      'matchId': seal.matchId,
      'watchId': document.genesis.writerInstallationId,
      'documentHash': seal.documentHash,
      'seq': index + 1,
      'previous': previous,
      'action': action,
      'at': at,
      'team': team,
      if (discipline is Map && action == 'DISCIPLINE')
        'discipline': {
          for (final key in [
            'sanction',
            'kind',
            'participantId',
            'code',
            'catalogueVersion'
          ])
            key: discipline[key],
        },
      // Older goal records have no number. Verify their original bytes.
      if (shirt != null) 'shirtNumber': shirt,
      if (action == 'SUBSTITUTION') 'incomingNumber': incoming,
      if (action == 'OBSERVATION') 'observation': observation,
    });
    final digest = core.sha256Hex(canonical);
    if (raw !=
        '${canonical.substring(0, canonical.length - 1)},"digest":"$digest"}') {
      return false;
    }
    if (at is int) lastAt = at;
    previous = core.sha256Hex(raw);
    phase = next;
  }
  return phase == 'finished' && previous == seal.head;
}

Map<String, Object?> _refused(String reason) =>
    {'ok': false, 'disposition': 'refused', 'reason': reason};

/// Bounded, ephemeral staging. A retry restarts at zero. No intermediate
/// response authorizes deletion. Existing immutable storage checks the replay.
class PhysicalUpload {
  Object? _identity;
  final _parts = <String>[];
  String? accept(Object identity, String packet) {
    if (!packet.startsWith('P2|')) return packet;
    final pieces = packet.split('|');
    if (pieces.length != 5 || !_hash.hasMatch(pieces[1])) {
      throw const FormatException();
    }
    final index = int.tryParse(pieces[2]), count = int.tryParse(pieces[3]);
    final chunk = pieces.last;
    if (count == null ||
        count < 2 ||
        count > 24 ||
        index == null ||
        index < 0 ||
        index >= count ||
        chunk.isEmpty ||
        chunk.length > 10000 ||
        index < count - 1 && chunk.length != 10000) {
      throw const FormatException();
    }
    final key = (identity, pieces[1], count);
    if (index == 0) {
      _identity = key;
      _parts.clear();
    }
    if (key != _identity || index != _parts.length) {
      throw const FormatException();
    }
    _parts.add(chunk);
    if (index < count - 1) return null;
    final result = _parts.join();
    _parts.clear();
    _identity = null;
    if (core.sha256Hex(result) != pieces[1]) throw const FormatException();
    return result;
  }
}
