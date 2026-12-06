import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:referee_phone/officiate/visual_watch_pairing.dart';
import 'package:uuid/uuid.dart';

const deviceAssociationFileName = 'forref_device_association_v2.json';

final _associationId = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

bool _associationUuid(Object? value) =>
    value is String && value.length == 36 && _associationId.hasMatch(value);

bool _comparisonCode(Object? value) =>
    value is String &&
    value.length == 5 &&
    value.split('').every(visualPairAlphabet.contains);

/// The only association document delivery and match issuance may trust.
final class VerifiedWatchAssociation {
  const VerifiedWatchAssociation({
    required this.associationId,
    required this.phoneInstallationId,
    required this.watchInstallationId,
  });

  final String associationId;
  final String phoneInstallationId;
  final String watchInstallationId;

  @override
  bool operator ==(Object other) =>
      other is VerifiedWatchAssociation &&
      other.associationId == associationId &&
      other.phoneInstallationId == phoneInstallationId &&
      other.watchInstallationId == watchInstallationId;

  @override
  int get hashCode => Object.hash(
        associationId,
        phoneInstallationId,
        watchInstallationId,
      );
}

/// Narrow read used by Match Document admission. Historical VPC files are not
/// an implementation of this interface.
abstract interface class ActiveWatchAssociation {
  VerifiedWatchAssociation? readVerifiedAssociation();

  String get associationFailure;
}

/// One current whole-file association. Absence is unpaired. Anything that is
/// not the canonical record is uncertain and never authorizes documents.
final class DeviceAssociationRecord {
  const DeviceAssociationRecord({
    required this.associationId,
    required this.phoneInstallationId,
    required this.watchInstallationId,
    required this.paired,
  });

  final String associationId;
  final String phoneInstallationId;
  final String watchInstallationId;
  final bool paired;

  bool get valid =>
      _associationUuid(associationId) &&
      _associationUuid(phoneInstallationId) &&
      _associationUuid(watchInstallationId) &&
      phoneInstallationId != watchInstallationId;

  String get canonical => jsonEncode({
        'schema': DeviceAssociationStore.schema,
        'associationId': associationId,
        'phoneInstallationId': phoneInstallationId,
        'watchInstallationId': watchInstallationId,
        'state': paired ? 'paired' : 'unpaired',
      });

  DeviceAssociationRecord revoked() => DeviceAssociationRecord(
        associationId: associationId,
        phoneInstallationId: phoneInstallationId,
        watchInstallationId: watchInstallationId,
        paired: false,
      );

  static DeviceAssociationRecord? parse(Map<dynamic, dynamic> json) {
    if (json.length != 5 || json['schema'] != DeviceAssociationStore.schema) {
      return null;
    }
    final state = json['state'];
    if (state != 'paired' && state != 'unpaired') return null;
    final record = DeviceAssociationRecord(
      associationId: json['associationId'] is String
          ? json['associationId'] as String
          : '',
      phoneInstallationId: json['phoneInstallationId'] is String
          ? json['phoneInstallationId'] as String
          : '',
      watchInstallationId: json['watchInstallationId'] is String
          ? json['watchInstallationId'] as String
          : '',
      paired: state == 'paired',
    );
    return record.valid ? record : null;
  }
}

final class DeviceAssociationView {
  const DeviceAssociationView._(this.record, this.uncertain);

  const DeviceAssociationView.absent() : this._(null, false);
  const DeviceAssociationView.uncertain() : this._(null, true);
  const DeviceAssociationView.of(DeviceAssociationRecord record)
      : this._(record, false);

  final DeviceAssociationRecord? record;
  final bool uncertain;

  bool get absent => !uncertain && record == null;
  bool get paired => !uncertain && record?.paired == true;
  bool get revoked => !uncertain && record != null && record!.paired == false;
}

final class DeviceAssociationStore {
  DeviceAssociationStore(Directory root)
      : file = File('${root.path}/$deviceAssociationFileName');

  static const schema = 'forref.device-association.v2';

  final File file;

