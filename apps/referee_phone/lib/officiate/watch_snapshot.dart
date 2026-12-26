import 'dart:convert';
import 'dart:io';
import '../account/account_store.dart';
import 'minimal_watch_association.dart';

typedef JsonRow = Map<String, dynamic>;

/// Read-only device observations. Never replay snapshots into Match Memory.
class WatchSnapshotStore {
  WatchSnapshotStore(this.root, this.peer);
  final Directory root;
  final VerifiedWatchAssociation peer;
  File _file(String kind) =>
      File('${root.path}/forref_$kind-${peer.associationId}.json');
  JsonRow? _load(String kind) {
    final f = _file(kind);
    if (!f.existsSync()) return null;
    final value = jsonDecode(f.readAsStringSync()) as JsonRow;
    if (!owns(value)) throw const FormatException();
    return value;
  }

  bool owns(Map<String, Object?> value) =>
      value['associationId'] == peer.associationId &&
      value['phoneInstallationId'] == peer.phoneInstallationId &&
      value['watchInstallationId'] == peer.watchInstallationId;
  void _save(String kind, JsonRow value) {
    final f = _file(kind);
    final temp = File('${f.path}.tmp');
    temp.writeAsStringSync(
        jsonEncode({
          ...value,
          'associationId': peer.associationId,
          'phoneInstallationId': peer.phoneInstallationId,
          'watchInstallationId': peer.watchInstallationId
        }),
        flush: true);
    temp.renameSync(f.path);
  }

  JsonRow? get snapshot {
    try {
      final s = _load('inventory');
      return s != null && valid(s) && s['received'] is int ? s : null;
    } catch (_) {
      return null;
    }
  }

  JsonRow? get offer {
    try {
      return _load('display')?['value'] as JsonRow?;
    } catch (_) {
      return null;
    }
  }

  void queue(WatchPreferenceDraft draft) =>
      _save('display', {'value': draft.toJson()});
  bool confirmed(WatchPreferenceDraft draft) {
    final current = snapshot?['preferences'];
    return current is Map &&
        draft.toJson().entries.every((p) => current[p.key] == p.value);
  }

  static bool valid(Map<String, Object?> b) {
    final ids = RegExp(r'^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$');
    final hash = RegExp(r'^[a-f0-9]{64}$');
    bool id(Object? x) => x is String && ids.hasMatch(x);
    bool digest(Object? x) => x is String && hash.hasMatch(x);
    bool number(Object? x, int max) => x is int && x >= 0 && x <= max;
    final matches = b['matches'],
        plans = b['plans'],
        recordings = b['recordings'];
    if (!number(b['seq'], 9007199254740991) ||
        b['seq'] == 0 ||
        !id(b['requestId']) ||
        b['complete'] is! bool ||
        matches is! List ||
        plans is! List ||
        recordings is! List) {
      return false;
    }
    final seen = <String>{};
    for (final m in matches) {
      if (m is! Map ||
          !id(m['id']) ||
          !seen.add(m['id'] as String) ||
          !digest(m['hash'])) {
        return false;
      }
      final s = m['status'];
      if (s == null) continue;
      if (s is! Map ||
          !number(s['seq'], 10000) ||
          s['seq'] == 0 ||
          !number(s['period'], 4) ||
          s['period'] == 0 ||
          !number(s['home'], 10000) ||
          !number(s['away'], 10000)) {
        return false;
      }
      if (s['phase'] is! String ||
          !RegExp(r'^(?:(?:FIRST|SECOND)_HALF_(?:RUNNING|PAUSED|SUSPENDED)|HALF_TIME|FULL_TIME)$')
              .hasMatch(s['phase'])) {
        return false;
      }
      if (s['time'] != null &&
          (s['time'] is! String ||
              !RegExp(r'^[0-9:+ ]{3,22}$').hasMatch(s['time']))) {
        return false;
      }
    }
    final summary = b['summary'];
    if (summary != null) {
      if (summary is! Map || summary['transfers'] is! List) {
        return false;
      }
      for (final k in [
        'matchesStored',
        'plansStored',
        'sessionsReceived',
        'sessionsPending'
      ]) {
        if (!number(summary[k], 10000)) {
          return false;
        }
      }
      final transferred = <String>{};
      for (final row in summary['transfers'] as List) {
        if (row is! Map ||
            !seen.contains(row['id']) ||
            !transferred.add(row['id'])) {
          return false;
        }
        if (!['received', 'pending'].contains(row['journal'])) {
          return false;
        }
        for (final key in ['activity', 'warmup']) {
          if (!['received', 'pending', 'absent'].contains(row[key])) {
            return false;
          }
        }
        if (row['journal'] == 'pending' && row['activity'] != 'pending' ||
            row['activity'] == 'pending' && row['warmup'] != 'pending') {
          return false;
        }
        if (b['complete'] == true && row.values.contains('pending')) {
          return false;
        }
      }
      if (b['complete'] == true && summary['sessionsPending'] != 0) {
        return false;
      }
    }
    final p = b['preferences'];
    if (p != null &&
        (p is! Map ||
            !['elapsed', 'remaining'].contains(p['time']) ||
            !['continuous', 'relative'].contains(p['half']) ||
            !['system', 'romanian', 'english'].contains(p['language']))) {
      return false;
    }
    return plans.every(
            (v) => v is List && v.length == 2 && id(v[0]) && digest(v[1])) &&
        recordings.every(id);
  }

  bool accept(Map<String, Object?> body) {
    if (!owns(body) || !valid(body)) return false;
    final old = _load('inventory');
    if (old != null && (old['seq'] as int) >= (body['seq'] as int)) {
      return false;
    }
    for (final m in body['matches'] as List) {
      final prior = (old?['matches'] as List?)
          ?.where((v) => v['id'] == m['id'] && v['hash'] == m['hash'])
          .firstOrNull;
      if (m['status'] != null &&
          prior?['status'] != null &&
          m['status']['seq'] < prior['status']['seq']) {
        return false;
      }
    }
    _save('inventory', {
      for (final k in [
        'seq',
        'requestId',
        'complete',
        'matches',
        'plans',
        'recordings',
        'preferences',
        'summary'
      ])
        k: body[k],
      'received': DateTime.now().millisecondsSinceEpoch
    });
    return true;
  }
}
