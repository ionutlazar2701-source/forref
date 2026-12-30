import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../precision.dart';
import '../matches/match_icons.dart';
import '../matches/match_views.dart' as m;
import '../matches/match_review.dart';
import '../training/training_views.dart' as v;

enum Transfer {
  local,
  sending,
  offline,
  failed,
  waiting,
  stored,
  acknowledged,
  changed
}

Widget details(AppLocalizations l,
    {required m.Sides sides,
    required String day,
    required String date,
    required String competition,
    required String role,
    required int duration,
    required int players,
    required int? officials,
    required Transfer transfer,
    required VoidCallback more,
    required VoidCallback status,
    required ValueChanged<int> view,
    required VoidCallback? edit,
    required VoidCallback? send,
    required VoidCallback warmup,
    String? notice,
    bool scope = true,
    bool draft = false}) {
  final (label, cta) = switch (transfer) {
    Transfer.local => (draft ? l.mViewDraft : l.mViewSaved, l.mViewSend),
    Transfer.sending => (l.mViewSending, l.mViewSendingButton),
    Transfer.offline => (l.mViewDisconnected, l.mViewConnect),
    Transfer.failed => (l.mViewInterrupted, l.mViewRetrySend),
    Transfer.waiting => (l.mViewUnconfirmed, l.mViewCheckSend),
    Transfer.stored => (l.mViewStored, l.mViewResend),
    Transfer.acknowledged => (l.mViewStored, l.mViewCheckTransfer),
    Transfer.changed => (l.mViewDifferentVersions, l.mViewSync)
  };
  final confirmed = transfer == Transfer.stored ||
      transfer == Transfer.acknowledged ||
      transfer == Transfer.changed;
  return v.Screen(
      heading: l.matchDetails,
      headline: l.matchDetails,
      more: more,
      footer: confirmed || !scope
          ? null
          : m.action(cta, send,
              inProgress: transfer == Transfer.sending,
              key: const ValueKey('match-send')),
      children: [
        v.tap(m.banner(sides, day, label, role, competition), status,
            hint: l.mViewMatchStatus),
        v.pad(v.stack([
          m.section(l.mViewSheet),
          m.entry(l.mViewWhen, date, () => view(0), icon: Glyph.calendar),
          m.entry(l.mViewRules, '$duration ${l.mViewMinutes}', () => view(1),
              icon: Glyph.rules),
          m.entry(l.mViewCrew, role, () => view(2), icon: Glyph.crew),
          m.entry(
              l.mViewSquads,
              m.count(players, l.mViewOnePlayer, l.mViewParticipants),
              () => view(3),
              icon: Glyph.shirt),
          m.entry(l.mViewOfficials,
              m.count(officials, l.mViewPerson, l.mViewPeople), () => view(4),
              icon: Glyph.document, last: true)
        ])),
        v.gap(16),
        m.rule(),
        v.pad(v.stack([
          v.gap(16),
          if (confirmed) ...[
            m.status(
                transfer == Transfer.changed
                    ? l.mViewUpdate
                    : transfer == Transfer.stored
                        ? l.mViewAvailable
                        : l.fmStored,
                transfer == Transfer.changed
                    ? l.mViewPrevious
                    : transfer == Transfer.stored
                        ? l.fmStored
                        : l.mViewStoredInfo),
            v.gap(12),
            m.action(cta, send, secondary: true),
            v.gap(12)
          ],
          if (notice != null) ...[v.small(notice, m.warning), v.gap(12)],
          if (edit != null)
            m.action(l.matchEdit, edit, secondary: true)
          else if (scope)
            v.small(l.matchLocked),
          v.gap(12),
          m.entry(l.matchWarmup, l.mViewPlan, warmup,
              icon: Glyph.cone, last: true)
        ]))
      ]);
}

