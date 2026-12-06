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

/// One versioned association record in the existing local pairing/identity
/// directory. This is not a match fixture or a second database. Legacy pair
/// evidence is read for upgrade eligibility and never rewritten.
class VisualPairStore {
  VisualPairStore(Directory root)
      : file = File('${root.path}/forref_watch_visual_pair_v1.json');

  final File file;

  VisualPairCommitted? read() {
    try {
      final raw = file.readAsStringSync();
      final json = jsonDecode(raw) as Map<String, Object?>;
      final tuple = _tuple(json);
      final mode = VisualPairMode.values.byName(json['mode'] as String);
      if (tuple == null || raw != _encode((tuple: tuple, mode: mode))) {
        throw const FormatException('visual pairing evidence');
      }
      return (tuple: tuple, mode: mode);
    } on PathNotFoundException {
      return null;
    }
  }

  String _encode(VisualPairCommitted value) => jsonEncode({
        'v': 1,
        ..._json(value.tuple),
        'mode': value.mode.name,
      });

  bool commit(VisualPairCommitted value) {
    final raw = _encode(value);
    final temp = File('${file.path}.pending');
    try {
      file.parent.createSync(recursive: true);
      temp.writeAsStringSync(raw, flush: true);
      if (temp.readAsStringSync() != raw) return false;
      temp.renameSync(file.path);
      return read() == value;
    } on Object {
      return false;
    }
  }
}

final class _Session {
  _Session(this.id, this.code, this.mode, this.deadline, this.expectedWatch);

  final String id;
  final String code;
  final VisualPairMode mode;
  final Duration deadline;
  final String? expectedWatch;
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
  VisualPairCommitted? _committed;
  bool _storageUncertain = false;
  String status = 'idle';

  static Duration Function() _monotonic() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  String? get associatedWatch => _storageUncertain
      ? null
      : _committed?.tuple.watchInstallationId ?? _legacyWatch;
  bool get verified => !_storageUncertain && _committed != null;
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
    if (_storageUncertain || committed == null || !_readBack(committed)) {
      return null;
    }
    return committed.tuple;
  }

  void markUnavailable() => _change('offline');

  void restore({String? legacyWatch, bool legacyUncertain = false}) {
    _legacyWatch = legacyWatch;
    _legacyUncertain = legacyUncertain;
    try {
      final committed = _store.read();
      if (committed != null &&
          committed.tuple.phoneInstallationId != phoneInstallationId) {
        throw const FormatException('visual pairing installation');
      }
      if (_committed != null &&
          _committed != committed &&
          (committed == null || committed.tuple.sessionId != _pending?.id)) {
        throw const FormatException('visual pairing evidence changed');
      }
      _committed = committed;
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

  bool start({bool replace = false}) {
    _expire();
    if (_pending != null || _storageUncertain || !_uuid(phoneInstallationId)) {
      return false;
    }
    if (_committed == null && _legacyUncertain) {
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

  Map<String, Object?> handle(Map<String, Object?>? body) {
    _expire();
    if (body == null) return _refuse('message');
    if (_storageUncertain) return _refuse('storage');
    final fields = {...body}
      ..remove('protocolVersion')
      ..remove('operation');
    return switch (body['operation']) {
      'pair.visual.poll' => _poll(fields),
      'pair.visual.ack' => _ack(fields),
      _ => _refuse('operation'),
    };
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
        if (!_readBack(committed)) return _refuse('storage');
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
      return _readBack(_committed) ? _confirmed(sent) : _refuse('storage');
    }
    final pending = _pending;
    if (pending == null || sent.sessionId != pending.id) {
      return _refuse('session-expired');
    }
    if (!pending.approved || sent != _binding(pending)) {
      return _refuse('session');
    }
    if (!_readBack(_committed)) return _refuse('storage');
    _expire();
    if (_pending != pending) return _refuse('session-expired');
    final saved = (tuple: sent, mode: pending.mode);
    if (!_store.commit(saved)) {
      // The write could have landed. Only read-back (now or after restart)
      // may distinguish the original commit from an incomplete attempt.
      try {
        if (_store.read() != saved) {
          if (_readBack(_committed)) _change('storage');
          return _refuse('storage');
        }
      } on Object {
        _storageUncertain = true;
        _change('storage');
        return _refuse('storage');
      }
    }
    _committed = saved;
    _end('verified');
    return _confirmed(sent);
  }

  bool _readBack(VisualPairCommitted? expected) {
    try {
      if (_store.read() == expected) return true;
    } on Object {
      // An unreadable record is not an absent association.
    }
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
