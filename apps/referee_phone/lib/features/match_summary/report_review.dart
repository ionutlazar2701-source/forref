part of 'match_summary_page.dart';

class _ReviewLink extends StatefulWidget {
  const _ReviewLink({required this.review, required this.lines});
  final MatchReview review;
  final List<String> lines;
  @override
  State<_ReviewLink> createState() => _ReviewLinkState();
}

class _ReviewLinkState extends State<_ReviewLink> {
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final root = AppScope.of(context).storageRoot;
    final r = widget.review;
    final store = root == null ? null : ReportStore(root, r.match.matchId);
    PersonalReport? current;
    try {
      current = store?.read();
    } catch (_) {
      return Text(l.dataUncertain);
    }
    if (store == null || current == null) return Text(l.dataUnavailable);
    final report = current;
    return ListTile(
        leading: const Icon(Icons.fact_check_outlined),
        title: Text(l.fmReview),
        subtitle: Text(canApprove(r) && report.matches(reportKey(r))
            ? l.fmApproved
            : l.fmDraft),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          await Navigator.push<void>(
              context,
              MaterialPageRoute(
                  builder: (_) => _ReviewPage(r, widget.lines, store, report)));
          if (mounted) setState(() {});
        });
  }
}

class _ReviewPage extends StatefulWidget {
  const _ReviewPage(this.review, this.lines, this.store, this.report);
  final MatchReview review;
  final List<String> lines;
  final ReportStore store;
  final PersonalReport report;
  @override
  State<_ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<_ReviewPage> {
  late final notes = TextEditingController(text: widget.report.notes);
  late PersonalReport saved = widget.report;
  late final version = reportKey(widget.review);
  bool busy = false;
  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  Future<void> persist({bool approve = false}) async {
    if (busy) return;
    final l = AppLocalizations.of(context);
    setState(() => busy = true);
    try {
      final fresh = await MatchReview.detail(
          AppScope.of(context), widget.review.match.matchId);
      if (!mounted) return;
      if (fresh == null ||
          reportKey(fresh) != version ||
          (approve && !canApprove(fresh))) {
        throw StateError('Stale');
      }
      saved = widget.store
          .save(saved, notes.text, approveVersion: approve ? version : null);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(approve ? l.fmApproved : l.fmSaved)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.fmChanged)));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final r = widget.review;
    final m = r.match;
    final dirty = notes.text != saved.notes;
    final approved = canApprove(r) && saved.matches(version);
    final state = approved ? l.fmApproved : l.fmDraft;
    final fixture =
        '${homeLabel(m, l)}  ${r.displayScore == null ? '–' : _score(r.displayScore!)}  ${awayLabel(m, l)}';
    final facts = [
      m.date,
      if (m.competition != null) m.competition!,
      if (m.venue != null) m.venue!,
      reviewStatus(r, l),
      if (r.usesWatch) l.watchJournal,
      for (final a in [
        (l.crewReferee, m.crew.referee),
        (l.crewAr1, m.crew.assistant1),
        (l.crewAr2, m.crew.assistant2),
        (l.crewFourth, m.crew.fourthOfficial)
      ])
        if (a.$2 != null) '${a.$1} · ${a.$2!.name}'
    ];
    return Scaffold(
        appBar: AppBar(title: Text(l.fmReview)),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Text(l.fmReview.toUpperCase(), style: display),
          const SizedBox(height: 16),
          PrecisionPanel(label: state, children: [
            Text(fixture, style: display.copyWith(fontSize: 26)),
            Text(reviewStatus(r, l))
          ]),
          ExpansionTile(title: Text(l.matchEvents), children: [
            for (final line in widget.lines) ListTile(title: Text(line))
          ]),
          const SizedBox(height: 16),
          TextField(
              controller: notes,
              onChanged: (_) => setState(() {}),
              enabled: !busy,
              maxLength: 4000,
              minLines: 4,
              maxLines: 10,
              decoration: InputDecoration(
                  labelText: l.fmNotes, alignLabelWithHint: true)),
          FilledButton(
              onPressed: busy || !dirty ? null : () => persist(),
              child: Text(l.fmSave)),
          const SizedBox(height: 16),
          Text(l.fmApprovalRule),
          if (!approved)
            OutlinedButton(
                onPressed: dirty || busy || !canApprove(r)
                    ? null
                    : () async {
                        final yes = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                                builder: (ctx) => Scaffold(
                                    appBar: AppBar(title: Text(l.fmApprove)),
                                    body: ListView(
                                        padding: const EdgeInsets.all(20),
                                        children: [
                                          PrecisionPanel(
                                              label: l.matchReport,
                                              children: [
                                                Text(fixture, style: display)
                                              ]),
                                          const SizedBox(height: 16),
                                          Text(l.fmApprovalRule),
                                          ListTile(
                                              title: Text(l.fmNotes),
                                              subtitle: Text(saved.notes)),
                                          Text(l.fmChecked),
                                          const SizedBox(height: 16),
                                          FilledButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx, true),
                                              child: Text(l.fmApprove))
                                        ]))));
                        if (yes == true && mounted) {
                          await persist(approve: true);
                        }
                      },
                child: Text(l.fmApprove)),
          const SizedBox(height: 16),
          Text(l.fmPrivacy),
          FilledButton.icon(
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: Text(l.fmPdf),
              onPressed: busy || dirty
                  ? null
                  : () async {
                      setState(() => busy = true);
                      try {
                        final fresh = await MatchReview.detail(
                            AppScope.of(context), m.matchId);
                        if (!context.mounted) return;
                        if (fresh == null ||
                            reportKey(fresh) != version ||
                            widget.store.read().encode(m.matchId) !=
                                saved.encode(m.matchId)) {
                          throw StateError('Changed');
                        }
                        await Navigator.push<void>(
                            context,
                            MaterialPageRoute(
                                builder: (ctx) => Scaffold(
                                    appBar: AppBar(title: Text(l.fmPdf)),
                                    body: PdfPreview(
                                        pdfFileName: 'FORREF-${m.date}.pdf',
                                        canChangeOrientation: false,
                                        canChangePageFormat: false,
                                        canDebug: false,
                                        build: (format) => renderReport(
                                            title: l.matchReport,
                                            state: state,
                                            fixture: fixture,
                                            facts: facts,
                                            timeline: l.matchEvents,
                                            events: widget.lines.isEmpty
                                                ? [l.matchNoEvents]
                                                : widget.lines,
                                            notesLabel: l.fmNotes,
                                            notes: saved.notes,
                                            format: format)))));
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(l.fmChanged)));
                        }
                      } finally {
                        if (mounted) setState(() => busy = false);
                      }
                    })
        ]));
  }
}

