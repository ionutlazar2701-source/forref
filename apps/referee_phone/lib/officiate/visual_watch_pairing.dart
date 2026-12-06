import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

const visualPairLifetime = Duration(seconds: 60);
const visualPairAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const _tupleKeys = {
  'sessionId',
  'phoneInstallationId',
  'watchInstallationId',
  'code',
};
final _uuidPattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);
bool _uuid(Object? value) =>
    value is String && value.length == 36 && _uuidPattern.hasMatch(value);

enum VisualPairMode { pair, upgrade, replace }

enum _PairOperation { poll, ack, reconcile, unpair, unknown }

enum _PairTrace { stagedPoll, refusal, ackReplay, ackCommit, ownership }

enum _PairDiskCheck { matched, failed, notRun }

enum _CommittedTuple { match, mismatch, absent, invalid }

enum _PollCheck { preflight, replay }

enum _PairOwnership { current, retired, unmatched }

enum _PairRefusal {
  message('message'),
  operation('operation'),
  storage('storage'),
  identity('identity'),
  sessionExpired('session-expired'),
  session('session'),
  candidate('candidate'),
  associationStorage('association-storage'),
  associationMismatch('association-mismatch');

  const _PairRefusal(this.wire);
  final String wire;
}

void _traceVPC(
  _PairOperation operation,
  _PairTrace stage, {
  _CommittedTuple? committed,
  _PairDiskCheck? readBack,
  _PollCheck? check,
  _PairRefusal? reason,
  _PairOwnership? ownership,
  bool? revoked,
}) {
  if (!kDebugMode) return;
  // Only closed-vocabulary facts enter the log. No packet, tuple, record,
  // exception, or filesystem path can be passed to the diagnostic sink.
  try {
    debugPrint([
      'FORREF_VPC_DIAG',
      if (stage == _PairTrace.stagedPoll) 'D04',
      'hop=phone op=${operation.name} stage=${stage.name}',
      if (committed != null) 'committed=${committed.name}',
      if (check != null) 'check=${check.name}',
      if (readBack != null) 'readback=${readBack.name}',
      if (reason != null) 'reason=${reason.wire}',
      if (ownership != null) 'ownership=${ownership.name}',
      if (revoked != null) 'revoked=$revoked',
    ].join(' '));
  } on Object {
    // Diagnostics must not change the protocol or persistence outcome.
  }
}

typedef VisualPairTuple = ({
  String sessionId,
  String phoneInstallationId,
  String watchInstallationId,
  String code,
});

VisualPairTuple? _tuple(Map<Object?, Object?> data) {
  final session = data['sessionId'];
  final phone = data['phoneInstallationId'];
  final watch = data['watchInstallationId'];
  final code = data['code'];
  if (!_uuid(session) ||
      !_uuid(phone) ||
      !_uuid(watch) ||
      phone == watch ||
      code is! String ||
      code.length != 5 ||
      !code.split('').every(visualPairAlphabet.contains)) {
    return null;
  }
  return (
    sessionId: session as String,
    phoneInstallationId: phone as String,
    watchInstallationId: watch as String,
    code: code,
  );
}

Map<String, Object?> _json(VisualPairTuple value) => {
      'sessionId': value.sessionId,
      'phoneInstallationId': value.phoneInstallationId,
      'watchInstallationId': value.watchInstallationId,
      'code': value.code,
    };

typedef VisualPairCommitted = ({VisualPairTuple tuple, VisualPairMode mode});
typedef _PairEvidence = ({VisualPairCommitted pair, bool revoked});
const _identityKeys = {
  'sessionId',
  'phoneInstallationId',
  'watchInstallationId',
};

Map<String, Object?> _identity(VisualPairTuple tuple) => {
      'sessionId': tuple.sessionId,
      'phoneInstallationId': tuple.phoneInstallationId,
      'watchInstallationId': tuple.watchInstallationId,
    };

/// One versioned association record in the existing local pairing/identity
/// directory. This is not a match fixture or a second database. Legacy pair
/// evidence is read for upgrade eligibility and never rewritten.
class VisualPairStore {
  VisualPairStore(Directory root)
      : file = File('${root.path}/forref_watch_visual_pair_v1.json');

  final File file;

  VisualPairCommitted? read() {
    final evidence = _read();
    return evidence == null || evidence.revoked ? null : evidence.pair;
  }

