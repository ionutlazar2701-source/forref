import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../account/account_store.dart';
import '../../l10n/app_localizations.dart';
import '../../precision.dart';
import '../training/training_views.dart' as v;
import 'performance_projection.dart';
import 'performance_readout.dart';

part 'performance_sources.dart';
part 'performance_chart.dart';

enum PerformanceAction {
  watch,
  account,
  period,
  retry,
  sources,
  training,
  officiating,
  timeline,
  distance,
  compare,
  history,
  insight,
  events,
  cautions,
  sendOffs,
  pulse,
  duration,
}

typedef OpenPerformance = void Function(PerformanceAction action);

const _divider = SizedBox(height: 1, child: ColoredBox(color: line));
const _dash = '—';

String periodName(AppLocalizations l, PerformancePeriod period) =>
    switch (period) {
      PerformancePeriod.fourWeeks => l.perfFour,
      PerformancePeriod.eightWeeks => l.perfEight,
      PerformancePeriod.season => l.perfSeason,
      PerformancePeriod.currentWeek => l.homeWeek,
      PerformancePeriod.month => l.pViewMonth,
    };

Widget _fit(Widget child) => FittedBox(
    fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: child);

String _number(num? n, {int decimals = 0}) {
  if (n == null) return _dash;
  // Do not turn a small positive measurement into a displayed zero.
  if (n != 0 && double.parse(n.toStringAsFixed(decimals)) == 0) {
    return '<${math.pow(10, -decimals).toStringAsFixed(decimals)}';
  }
  return n.toStringAsFixed(decimals);
}

Widget _icon(String name) => switch (name) {
      'pulse' || 'signal' || 'time' || 'distance' => Image.asset(
          'assets/fmobile/performance/$name.png',
          width: 24,
          height: 24,
          excludeFromSemantics: true),
      'document' => Image.asset('assets/fmobile/account/document.png',
          width: 24, height: 24, excludeFromSemantics: true),
      _ => v.icon(name, color: ink),
    };

Widget _link(String icon, String title, String subtitle, VoidCallback onTap,
        {bool last = false}) =>
    v.tap(
        Container(
            constraints: const BoxConstraints(minHeight: 67.1),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
                border: last
                    ? null
                    : const Border(bottom: BorderSide(color: line))),
            child: Row(children: [
              _icon(icon),
              const SizedBox(width: 9),
              Expanded(
                  child: v.stack([
                Text(title, style: v.type(15, 21.8, weight: 700)),
                v.gap(3),
                v.small(subtitle)
              ])),
              v.icon('chevron')
            ])),
        onTap);

