import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../l10n/app_localizations.dart';
import '../../precision.dart';

typedef HomeTeam = ({String name, String code, List<Color> colors});
typedef HomeStage = ({String role, int milliseconds});
typedef HomeCounts = ({int? matches, int? training});

sealed class HomePanel {
  const HomePanel(this.label, this.title, this.action);
  final String label;
  final String? title, action;
}

class FixturePanel extends HomePanel {
  const FixturePanel(super.label, super.title, super.action, this.home,
      this.away, this.role, this.status,
      {this.note});
  final HomeTeam home, away;
  final String role, status;
  final String? note;
}

class PlanPanel extends HomePanel {
  const PlanPanel(super.label, super.title, super.action, this.duration,
      this.stages, this.note);
  final String? duration;
  final List<HomeStage> stages;
  final String note;
}

class TrainingStatusPanel extends HomePanel {
  const TrainingStatusPanel(super.label, super.title, super.action, this.status,
      this.when, this.note);
  final String status, when, note;
}

class ProgressPanel extends HomePanel {
  ProgressPanel(AppLocalizations l, this.totals)
      : super(l.dashProgress, l.dashProgressTitle, l.dashPerformance);
  final HomeCounts totals;
}

class MessagePanel extends HomePanel {
  const MessagePanel(super.label, super.title, super.action, this.note,
      {this.first = false});
  final String note;
  final bool first;
}

class HomeReport {
  const HomeReport(this.message,
      {this.detail, this.date, this.home, this.away, this.score});
  final String message;
  final String? detail, date, home, away, score;
}

class HomeWeek {
  const HomeWeek(this.counts, this.caption,
      {this.distance, this.unit = 'km', this.days});
  final HomeCounts counts;
  final String caption, unit;
  final String? distance;
  final List<num?>? days;
}

const _secondary = Color(0xffc1cdca);
const _white = Colors.white;
const _inset = EdgeInsets.symmetric(horizontal: 20);
TextStyle _type(double size, double leading,
        {Color color = muted,
        int weight = 400,
        double spacing = 0,
        String? family}) =>
    TextStyle(
        inherit: false,
        fontFamily:
            family ?? (weight >= 800 ? 'HomeInter' : 'FORREFOverviewInter'),
        fontSize: size,
        height: leading / size,
        letterSpacing: spacing,
        color: color,
        fontWeight: FontWeight.values[weight ~/ 100 - 1],
        leadingDistribution: TextLeadingDistribution.even);
TextStyle _mono(double size, double spacing, Color color) => _type(size, size,
    spacing: spacing, weight: 700, color: color, family: 'HomeMono');
Widget _icon(String name, [double size = 21]) =>
    Image.asset('assets/fmobile/home/$name.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true);
Widget _gap(double height) => SizedBox(height: height);
Widget _label(String text, [Color color = muted]) => Text(text.toUpperCase(),
    style: _type(10, 14, color: color, weight: 700, spacing: 1.1));
Widget _hint(String text, [Color color = muted]) =>
    Text(text, style: _type(12, 17.4, color: color));
Widget _fit(Widget child) => FittedBox(
    fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: child);

class HomeNavigation extends StatelessWidget {
  const HomeNavigation({super.key, required this.select, this.selected = 0});
  final int selected;
  final ValueChanged<int> select;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final labels = [
      l.dashNavHome,
      l.matchesTitle,
      l.dashNavTraining,
      l.dashNavPerformance
    ];
    const names = ['home', 'matches', 'training', 'performance'];
    return Material(
        color: paper,
        child: SafeArea(
            top: false,
            child: DecoratedBox(
                decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: line))),
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(children: [
                      for (int i = 0; i < 4; i++)
                        Expanded(
                            child: Semantics(
                                selected: i == selected,
                                button: true,
                                child: InkWell(
                                    key: ValueKey('home-tab-$i'),
                                    onTap: () => select(i),
                                    child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                              height: 3,
                                              width: 33.4,
                                              color:
                                                  i == selected ? deep : null),
                                          _gap(selected == 2 || selected == 3
                                              ? 10.3
                                              : 11.8),
                                          selected == 2 || selected == 3
                                              ? Image.asset(
                                                  'assets/fmobile/training/${names[i]}.png',
                                                  color: selected == 3
                                                      ? (i == selected
                                                          ? deep
                                                          : muted)
                                                      : null,
                                                  width: 24,
                                                  height: 24,
                                                  excludeFromSemantics: true)
                                              : _icon(names[i]),
                                          _gap(selected == 2 || selected == 3
                                              ? 2.3
                                              : 3.8),
                                          _fit(Text(labels[i],
                                              style: _type(10, 14.5,
                                                  weight:
                                                      i == selected ? 800 : 600,
                                                  color: i == selected
                                                      ? deep
                                                      : muted))),
                                          _gap(10.4),
                                        ]))))
                    ])))));
  }
}