  _PairEvidence? _read([File? source]) {
    final bytes = _snapshot(source ?? file);
    if (bytes == null) {
      if (source == null &&
          (FileSystemEntity.typeSync(_pendingPath.path, followLinks: false) !=
                  FileSystemEntityType.notFound ||
              FileSystemEntity.typeSync('${file.path}.history',
                      followLinks: false) !=
                  FileSystemEntityType.notFound ||
              FileSystemEntity.typeSync('${file.path}.pending.recovery',
                      followLinks: false) !=
                  FileSystemEntityType.notFound)) {
        throw const FormatException('missing visual pairing record');
      }
      return null;
    }
    final raw = utf8.decode(bytes);
    final json = jsonDecode(raw) as Map<String, Object?>;
    final tuple = _tuple(json);
    final mode = VisualPairMode.values.byName(json['mode'] as String);
    final revoked = json['v'] == 2 && json['state'] == 'revoked';
    if (tuple == null) throw const FormatException('visual pairing identity');
    final value = (pair: (tuple: tuple, mode: mode), revoked: revoked);
    if (raw != _encode(value)) {
      throw const FormatException('visual pairing evidence');
    }
    return value;
  }

  String _encode(_PairEvidence value) => jsonEncode({
        'v': value.revoked ? 2 : 1,
        ..._json(value.pair.tuple),
        'mode': value.pair.mode.name,
        if (value.revoked) 'state': 'revoked',
      });

  List<int>? _snapshot(File source) {
    final type = FileSystemEntity.typeSync(source.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type != FileSystemEntityType.file) {
      throw const FormatException('visual pairing path');
    }
    return source.readAsBytesSync();
  }

  File get _pendingPath => File('${file.path}.pending');

  bool _write(File destination, List<int> bytes, {bool recovery = false}) {
    final temp =
        File('${destination.path}.pending${recovery ? '.recovery' : ''}');
    try {
      destination.parent.createSync(recursive: true);
      temp.writeAsBytesSync(bytes, flush: true);
      if (!listEquals(_snapshot(temp), bytes)) return false;
      temp.renameSync(destination.path);
      return listEquals(_snapshot(destination), bytes);
    } on Object {
      return false;
    }
  }

  bool commit(VisualPairCommitted value) =>
      _commit((pair: value, revoked: false));

  bool _commit(_PairEvidence value, {bool recovery = false}) =>
      _write(file, utf8.encode(_encode(value)), recovery: recovery);

  File _history(String session, {bool revoked = false}) =>
      File('${file.path}.history/$session${revoked ? '.revoked' : ''}.json');

  bool _keep(_PairEvidence value) => _keepBytes(
        _history(value.pair.tuple.sessionId, revoked: value.revoked),
        utf8.encode(_encode(value)),
      );

  bool _keepBytes(File destination, List<int> bytes) {
    final before = _snapshot(destination);
    return before == null
        ? _write(destination, bytes)
        : listEquals(before, bytes);
  }

  // An explicit recovery preserves the exact old bytes before authorized
  // replacement, including a non-UTF-8 or truncated association record.
  bool _keepUncertain(String session, List<int> bytes,
          {bool pending = false}) =>
      _keepBytes(
        File(
            '${file.path}.history/recovery-$session${pending ? '.pending' : ''}.bin'),
        bytes,
      );
}

final class _Session {
  _Session(this.id, this.code, this.mode, this.deadline, this.expectedWatch,
      this.recovering, this.recoverySnapshot, this.recoveryPending);

  final String id;
  final String code;
  final VisualPairMode mode;
  final Duration deadline;
  final String? expectedWatch;
  final bool recovering;
  final List<int>? recoverySnapshot;
  final List<int>? recoveryPending;
  String? watch;
  bool approved = false;
}

/// One process-local, monotonic window. No watch clock or random source is
/// involved. Only an exact, read-back Watch ACK can promote the association.
final class VisualWatchPairing extends ChangeNotifier {
  VisualWatchPairing({
    required this.phoneInstallationId,
    required VisualPairStore store,
    @visibleForTesting Duration Function()? elapsed,
  })  : _store = store,
        _elapsed = elapsed ?? _monotonic();