Widget lastStatus(AppLocalizations l,
        {required m.Sides sides,
        required String source,
        required String phase,
        required String time,
        required String explanation,
        required VoidCallback more,
        required VoidCallback back,
        String? button}) =>
    v.Screen(
        heading: l.mViewMatchStatus,
        kicker: l.mViewLastKnown,
        headline: l.mViewMatchStatus,
        more: more,
        children: [
          m.dark([
            m.caption(source),
            v.gap(21),
            m.versus(sides),
            v.gap(25),
            Text(phase, style: m.condensed(28, color: m.white)),
            v.gap(12),
            m.fit(Text(time, style: v.mono(48, color: m.white))),
            v.gap(12),
            v.small(explanation, pale)
          ]),
          v.gap(24),
          v.pad(v.stack([
            m.body(l.mViewWatchOnly),
            v.gap(3),
            m.action(button ?? l.mViewBack, back, secondary: true)
          ]))
        ]);

typedef Moment = ({
  String time,
  String title,
  String description,
  ReviewEventKind kind,
  VoidCallback? open
});
typedef Summary = ({
  m.Sides teams,
  String score,
  String date,
  String role,
  String competition,
  List<Moment> moments
});
typedef Measures = ({
  String? distance,
  String? pulse,
  String? minutes,
  String unit
});
// Some platform font fallbacks have no substitution arrow. Keep its
// direction legible without depending on the installed symbol fonts.
Widget _description(Moment event) {
  final text = event.description;
  if (event.kind != ReviewEventKind.substitution || !text.contains(' → ')) {
    return v.small(text);
  }
  final parts = text.split(' → ');
  return Text.rich(
      TextSpan(children: [
        TextSpan(text: parts.first),
        for (final player in parts.skip(1)) ...[
          WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: symbol(Glyph.arrow, size: 12, color: muted))),
          TextSpan(text: player),
        ]
      ]),
      semanticsLabel: text,
      style: v.type(12, 17.4, color: muted));
}

Widget event(Moment e) => v.tap(
    Container(
        decoration: const BoxDecoration(border: m.end),
        constraints: const BoxConstraints(minHeight: 58.7),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          SizedBox(width: 54, child: m.fit(Text(e.time, style: v.mono(18)))),
          const SizedBox(width: 3),
          Container(
              width: 5,
              height: 32,
              color: switch (e.kind) {
                ReviewEventKind.yellow => const Color(0xffe1ad00),
                ReviewEventKind.red => const Color(0xffc63538),
                ReviewEventKind.substitution => deep,
                _ => ink
              }),
          const SizedBox(width: 14),
          Expanded(
              child: v.stack([
            Text(e.title, style: v.type(14, 20, weight: 700)),
            if (e.description.isNotEmpty) ...[v.gap(2), _description(e)]
          ]))
        ])),
    e.open);
Widget _metrics(AppLocalizations l, Measures measures, VoidCallback physical) {
  Widget metric(String? value, String unit, String title) => Expanded(
          child: v.stack([
        m.fit(Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value ?? m.dash, style: v.mono(29)),
              Text('  $unit', style: v.mono(14))
            ])),
        v.gap(4),
        Text(title, style: v.type(11, 15, color: muted))
      ]));
  Widget separator() => Container(
      width: 1,
      height: 49,
      color: line,
      margin: const EdgeInsets.symmetric(horizontal: 10));
  return v.pad(v.stack([
    m.section(l.mViewPhysical,
        hint: measures.distance == null
            ? measures.pulse == null
                ? l.mViewNoMeasures
                : l.mViewNoGps
            : measures.pulse == null
                ? l.mViewPartial
                : l.mViewMeasured,
        border: false),
    Row(children: [
      metric(measures.distance, measures.unit, l.mViewDistance),
      separator(),
      metric(measures.pulse, 'bpm', l.mViewPulse),
      separator(),
      metric(measures.minutes, 'min', l.mViewMeasuredTime)
    ]),
    v.gap(12),
    m.entry(l.mViewAnalysis, l.mViewPerformance, physical,
        icon: Glyph.pulse, last: true),
    v.gap(14)
  ]));
}

