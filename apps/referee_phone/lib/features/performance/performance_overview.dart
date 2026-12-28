part of 'performance_page.dart';

typedef _OverviewData = ({
  List<_Metric> metrics,
  List<_GraphPoint> bins,
  bool hasPeriodRecords,
  bool hasHistory,
  bool unavailable,
});

class _OverviewColors {
  _OverviewColors(BuildContext context)
      : dark = Theme.of(context).brightness == Brightness.dark;

  final bool dark;
  Color get background =>
      dark ? const Color(0xff101818) : const Color(0xfff4f4f0);
  Color get surface => dark ? const Color(0xff192625) : const Color(0xfff4f4f0);
  Color get ink => dark ? Colors.white : const Color(0xff101818);
  Color get secondary =>
      dark ? const Color(0xffa9bcb7) : const Color(0xff575f5d);
  Color get line => dark ? const Color(0xff354441) : const Color(0xffc6ccc7);
  Color get action => dark ? const Color(0xff3fc3be) : const Color(0xff197a76);
  Color get accent => dark ? const Color(0xff3fc3be) : const Color(0xff3fc3be);
  Color get volume => const Color(0xff21865b);
  Color get distance => const Color(0xff3fc3be);

  TextStyle text(double size, {bool bold = false, bool muted = false}) =>
      TextStyle(
        fontFamily: 'FORREFOverviewInter',
        color: muted ? secondary : ink,
        fontSize: size,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        height: 1.25,
      );

  TextStyle number(double size) => TextStyle(
        fontFamily: 'FORREFOverviewMono',
        fontSize: size,
        fontWeight: FontWeight.w500,
        color: ink,
        height: 1.2,
        letterSpacing: -1,
      );
}

class _PerformanceOverview extends StatelessWidget {
  const _PerformanceOverview({
    required this.scope,
    required this.settings,
    required this.data,
    required this.refresh,
    required this.series,
    required this.selectSeries,
    required this.readOverview,
  });

  final AppScope scope;
  final _PerformanceSettings settings;
  final Future<PerformanceSnapshot> data;
  final VoidCallback refresh;
  final int series;
  final ValueChanged<int> selectSeries;
  final _OverviewData Function(PerformanceSnapshot, PerformanceRange)
      readOverview;

