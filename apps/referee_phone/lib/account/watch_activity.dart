import 'dart:convert';
import 'dart:io';

enum WatchActivityKind {
  matchOffer,
  matchPrepared,
  matchStored,
  rehearsalReceived,
  trainingOffer,
  trainingStored,
  trainingReceived,
  associationVerified,
}

enum WatchActivityOutcome {
  pending,
  prepared,
  stored,
  received,
  confirmed,
  unavailable
}

class WatchActivity {
  const WatchActivity({
    required this.kind,
    required this.outcome,
    required this.at,
    required this.association,
    required this.installation,
    this.entity,
    this.revision,
  });

  final WatchActivityKind kind;
  final WatchActivityOutcome outcome;
  final DateTime at;
  final String association, installation;
  final String? entity, revision;

  bool get confirmsCommunication => switch (outcome) {
        WatchActivityOutcome.prepared ||
        WatchActivityOutcome.stored ||
        WatchActivityOutcome.received ||
        WatchActivityOutcome.confirmed =>
          true,
        WatchActivityOutcome.pending ||
        WatchActivityOutcome.unavailable =>
          false,
      };

  Map<String, Object?> toJson() => {
        'kind': kind.name,
        'outcome': outcome.name,
        'at': at.toUtc().toIso8601String(),
        'association': association,
        'installation': installation,
        'entity': entity,
        'revision': revision,
      };

  factory WatchActivity.fromJson(Object? row) {
    if (row is! Map<String, Object?> ||
        row['kind'] is! String ||
        row['outcome'] is! String ||
        row['at'] is! String ||
        row['association'] is! String ||
        row['installation'] is! String ||
        row['entity'] != null && row['entity'] is! String ||
        row['revision'] != null && row['revision'] is! String) {
      throw const FormatException('Unknown transfer evidence');
    }
    try {
      return WatchActivity(
        kind: WatchActivityKind.values.byName(row['kind'] as String),
        outcome: WatchActivityOutcome.values.byName(row['outcome'] as String),
        at: DateTime.parse(row['at'] as String),
        association: row['association'] as String,
        installation: row['installation'] as String,
        entity: row['entity'] as String?,
        revision: row['revision'] as String?,
      );
    } on ArgumentError {
      throw const FormatException('Unknown transfer evidence');
    }
  }
}

/// Local UI history of accepted observations. It never authorizes or
/// acknowledges transport, sporting records or device retirement.
class WatchActivityStore {
  WatchActivityStore(Directory root) : _file = File('${root.path}/$fileName');
  static const fileName = 'forref_watch_activity_v1.json';
  final File _file;

  List<WatchActivity> read() {
    if (!_file.existsSync()) return [];
    final value = jsonDecode(_file.readAsStringSync());
    if (value is! List) {
      throw const FormatException('Unreadable transfer history');
    }
    return value.map(WatchActivity.fromJson).toList();
  }

  bool observe(WatchActivity event) {
    try {
      final rows = read();
      if ((event.kind == WatchActivityKind.trainingStored ||
              event.kind == WatchActivityKind.trainingReceived ||
              event.kind == WatchActivityKind.matchStored ||
              event.kind == WatchActivityKind.rehearsalReceived ||
              event.kind == WatchActivityKind.matchPrepared) &&
          rows.any((row) =>
              row.kind == event.kind &&
              row.association == event.association &&
              row.installation == event.installation &&
              row.entity == event.entity &&
              row.revision == event.revision)) {
        return true;
      }
      final text =
          jsonEncode([event.toJson(), for (final row in rows) row.toJson()]);
      final pending = File('${_file.path}.tmp');
      pending.writeAsStringSync(text, flush: true);
      if (pending.readAsStringSync() != text) return false;
      pending.renameSync(_file.path);
      return _file.readAsStringSync() == text;
    } on Exception {
      return false;
    }
  }
}