  final String phoneInstallationId;
  final VisualPairStore _store;
  final Duration Function() _elapsed;
  final _random = Random.secure();
  _Session? _pending;
  Timer? _timer;
  String? _lastCode;
  String? _legacyWatch;
  bool _legacyUncertain = false;
  _PairEvidence? _retained;
  VisualPairCommitted? get _committed =>
      _retained?.revoked == false ? _retained!.pair : null;
  bool _storageUncertain = false;
  String status = 'idle';

  static Duration Function() _monotonic() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  String? get associatedWatch {
    if (associationState == 'uncertain') return null;
    return _committed?.tuple.watchInstallationId ??
        (_retained == null ? _legacyWatch : null);
  }

  bool get verified => associationState == 'associated';
  String get associationState {
    if (_associationDiskCheck() != _PairDiskCheck.matched) return 'uncertain';
    if (_retained?.revoked == true) return 'revoked';
    if (_committed != null) return 'associated';
    return _legacyWatch == null ? 'unpaired' : 'legacy';
  }

  _PairDiskCheck _associationDiskCheck() {
    if (!_uuid(phoneInstallationId) || _storageUncertain) {
      return _PairDiskCheck.notRun;
    }
    return _matchesDisk() ? _PairDiskCheck.matched : _PairDiskCheck.failed;
  }

  String? get code => _pending?.code;
  String? get sessionId => _pending?.id;
  bool get canConfirm =>
      _pending?.watch != null && !(_pending?.approved ?? true);
  bool get canCancel => _pending != null && !_pending!.approved;
  bool get replacing => _pending?.mode == VisualPairMode.replace;

  /// New document transport must never use [associatedWatch], which is also
  /// used by Settings to display and upgrade a legacy peer.
  VisualPairTuple? readVerifiedAssociation() {
    final committed = _committed;
    return associationState == 'associated' ? committed?.tuple : null;
  }

  String get associationFailure {
    if (!_uuid(phoneInstallationId)) return 'association-installation';
    return switch (associationState) {
      'uncertain' => 'association-storage',
      'revoked' => 'association-revoked',
      'associated' => 'association-mismatch',
      _ => _pending == null ? 'association-absent' : 'association-pending',
    };
  }

  void markUnavailable() => _change('offline');
  void verify() => _change('checking');

  void restore({String? legacyWatch, bool legacyUncertain = false}) {
    _legacyWatch = legacyWatch;
    _legacyUncertain = legacyUncertain;
    try {
      final retained = _store._read();
      final committed = retained?.pair;
      if (committed != null &&
          committed.tuple.phoneInstallationId != phoneInstallationId) {
        throw const FormatException('visual pairing installation');
      }
      if (_retained != null &&
          _retained != retained &&
          (committed == null || committed.tuple.sessionId != _pending?.id)) {
        throw const FormatException('visual pairing evidence changed');
      }
      _retained = retained;
      _storageUncertain = false;
      if (_pending?.id == committed?.tuple.sessionId && _pending != null) {
        _end('verified');
        return;
      }
      if (status == 'storage' && _pending == null) status = 'idle';
    } on Object {
      _storageUncertain = true;
      status = 'storage';
    }
    notifyListeners();
  }

  bool start({bool replace = false, bool recover = false}) {
    _expire();
    final uncertain = associationState == 'uncertain';
    if (_pending != null ||
        !_uuid(phoneInstallationId) ||
        (recover ? !uncertain || replace : uncertain)) {
      return false;
    }
    List<int>? recoverySnapshot;
    List<int>? recoveryPending;
    if (recover) {
      try {
        recoverySnapshot = _store._snapshot(_store.file);
        recoveryPending = _store._snapshot(_store._pendingPath);
      } on Object {
        _change('storage');
        return false;
      }
    }
    if (!recover && _retained == null && _legacyUncertain) {
      _change('storage');
      return false;
    }
    final existing = associatedWatch;
    if (replace && existing == null) return false;
    final mode = replace
        ? VisualPairMode.replace
        : existing == null
            ? VisualPairMode.pair
            : VisualPairMode.upgrade;
    String code;
    do {
      code = List.generate(
          5,
          (_) => visualPairAlphabet[
              _random.nextInt(visualPairAlphabet.length)]).join();
    } while (code == _lastCode || code == _committed?.tuple.code);
    _lastCode = code;
    _pending = _Session(
      const Uuid().v4(),
      code,
      mode,
      _elapsed() + visualPairLifetime,
      existing,
      recover,
      recoverySnapshot,
      recoveryPending,
    );
    _timer = Timer(visualPairLifetime, _expire);
    _change('waiting');
    return true;
  }