  @override
  Widget build(BuildContext context) {
    final colors = _OverviewColors(context);
    final l = _local(context);
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        backgroundColor: colors.surface,
        foregroundColor: colors.ink,
        elevation: 0,
        shape: Border(bottom: BorderSide(color: colors.line)),
        title: Text('FORREF',
            style: colors.text(22, bold: true).copyWith(letterSpacing: 0.6)),
        actions: [
          EvolutionButton(settings.season),
          ListenableBuilder(
            listenable: scope.sync,
            builder: (context, _) {
              final watch = mobileWatchStatus(scope);
              return IconButton(
                tooltip: l.accountSync,
                onPressed: () => Navigator.of(context)
                    .pushNamed(AppRouter.devicesSyncPath)
                    .then((_) => refresh()),
                icon: Badge(
                  isLabelVisible: watch == MobileWatchStatus.attention,
                  child: Icon(
                      switch (watch) {
                        MobileWatchStatus.unconfigured => Icons.watch_outlined,
                        MobileWatchStatus.limited => Icons.watch,
                        MobileWatchStatus.attention => Icons.watch_off_outlined,
                      },
                      semanticLabel: mobileWatchLabel(l, watch)),
                ),
              );
            },
          ),
          IconButton(
            tooltip: l.accountTitle,
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRouter.accountPath),
            icon: const Icon(Icons.account_circle_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ListenableBuilder(
          listenable: settings,
          builder: (context, _) => FutureBuilder(
            future: data,
            builder: (context, snapshot) {
              final available = snapshot.data;
              final range = settings.range;
              final result = available == null || range == null
                  ? null
                  : readOverview(available, range);
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                children: [
                  Semantics(
                      header: true, child: Text(l.perfTitle, style: display)),
                  const SizedBox(height: 16),
                  _OverviewPills(
                    items: [
                      (l.perfFour, PerformancePeriod.fourWeeks),
                      (l.perfEight, PerformancePeriod.eightWeeks),
                      (l.perfSeason, PerformancePeriod.season),
                      (l.homeWeek, PerformancePeriod.currentWeek),
                      (l.fmMonth, PerformancePeriod.month),
                    ],
                    selected: settings.period,
                    select: settings.select,
                  ),
                  const SizedBox(height: 8),
                  if (range != null)
                    Row(children: [
                      Icon(Icons.calendar_today_outlined,
                          size: 15, color: colors.action),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(_exactRange(context, range),
                              style: colors.text(13, muted: true))),
                    ]),
                  if (settings.period == PerformancePeriod.season)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () => _pickSeason(context, settings),
                        icon: const Icon(Icons.date_range_outlined, size: 18),
                        label: Text(l.perfSeasonDates),
                      ),
                    ),
                  if (settings.preferencesUnavailable)
                    _OverviewNote(text: l.perfOffline),
                  const SizedBox(height: 20),
                  if (available == null)
                    _OverviewState(
                      title: snapshot.hasError
                          ? l.perfOverviewUnavailable
                          : l.perfOverviewLoading,
                      icon: snapshot.hasError
                          ? Icons.error_outline
                          : Icons.hourglass_empty,
                      trailing: snapshot.hasError
                          ? IconButton(
                              tooltip: l.retryAction,
                              onPressed: refresh,
                              icon: const Icon(Icons.refresh),
                            )
                          : null,
                    )
                  else if (result == null)
                    _OverviewState(
                        title: l.perfSeasonMissing,
                        icon: Icons.date_range_outlined)
                  else ...[
                    _DistanceCard(available, range!),
                    if (result.hasPeriodRecords) ...[
                      _OverviewHeading(l.perfActivity),
                      const SizedBox(height: 10),
                      _OverviewMetrics(
                          metrics: result.metrics, scope: _MetricScope(range)),
                      const SizedBox(height: 20),
                      _OverviewHeading(l.perfTimeline),
                      const SizedBox(height: 10),
                      _OverviewTimeline(
                        points: result.bins,
                        series: series,
                        select: selectSeries,
                        incompleteMatches: available.matchesPartiallyRead,
                      ),
                    ] else
                      _OverviewState(
                        title:
                            result.unavailable || available.matchesPartiallyRead
                                ? l.perfOverviewUnavailable
                                : result.hasHistory
                                    ? l.perfOverviewNoPeriod
                                    : l.perfOverviewNoHistory,
                        icon:
                            result.unavailable || available.matchesPartiallyRead
                                ? Icons.info_outline
                                : Icons.event_note_outlined,
                      ),
                    if (result.unavailable ||
                        available.matchesPartiallyRead) ...[
                      const SizedBox(height: 8),
                      _OverviewNote(
                          text: available.matchesPartiallyRead
                              ? l.perfUndated
                              : l.perfOffline),
                    ],
                  ],
                  if (available != null) ...[
                    const SizedBox(height: 22),
                    _OverviewHeading(l.perfOverviewExplore),
                    const SizedBox(height: 10),
                    _OverviewPanel(children: [
                      _OverviewLink(
                        icon: Icons.timeline,
                        title: l.perfTraining,
                        subtitle: l.perfOverviewTrainingTopics,
                        onTap: () => _push(
                            context, _TrainingPerformance(available, settings)),
                      ),
                      Divider(
                          height: 1,
                          color: colors.line,
                          indent: 14,
                          endIndent: 14),
                      _OverviewLink(
                        icon: Icons.assignment_outlined,
                        title: l.perfOfficiating,
                        subtitle: l.perfOverviewOfficiatingTopics,
                        onTap: () => _push(context,
                            _OfficiatingPerformance(available, settings)),
                      ),
                    ]),
                  ],
                  if (result != null || snapshot.hasError) ...[
                    const SizedBox(height: 22),
                    _OverviewHeading(l.perfOverviewSources,
                        trailing: IconButton(
                          tooltip: l.retryAction,
                          onPressed: refresh,
                          icon: const Icon(Icons.refresh, size: 20),
                        )),
                    if (result != null)
                      _OverviewPanel(children: [
                        for (final (index, metric)
                            in result.metrics.indexed) ...[
                          if (index > 0)
                            Divider(
                                height: 1,
                                color: colors.line,
                                indent: 14,
                                endIndent: 14),
                          _OverviewLink(
                            title: metric.title,
                            subtitle: _coverageLine(l, metric.coverage),
                            onTap: () => _push(context,
                                _MetricDetails(metric, _MetricScope(range!))),
                          ),
                        ],
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                          child: Text(l.perfOverviewMethod,
                              style: colors.text(12, muted: true)),
                        ),
                      ]),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

String _exactRange(BuildContext context, PerformanceRange range) {
  final format = DateFormat.yMMMd(_local(context).localeName);
  return '${format.format(range.first)} – ${format.format(range.last)}';
}

class _OverviewPills<T> extends StatelessWidget {
  const _OverviewPills(
      {required this.items, required this.selected, required this.select});

  final List<(String, T)> items;
  final T selected;
  final ValueChanged<T> select;

  @override
  Widget build(BuildContext context) {
    final colors = _OverviewColors(context);
    return LayoutBuilder(builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final equal = items.length <= 3 &&
          constraints.maxWidth / items.length >= 96 * scale;
      final buttons = [
        for (final (label, value) in items)
          Semantics(
            button: true,
            selected: value == selected,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => select(value),
              child: Ink(
                decoration: BoxDecoration(
                  color: value == selected
                      ? colors.action.withValues(alpha: .10)
                      : colors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: value == selected ? colors.action : colors.line),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(minHeight: 32, minWidth: 48),
                  child: Center(
                      widthFactor: equal ? null : 1,
                      child: Text(label,
                          textAlign: TextAlign.center,
                          style: colors.text(12, bold: value == selected))),
                ),
              ),
            ),
          ),
      ];
      return equal
          ? Row(children: [
              for (final (index, button) in buttons.indexed) ...[
                if (index > 0) const SizedBox(width: 6),
                Expanded(child: button),
              ],
            ])
          : Wrap(spacing: 6, runSpacing: 6, children: buttons);
    });
  }
}

class _OverviewHeading extends StatelessWidget {
  const _OverviewHeading(this.title, {this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child: Semantics(
                header: true,
                child: Text(title,
                    style: _OverviewColors(context)
                        .text(20, bold: true)
                        .copyWith(letterSpacing: -.4)))),
        if (trailing != null) trailing!,
      ]);
}

class _OverviewPanel extends StatelessWidget {
  const _OverviewPanel({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = _OverviewColors(context);
    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colors.line)),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class _OverviewState extends StatelessWidget {
  const _OverviewState(
      {required this.title, required this.icon, this.trailing});
  final String title;
  final IconData icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = _OverviewColors(context);
    return _OverviewPanel(children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Icon(icon, color: colors.action),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: colors.text(15, bold: true))),
          if (trailing != null) trailing!,
        ]),
      ),
    ]);
  }
}