  DeviceAssociationView read({required String phoneInstallationId}) {
    try {
      final type = FileSystemEntity.typeSync(file.path, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        return const DeviceAssociationView.absent();
      }
      if (type != FileSystemEntityType.file) {
        return const DeviceAssociationView.uncertain();
      }
      final bytes = file.readAsBytesSync();
      final text = utf8.decode(bytes);
      final decoded = jsonDecode(text);
      if (decoded is! Map) return const DeviceAssociationView.uncertain();
      final record = DeviceAssociationRecord.parse(decoded);
      if (record == null ||
          record.phoneInstallationId != phoneInstallationId ||
          text != record.canonical ||
          !listEquals(bytes, utf8.encode(record.canonical))) {
        return const DeviceAssociationView.uncertain();
      }
      return DeviceAssociationView.of(record);
    } on Object {
      return const DeviceAssociationView.uncertain();
    }
  }

  VerifiedWatchAssociation? readVerified(
      {required String phoneInstallationId}) {
    final view = read(phoneInstallationId: phoneInstallationId);
    final record = view.record;
    if (!view.paired || record == null) return null;
    return VerifiedWatchAssociation(
      associationId: record.associationId,
      phoneInstallationId: record.phoneInstallationId,
      watchInstallationId: record.watchInstallationId,
    );
  }

  /// Temp file, flush, one read-back, then rename and one read-back.
  /// A leftover temp is not the current record.
  bool commit(DeviceAssociationRecord record) {
    if (!record.valid) return false;
    final bytes = utf8.encode(record.canonical);
    final temp = File('${file.path}.tmp');
    try {
      file.parent.createSync(recursive: true);
      temp.writeAsBytesSync(bytes, flush: true);
      if (!listEquals(temp.readAsBytesSync(), bytes)) {
        _discard(temp);
        return false;
      }
      temp.renameSync(file.path);
      return listEquals(file.readAsBytesSync(), bytes);
    } on Object {
      _discard(temp);
      return false;
    }
  }
}

void _discard(File temp) {
  try {
    if (temp.existsSync()) temp.deleteSync();
  } on Object {
    // The current file is the only record. A temp leftover stays unauthorized.
  }
}

final class _LiveSession {
  _LiveSession(this.id, this.code, this.deadline);

  final String id;
  final String code;
  final Duration deadline;
  String? watch;
  bool approved = false;
}

