part of 'match_summary_page.dart';

m.Sides _sides(MatchReview r, AppLocalizations l) => (
      m.Side(homeLabel(r.match, l), r.preparation?.homeKit),
      m.Side(awayLabel(r.match, l), r.preparation?.awayKit)
    );
String _role(MatchReview r, AppLocalizations l) =>
    switch (r.preparation?.role) {
      null => m.dash,
      RefereeRole.referee => l.mViewMain,
      final role => refereeRoleLabel(role, l)
    };

class _ReviewPage extends StatefulWidget {
  const _ReviewPage(this.review, this.lines, this.store, this.report, this.data,
      this.preview);
  final ui.Summary data;
  final bool preview;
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

  ui.Operation state = ui.Operation.idle;
  Future<bool> persist({bool approve = false}) async {
    if (busy) return false;
    final l = AppLocalizations.of(context);
    setState(() => busy = true);
    try {
      final fresh = await MatchReview.detail(
          AppScope.of(context), widget.review.match.matchId);
      if (!mounted) return false;
      if (fresh == null ||
          reportKey(fresh) != version ||
          (approve && !canApprove(fresh))) {
        throw StateError('Stale');
      }
      saved = widget.store
          .save(saved, notes.text, approveVersion: approve ? version : null);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(approve ? l.fmApproved : l.fmSaved)));
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.fmChanged)));
      }
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool get approved => canApprove(widget.review) && saved.matches(version);

  Future<void> _export() async {
    if (busy || notes.text != saved.notes) return;
    setState(() {
      busy = true;
      state = ui.Operation.working;
    });
    final l = AppLocalizations.of(context), r = widget.review, m = r.match;
    final approvalLabel = approved ? l.fmApproved : l.fmDraft;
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
    try {
      final fresh = await MatchReview.detail(AppScope.of(context), m.matchId);
      if (!mounted) return;
      if (fresh == null ||
          reportKey(fresh) != version ||
          widget.store.read().encode(m.matchId) != saved.encode(m.matchId)) {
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
                          state: approvalLabel,
                          fixture: fixture,
                          facts: facts,
                          timeline: l.matchEvents,
                          events: widget.lines.isEmpty
                              ? [l.matchNoEvents]
                              : widget.lines,
                          notesLabel: l.fmNotes,
                          notes: saved.notes,
                          format: format)))));
      if (mounted) setState(() => state = ui.Operation.idle);
    } catch (_) {
      if (mounted) setState(() => state = ui.Operation.failed);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.fmChanged)));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _approve() async {
    if (busy || !canApprove(widget.review) || notes.text != saved.notes) return;
    final l = AppLocalizations.of(context);
    var phase = ui.Operation.idle;
    await Navigator.push<void>(
        context,
        MaterialPageRoute(
            builder: (c) => StatefulBuilder(
                builder: (c, update) => PopScope(
                    canPop: phase != ui.Operation.working,
                    child: ui.approval(l, widget.data,
                        notes: saved.notes,
                        state: phase,
                        more: () => _more(c),
                        approve: () async {
                          if (busy || phase == ui.Operation.working) return;
                          update(() => phase = ui.Operation.working);
                          final ok = await persist(approve: true);
                          if (!c.mounted) return;
                          if (ok) {
                            Navigator.pop(c);
                          } else {
                            update(() => phase = ui.Operation.failed);
                          }
                        })))));
  }

  Future<void> _preview() async {
    if (busy || notes.text != saved.notes) return;
    await Navigator.push<void>(
        context,
        MaterialPageRoute(
            builder: (_) => _ReviewPage(widget.review, widget.lines,
                widget.store, saved, widget.data, true)));
  }

  void _more(BuildContext c) {
    final l = AppLocalizations.of(c);
    m.menu(c, {
      l.matchEvents: () => m.info(c, l.matchEvents,
          widget.lines.isEmpty ? l.matchNoEvents : widget.lines.join('\n\n')),
      l.mViewApproval: () => m.info(c, l.mViewApproval, l.fmApprovalRule),
      l.fmPdf: () => m.info(c, l.fmPdf, l.fmPrivacy),
      if (!widget.preview && notes.text == saved.notes && !busy)
        l.mViewPreviewAction: _preview
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context), dirty = notes.text != saved.notes;
    if (widget.preview) {
      return ui.preview(l, widget.data,
          notes: saved.notes,
          approved: approved,
          state: state,
          more: () => _more(context),
          export: _export);
    }
    return ui.review(l, widget.data,
        notes: notes,
        eligible: canApprove(widget.review),
        approved: approved && !dirty,
        busy: busy,
        more: () => _more(context),
        change: (_) => setState(() {}),
        next: () async {
          if (dirty) return;
          if (approved) {
            await _preview();
          } else {
            await _approve();
          }
        },
        save: () => persist(),
        dirty: dirty);
  }
}

class _LastStatus extends StatelessWidget {
  const _LastStatus(this.review);
  final MatchReview review;
  @override
  Widget build(BuildContext context) {
    final sync = AppScope.of(context).sync, l = AppLocalizations.of(context);
    return ListenableBuilder(
        listenable: sync,
        builder: (c, _) {
          final snap = sync.inventory?.snapshot;
          final row = (snap?['matches'] as List?)
              ?.where((e) => e['id'] == review.match.matchId)
              .firstOrNull;
          final status = row?['status'];
          final when = status == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(snap!['received']);
          final historic =
              when != null && !DateUtils.isSameDay(when, DateTime.now());
          final conflict = review.recordConflict || review.uncertainHistory;
          final waiting =
              status?['phase'] == 'FULL_TIME' && review.displayScore == null;
          final phase = conflict
              ? l.mViewConflict
              : switch (status?['phase']) {
                  'HALF_TIME' => l.mViewBreak,
                  'FULL_TIME' => l.mViewEnded,
                  'FIRST_HALF_PAUSED' || 'SECOND_HALF_PAUSED' => l.watchPaused,
                  'FIRST_HALF_SUSPENDED' ||
                  'SECOND_HALF_SUSPENDED' =>
                    l.mViewSuspended,
                  'FIRST_HALF_RUNNING' ||
                  'SECOND_HALF_RUNNING' =>
                    l.mViewPlaying,
                  _ => l.mViewUnknown
                };
          void devices() {
            Navigator.pushNamed(c, AppRouter.devicesSyncPath);
          }

          return ui.lastStatus(l,
              sides: _sides(review, l),
              source: when == null
                  ? l.mViewNoStatus
                  : m.compose([
                      l.mViewReceived,
                      if (historic) m.date(when, l),
                      formatMobileTime(c, TimeOfDay.fromDateTime(when))
                    ]),
              phase: phase,
              time: conflict || waiting ? m.dash : status?['time'] ?? m.dash,
              explanation: conflict
                  ? l.mViewVerify
                  : waiting
                      ? l.mViewPending
                      : status == null
                          ? l.mViewUnknownHint
                          : historic
                              ? l.mViewOld
                              : l.mViewSnapshot,
              more: () => m.menu(c, {
                    if (status != null)
                      l.fmStatus: () => m.info(
                          c,
                          l.fmStatus,
                          m.compose([
                            _period(l, status['period']),
                            "${status['home']} – ${status['away']}",
                            status['time'],
                            l.fmSnapshot
                          ])),
                    l.accountSync: devices
                  }),
              button: conflict ? l.mViewDetails : null,
              back: conflict ? devices : () => Navigator.pop(c));
        });
  }
}
