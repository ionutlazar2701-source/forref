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
    if (!_uuid(phoneInstallationId) || _storageUncertain || !_matchesDisk()) {
      return 'uncertain';
    }
    if (_retained?.revoked == true) return 'revoked';
    if (_committed != null) return 'associated';
    return _legacyWatch == null ? 'unpaired' : 'legacy';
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
      return false;
    }
    if (!_readBack()) return false;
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
      return false;
    }
    _retained = revoked;
    _end('unpaired');
    return true;
  }

  String? get activeSessionId => verified ? _committed?.tuple.sessionId : null;

  Map<String, Object?> handle(Map<String, Object?>? body) {
    _expire();
    if (body == null) return _refuse('message');
    final fields = {...body}
      ..remove('protocolVersion')
      ..remove('operation');
    if (body['operation'] == 'pair.visual.reconcile') {
      return _reconcile(fields);
    }
    if (associationState == 'uncertain' && _pending?.recovering != true) {
      return _refuse('storage');
    }
    return switch (body['operation']) {
      'pair.visual.poll' => _poll(fields),
      'pair.visual.ack' => _ack(fields),
      _ => _refuse('operation'),
    };
  }

  Map<String, Object?> _reconcile(Map<String, Object?> fields) {
    if (fields.length != 4 ||
        !fields.keys
            .every((key) => _identityKeys.contains(key) || key == 'revoked') ||
        !_identityKeys.every((key) => _uuid(fields[key])) ||
        fields['phoneInstallationId'] != phoneInstallationId ||
        fields['watchInstallationId'] == phoneInstallationId ||
        fields['revoked'] is! bool) {
      return _refuse('message');
    }
    if (associationState == 'uncertain') return _refuse('association-storage');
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
        return _refuse('association-mismatch');
      }
      if (isCurrent &&
          fields['revoked'] == true &&
          !unpair(sessionId: session)) {
        return _refuse('association-storage');
      }
      final revoked = !isCurrent || _retained?.revoked == true;
      if (!revoked && status == 'checking') _change('verified');
      return {
        'ok': true,
        'disposition': 'verified',
        ..._identity(evidence.pair.tuple),
        'revoked': revoked,
      };
    } on Object {
      return _refuse('association-storage');
    }
  }

  Map<String, Object?> _poll(Map<String, Object?> fields) {
    final watch = fields['watchInstallationId'];
    if (!_uuid(watch) || watch == phoneInstallationId) {
      return _refuse('identity');
    }
    final pending = _pending;
    if (fields.length == 4 && fields.keys.every(_tupleKeys.contains)) {
      final sent = _tuple(fields);
      if (sent == null) return _refuse('message');
      final committed = _committed;
      if (committed != null && sent == committed.tuple) {
        if (!_readBack()) return _refuse('storage');
        return _offer(sent, committed.mode, 0, 'approved');
      }
      if (pending == null || !pending.approved || sent != _binding(pending)) {
        return _refuse('session-expired');
      }
    } else if (fields.length != 1) {
      return _refuse('message');
    }
    if (pending == null) return _refuse('session-expired');
    if ((pending.watch != null && pending.watch != watch) ||
        (pending.mode == VisualPairMode.upgrade &&
            pending.expectedWatch != watch) ||
        (pending.mode == VisualPairMode.replace &&
            pending.expectedWatch == watch)) {
      return _refuse('candidate');
    }
    if (pending.watch == null) {
      pending.watch = watch as String;
      _change('compare');
    }
    final remaining = (pending.deadline - _elapsed()).inMilliseconds;
    if (remaining <= 0) {
      _end('expired');
      return _refuse('session-expired');
    }
    return _offer(_binding(pending), pending.mode, remaining,
        pending.approved ? 'approved' : 'compare');
  }

  Map<String, Object?> _ack(Map<String, Object?> fields) {
    if (fields.length != 4 || !fields.keys.every(_tupleKeys.contains)) {
      return _refuse('message');
    }
    final sent = _tuple(fields);
    if (sent == null) return _refuse('identity');
    if (_committed?.tuple == sent) {
      return _readBack() ? _confirmed(sent) : _refuse('storage');
    }
    final pending = _pending;
    if (pending == null || sent.sessionId != pending.id) {
      return _refuse('session-expired');
    }
    if (!pending.approved || sent != _binding(pending)) {
      return _refuse('session');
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
          return _refuse('storage');
        }
      } else {
        if (!_readBack()) return _refuse('storage');
        final prior = _retained;
        if (prior != null && !_store._keep(prior)) return _refuse('storage');
      }
    } on Object {
      return _refuse('storage');
    }
    _expire();
    if (_pending != pending) return _refuse('session-expired');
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
          return _refuse('storage');
        }
      } on Object {
        _storageUncertain = true;
        _change('storage');
        return _refuse('storage');
      }
    }
    _retained = (pair: saved, revoked: false);
    _storageUncertain = false;
    _end('verified');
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

  Map<String, Object?> _refuse(String reason) => {
        'disposition': 'refused',
        'ok': false,
        'reason': reason,
      };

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