  bool confirm(String id) {
    _expire();
    final pending = _pending;
    if (pending == null || pending.id != id || pending.watch == null) {
      return false;
    }
    if (!pending.approved) {
      pending.approved = true;
      _change('approved');
    }
    return true;
  }

  bool cancel(String id) {
    _expire();
    if (_pending?.id != id || !canCancel) return false;
    _end('cancelled');
    return true;
  }

  /// Unpair locally even if the peer or the listener is unreachable.
  bool unpair({required String sessionId}) {
    final current = _retained;
    if (current == null || current.pair.tuple.sessionId != sessionId) {
      _traceVPC(_PairOperation.unpair, _PairTrace.refusal,
          ownership: _PairOwnership.unmatched,
          reason: _PairRefusal.associationMismatch);
      return false;
    }
    if (!_readBack()) {
      _traceVPC(_PairOperation.unpair, _PairTrace.refusal,
          ownership: _PairOwnership.current, reason: _PairRefusal.storage);
      return false;
    }
    if (current.revoked) return true;
    final revoked = (pair: current.pair, revoked: true);
    try {
      if (!_store._keep(current) ||
          (!_store._commit(revoked) && !_matchesDisk(revoked))) {
        throw const FileSystemException('visual revocation');
      }
    } on Object {
      _storageUncertain = true;
      _end('storage');
      _traceVPC(_PairOperation.unpair, _PairTrace.refusal,
          ownership: _PairOwnership.current, reason: _PairRefusal.storage);
      return false;
    }
    _retained = revoked;
    _end('unpaired');
    _traceVPC(_PairOperation.unpair, _PairTrace.ownership,
        ownership: _PairOwnership.current, revoked: true);
    return true;
  }

  String? get activeSessionId => verified ? _committed?.tuple.sessionId : null;

  Map<String, Object?> handle(Map<String, Object?>? body) {
    _expire();
    if (body == null) {
      return _refuse(_PairOperation.unknown, _PairRefusal.message);
    }
    final fields = {...body}
      ..remove('protocolVersion')
      ..remove('operation');
    final operation = switch (body['operation']) {
      'pair.visual.poll' => _PairOperation.poll,
      'pair.visual.ack' => _PairOperation.ack,
      'pair.visual.reconcile' => _PairOperation.reconcile,
      _ => _PairOperation.unknown,
    };
    if (operation == _PairOperation.reconcile) {
      return _reconcile(fields);
    }
    final preflight = _associationDiskCheck();
    if (preflight != _PairDiskCheck.matched && _pending?.recovering != true) {
      if (kDebugMode &&
          operation == _PairOperation.poll &&
          _hasTupleFields(fields)) {
        _traceVPC(operation, _PairTrace.stagedPoll,
            committed: _committedMatch(_tuple(fields), _committed),
            check: _PollCheck.preflight,
            readBack: preflight);
      }
      return _refuse(operation, _PairRefusal.storage);
    }
    return switch (operation) {
      _PairOperation.poll => _poll(fields),
      _PairOperation.ack => _ack(fields),
      _ => _refuse(operation, _PairRefusal.operation),
    };
  }