class HomeDashboard extends StatelessWidget {
  const HomeDashboard(
      {super.key,
      required this.now,
      required this.panel,
      required this.week,
      required this.report,
      required this.watchLabel,
      required this.paired,
      required this.refresh,
      required this.onWatch,
      required this.onAccount,
      required this.onPrimary,
      required this.onMatch,
      required this.onTraining,
      required this.onReport,
      required this.onWeek,
      this.banner,
      this.success = false,
      this.onBanner,
      this.onDay,
      this.profile});
  final DateTime now;
  final HomePanel panel;
  final HomeWeek week;
  final HomeReport? report;
  final String? banner, profile;
  final String watchLabel;
  final bool paired, success;
  final RefreshCallback refresh;
  final VoidCallback onWatch,
      onAccount,
      onPrimary,
      onMatch,
      onTraining,
      onReport,
      onWeek;
  final VoidCallback? onBanner;
  final ValueChanged<int>? onDay;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final date = DateFormat('EEEE, d MMMM', l.localeName).format(now);
    return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Material(
            color: paper,
            child: SafeArea(
                bottom: false,
                child: Column(children: [
                  Container(
                      height: 50,
                      margin: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: const BoxDecoration(
                          border: Border(bottom: BorderSide(color: line))),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Semantics(
                                label: watchLabel,
                                child: Tooltip(
                                    message: l.accountSync,
                                    child: InkWell(
                                        onTap: onWatch,
                                        child: SizedBox(
                                            width: 47,
                                            height: 50,
                                            child: Stack(
                                                alignment: Alignment.center,
                                                children: [
                                                  Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                              top: 2),
                                                      child: _icon('watch')),
                                                  Positioned(
                                                      top: 13,
                                                      right: 12.5,
                                                      child: Container(
                                                          height: 6,
                                                          width: 6,
                                                          decoration: BoxDecoration(
                                                              shape: BoxShape
                                                                  .circle,
                                                              color: paired
                                                                  ? deep
                                                                  : muted,
                                                              border: Border.all(
                                                                  color:
                                                                      paper))))
                                                ]))))),
                            Semantics(
                                label: profile,
                                child: Tooltip(
                                    message: l.accountTitle,
                                    child: InkWell(
                                        onTap: onAccount,
                                        child: SizedBox(
                                            width: 44,
                                            height: 50,
                                            child: Padding(
                                                padding: const EdgeInsets.only(
                                                    left: 4, top: 2),
                                                child: Center(
                                                    child:
                                                        _icon('account')))))))
                          ])),
                  Expanded(
                      child: RefreshIndicator.noSpinner(
                          onRefresh: refresh,
                          child: SingleChildScrollView(
                              key: const PageStorageKey('home-content'),
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Padding(
                                        padding: _inset,
                                        child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                minHeight: 39.4),
                                            child: Row(children: [
                                              Expanded(child: _label(date)),
                                              _hint('${now.year}')
                                            ]))),
                                    if (banner != null)
                                      InkWell(
                                          onTap: onBanner,
                                          child: Padding(
                                              padding: _inset,
                                              child: ConstrainedBox(
                                                  constraints: BoxConstraints(
                                                      minHeight:
                                                          panel is MessagePanel
                                                              ? 30
                                                              : 29),
                                                  child: Align(
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      child: _hint(
                                                          banner!,
                                                          success
                                                              ? deep
                                                              : muted))))),
                                    _hero(l),
                                    _shortcuts(l),
                                    if (report case final r?) _report(l, r),
                                    _weekly(l),
                                  ]))))
                ]))));
  }

  Widget _button(String text, VoidCallback action, {bool outline = false}) =>
      Material(
          color: outline ? ink : accent,
          child: InkWell(
              onTap: action,
              child: Container(
                  constraints: BoxConstraints(minHeight: outline ? 46 : 48),
                  decoration: outline
                      ? BoxDecoration(
                          border: Border.all(color: const Color(0xff9ca8a5)))
                      : null,
                  padding: EdgeInsets.symmetric(
                      horizontal: outline ? 13 : 16, vertical: 6),
                  child: Row(children: [
                    Expanded(
                        child: Text(text,
                            style: _type(14, 20.3,
                                weight: outline ? 600 : 700,
                                color: outline ? _white : ink))),
                    _icon(outline ? 'next' : 'arrow')
                  ]))));

  Widget _hero(AppLocalizations l) {
    final p = panel;
    final scheduled = p is FixturePanel && p.note == null;
    final first = p is MessagePanel && p.first;
    return Material(
        color: ink,
        child: Padding(
            padding: _inset,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (scheduled) ...[
                    _gap(17),
                    InkWell(
                        onTap: onPrimary,
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(child: _label(p.label, pale)),
                                _icon('open')
                              ]),
                              _gap(8.1),
                              Text(p.title!,
                                  style: _type(25, 28.8,
                                      weight: 700,
                                      family: 'BarlowCondensed',
                                      spacing: -.9,
                                      color: _white)),
                              _gap(17.8),
                              _teams(p),
                            ])),
                    _gap(21.6),
                    const ColoredBox(
                        color: darkLine, child: SizedBox(height: 1)),
                    _gap(8.4),
                    _status(p.role, p.status, false),
                    _gap(9.9),
                  ] else ...[
                    _gap(17),
                    _label(p.label, pale),
                    if (p.title case final title?) ...[
                      _gap(8.9),
                      Text(title,
                          style: _type(29, 30.2,
                              family: 'HomeCondensed',
                              weight: 800,
                              spacing: -1,
                              color: _white)),
                    ],
                    if (p is FixturePanel) ...[
                      _gap(17),
                      _teams(p),
                      _gap(21.8),
                      _status(p.role, p.status, true),
                      _gap(9.4),
                      _hint(p.note!, pale),
                      _gap(9.2)
                    ] else if (p is ProgressPanel) ...[
                      _gap(9),
                      _metrics(l, p.totals),
                      _gap(9)
                    ] else if (p is PlanPanel) ...[
                      _gap(8.7),
                      _fit(Text(p.duration ?? '—',
                          style: _mono(49, -3.9, _white))),
                      _gap(9.5),
                      _stages(p),
                      _gap(9)
                    ] else if (p is TrainingStatusPanel) ...[
                      _gap(13.1),
                      _status(p.status, p.when, true),
                      _gap(14),
                      _hint(p.note, pale),
                      _gap(17),
                    ] else if (p is MessagePanel) ...[
                      _gap(9.4),
                      _hint(p.note, pale),
                      _gap(p.action == null ? 14.7 : 9.2)
                    ]
                  ],
                  if (p.action case final action?) _button(action, onPrimary),
                  if (first) ...[
                    _gap(9),
                    _button(l.trainingNew, onTraining, outline: true)
                  ],
                  _gap(p is MessagePanel && !first && p.action != null
                      ? 19.5
                      : p is PlanPanel
                          ? 17.1
                          : 17)
                ])));
  }

  Widget _teams(FixturePanel p) => Row(children: [
        Expanded(child: _team(p.home, false)),
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text('VS', style: _type(12, 17.4, spacing: 1, color: pale))),
        Expanded(child: _team(p.away, true))
      ]);
  Widget _team(HomeTeam team, bool away) => Column(
          crossAxisAlignment:
              away ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 32),
                child: _fit(Row(
                    textDirection: away ? TextDirection.rtl : TextDirection.ltr,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (team.colors.isNotEmpty) ...[
                        Column(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 2,
                            children: [
                              for (final color in team.colors)
                                Container(
                                    width: 7,
                                    height: team.colors.length == 1 ? 27 : 12.5,
                                    decoration: BoxDecoration(
                                        color: color,
                                        border: Border.all(
                                            color: const Color(0x26ffffff))))
                            ]),
                        const SizedBox(width: 7)
                      ],
                      Text(team.code,
                          style: _type(32, 32,
                              weight: 800,
                              family: 'HomeCondensed',
                              spacing: -1.3,
                              color: _white))
                    ]))),
            _gap(3.4),
            Text(team.name,
                textAlign: away ? TextAlign.right : TextAlign.left,
                style: _type(12, 16.2, color: _secondary))
          ]);
  Widget _status(String a, String b, bool strong) =>
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Flexible(
            flex: 5,
            child: Text(a,
                style: _type(14, 20.3,
                    color: _white, weight: strong ? 700 : 400))),
        const SizedBox(width: 6),
        Flexible(
            flex: strong ? 4 : 3,
            fit: FlexFit.loose,
            child: Text(b,
                textAlign: TextAlign.right,
                style: _type(11, 16, weight: 600, color: _secondary)))
      ]);

  Widget _stages(PlanPanel p) {
    if (p.stages.isEmpty) {
      return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 27),
          child: Padding(
              padding: const EdgeInsets.only(top: 1.9),
              child: _hint(p.note, pale)));
    }
    return SizedBox(
        height: 27,
        child: LayoutBuilder(
            builder: (_, constraints) => Row(
                    spacing: math.min(
                        2, constraints.maxWidth / (p.stages.length * 2)),
                    children: [
                      for (final step in p.stages)
                        Expanded(
                            flex: step.milliseconds,
                            child: ColoredBox(
                                color: switch (step.role) {
                                  'work' => accent,
                                  'recovery' => const Color(0xff3d5955),
                                  _ => const Color(0xff7b8c87)
                                },
                                child: const SizedBox.expand()))
                    ])));
  }

  Widget _shortcuts(AppLocalizations l) {
    Widget shortcut(String text, VoidCallback action, double left) => Expanded(
        child: InkWell(
            onTap: action,
            child: Container(
                constraints: const BoxConstraints(minHeight: 76),
                padding:
                    EdgeInsets.only(left: left, right: 4, top: 8, bottom: 9),
                child: Row(children: [
                  _icon('add', 23),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(text,
                          style: _type(14, 16.8, weight: 700, color: ink)))
                ]))));
    return Row(children: [
      shortcut(l.newMatch, onMatch, 20),
      const SizedBox(height: 54, width: 1, child: ColoredBox(color: line)),
      shortcut(l.trainingNew, onTraining, 12)
    ]);
  }

  Widget _report(AppLocalizations l, HomeReport r) {
    final result = r.home != null;
    return InkWell(
        onTap: result ? onReport : null,
        child: DecoratedBox(
            decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: line))),
            child: Padding(
                padding: _inset,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _gap(11.8),
                      Row(children: [
                        Expanded(child: _label(l.fmLatest)),
                        _hint(r.date ?? '')
                      ]),
                      if (result) ...[
                        _gap(8.6),
                        Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(children: [
                              Expanded(
                                  child: _fit(Row(spacing: 12, children: [
                                Text(r.home!,
                                    style: _type(14, 20.3,
                                        weight: 900, color: ink)),
                                Text(r.score ?? '—', style: _mono(27, -3, ink)),
                                Text(r.away!,
                                    style: _type(14, 20.3,
                                        weight: 900, color: ink)),
                              ]))),
                              _icon('detail')
                            ])),
                        _gap(11.2),
                        _hint(r.message),
                        _gap(12.1)
                      ] else ...[
                        _gap(7.6),
                        Text(r.message, style: _type(14, 17.4)),
                        if (r.detail case final detail?) ...[
                          _gap(5.6),
                          _hint(detail),
                          _gap(13.6)
                        ] else
                          _gap(18.6)
                      ]
                    ]))));
  }

  Widget _metrics(AppLocalizations l, HomeCounts counts, {HomeWeek? activity}) {
    final dark = activity == null;
    final values = [
      '${counts.matches ?? '—'}',
      '${counts.training ?? '—'}',
      if (activity != null) activity.distance ?? '—'
    ];
    final labels = [
      dark ? l.recordedMatches : l.matchesTitle,
      l.dashTrainings,
      l.dashDistance
    ];
    return IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (int i = 0; i < values.length; i++) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(
            child: Container(
                decoration: i == 0
                    ? null
                    : BoxDecoration(
                        border: Border(
                            left: BorderSide(color: dark ? darkLine : line))),
                padding: EdgeInsets.only(left: i == 0 ? 0 : 11),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 29),
                          child: _fit(
                              Row(mainAxisSize: MainAxisSize.min, children: [
                            Text(values[i],
                                style: _mono(29, -2.3, dark ? _white : ink)),
                            if (i == 2) ...[
                              SizedBox(width: values[i].length == 3 ? 29 : 14),
                              Padding(
                                  padding: const EdgeInsets.only(top: 7),
                                  child: Text(activity!.unit,
                                      style: _type(14, 14,
                                          family: 'FORREFOverviewMono',
                                          weight: 500,
                                          color: ink)))
                            ]
                          ]))),
                      _gap(5.1),
                      Text(labels[i],
                          style: _type(11, 13.8, color: dark ? pale : muted)),
                      _gap(.9)
                    ])))
      ]
    ]));
  }

  Widget _weekly(AppLocalizations l) {
    final days = week.days;
    final names = l.dashDays.split(' ');
    final peak = days?.whereType<num>().fold<num>(0, math.max) ?? 0;
    return InkWell(
        onTap: onWeek,
        child: DecoratedBox(
            decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: line))),
            child: Padding(
                padding: _inset,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _gap(23.5),
                      Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(children: [
                            Expanded(child: _label(l.dashWeek)),
                            _icon('detail')
                          ])),
                      _gap(19.5),
                      _metrics(l, week.counts, activity: week),
                      if (days != null) ...[
                        _gap(9.5),
                        Row(spacing: 7, children: [
                          for (int i = 0; i < 7; i++)
                            Expanded(
                                child: InkWell(
                                    onTap:
                                        onDay == null ? null : () => onDay!(i),
                                    child: Column(children: [
                                      Container(
                                          height: 33,
                                          alignment: Alignment.bottomCenter,
                                          child: Container(
                                              height: peak == 0
                                                  ? 2
                                                  : math.max(
                                                      2,
                                                      33 *
                                                          (days[i] ?? 0) /
                                                          peak),
                                              color: i == now.weekday - 1
                                                  ? deep
                                                  : (days[i] ?? 0) > 0
                                                      ? const Color(0xff213c36)
                                                      : const Color(
                                                          0xffd0d9d2))),
                                      _gap(2.8),
                                      Text(names[i], style: _type(10, 14.5))
                                    ])))
                        ]),
                        _gap(8)
                      ] else
                        _gap(15.2),
                      _hint(week.caption),
                      _gap(days == null ? 18.6 : 11.1)
                    ]))));
  }
}