/// In-memory five-character confirmation. The durable record stores no code.
final class MinimalWatchAssociation extends ChangeNotifier
    implements ActiveWatchAssociation {
  MinimalWatchAssociation({
    required this.phoneInstallationId,
    required DeviceAssociationStore store,
    @visibleForTesting Duration Function()? elapsed,
  })  : _store = store,
        _elapsed = elapsed ?? _monotonic();

  final String phoneInstallationId;
  final DeviceAssociationStore _store;
  final Duration Function() _elapsed;
  final _random = Random.secure();
  _LiveSession? _pending;
  Timer? _timer;
  String? _lastCode;
  String status = 'idle';

  static Duration Function() _monotonic() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  bool get _validPhone => _associationUuid(phoneInstallationId);

  DeviceAssociationView _read() =>
      _store.read(phoneInstallationId: phoneInstallationId);

  String? get code => _pending?.code;
  String? get sessionId => _pending?.id;
  bool get canConfirm => _pending?.watch != null && _pending?.approved == false;
  bool get canCancel => _pending != null && !_pending!.approved;
  bool get replacing => _pending != null && _read().paired;

  String? get associatedWatch {
    final view = _read();
    return view.paired ? view.record!.watchInstallationId : null;
  }

  String? get activeSessionId {
    final view = _read();
    return view.paired ? view.record!.associationId : null;
  }

  String get associationState {
    if (!_validPhone) return 'uncertain';
    final view = _read();
    if (view.uncertain) return 'uncertain';
    if (view.paired) return 'associated';
    if (view.revoked) return 'revoked';
    return 'unpaired';
  }

  @override
  VerifiedWatchAssociation? readVerifiedAssociation() =>
      _store.readVerified(phoneInstallationId: phoneInstallationId);

  @override
  String get associationFailure {
    if (!_validPhone) return 'association-installation';
    final view = _read();
    if (view.uncertain) return 'association-storage';
    if (view.revoked) return 'association-revoked';
    if (view.paired) return 'association-mismatch';
    return _pending == null ? 'association-absent' : 'association-pending';
  }

  void markUnavailable() => _change('offline');

  /// A bound listener is not proof that the Watch can reach it.
  void markListenerReady() {
    if (status == 'offline') _change('idle');
  }

  void verify() {
    final view = _read();
    if (view.paired || view.revoked) _change('checking');
  }

  void restore() {
    final view = _read();
    if (view.uncertain) {
      status = 'storage';
    } else if (status == 'storage') {
      status = 'idle';
    }
    notifyListeners();
  }

  bool start({bool replace = false, bool recover = false}) {
    _expire();
    if (_pending != null || !_validPhone || (replace && recover)) return false;
    final view = _read();
    if (view.uncertain) {
      if (!recover) return false;
    } else if (recover || (replace && !view.paired)) {
      return false;
    }
    String next;
    do {
      next = List.generate(
        5,
        (_) => visualPairAlphabet[_random.nextInt(visualPairAlphabet.length)],
      ).join();
    } while (next == _lastCode);
    _lastCode = next;
    _pending = _LiveSession(
      const Uuid().v4(),
      next,
      _elapsed() + visualPairLifetime,
    );
    _timer?.cancel();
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

  /// Explicit local unpair. The peer learns the same tuple on reconcile.
  bool unpair({required String sessionId}) {
    final view = _read();
    final record = view.record;
    if (view.uncertain || record == null || record.associationId != sessionId) {
      return false;
    }
    if (!record.paired) return true;
    if (!_store.commit(record.revoked())) {
      _change('storage');
      return false;
    }
    // Explicit local unpair supersedes any live replacement approval.
    // A delayed ACK must not reconnect after the user just disconnected.
    _end('unpaired');
    return true;
  }

  Map<String, Object?> handle(Map<String, Object?>? body) {
    if (body == null) return _refuse('message');
    if (body['protocolVersion'] != 2) return _refuse('protocol-version');
    return switch (body['operation']) {
      'pair.visual.poll' => _poll(body),
      'pair.visual.ack' => _ack(body),
      'pair.visual.reconcile' => _reconcile(body),
      _ => _refuse('operation'),
    };
  }

  Map<String, Object?> _poll(Map<String, Object?> body) {
    _expire();
    const discovery = {
      'protocolVersion',
      'operation',
      'watchInstallationId',
    };
    const staged = {
      'protocolVersion',
      'operation',
      'sessionId',
      'phoneInstallationId',
      'watchInstallationId',
      'code',
    };
    final discoveryOnly = _exact(body, discovery);
    if (!discoveryOnly && !_exact(body, staged)) return _refuse('message');
    final watch = body['watchInstallationId'];
    if (!_associationUuid(watch) || watch == phoneInstallationId) {
      return _refuse('identity');
    }
    if (!_validPhone) return _refuse('association-installation');
    final pending = _pending;
    if (!discoveryOnly) {
      if (body['phoneInstallationId'] != phoneInstallationId) {
        return _refuse('identity');
      }
      if (!_associationUuid(body['sessionId']) ||
          !_comparisonCode(body['code'])) {
        return _refuse('message');
      }
      if (pending == null ||
          pending.id != body['sessionId'] ||
          pending.code != body['code']) {
        return _refuse('session-expired');
      }
      if (pending.watch != null && pending.watch != watch) {
        return _refuse('candidate');
      }
    } else if (pending == null) {
      return _refuse('session-expired');
    } else if (pending.watch != null && pending.watch != watch) {
      return _refuse('candidate');
    }
    return _offer(watch as String);
  }

  Map<String, Object?> _offer(String watch) {
    final pending = _pending;
    if (pending == null) return _refuse('session-expired');
    pending.watch ??= watch;
    if (status == 'waiting') _change('compare');
    final remaining = (pending.deadline - _elapsed()).inMilliseconds;
    if (remaining < 1 || remaining > 60000) {
      _end('expired');
      return _refuse('session-expired');
    }
    return {
      'ok': true,
      'disposition': 'prepared',
      'visual': {
        'sessionId': pending.id,
        'phoneInstallationId': phoneInstallationId,
        'watchInstallationId': pending.watch,
        'code': pending.code,
        'phase': pending.approved ? 'approved' : 'compare',
        'remainingMs': remaining,
      },
    };
  }

  Map<String, Object?> _ack(Map<String, Object?> body) {
    _expire();
    const keys = {
      'protocolVersion',
      'operation',
      'sessionId',
      'phoneInstallationId',
      'watchInstallationId',
    };
    if (!_exact(body, keys)) return _refuse('message');
    final session = body['sessionId'];
    final phone = body['phoneInstallationId'];
    final watch = body['watchInstallationId'];
    if (!_associationUuid(session) ||
        !_associationUuid(phone) ||
        !_associationUuid(watch)) {
      return _refuse('message');
    }
    if (phone != phoneInstallationId || watch == phone) {
      return _refuse('identity');
    }
    final view = _read();
    final current = view.record;
    if (view.paired &&
        current!.associationId == session &&
        current.watchInstallationId == watch) {
      return _verified(current);
    }
    if (view.revoked &&
        current!.associationId == session &&
        current.watchInstallationId == watch) {
      return _refuse('association-revoked');
    }
    if (view.uncertain && _pending?.id != session) {
      return _refuse('association-storage');
    }
    final pending = _pending;
    if (pending == null || pending.id != session) {
      return _refuse('session-expired');
    }
    if (!pending.approved) return _refuse('session');
    if (pending.watch != watch) return _refuse('candidate');
    final saved = DeviceAssociationRecord(
      associationId: pending.id,
      phoneInstallationId: phoneInstallationId,
      watchInstallationId: pending.watch!,
      paired: true,
    );
    if (!_store.commit(saved)) {
      final landed = _read();
      final record = landed.record;
      if (!landed.paired ||
          record == null ||
          record.associationId != saved.associationId ||
          record.watchInstallationId != saved.watchInstallationId) {
        if (landed.uncertain) _change('storage');
        return _refuse(landed.uncertain ? 'association-storage' : 'storage');
      }
    }
    _end('verified');
    return _verified(saved);
  }

  Map<String, Object?> _reconcile(Map<String, Object?> body) {
    _expire();
    const keys = {
      'protocolVersion',
      'operation',
      'sessionId',
      'phoneInstallationId',
      'watchInstallationId',
      'revoked',
    };
    if (!_exact(body, keys) || body['revoked'] is! bool) {
      return _refuse('message');
    }
    final session = body['sessionId'];
    final phone = body['phoneInstallationId'];
    final watch = body['watchInstallationId'];
    if (!_associationUuid(session) ||
        !_associationUuid(phone) ||
        !_associationUuid(watch)) {
      return _refuse('message');
    }
    if (phone != phoneInstallationId || watch == phone) {
      return _refuse('identity');
    }
    final view = _read();
    if (view.uncertain) return _refuse('association-storage');
    final record = view.record;
    if (record == null) return _refuse('association-absent');
    if (record.associationId != session ||
        record.watchInstallationId != watch) {
      return _refuse('association-mismatch');
    }
    if (body['revoked'] == true && record.paired) {
      final revoked = record.revoked();
      if (!_store.commit(revoked)) return _refuse('storage');
      if (_pending == null) {
        _change('unpaired');
      } else {
        notifyListeners();
      }
      return _reconciled(revoked, revoked: true);
    }
    final revoked = !record.paired;
    if (!revoked && status == 'checking') _change('verified');
    if (revoked && status == 'checking' && _pending == null) {
      _change('unpaired');
    }
    return _reconciled(record, revoked: revoked);
  }

  Map<String, Object?> _verified(DeviceAssociationRecord record) {
    if (_pending?.id == record.associationId) _end('verified');
    return {
      'ok': true,
      'disposition': 'verified',
      'sessionId': record.associationId,
      'phoneInstallationId': record.phoneInstallationId,
      'watchInstallationId': record.watchInstallationId,
    };
  }

  Map<String, Object?> _reconciled(
    DeviceAssociationRecord record, {
    required bool revoked,
  }) =>
      {
        'ok': true,
        'disposition': 'verified',
        'sessionId': record.associationId,
        'phoneInstallationId': record.phoneInstallationId,
        'watchInstallationId': record.watchInstallationId,
        'revoked': revoked,
      };

  bool _exact(Map<String, Object?> body, Set<String> keys) =>
      body.length == keys.length && body.keys.every(keys.contains);

  Map<String, Object?> _refuse(String reason) => {
        'ok': false,
        'disposition': 'refused',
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