Widget report(AppLocalizations l, Summary data,
    {required Measures measures,
    required VoidCallback more,
    required VoidCallback physical,
    required VoidCallback sources,
    required VoidCallback? review,
    required int filter,
    required ValueChanged<int> select,
    required bool verifiedEmpty,
    bool approved = false,
    bool partial = false,
    String? state,
    String? coverage,
    VoidCallback? sync}) {
  final rows = data.moments.where((e) => switch (filter) {
        1 => e.kind == ReviewEventKind.goal,
        2 => e.kind == ReviewEventKind.yellow || e.kind == ReviewEventKind.red,
        3 => e.kind == ReviewEventKind.substitution,
        _ => true
      });
  final noJournal =
      !partial && filter == 0 && data.moments.isEmpty && !verifiedEmpty;
  return v.Screen(
      heading: l.mViewReport,
      headline: l.mViewReport,
      more: more,
      children: [
        m.banner(
            data.teams,
            data.date,
            (state ?? (partial ? l.mViewPartial : l.mViewEnded)).toUpperCase(),
            data.role,
            approved ? l.mViewSigned : l.mViewDraftReport,
            result: data.score),
        if (noJournal) ...[
          v.gap(19),
          v.pad(m.message(l.mViewUnavailable, l.mViewNotZero,
              error: true, button: l.mViewSources, go: sources))
        ] else if (partial) ...[
          v.gap(19),
          v.pad(m.message(l.mViewIncomplete, l.mViewNoGuess,
              error: true, button: l.mViewCheckSync, go: sync))
        ] else ...[
          v.pad(v.stack([
            m.section(l.mViewTimeline,
                hint: coverage ?? l.mViewEvents, border: false),
            m.tabs([
              l.mViewAll,
              l.mViewGoals,
              l.fmDiscipline,
              l.mViewSubs
            ], filter, select, inner: true),
            v.gap(12),
            if (rows.isEmpty)
              m.message(verifiedEmpty ? l.mViewNoneHere : l.mViewUnavailable,
                  verifiedEmpty ? l.mViewNoneVerified : l.mViewNotZero,
                  error: !verifiedEmpty),
            if (rows.isEmpty) v.gap(8)
          ])),
          for (final row in rows) v.pad(event(row)),
          v.gap(17),
          m.rule(),
          _metrics(l, measures, physical),
          m.rule(),
          v.gap(16),
          v.pad(m.action(
              approved
                  ? l.mViewPreviewAction
                  : review == null
                      ? l.dataUnavailable
                      : l.fmReview,
              review)),
          v.gap(12)
        ],
        if (!noJournal && !partial)
          v.pad(m.action(l.mViewSources, sources, secondary: true))
      ]);
}

Widget review(AppLocalizations l, Summary data,
        {required TextEditingController notes,
        required bool eligible,
        required bool approved,
        required bool busy,
        required VoidCallback more,
        required ValueChanged<String> change,
        required VoidCallback next,
        required VoidCallback save,
        required bool dirty}) =>
    v.Screen(
        heading: l.mViewReview,
        headline: l.mViewReview,
        more: more,
        footer: m.action(
            approved
                ? l.mViewPreviewAction
                : eligible
                    ? l.mViewNext
                    : l.mViewNoApproval,
            dirty || busy || !eligible ? null : next),
        children: [
          v.gap(16),
          v.pad(v.stack([
            m.pair(
                v.label(l.mViewSummary),
                Text(
                    m.compose(
                        [data.teams.$1.code, data.score, data.teams.$2.code],
                        ' '),
                    textAlign: TextAlign.end,
                    style: v.type(14, 20, weight: 700))),
            v.gap(12),
            Container(
                decoration: const BoxDecoration(
                    color: Color(0xffe5e9e4),
                    border: Border(left: BorderSide(width: 3, color: deep))),
                padding: const EdgeInsets.fromLTRB(12, 19, 12, 4),
                child: v.small(l.mViewRead, ink)),
            v.gap(12),
            m.status(
                approved
                    ? l.mViewSigned
                    : eligible
                        ? l.mViewData
                        : l.mViewBlocked,
                eligible ? l.mViewValidate : l.mViewBlockedInfo),
            v.gap(12),
            m.field(
                l.fmNotes,
                TextField(
                    controller: notes,
                    onChanged: change,
                    maxLength: 4000,
                    minLines: 3,
                    maxLines: 10,
                    enabled: !busy,
                    style: v.type(14, 22),
                    decoration: m.decoration(hint: l.mViewNotes))),
            if (dirty) ...[
              v.gap(12),
              m.action(l.fmSave, busy ? null : save, secondary: true)
            ]
          ]))
        ]);