  Map<String, Object?> _reconcile(Map<String, Object?> fields) {
    const operation = _PairOperation.reconcile;
    if (fields.length != 4 ||
        !fields.keys
            .every((key) => _identityKeys.contains(key) || key == 'revoked') ||
        !_identityKeys.every((key) => _uuid(fields[key])) ||
        fields['phoneInstallationId'] != phoneInstallationId ||
        fields['watchInstallationId'] == phoneInstallationId ||
        fields['revoked'] is! bool) {
      return _refuse(operation, _PairRefusal.message);
    }
    if (associationState == 'uncertain') {
      return _refuse(operation, _PairRefusal.associationStorage);
    }
    final session = fields['sessionId'] as String;
    final current = _retained;
    try {
      final isCurrent = current?.pair.tuple.sessionId == session;
      final evidence =
          isCurrent ? current : _store._read(_store._history(session));
      if (evidence == null ||
          !_identity(evidence.pair.tuple)
              .entries
              .every((entry) => fields[entry.key] == entry.value)) {
        return _refuse(operation, _PairRefusal.associationMismatch,
            ownership: _PairOwnership.unmatched);
      }
      if (isCurrent &&
          fields['revoked'] == true &&
          !unpair(sessionId: session)) {
        return _refuse(operation, _PairRefusal.associationStorage,
            ownership: _PairOwnership.current);
      }
      final revoked = !isCurrent || _retained?.revoked == true;
      if (!revoked && status == 'checking') _change('verified');
      _traceVPC(operation, _PairTrace.ownership,
          ownership:
              isCurrent ? _PairOwnership.current : _PairOwnership.retired,
          revoked: revoked);
      return {
        'ok': true,
        'disposition': 'verified',
        ..._identity(evidence.pair.tuple),
        'revoked': revoked,
      };
    } on Object {
      return _refuse(operation, _PairRefusal.associationStorage);
    }
  }

  static bool _hasTupleFields(Map<String, Object?> fields) =>
      fields.length == 4 && fields.keys.every(_tupleKeys.contains);

  static _CommittedTuple _committedMatch(
      VisualPairTuple? sent, VisualPairCommitted? committed) {
    if (sent == null) return _CommittedTuple.invalid;
    if (committed == null) return _CommittedTuple.absent;
    return sent == committed.tuple
        ? _CommittedTuple.match
        : _CommittedTuple.mismatch;
  }

  Map<String, Object?> _poll(Map<String, Object?> fields) {
    const operation = _PairOperation.poll;
    _CommittedTuple? stagedMatch;
    void traceStaged([_PairDiskCheck check = _PairDiskCheck.notRun]) {
      if (stagedMatch == null) return;
      _traceVPC(operation, _PairTrace.stagedPoll,
          committed: stagedMatch, check: _PollCheck.replay, readBack: check);
    }

    Map<String, Object?> refuse(_PairRefusal reason) {
      traceStaged();
      return _refuse(operation, reason);
    }

    final watch = fields['watchInstallationId'];
    if (!_uuid(watch) || watch == phoneInstallationId) {
      return refuse(_PairRefusal.identity);
    }
    final pending = _pending;
    if (_hasTupleFields(fields)) {
      final sent = _tuple(fields);
      if (sent == null) {
        stagedMatch = _CommittedTuple.invalid;
        return refuse(_PairRefusal.message);
      }
      final committed = _committed;
      if (committed != null && sent == committed.tuple) {
        stagedMatch = _CommittedTuple.match;
        final readBack = _readBack();
        traceStaged(readBack ? _PairDiskCheck.matched : _PairDiskCheck.failed);
        if (!readBack) return _refuse(operation, _PairRefusal.storage);
        return _offer(sent, committed.mode, 0, 'approved');
      }
      stagedMatch =
          committed == null ? _CommittedTuple.absent : _CommittedTuple.mismatch;
      if (pending == null || !pending.approved || sent != _binding(pending)) {
        return refuse(_PairRefusal.sessionExpired);
      }
    } else if (fields.length != 1) {
      return refuse(_PairRefusal.message);
    }
    if (pending == null) return refuse(_PairRefusal.sessionExpired);
    if ((pending.watch != null && pending.watch != watch) ||
        (pending.mode == VisualPairMode.upgrade &&
            pending.expectedWatch != watch) ||
        (pending.mode == VisualPairMode.replace &&
            pending.expectedWatch == watch)) {
      return refuse(_PairRefusal.candidate);
    }
    if (pending.watch == null) {
      pending.watch = watch as String;
      _change('compare');
    }
    final remaining = (pending.deadline - _elapsed()).inMilliseconds;
    if (remaining <= 0) {
      _end('expired');
      return refuse(_PairRefusal.sessionExpired);
    }
    traceStaged();
    return _offer(_binding(pending), pending.mode, remaining,
        pending.approved ? 'approved' : 'compare');
  }

