part of 'performance_views.dart';

class _DistanceHero extends StatelessWidget {
  const _DistanceHero(
      this.facts, this.range, this.units, this.section, this.open);
  final PerformanceReadout facts;
  final PerformanceRange? range;
  final MeasurementUnits units;
  final PerformanceSection section;
  final OpenPerformance open;

  String _message(AppLocalizations l) {
    final physical = section == PerformanceSection.physical;
    if (facts.loading) {
      return physical ? l.pViewPhysicalLoading : l.pViewLoading;
    }
    if (facts.failed) return physical ? l.pViewPhysicalError : l.pViewReadError;
    if (range == null) return l.perfSeasonMissing;
    if (facts.noHistory) return physical ? l.pViewFirstPhysical : l.pViewImport;
    if (facts.emptyPeriod) {
      return physical ? l.pViewConfirmedPhysical : l.pViewConfirmed;
    }
    if (facts.gps == SignalCoverage.partial) return l.pViewPartialGps;
    if (physical) {
      return facts.hasEligible ? l.pViewNoPhysicalGps : l.pViewNoEligible;
    }
    if (facts.missingCounts || facts.incompleteImport) {
      return l.pViewPartialActivities;
    }
    if (facts.matches == 0 || facts.sessions == 0) return l.pViewOneSource;
    return l.pViewNoGps;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final meters =
        facts.gps == SignalCoverage.available ? facts.distance?.meters : null;
    final value = meters == null ? null : displayedDistance(meters, units);
    final unit = units == MeasurementUnits.metric ? 'km' : 'mi';
    final plotted = value != null && range != null;
    final caption = facts.emptyPeriod
        ? l.pViewEmpty
        : plotted
            ? l.pViewEligible
            : l.pViewSourcesLink;
    final digits = value != null && value > 0 && value < 0.1 ? 2 : 1;
    return Material(
        color: ink,
        child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 19.5),
            child: v.stack([
              v.label(l.pViewDistance, pale),
              v.gap(12),
              v.tap(
                  _fit(Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 102),
                            child: Text(
                                _number(facts.emptyPeriod ? 0 : value,
                                    decimals: digits),
                                style: v.mono(49, color: Colors.white))),
                        Transform.translate(
                            offset: const Offset(0, -4),
                            child: Text(unit,
                                style: v.type(14, 14,
                                    color: Colors.white,
                                    weight: 500,
                                    family: 'FORREFOverviewMono')))
                      ])),
                  () => open(PerformanceAction.distance)),
              v.gap(12),
              if (plotted)
                _DistanceChart(facts.distance!, range!, units)
              else
                Container(
                    constraints: const BoxConstraints(minHeight: 137.4),
                    padding: const EdgeInsets.only(top: 20),
                    child: Text(_message(l),
                        style: v.type(14, 17.4, color: pale))),
              v.gap(12),
              v.tap(
                  Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(children: [
                        Expanded(
                            child: Text(caption,
                                style: v.type(12, 17.4,
                                    weight: 700, color: pale))),
                        v.icon('open', color: accent)
                      ])),
                  () => open(plotted
                      ? PerformanceAction.distance
                      : PerformanceAction.sources))
            ])));
  }
}

class _DistanceChart extends StatelessWidget {
  const _DistanceChart(this.series, this.range, this.units);
  final DistanceSeries series;
  final PerformanceRange range;
  final MeasurementUnits units;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final values = [
      for (final m in series.groups)
        m == null ? null : displayedDistance(m, units)
    ];
    final peak = values.whereType<double>().fold<double>(0, math.max);
    final step = peak >= 10
        ? 4.0
        : peak >= 1
            ? .4
            : peak >= .1
                ? .04
                : .004;
    final limit = math.max(1, (peak / step).ceil()) * step;
    final last = values.lastIndexWhere((e) => e != null);
    final style = v.type(10.6, 13, color: pale);
    final fmt = NumberFormat('0.###', l.localeName);
    final date = DateFormat.MMMd(l.localeName);
    final unit = units == MeasurementUnits.metric ? 'km' : 'mi';
    Widget bucket(int i) {
      final first = range.first.add(Duration(days: i * series.span));
      final end = first.add(Duration(days: series.span - 1));
      final label = series.span == 1
          ? DateFormat.E(l.localeName).format(first)
          : series.span == 7
              ? '${l.pViewWeek}${i + 1}'
              : DateFormat('d/M').format(first);
      final when = series.span == 1
          ? date.format(first)
          : '${date.format(first)} – ${date.format(end.isAfter(range.last) ? range.last : end)}';
      final value = values[i];
      final description =
          value == null ? l.dataUnavailable : '${fmt.format(value)} $unit';
      return Expanded(
          child: Tooltip(
              message: '$when · $description',
              child:
                  Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (value != null && value > 0)
                  FractionallySizedBox(
                      widthFactor: .55,
                      child: Container(
                          height: 86 * value / limit,
                          color: i == last ? accent : const Color(0xff536763))),
                const SizedBox(height: 8),
                SizedBox(height: 13, child: _fit(Text(label, style: style)))
              ])));
    }

    return SizedBox(
        height: 137.4,
        child: Stack(children: [
          for (int i = 0; i < 3; i++)
            Positioned(
                top: 17.5 + 43.0 * i,
                left: 0,
                right: 9,
                height: 13,
                child: Row(children: [
                  SizedBox(
                      width: 32,
                      child: _fit(
                          Text(fmt.format(limit * (2 - i) / 2), style: style))),
                  const Expanded(child: CustomPaint(painter: _Guide()))
                ])),
          Positioned(
              left: 26,
              right: 29,
              bottom: 6.4,
              top: 0,
              child: Row(children: [
                for (int i = 0; i < values.length; i++) bucket(i)
              ]))
        ]));
  }
}

class _Guide extends CustomPainter {
  const _Guide();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = darkLine
      ..strokeWidth = 1;
    for (double x = 2; x < size.width; x += 7.5) {
      canvas.drawLine(
          Offset(x, 0), Offset(math.min(x + 3, size.width), 0), paint);
    }
  }

  @override
  bool shouldRepaint(_Guide oldDelegate) => false;
}