class _LastStatus extends StatelessWidget {
  const _LastStatus(this.review);
  final MatchReview review;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final sync = AppScope.of(context).sync;
    return ListenableBuilder(
        listenable: sync,
        builder: (ctx, _) {
          final snapshot = sync.inventory?.snapshot;
          final row = (snapshot?['matches'] as List?)
              ?.where((r) => r['id'] == review.match.matchId)
              .firstOrNull;
          final status = row?['status'];
          if (status == null) {
            return ListTile(
                title: Text(l.fmStatus), subtitle: Text(l.fmNoStatus));
          }
          final when =
              DateTime.fromMillisecondsSinceEpoch(snapshot!['received']);
          final phase = switch (status['phase']) {
            'HALF_TIME' => l.statusHalfTime,
            'FULL_TIME' => l.watchEndRegulation,
            'FIRST_HALF_PAUSED' || 'SECOND_HALF_PAUSED' => l.watchPaused,
            'FIRST_HALF_SUSPENDED' ||
            'SECOND_HALF_SUSPENDED' =>
              l.matchSuspended,
            _ => l.statusLive
          };
          return ListTile(
              title: Text(l.fmStatus),
              subtitle: Text('$phase · ${status['home']} – ${status['away']}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                      builder: (ctx) => Scaffold(
                          appBar: AppBar(title: Text(l.fmStatus)),
                          body: ListView(children: [
                            PrecisionPanel(
                                label:
                                    '${MaterialLocalizations.of(ctx).formatShortDate(when)} · ${formatMobileTime(ctx, TimeOfDay.fromDateTime(when))}',
                                children: [
                                  Text(
                                      '${homeLabel(review.match, l)}  ${status['home']} – ${status['away']}  ${awayLabel(review.match, l)}',
                                      style: display.copyWith(fontSize: 25)),
                                  Text(
                                      '$phase · ${_period(l, status['period'])}'),
                                  Text(status['time'] ?? l.dataUncertain,
                                      style: metric)
                                ]),
                            Padding(
                                padding: const EdgeInsets.all(20),
                                child: Text(l.fmSnapshot))
                          ])))));
        });
  }
}