  Map<String, Object?> _ack(Map<String, Object?> fields) {
    const operation = _PairOperation.ack;
    Map<String, Object?> refuse(_PairRefusal reason) =>
        _refuse(operation, reason);

    if (!_hasTupleFields(fields)) {
      return refuse(_PairRefusal.message);
    }
    final sent = _tuple(fields);
    if (sent == null) return refuse(_PairRefusal.identity);
    if (_committed?.tuple == sent) {
      final readBack = _readBack();
      _traceVPC(operation, _PairTrace.ackReplay,
          readBack: readBack ? _PairDiskCheck.matched : _PairDiskCheck.failed);
      return readBack ? _confirmed(sent) : refuse(_PairRefusal.storage);
    }
    final pending = _pending;
    if (pending == null || sent.sessionId != pending.id) {
      return refuse(_PairRefusal.sessionExpired);
    }
    if (!pending.approved || sent != _binding(pending)) {
      return refuse(_PairRefusal.session);
    }
    try {
      if (pending.recovering) {
        final raw = _store._snapshot(_store.file);
        final staged = _store._snapshot(_store._pendingPath);
        if (!listEquals(pending.recoverySnapshot, raw) ||
            !listEquals(pending.recoveryPending, staged) ||
            (raw != null && !_store._keepUncertain(pending.id, raw)) ||
            (staged != null &&
                !_store._keepUncertain(pending.id, staged, pending: true))) {
          return refuse(_PairRefusal.storage);
        }
      } else {
        if (!_readBack()) return refuse(_PairRefusal.storage);
        final prior = _retained;
        if (prior != null && !_store._keep(prior)) {
          return refuse(_PairRefusal.storage);
        }
      }
    } on Object {
      return refuse(_PairRefusal.storage);
    }
    _expire();
    if (_pending != pending) return refuse(_PairRefusal.sessionExpired);
    final saved = (tuple: sent, mode: pending.mode);
    final committed = pending.recovering
        ? _store._commit((pair: saved, revoked: false), recovery: true)
        : _store.commit(saved);
    if (!committed) {
      // The write could have landed. Only read-back (now or after restart)
      // may distinguish the original commit from an incomplete attempt.
      try {
        if (_store.read() != saved) {
          if (_readBack()) _change('storage');
          _traceVPC(operation, _PairTrace.ackCommit,
              readBack: _PairDiskCheck.failed);
          return refuse(_PairRefusal.storage);
        }
      } on Object {
        _storageUncertain = true;
        _change('storage');
        _traceVPC(operation, _PairTrace.ackCommit,
            readBack: _PairDiskCheck.failed);
        return refuse(_PairRefusal.storage);
      }
    }
    _retained = (pair: saved, revoked: false);
    _storageUncertain = false;
    _end('verified');
    _traceVPC(operation, _PairTrace.ackCommit,
        readBack: _PairDiskCheck.matched);
    return _confirmed(sent);
  }

  bool _matchesDisk([_PairEvidence? next]) {
    try {
      return _store._read() == (next ?? _retained);
    } on Object {
      // An unreadable record is not an absent association.
      return false;
    }
  }

  bool _readBack() {
    if (_matchesDisk()) return true;
    _storageUncertain = true;
    _change('storage');
    return false;
  }

  VisualPairTuple _binding(_Session pending) => (
        sessionId: pending.id,
        phoneInstallationId: phoneInstallationId,
        watchInstallationId: pending.watch!,
        code: pending.code,
      );

  Map<String, Object?> _offer(
    VisualPairTuple tuple,
    VisualPairMode mode,
    int remainingMs,
    String phase,
  ) =>
      {
        'disposition': 'prepared',
        'ok': true,
        'visual': {
          ..._json(tuple),
          'remainingMs': remainingMs,
          'phase': phase,
          'mode': mode.name
        },
      };

  Map<String, Object?> _confirmed(VisualPairTuple tuple) => {
        'disposition': 'verified',
        'ok': true,
        ..._json(tuple),
      };

  Map<String, Object?> _refuse(_PairOperation operation, _PairRefusal reason,
      {_PairOwnership? ownership}) {
    _traceVPC(operation, _PairTrace.refusal,
        reason: reason, ownership: ownership);
    return {
      'disposition': 'refused',
      'ok': false,
      'reason': reason.wire,
    };
  }

  void _expire() {
    final pending = _pending;
    if (pending != null && _elapsed() >= pending.deadline) _end('expired');
  }

  void _end(String next) {
    _timer?.cancel();
    _timer = null;
    _pending = null;
    _change(next);
  }

  void _change(String next) {
    status = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pending = null;
    super.dispose();
  }
}
