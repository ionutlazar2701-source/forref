import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../matches/match_review.dart';

String _key(Object value) =>
    sha256.convert(utf8.encode(jsonEncode(value))).toString();

bool canApprove(MatchReview r) {
  if (r.recordConflict ||
      r.uncertainHistory ||
      r.abandoned ||
      r.displayScore == null) {
    return false;
  }
  if (r.usesWatch) {
    final w = r.watch!;
    return !w.interrupted &&
        w.periods.isNotEmpty &&
        w.periods.every((p) => p.elapsedMs != null) &&
        w.events.isNotEmpty &&
        w.events.last.action == 'FINISH' &&
        !w.events.any((e) =>
            e.action.endsWith('_AT_LIMIT') ||
            (e.phase == 'PLAY' && e.clockMs == null));
  }
  return r.officialHistory && r.temporal.matchNormallyEnded && r.watch == null;
}

String reportKey(MatchReview r) {
  final m = r.match;
  return _key([
    1,
    m.matchId,
    m.date,
    m.teams.home.name,
    m.teams.away.name,
    m.competition,
    m.venue,
    r.preparation?.kickoffMinutes,
    r.preparation?.role?.name,
    m.crew.referee?.name,
    m.crew.assistant1?.name,
    m.crew.assistant2?.name,
    m.crew.fourthOfficial?.name,
    r.displayScore?.$1,
    r.displayScore?.$2,
    r.watch?.version,
    r.officialHistory,
    r.uncertainHistory,
    r.recordConflict,
    r.abandoned,
    if (!r.usesWatch)
      for (final e in r.events)
        [
          e.kind.name,
          e.teamId,
          e.minute,
          e.transition?.name,
          e.details,
          e.secondCaution,
          e.incomplete
        ]
  ]);
}

class PersonalReport {
  const PersonalReport({this.notes = '', this.approved});
  final String notes;
  final String? approved;
  bool matches(String version) => approved == _key([version, notes]);
  String encode(String id) =>
      jsonEncode({'id': id, 'notes': notes, 'approved': approved});
}

class ReportStore {
  ReportStore(Directory root, this.id)
      : file = File('${root.path}/reviews/${_key(id)}.json');
  final String id;
  final File file;
  PersonalReport read() {
    if (!file.existsSync()) return const PersonalReport();
    final map = jsonDecode(file.readAsStringSync());
    if (map['id'] != id) throw const FormatException();
    return PersonalReport(
        notes: map['notes'] as String, approved: map['approved'] as String?);
  }

  PersonalReport save(PersonalReport previous, String text,
      {String? approveVersion}) {
    if (read().encode(id) != previous.encode(id) || text.length > 4000) {
      throw StateError('Report changed');
    }
    final current = PersonalReport(
        notes: text,
        approved: approveVersion != null
            ? _key([approveVersion, text])
            : text == previous.notes
                ? previous.approved
                : null);
    file.parent.createSync(recursive: true);
    final temp = File('${file.path}.tmp');
    temp.writeAsStringSync(current.encode(id), flush: true);
    temp.renameSync(file.path);
    return read();
  }
}

Future<Uint8List> renderReport(
    {required String title,
    required String state,
    required String fixture,
    required List<String> facts,
    required String timeline,
    required List<String> events,
    required String notesLabel,
    required String notes,
    required PdfPageFormat format}) async {
  final normal = pw.Font.ttf(
      await rootBundle.load('assets/performance/inter-regular.ttf'));
  final bold =
      pw.Font.ttf(await rootBundle.load('assets/performance/inter-bold.ttf'));
  final pdf =
      pw.Document(theme: pw.ThemeData.withFont(base: normal, bold: bold));
  final ink = PdfColor.fromHex('#101818');
  final deep = PdfColor.fromHex('#197A76');
  pw.Widget heading(String text) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 10),
      child: pw.Text(text,
          style: pw.TextStyle(font: bold, fontSize: 13, color: deep)));
  pdf.addPage(pw.MultiPage(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(36),
      maxPages: 250,
      header: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 16),
          padding: const pw.EdgeInsets.all(10),
          color: ink,
          child: pw.Text('FORREF   /   $title   ·   $state',
              style: pw.TextStyle(font: bold, color: PdfColors.white))),
      footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('${context.pageNumber} / ${context.pagesCount}')),
      build: (context) => [
            pw.Text(fixture, style: pw.TextStyle(font: bold, fontSize: 19)),
            for (final fact in facts) pw.Text(fact),
            heading(timeline),
            for (final event in events) ...[
              pw.Divider(color: PdfColors.grey300),
              pw.Text(event, style: const pw.TextStyle(fontSize: 10))
            ],
            heading(notesLabel),
            pw.Text(notes),
          ]));
  return pdf.save();
}
