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

class _PerformanceOverview extends StatefulWidget {
  const _PerformanceOverview(
      {required this.scope,
      required this.settings,
      required this.data,
      required this.refresh,
      required this.readOverview});
  final AppScope scope;
  final _PerformanceSettings settings;
  final Future<PerformanceSnapshot> data;
  final VoidCallback refresh;
  final _OverviewData Function(PerformanceSnapshot, PerformanceRange, int)
      readOverview;
  @override
  State<_PerformanceOverview> createState() => _PerformanceOverviewState();
}

class _PerformanceOverviewState extends State<_PerformanceOverview> {
  PerformanceSection section = PerformanceSection.overview;
  _PerformanceSettings get settings => widget.settings;

  Future<void> _period() async {
    final l = _local(context);
    final selected = await showModalBottomSheet<PerformancePeriod>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (sheet) => SingleChildScrollView(
                child: SafeArea(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final period in PerformancePeriod.values)
                ListTile(
                    selected: period == settings.period,
                    title: Text(periodName(l, period)),
                    trailing: period == settings.period
                        ? const Icon(Icons.check)
                        : null,
                    onTap: () => Navigator.pop(sheet, period)),
              if (settings.season != null)
                ListTile(
                    title: Text(l.perfSeasonDates),
                    onTap: () =>
                        Navigator.pop(sheet, PerformancePeriod.season)),
            ]))));
    if (!mounted || selected == null) return;
    if (selected == PerformancePeriod.season) {
      await _pickSeason(context, settings);
      if (!mounted || settings.season == null) return;
    }
    settings.select(selected);
  }

  /// All existing breakdowns remain reachable, including filters, source
  /// records, period controls, weekly series and the physical history.
  void _breakdown(PerformanceSnapshot data, {required bool distance}) {
    final l = _local(context);
    var series = 0;
    _push(
        context,
        StatefulBuilder(
            builder: (c, update) => Scaffold(
                appBar: AppBar(
                    title: Text(distance ? l.perfDistance : l.perfTimeline),
                    actions: [EvolutionButton(settings.season)]),
                body: ListenableBuilder(
                    listenable: settings,
                    builder: (c, _) {
                      final range = settings.range;
                      final result = range == null || distance
                          ? null
                          : widget.readOverview(data, range, series);
                      return _list([
                        _PeriodControl(settings: settings),
                        if (range == null)
                          _notice(l.perfSeasonMissing)
                        else if (distance)
                          _DistanceCard(data, range)
                        else if (result != null) ...[
                          if (!result.hasPeriodRecords)
                            _notice(result.unavailable
                                ? l.perfOverviewUnavailable
                                : result.hasHistory
                                    ? l.perfOverviewNoPeriod
                                    : l.perfOverviewNoHistory),
                          if (data.matchesPartiallyRead) _notice(l.perfUndated),
                          _OverviewMetrics(
                              metrics: result.metrics,
                              scope: _MetricScope(range)),
                          _OverviewTimeline(
                              points: result.bins,
                              series: series,
                              select: (value) => update(() => series = value),
                              incompleteMatches: data.matchesPartiallyRead),
                          _notice(l.perfOverviewMethod)
                        ]
                      ]);
                    }))));
  }

  void _more(OpenPerformance open) {
    final l = _local(context);
    showModalBottomSheet<PerformanceAction>(
        context: context,
        builder: (ctx) => SafeArea(
                child: ListView(shrinkWrap: true, children: [
              for (final item in [
                (l.perfTraining, PerformanceAction.training),
                (l.perfOfficiating, PerformanceAction.officiating),
                (l.perfTimeline, PerformanceAction.timeline),
                (l.retryAction, PerformanceAction.retry),
              ])
                ListTile(
                    title: Text(item.$1),
                    onTap: () => Navigator.pop(ctx, item.$2)),
              EvolutionButton(settings.season)
            ]))).then((action) {
      if (mounted && action != null) open(action);
    });
  }

  void _open(PerformanceAction action, PerformanceSnapshot? data,
      PerformanceReadout facts) {
    void open(PerformanceAction target) => _open(target, data, facts);
    switch (action) {
      case PerformanceAction.watch:
        Navigator.of(context).pushNamed(AppRouter.devicesSyncPath).then((_) {
          if (mounted) widget.refresh();
        });
      case PerformanceAction.account:
        Navigator.of(context).pushNamed(AppRouter.accountPath);
      case PerformanceAction.period:
        _period();
      case PerformanceAction.retry:
        Navigator.popUntil(context, (route) => route == ModalRoute.of(context));
        widget.refresh();
      case PerformanceAction.compare:
        _push(context, const TrainingComparisonPage());
      case PerformanceAction.history:
        Navigator.pushNamed(context, AppRouter.trainingHistoryPath);
      case PerformanceAction.insight:
        _push(
            context,
            PerformanceInsight(
                hasEligible: facts.hasEligible,
                more: () => open(PerformanceAction.sources)));
      case PerformanceAction.sources:
        _push(
            context,
            PerformanceSources(
                facts: facts, open: open, more: () => _more(open)));
      default:
        if (data == null) {
          if (!facts.loading) open(PerformanceAction.retry);
          return;
        }
        if (settings.range == null) {
          _period();
          return;
        }
        switch (action) {
          case PerformanceAction.timeline || PerformanceAction.distance:
            _breakdown(data, distance: action == PerformanceAction.distance);
          case PerformanceAction.duration || PerformanceAction.pulse:
            final range = settings.range!;
            final l = _local(context);
            final sessions = data.independent(range);
            final detail = action == PerformanceAction.duration
                ? _Metric(
                    l.perfDuration,
                    PerformanceUnit.time,
                    _trainingRows(sessions, (row) => row.duration),
                    l.perfDurationMethod,
                    emptyIsZero: facts.emptyPeriod)
                : _Metric(
                    l.trnPulse,
                    PerformanceUnit.bpm,
                    _trainingRows(sessions, (row) => row.heartAverage),
                    l.perfHeartMethod,
                    reduction: Reduction.mean);
            _push(context, _MetricDetails(detail, _MetricScope(range)));
          case PerformanceAction.training:
            _push(context, _TrainingPerformance(data, settings));
          case PerformanceAction.events ||
                PerformanceAction.officiating ||
                PerformanceAction.cautions ||
                PerformanceAction.sendOffs:
            final category = switch (action) {
              PerformanceAction.cautions => EventCategory.yellow,
              PerformanceAction.sendOffs => EventCategory.red,
              PerformanceAction.events => EventCategory.goal,
              _ => null
            };
            _push(context,
                _OfficiatingPerformance(data, settings, category: category));
          default:
            break;
        }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: settings,
      builder: (context, _) => FutureBuilder<PerformanceSnapshot>(
          future: widget.data,
          builder: (context, snapshot) {
            final range = settings.range;
            final data = snapshot.data;
            final waiting = snapshot.connectionState != ConnectionState.done;
            final sync = widget.scope.sync;
            return ListenableBuilder(
                listenable: sync,
                builder: (context, _) {
                  final offline = sync.link == 'offline' ||
                      sync.visualPairing?.status == 'offline';
                  final facts = range == null
                      ? const PerformanceReadout(
                          load: PerformanceLoad.seasonMissing)
                      : data == null
                          ? PerformanceReadout(
                              load: waiting
                                  ? PerformanceLoad.loading
                                  : PerformanceLoad.error)
                          : PerformanceReadout.fromSnapshot(data, range,
                              load: waiting
                                  ? PerformanceLoad.refreshing
                                  : offline
                                      ? PerformanceLoad.offline
                                      : PerformanceLoad.ready);
                  return PerformanceDashboard(
                      section: section,
                      select: (value) => setState(() => section = value),
                      open: (action) => _open(action, data, facts),
                      facts: facts,
                      range: range,
                      period: settings.period,
                      settingsError: settings.preferencesUnavailable,
                      paired: mobileWatchStatus(widget.scope) ==
                              MobileWatchStatus.limited &&
                          !offline &&
                          sync.link != 'reconnecting',
                      units: AppScope.of(context).presentation.units);
                });
          }));
}

class PerformanceOverviewNavigation extends StatelessWidget {
  const PerformanceOverviewNavigation({super.key, required this.select});
  final ValueChanged<int> select;
  @override
  Widget build(BuildContext context) =>
      HomeNavigation(selected: 3, select: select);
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
    final series = DistanceSeries(r, rows);
    final measured = series.meters;
    final span = series.span;
    final groups = series.groups;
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