enum Operation { idle, working, failed }

Widget approval(AppLocalizations l, Summary data,
        {required String notes,
        required Operation state,
        required VoidCallback more,
        required VoidCallback approve,
        bool eligible = true}) =>
    v.Screen(
        heading: l.mViewApproval,
        headline: l.mViewApproveTitle,
        more: more,
        footer: m.action(
            switch (state) {
              Operation.idle => l.mViewApprove,
              Operation.working => l.mViewProgress,
              Operation.failed => l.mViewRetryApproval
            },
            state == Operation.working ? null : approve,
            inProgress: state == Operation.working),
        children: [
          m.dark([
            m.caption(l.mViewFinal),
            v.gap(21),
            m.versus(data.teams, result: data.score),
            v.gap(24),
            v.small(l.mViewReport, pale)
          ]),
          v.gap(16),
          v.pad(v.stack([
            Text(l.mViewConfirm, style: m.condensed(20)),
            v.gap(30),
            m.body(l.mViewRule),
            v.gap(12),
            m.rule(),
            v.gap(12),
            v.label(l.mViewObservations),
            v.gap(10),
            m.body(notes.trim().isEmpty ? l.mViewNoNotes : notes),
            v.gap(20),
            v.small(
                switch (state) {
                  Operation.idle => eligible ? l.mViewEligible : l.mViewAllowed,
                  Operation.working => l.mViewApproving,
                  Operation.failed => l.mViewNotApproved
                },
                state == Operation.failed ? m.warning : muted)
          ]))
        ]);

Widget preview(AppLocalizations l, Summary data,
        {required String notes,
        required bool approved,
        required Operation state,
        required VoidCallback more,
        required VoidCallback export}) =>
    v.Screen(
        heading: l.mViewPreviewReport,
        kicker: l.mViewReport,
        headline: l.mViewPreview,
        more: more,
        children: [
          v.gap(16),
          v.pad(Container(
              decoration: BoxDecoration(
                  color: m.white, border: Border.all(color: line)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: v.stack([
                m.pair(Text('FORREF.', style: v.type(14, 20, weight: 700)),
                    v.label(l.mViewReport)),
                v.gap(12),
                m.rule(),
                v.gap(12),
                v.label(m.compose(
                    [data.date, approved ? l.mViewSigned : l.fmDraft])),
                v.gap(8),
                m.versus(data.teams,
                    result: data.score, color: ink, preview: true),
                v.gap(12),
                v.small(m.compose([data.role, data.competition])),
                v.gap(12),
                m.rule(),
                v.gap(12),
                v.label(l.matchEvents),
                for (final row in data.moments) event(row),
                if (data.moments.isEmpty) v.small(l.matchNoEvents),
                v.gap(15),
                v.small(
                    '${l.mViewObservations}: ${notes.trim().isEmpty ? m.dash : notes}'),
                v.gap(23),
                v.small(approved ? l.mViewInternal : l.mViewDraftOnly)
              ]))),
          v.gap(12),
          v.pad(m.action(
              switch (state) {
                Operation.idle => l.mViewPrint,
                Operation.working => l.mViewExporting,
                Operation.failed => l.retryAction
              },
              state == Operation.working ? null : export,
              inProgress: state == Operation.working,
              secondary: true,
              icon: Glyph.download)),
          v.gap(12),
          v.pad(v.small(switch (state) {
            Operation.failed => l.mViewExportFailed,
            _ => approved ? l.mViewReportApproved : l.mViewPrintInfo
          }))
        ]);