class PerformanceDashboard extends StatelessWidget {
  const PerformanceDashboard(
      {super.key,
      required this.section,
      required this.select,
      required this.open,
      required this.facts,
      required this.range,
      required this.period,
      required this.units,
      required this.paired,
      this.settingsError = false});
  final PerformanceSection section;
  final ValueChanged<PerformanceSection> select;
  final OpenPerformance open;
  final PerformanceReadout facts;
  final PerformanceRange? range;
  final PerformancePeriod period;
  final MeasurementUnits units;
  final bool paired, settingsError;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final overview = section == PerformanceSection.overview;
    final subtitle = switch (facts.load) {
      PerformanceLoad.refreshing => l.pViewRefreshing,
      PerformanceLoad.offline => switch (section) {
          PerformanceSection.overview => l.pViewOffline,
          PerformanceSection.physical => l.pViewPhysicalOffline,
          PerformanceSection.officiating => l.pViewMatchOffline,
        },
      PerformanceLoad.ready when overview && facts.noHistory => l.pViewFirst,
      PerformanceLoad.ready
          when overview && (facts.missingCounts || facts.incompleteImport) =>
        l.pViewPartialActivities,
      _ => l.pViewProgress,
    };
    final labels = [l.pViewOverview, l.pViewFitness, l.accountGuideOfficiating];
    return v.Screen(
        paired: paired,
        watch: () => open(PerformanceAction.watch),
        account: () => open(PerformanceAction.account),
        children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: v.stack([
                Semantics(
                    header: true, child: _fit(v.title(l.dashNavPerformance))),
                v.gap(5.9),
                v.small(subtitle),
              ])),
          Row(children: [
            for (final option in PerformanceSection.values)
              Expanded(
                  child: Semantics(
                      selected: section == option,
                      child: v.tap(
                          Container(
                              constraints: const BoxConstraints(minHeight: 44),
                              decoration: BoxDecoration(
                                  border: Border(
                                      bottom: BorderSide(
                                          color: section == option
                                              ? deep
                                              : Colors.transparent,
                                          width: 3))),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 6),
                              child: Text(labels[option.index],
                                  textAlign: TextAlign.center,
                                  style: v.type(12, 17.4,
                                      weight: 700,
                                      color: section == option ? ink : muted))),
                          () => select(option),
                          key: ValueKey('performance-${option.name}'))))
          ]),
          _divider,
          _period(context, l),
          if (settingsError) v.pad(v.small(l.perfOffline)),
          if (section == PerformanceSection.officiating)
            ..._officiating(l)
          else ...[
            _DistanceHero(facts, range, units, section, open),
            if (overview) ..._overview(l) else _physical(l),
            _divider,
            v.pad(v.stack([
              v.gap(16),
              _link('performance', l.trnCompare, l.pViewCompare,
                  () => open(PerformanceAction.compare)),
              v.gap(12),
              _link('history', l.pViewHistory, l.pViewHistoryHint,
                  () => open(PerformanceAction.history)),
              v.gap(12),
              _link('info', l.pViewSources, l.pViewOrigin,
                  () => open(PerformanceAction.sources),
                  last: true),
              v.gap(16)
            ])),
            Material(
                color: ink,
                child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: v.stack([
                      v.label(l.pViewConcept, pale),
                      v.gap(12),
                      v.title(l.pViewEffort, onDark: true),
                      v.gap(20),
                      v.small(l.pViewProposal, pale),
                      v.gap(4),
                      v.button(
                          l.pViewExplore, () => open(PerformanceAction.insight),
                          bright: true)
                    ])))
          ]
        ]);
  }

  Widget _period(BuildContext context, AppLocalizations l) {
    final r = range;
    final date = DateFormat.yMMMd(l.localeName);
    final caption = r == null
        ? l.perfSeasonDates
        : period == PerformancePeriod.month
            ? DateFormat.yMMMM(l.localeName).format(r.first)
            : '${date.format(r.first)} – ${date.format(r.last)}';
    final label = periodName(l, period);
    return Semantics(
        selected: true,
        child: v.tap(
            Container(
                constraints: const BoxConstraints(minHeight: 64),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Row(children: [
                  Expanded(child: v.label(caption)),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                      constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .40),
                      child: Text(label,
                          textAlign: TextAlign.end,
                          style: v.type(14, 20.3, weight: 700, color: deep))),
                  const SizedBox(width: 6),
                  v.icon('down', color: deep, size: 20),
                ])),
            () => open(PerformanceAction.period),
            key: const ValueKey('performance-period')));
  }

  List<Widget> _overview(AppLocalizations l) => [
        _pair(
            l.pViewProfessional,
            _metric(_number(facts.matches), l.matchesTitle,
                PerformanceAction.officiating),
            _metric(_number(facts.sessions), l.dashTrainings,
                PerformanceAction.training)),
        _divider,
        _pair(
            l.pViewPreparation,
            _metric(
                _number(facts.minutes), l.pViewTime, PerformanceAction.duration,
                minutes: true),
            _metric(_number(facts.frequency, decimals: 1), l.pViewFrequency,
                PerformanceAction.timeline))
      ];

  Widget _pair(String heading, Widget a, Widget b) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: v.stack([
        v.label(heading),
        v.gap(12),
        IntrinsicHeight(
            child:
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: a),
          const SizedBox(width: 21),
          const SizedBox(width: 1, child: ColoredBox(color: line)),
          const SizedBox(width: 10),
          Expanded(child: b),
        ]))
      ]));

  Widget _metric(String number, String desc, PerformanceAction action,
          {bool minutes = false}) =>
      v.tap(
          v.stack([
            _fit(Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  ConstrainedBox(
                      constraints: BoxConstraints(minWidth: minutes ? 50 : 0),
                      child: Text(number, style: v.mono(29))),
                  if (minutes) ...[
                    const SizedBox(width: 10),
                    Text('min',
                        style: v.type(14, 14,
                            family: 'FORREFOverviewMono', weight: 500))
                  ]
                ])),
            v.gap(5),
            Text(desc, style: v.type(11, 13.8, color: muted)),
          ]),
          () => open(action),
          key: ValueKey('metric-${action.name}'));

  Widget _physical(AppLocalizations l) {
    Widget row(String title, String value, PerformanceAction action,
            {String? hint}) =>
        v.tap(
            Container(
                constraints: const BoxConstraints(minHeight: 59),
                child: Row(children: [
                  Expanded(
                      flex: 2,
                      child: Text.rich(TextSpan(children: [
                        TextSpan(
                            text: title, style: v.type(14, 20.3, weight: 700)),
                        if (hint != null)
                          TextSpan(
                              text: ' $hint',
                              style: v.type(12, 17.4, color: muted))
                      ]))),
                  const SizedBox(width: 6),
                  Flexible(
                      child: Align(
                          alignment: Alignment.centerRight,
                          child: _fit(Text(value,
                              style: v.mono(14).copyWith(letterSpacing: -.8)))))
                ])),
            () => open(action));
    final hint = switch (facts.heart) {
      SignalCoverage.partial => l.pViewPartial,
      SignalCoverage.missing => l.pViewUnavailable,
      _ => l.pViewEligibleSessions
    };
    return v.pad(v.stack([
      v.gap(16),
      v.label(l.pViewPhysical),
      v.gap(12),
      _divider,
      row(l.trnPulse, '${_number(facts.pulse)} bpm', PerformanceAction.pulse,
          hint: hint),
      _divider,
      row(l.pViewTime, '${_number(facts.minutes)} min',
          PerformanceAction.duration),
      v.gap(15)
    ]));
  }

  List<Widget> _officiating(AppLocalizations l) {
    Widget role(String text, num? n) => Row(children: [
          Expanded(child: v.small(text, pale)),
          Text(_number(n),
              style: v
                  .mono(14, color: Colors.white)
                  .copyWith(height: 20.3 / 14, letterSpacing: -.8))
        ]);
    Widget event(String title, num? n, Color c, PerformanceAction target) =>
        v.tap(
            Container(
                constraints: const BoxConstraints(minHeight: 54),
                child: Row(children: [
                  Container(width: 4, height: 30, color: c),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(title, style: v.type(14, 20.3, weight: 700))),
                  Flexible(
                      child: Align(
                          alignment: Alignment.centerRight,
                          child: _fit(Text(_number(n), style: v.mono(26)))))
                ])),
            () => open(target));
    final text = switch (facts.load) {
      PerformanceLoad.loading => l.pViewLoading,
      PerformanceLoad.seasonMissing => l.perfSeasonMissing,
      PerformanceLoad.error => l.pViewMatchError,
      _ when facts.matches == null => l.pViewMatchError,
      _ when facts.incompleteImport => l.pViewIncomplete,
      _ when facts.matches == 0 => l.pViewNoMatches,
      _ when facts.missingEvents && facts.assistant == facts.matches =>
        l.pViewAssistant,
      _ when facts.missingEvents => l.pViewNoEvents,
      _ => l.pViewDisclaimer,
    };
    return [
      Material(
          color: ink,
          child: v.tap(
              Padding(
                  padding: const EdgeInsets.all(20),
                  child: v.stack([
                    v.label(l.pViewMatches, pale),
                    v.gap(12),
                    Text(_number(facts.matches),
                        style: v.mono(49, color: Colors.white)),
                    v.gap(12),
                    const SizedBox(
                        height: 1, child: ColoredBox(color: darkLine)),
                    v.gap(11),
                    role(l.perfMainRole, facts.main),
                    v.gap(12),
                    role(l.perfAssistantRole, facts.assistant)
                  ])),
              () => open(PerformanceAction.officiating))),
      v.pad(v.stack([
        v.gap(16),
        v.label(l.pViewEvents),
        event(l.pViewCautions, facts.cautions, const Color(0xffd9ad17),
            PerformanceAction.cautions),
        _divider,
        event(l.pViewSendOffs, facts.sendOffs, const Color(0xffbb3439),
            PerformanceAction.sendOffs),
        _divider,
        event(l.perfGoals, facts.goals, ink, PerformanceAction.events),
        _divider,
        v.gap(12),
        v.small(text),
        v.gap(12),
        _link('document', l.pViewReports, l.pViewReportHint,
            () => open(PerformanceAction.events)),
        v.gap(12),
        _link('info', l.trnSources, l.pViewCoverageHint,
            () => open(PerformanceAction.sources),
            last: true),
        v.gap(16)
      ]))
    ];
  }
}