class _OverviewNote extends StatelessWidget {
  const _OverviewNote({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = _OverviewColors(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline, size: 17, color: colors.action),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: colors.text(13, muted: true))),
      ]),
    );
  }
}

class _OverviewLink extends StatelessWidget {
  const _OverviewLink(
      {this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap});
  final IconData? icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = _OverviewColors(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          if (icon != null) ...[
            Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.action.withValues(alpha: .08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: colors.action, size: 21)),
            const SizedBox(width: 12),
          ],
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title, style: colors.text(14, bold: true)),
                const SizedBox(height: 4),
                Text(subtitle, style: colors.text(12, muted: true)),
              ])),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right, size: 19, color: colors.action),
        ]),
      ),
    );
  }
}

class _OverviewMetrics extends StatelessWidget {
  const _OverviewMetrics({required this.metrics, required this.scope});
  final List<_Metric> metrics;
  final _MetricScope scope;

  @override
  Widget build(BuildContext context) {
    final colors = _OverviewColors(context);
    const icons = [
      Icons.fitness_center,
      Icons.assignment_outlined,
      Icons.timer_outlined,
      Icons.directions_run_outlined
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final paired = constraints.maxWidth / 2 >= 142 * scale;
      final width =
          paired ? (constraints.maxWidth - 8) / 2 : constraints.maxWidth;
      return Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (index, metric) in metrics.indexed)
          SizedBox(
            width: width,
            child: _OverviewPanel(children: [
              InkWell(
                onTap: () => _push(context, _MetricDetails(metric, scope)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Icon(icons[index],
                                  size: 19,
                                  color: index.isEven
                                      ? (colors.dark
                                          ? colors.action
                                          : colors.volume)
                                      : colors.action),
                              Icon(Icons.chevron_right,
                                  size: 16, color: colors.secondary),
                            ]),
                        const SizedBox(height: 8),
                        Text(
                            metric.value == null
                                ? '—'
                                : scope.value(
                                    context, metric.value, metric.unit),
                            style: colors.number(27),
                            semanticsLabel: scope.value(
                                context, metric.value, metric.unit)),
                        const SizedBox(height: 4),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 32),
                          child: Text(metric.title,
                              style: colors.text(12, muted: true)),
                        ),
                      ]),
                ),
              ),
            ]),
          ),
      ]);
    });
  }
}

