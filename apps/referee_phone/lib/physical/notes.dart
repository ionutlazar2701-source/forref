import 'dart:convert';
import 'dart:io';
import 'package:sqlite3/sqlite3.dart' show sqlite3, OpenMode;
import 'session.dart';
import 'metrics.dart';

typedef Fields = Map<String, String>;
String day(DateTime d) => d.toIso8601String().substring(0, 10);

class Observation {
  Observation(this.key, this.at, this.fields);
  final String key;
  final int at;
  final Fields fields;
  double? value(String name) => double.tryParse(fields[name] ?? '');
  double? get established =>
      fields['hrMaxSource'] == 'measured' ? value('hrMax') : null;
  double? load(Session session) => value('rpe') == null || session.span <= 0
      ? null
      : value('rpe')! * session.span / 60000;
}

/// Local append-only questionnaire history. Not in sporting storage or PDFs.
class Notebook {
  Notebook(this.root);
  final Directory? root;
  List<Observation> rows = [];
  bool failed = false;
  String get path => '${root!.path}/forref_physical_v1.sqlite';
  void read() {
    try {
      if (root == null) {
        failed = true;
        return;
      }
      if (!File(path).existsSync()) return;
      final db = sqlite3.open(path, mode: OpenMode.readOnly);
      try {
        rows = [
          for (final row in db.select('SELECT * FROM notes ORDER BY seq DESC'))
            Observation(
                row['scope'] as String,
                row['created'] as int,
                (jsonDecode(row['payload'] as String) as Map)
                    .cast<String, String>())
        ];
        failed = false;
      } finally {
        db.close();
      }
    } on Object {
      failed = true;
    }
  }

  bool save(String key, Fields values) {
    if (root == null || failed) return false;
    try {
      final db = sqlite3.open(path);
      try {
        db.execute(
            'CREATE TABLE IF NOT EXISTS notes(seq INTEGER PRIMARY KEY,scope TEXT NOT NULL,created INTEGER NOT NULL,payload TEXT NOT NULL)');
        db.execute('INSERT INTO notes(scope,created,payload) VALUES(?,?,?)',
            [key, DateTime.now().millisecondsSinceEpoch, jsonEncode(values)]);
      } finally {
        db.close();
      }
      read();
      return !failed;
    } on Object {
      return false;
    }
  }

  Observation? latest(String key) =>
      rows.where((r) => r.key == key).firstOrNull;
  Iterable<Observation> get refs => rows.where((r) => r.key == 'profile');
  Observation? reference(DateTime? at) {
    if (at == null) return null;
    Observation? best;
    for (final r in refs) {
      final d = r.fields['date']!;
      if (d.compareTo(day(at)) <= 0 &&
          (best == null || d.compareTo(best.fields['date']!) > 0)) {
        best = r;
      }
    }
    return best;
  }
}

class Review {
  Review(this.s, this.notes)
      : ref = notes.reference(s.date),
        rpe = notes.latest('rpe/${s.key}'),
        context = notes.latest('context/${s.key}')?.fields ?? {},
        test = notes.latest('test/${s.key}')?.fields ?? {};
  final Session s;
  final Notebook notes;
  final Observation? ref, rpe;
  final Fields context, test;
  late final m = Metrics(s, reference: ref?.established);
  late final stages = {
    for (final p in [...s.phases, ...s.splits])
      p: Metrics(s, reference: ref?.established, phase: p)
  };
  String recoveryContext(Phase p) =>
      notes.latest('recovery/${p.from}-${p.to}/${s.key}')?.fields['recovery'] ??
      context['recovery'] ??
      'unknown';
  late final recoveries = [
    for (final p in s.phases.where((p) => p.recovery))
      Recovery(s, p, reportedInterruption: recoveryContext(p) == "interrupted")
  ];
  String? get protocol => test['protocol'] == null
      ? null
      : '${test["protocol"]} · v${test["version"]}';
  late final Metrics? evaluation = () {
    if (protocol == null) return null;
    final a = double.tryParse(test['from'] ?? '');
    final b = double.tryParse(test['to'] ?? '');
    if (a == null || b == null || a < 0 || b <= a || b * 1000 > s.span) {
      return null;
    }
    return Metrics(s,
        phase: Phase('evaluation', (a * 1000).round(), (b * 1000).round()),
        reference: ref?.established);
  }();
  String get source =>
      '${s.train ? "TRAIN" : "OFFICIATE"} · ${s.device.isEmpty ? "?" : s.device} · ${s.legacy ? "legacy" : "v1"}';
  String get conditionKey => [
        s.role ?? context['role'],
        s.level ?? context['level'],
        context['type'],
        context['objective'],
        context['surface'],
        context['environment'],
        context['temp'],
        context['humidity'],
        test['from'],
        test['to'],
        context['fatigue'],
        context['readiness'],
        context['sleep'],
        for (final p in s.phases.where((p) => p.recovery)) recoveryContext(p)
      ].map((v) => v ?? '—').join(' / ');
}