class _OverviewTimeline extends StatelessWidget {
  const _OverviewTimeline({
    required this.points,
    required this.series,
    required this.select,
    required this.incompleteMatches,
  });
  final List<_GraphPoint> points;
  final int series;
  final ValueChanged<int> select;
  final bool incompleteMatches;

  // A read with gaps cannot establish a zero for an empty weekly match bucket.
  num? _visibleValue(_GraphPoint point) =>
      series == 2 && incompleteMatches && point.metric.rows?.isEmpty == true
          ? null
          : point.metric.value;

  @override
  Widget build(BuildContext context) {
    final l = _local(context);
    final colors = _OverviewColors(context);
    final tint = series == 2 ? colors.distance : colors.volume;
    final maxValue =
        points.fold<num>(0, (a, b) => math.max(a, _visibleValue(b) ?? 0));
    final steps =
        maxValue <= 1 ? 1 : (series == 0 ? 2 : (maxValue >= 2 ? 2 : 1));
    final ceiling = maxValue == 0
        ? 0
        : series == 0
            ? (maxValue / (steps * 60000)).ceil() * steps * 60000
            : (maxValue / steps).ceil() * steps;
    String axis(num amount) => NumberFormat.decimalPattern(l.localeName)
        .format(series == 0 ? amount / 60000 : amount);
    final chartHeight =
        math.max(100.0, MediaQuery.textScalerOf(context).scale(11) * 7);
    return _OverviewPanel(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _OverviewPills(items: [
            (l.perfMinutes, 0),
            (l.perfOverviewSessionsShort, 1),
            (l.perfOverviewMatchesShort, 2),
          ], selected: series, select: select),
          const SizedBox(height: 12),
          Text(
              '${[
                l.perfMinutes,
                l.perfOverviewSessionsShort,
                l.perfOverviewMatchesShort
              ][series]} · ${l.perfOverviewWeeks}',
              style: colors.text(12, muted: true)),
          const SizedBox(height: 10),
          if (points.every((point) => _visibleValue(point) == null))
            _OverviewNote(text: l.perfOverviewUnavailable)
          else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 34,
                height: chartHeight,
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (ceiling > 0)
                        for (var step = steps; step > 0; step--)
                          FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(axis(ceiling * step / steps),
                                  style: colors.text(11, muted: true))),
                      if (ceiling == 0) const Spacer(),
                      Text('0', style: colors.text(11, muted: true)),
                    ]),
              ),
              const SizedBox(width: 8),
              Expanded(child: LayoutBuilder(builder: (context, constraints) {
                final width =
                    math.max(48.0, constraints.maxWidth / points.length);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Stack(children: [
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: chartHeight,
                      child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (var line = 0; line < steps; line++)
                              Divider(
                                  height: 1, thickness: 1, color: colors.line),
                            Divider(
                                height: 1,
                                thickness: 1,
                                color: colors.secondary),
                          ]),
                    ),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final point in points)
                            _bar(context, point, width, chartHeight, ceiling,
                                tint),
                        ]),
                  ]),
                );
              })),
            ]),
        ]),
      ),
    ]);
  }

  Widget _bar(BuildContext context, _GraphPoint point, double width,
      double height, num ceiling, Color tint) {
    final colors = _OverviewColors(context);
    final l = _local(context);
    final value = _visibleValue(point);
    final amount = value == null
        ? l.perfUnavailable
        : point.scope.value(context, value, point.metric.unit);
    final label = DateFormat.MMMd(l.localeName).format(point.scope.range.first);
    final open = value == null
        ? null
        : () {
            _push(context, _MetricDetails(point.metric, point.scope));
          };
    return SizedBox(
      width: width,
      child: Tooltip(
        message: '${point.label} · $amount',
        child: Semantics(
          label: '${point.label}, $amount',
          button: value != null,
          excludeSemantics: true,
          onTap: open,
          child: InkWell(
            onTap: open,
            child: Column(children: [
              SizedBox(
                  height: height,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: value == null
                        ? Text('—', style: colors.text(14, muted: true))
                        : value == 0
                            ? Container(width: 8, height: 2, color: tint)
                            : Container(
                                width: math.min(width * .56, 38),
                                height: (height - 1) *
                                    (value / ceiling).clamp(0, 1),
                                decoration: BoxDecoration(
                                  color: tint,
                                  borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(4)),
                                ),
                              ),
                  )),
              const SizedBox(height: 6),
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(label,
                      textAlign: TextAlign.center,
                      style: colors.text(11, muted: true))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Installed only while the Overview is the active primary destination.
class PerformanceOverviewNavigation extends StatelessWidget {
  const PerformanceOverviewNavigation({super.key, required this.select});
  final ValueChanged<int> select;

  @override
  Widget build(BuildContext context) {
    final l = _local(context);
    final colors = _OverviewColors(context);
    return Material(
      color: colors.surface,
      shape: Border(top: BorderSide(color: colors.line)),
      child: SafeArea(
        top: false,
        child: Row(children: [
          for (final (index, name) in [
            l.homeTitle,
            l.matchesTitle,
            l.homeTrain,
            l.perfTitle
          ].indexed)
            Expanded(
                child: Semantics(
              selected: index == 3,
              button: true,
              child: InkWell(
                onTap: () => select(index),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 40,
                      height: 25,
                      decoration: BoxDecoration(
                        color: index == 3
                            ? colors.action.withValues(alpha: .10)
                            : null,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      alignment: Alignment.center,
                      child: CustomPaint(
                          size: const Size.square(21),
                          painter: _OverviewNavGlyph(index,
                              index == 3 ? colors.action : colors.secondary)),
                    ),
                    const SizedBox(height: 4),
                    Text(name,
                        textAlign: TextAlign.center,
                        style: colors.text(10,
                            bold: index == 3, muted: index != 3)),
                  ]),
                ),
              ),
            )),
        ]),
      ),
    );
  }
}

class _OverviewNavGlyph extends CustomPainter {
  const _OverviewNavGlyph(this.index, this.color);
  final int index;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.55
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void line(double x, double y, double x2, double y2) =>
        canvas.drawLine(Offset(x, y), Offset(x2, y2), paint);
    void rect(double x, double y, double w, double h) => canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h), const Radius.circular(1.4)),
        paint);
    switch (index) {
      case 0:
        rect(1.5, 3.5, 18, 14);
        line(10.5, 3.5, 10.5, 17.5);
        canvas.drawCircle(const Offset(10.5, 10.5), 2.8, paint);
        rect(1.5, 7.5, 3, 6);
        rect(16.5, 7.5, 3, 6);
      case 1:
        rect(4.5, 3.5, 12, 16);
        rect(7.5, 1.5, 6, 4);
        line(7.5, 10, 13.5, 10);
        line(7.5, 14, 12, 14);
      case 2:
        final path = Path()
          ..moveTo(3.5, 16)
          ..lineTo(9, 3)
          ..quadraticBezierTo(10.5, 1.5, 12, 3)
          ..lineTo(17.5, 16)
          ..close();
        canvas.drawPath(path, paint);
        line(6.5, 10, 14.5, 10);
        line(2.5, 19, 18.5, 19);
      case 3:
        line(2.5, 18.5, 19, 18.5);
        line(5, 15, 5, 10);
        line(10.5, 15, 10.5, 5);
        line(16, 15, 16, 7);
    }
  }

  @override
  bool shouldRepaint(_OverviewNavGlyph oldDelegate) =>
      index != oldDelegate.index || color != oldDelegate.color;
}

class _DistanceCard extends StatefulWidget {
  const _DistanceCard(this.data, this.range);
  final PerformanceSnapshot data;
  final PerformanceRange range;
  @override
  State<_DistanceCard> createState() => _DistanceCardState();
}

class _DistanceCardState extends State<_DistanceCard> {
  DistanceSource filter = DistanceSource.all;
  @override
  Widget build(BuildContext context) {
    final l = _local(context);
    final labels = [l.fmAll, l.trainingTitle, l.matchesTitle, l.matchWarmup];
    final r = widget.range;
    final rows = distanceRows(widget.data, r, filter);
    final measured = measuredDistance(rows);
    final span = r.days <= 7
        ? 1
        : r.days <= 56
            ? 7
            : (r.days / 12).ceil();
    final groups = List<num?>.filled((r.days / span).ceil(), null);
    for (final row in rows) {
      final index = calendarDay(row.date).difference(r.first).inDays ~/ span;
      if (row.meters != null) {
        groups[index] = (groups[index] ?? 0) + row.meters!;
      }
    }
    final peak = groups.whereType<num>().fold<num>(1, math.max);
    final partial = rows.any((row) => row.partial || row.meters == null) ||
        (filter != DistanceSource.matches &&
            (widget.data.training == null || widget.data.warmups == null)) ||
        ((filter == DistanceSource.matches || filter == DistanceSource.all) &&
            (widget.data.matches == null || widget.data.matchesPartiallyRead));
    String label(int i) {
      final day = r.first.add(Duration(days: i * span));
      return span == 1
          ? DateFormat.E(Localizations.localeOf(context).languageCode)
              .format(day)
          : DateFormat('d/M').format(day);
    }

    return Column(children: [
      PrecisionPanel(label: l.perfDistance, children: [
        Text(
            measured == null
                ? l.dataUnavailable
                : formatMobileDistance(context, measured),
            style: metric.copyWith(fontSize: 34)),
        const SizedBox(height: 18),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, value) in groups.indexed)
            Expanded(
                child: Tooltip(
                    message:
                        '${label(i)} · ${value == null ? l.dataUnavailable : formatMobileDistance(context, value)}',
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Container(
                                  height: value == null
                                      ? 1
                                      : math.max(2.0, value / peak * 96),
                                  color: value == null
                                      ? darkLine
                                      : value == peak
                                          ? accent
                                          : const Color(0xff56726e)),
                              const SizedBox(height: 8),
                              FittedBox(
                                  child: Text(label(i),
                                      style: const TextStyle(
                                          color: pale, fontSize: 10)))
                            ]))))
        ]),
        if (partial)
          Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(l.trainPartial, style: const TextStyle(color: pale)))
      ]),
      Wrap(children: [
        for (final option in DistanceSource.values)
          ChoiceChip(
              selected: filter == option,
              label: Text(labels[option.index]),
              onSelected: (_) => setState(() => filter = option))
      ]),
      ExpansionTile(
          title: Text(l.fmSources),
          subtitle: Text(
              '${rows.where((e) => e.meters != null).length} / ${rows.length}'),
          children: [
            for (final row in rows)
              ListTile(
                  title: Text(
                      row.title.isEmpty ? labels[row.source.index] : row.title),
                  subtitle: Text(
                      '${MaterialLocalizations.of(context).formatShortDate(row.date)} · ${row.meters == null ? l.dataUnavailable : formatMobileDistance(context, row.meters!)}${row.partial ? ' · ${l.trainPartial}' : ''}'),
                  onTap: () {
                    if (row.source == DistanceSource.matches) {
                      Navigator.of(context)
                          .pushNamed(AppRouter.matchSummary, arguments: row.id);
                    } else {
                      Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                              builder: (_) => TrainingSessionPage(row.id)));
                    }
                  })
          ])
    ]);
  }
}
