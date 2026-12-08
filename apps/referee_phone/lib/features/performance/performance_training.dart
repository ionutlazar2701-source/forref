part of 'performance_page.dart';

class _TrainingPerformance extends StatefulWidget {
  const _TrainingPerformance(this.data, this.settings);
  final PerformanceSnapshot data;
  final _PerformanceSettings settings;

  @override
  State<_TrainingPerformance> createState() => _TrainingPerformanceState();
}

class _TrainingPerformanceState extends State<_TrainingPerformance> {
  int _section = 0;

  @override
  Widget build(BuildContext context) {
    final l = _local(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.perfTraining)),
      body: ListenableBuilder(
        listenable: widget.settings,
        builder: (context, _) {
          final range = widget.settings.range;
          final all = range == null ? null : widget.data.independent(range);
          final scope = range == null
              ? null
              : _MetricScope(range, widget.settings.imperial);
          return _list([
            _PeriodControl(settings: widget.settings),
            _choices([l.perfVolume, l.perfDistance, l.perfSpeed, l.perfHeart],
                _section, (value) => setState(() => _section = value)),
            if (scope == null)
              _notice(l.perfSeasonMissing)
            else if (all == null)
              _notice(l.perfOffline)
            else if (all.isEmpty)
              _notice(l.perfNoActivity)
            else
              ...switch (_section) {
                0 => _volume(context, all, scope),
                1 => _distance(context, all, scope),
                _ => _trend(context, all, scope, heart: _section == 3),
              },
          ]);
        },
      ),
    );
  }

  List<Widget> _volume(
      BuildContext context, List<TrainingEvidence> all, _MetricScope scope) {
    final l = _local(context);
    final rows = _trainingRows(all, (item) => item.duration)!;
    final bins = scope.range.weeksInRange().toList();
    final activeWeeks =
        bins.where((bin) => rows.any((row) => bin.includes(row.date!))).length;
    final durations = <_GraphPoint>[];
    final frequencies = <_GraphPoint>[];
    for (final bin in bins) {
      final matched = rows.where((row) => bin.includes(row.date!)).toList();
      final range = _MetricScope(bin, scope.imperial);
      final title = _rangeLabel(context, bin);
      durations.add(_GraphPoint(
          title,
          _Metric(
            l.perfDuration,
            PerformanceUnit.minutes,
            matched,
            l.perfWeekMethod,
            emptyIsZero: true,
          ),
          range));
      frequencies.add(_GraphPoint(
          title,
          _Metric(
            l.perfSessions,
            PerformanceUnit.count,
            matched,
            l.perfTrainingScope,
            reduction: Reduction.count,
            rowUnit: PerformanceUnit.time,
          ),
          range));
    }
    return [
      _tile(
          context,
          _Metric(
              l.perfDuration, PerformanceUnit.time, rows, l.perfDurationMethod),
          scope),
      _tile(
          context,
          _Metric(
              l.perfSessions, PerformanceUnit.count, rows, l.perfTrainingScope,
              reduction: Reduction.count, rowUnit: PerformanceUnit.time),
          scope),
      _tile(
          context,
          _Metric(
              l.perfMeanWeek, PerformanceUnit.minutes, rows, l.perfWeekMethod,
              divisor: scope.range.weeks),
          scope),
      _tile(
          context,
          _Metric(l.perfActiveWeeks, PerformanceUnit.count, rows,
              l.perfActiveWeekMethod,
              summary: () => activeWeeks, rowUnit: PerformanceUnit.time),
          scope),
      _graph(context, l.perfWeeklyDuration, durations),
      _graph(context, l.perfWeeklySessions, frequencies),
      if (!widget.data.categoriesReadable)
        _notice(l.perfCategorySourceMissing)
      else
        _graph(context, l.perfCategoryVolume, [
          for (final category in [...TrainingCategory.values, null])
            if (all.where((item) => item.category == category).toList()
                case final records when records.isNotEmpty)
              _GraphPoint(
                  _category(l, category),
                  _Metric(
                    l.perfDuration,
                    PerformanceUnit.minutes,
                    _trainingRows(records, (row) => row.duration),
                    l.perfDurationMethod,
                  ),
                  _MetricScope(scope.range, scope.imperial,
                      filters: _category(l, category))),
        ]),
    ];
  }

  List<Widget> _distance(
      BuildContext context, List<TrainingEvidence> all, _MetricScope scope) {
    final l = _local(context);
    final rows = _trainingRows(all, (item) => item.distance)!;
    final metric = _Metric(
        l.perfTotalDistance, PerformanceUnit.meters, rows, l.perfDistanceMethod,
        note: l.perfDistanceMethod);
    return [
      _tile(context, metric, scope),
      _tile(
          context,
          _Metric(l.perfDistanceSessions, PerformanceUnit.count, rows,
              l.perfDistanceMethod,
              reduction: Reduction.count, rowUnit: PerformanceUnit.meters),
          scope),
      _notice(l.perfDistanceMethod),
      _graph(context, l.perfWeeklyDistance, [
        for (final bin in scope.range.weeksInRange())
          _GraphPoint(
              _rangeLabel(context, bin),
              _Metric(
                l.perfTotalDistance,
                PerformanceUnit.meters,
                rows.where((row) => bin.includes(row.date!)).toList(),
                l.perfDistanceMethod,
                note: l.perfDistanceMethod,
              ),
              _MetricScope(bin, scope.imperial)),
      ]),
    ];
  }

  List<Widget> _trend(
      BuildContext context, List<TrainingEvidence> all, _MetricScope scope,
      {required bool heart}) {
    final l = _local(context);
    final archive = widget.data.independent()!;
    final plans = <String, TrainingEvidence>{
      for (final row in archive) row.recording.planId: row
    };
    final savedPlan = widget.settings.planId;
    final planId = plans.containsKey(savedPlan) ? savedPlan! : plans.keys.first;
    final choices = <TrainingEvidence>[];
    for (final row in archive.reversed
        .where((record) => record.recording.planId == planId)) {
      if (!choices
          .any((choice) => choice.recording.hasSameStructure(row.recording))) {
        choices.add(row);
      }
    }
    final savedStructure = widget.settings.trainingStructure;
    final structure = choices
            .where((candidate) =>
                savedStructure?.recording
                    .hasSameStructure(candidate.recording) ==
                true)
            .firstOrNull ??
        choices.first;
    final revision = structure.recording.execution['planRevision'];
    final records = all
        .where((item) =>
            item.recording.planId == planId &&
            structure.recording.hasSameStructure(item.recording))
        .toList();
    final description =
        '${structure.recording.name} · ${l.perfStructure} · ${l.perfRevision} $revision';
    final selected =
        _MetricScope(scope.range, scope.imperial, filters: description);
    final units = heart ? PerformanceUnit.bpm : PerformanceUnit.kmh;
    final rows = _trainingRows(
        records, (item) => heart ? item.heartAverage : item.speed)!;
    final method = heart ? l.perfHeartMethod : l.perfSpeedMethod;
    final chart = heart ? l.perfHeartTrend : l.perfSpeedTrend;
    final comparable = records
        .where(
            (item) => heart ? item.heartAverage.eligible : item.speed.eligible)
        .toList();
    _Metric observation(String title, Reduction reduction, {String? note}) =>
        _Metric(title, units, rows, method, reduction: reduction, note: note);
    return [
      DropdownButtonFormField<String>(
        key: ValueKey(planId),
        initialValue: planId,
        decoration: InputDecoration(labelText: l.perfPlan),
        isExpanded: true,
        items: [
          for (final entry in plans.entries)
            DropdownMenuItem(
                value: entry.key,
                child: Text(entry.value.recording.name,
                    overflow: TextOverflow.ellipsis))
        ],
        onChanged: (value) => setState(() {
          widget.settings.planId = value;
          widget.settings.trainingStructure = null;
        }),
      ),
      DropdownButtonFormField<TrainingEvidence>(
        key: ValueKey((planId, structure.recording.id)),
        initialValue: structure,
        decoration: InputDecoration(labelText: l.perfStructure),
        isExpanded: true,
        items: [
          for (final option in choices)
            DropdownMenuItem(
                value: option,
                child: Text(
                  '${l.perfRevision} ${option.recording.execution['planRevision']} · ${_date(context, option.recording.date)}',
                )),
        ],
        onChanged: (value) =>
            setState(() => widget.settings.trainingStructure = value),
      ),
      _notice(method),
      if (records.isEmpty) _notice(l.perfNoMatches),
      _tile(
          context,
          observation(
              heart ? l.perfMeanHeart : l.perfMeanSpeed, Reduction.mean),
          selected),
      _tile(
          context,
          observation(
              heart ? l.perfLowHeart : l.perfLowSpeed, Reduction.minimum),
          selected),
      _tile(
          context,
          observation(
              heart ? l.perfHighHeart : l.perfHighSpeed, Reduction.maximum),
          selected),
      if (heart) ...[
        _tile(
            context,
            _Metric(l.perfMaxHeart, units,
                _trainingRows(records, (item) => item.heartMaximum), method,
                reduction: Reduction.maximum),
            selected),
        _tile(
            context,
            observation(l.perfHeartVariation, Reduction.change,
                note: l.perfRequiresPair),
            selected),
      ] else ...[
        _tile(
            context,
            _Metric(l.perfCombinedSpeed, units, rows, l.perfCombinedMethod,
                summary: () {
              var meters = 0.0;
              var elapsed = 0;
              for (final row in comparable) {
                final movement = row.recording.fullyCoveredMovement!;
                meters += movement.meters;
                elapsed += movement.observedMs;
              }
              return combinedTrainingSpeed(meters, elapsed);
            }),
            selected),
        _tile(
            context, observation(l.perfFirstSpeed, Reduction.first), selected),
        _tile(
            context, observation(l.perfLastSpeed, Reduction.latest), selected),
        _tile(
            context,
            observation(l.perfDelta, Reduction.change,
                note: l.perfRequiresPair),
            selected),
        _tile(
            context,
            _Metric(l.perfPercentDelta, PerformanceUnit.percent, rows,
                l.perfChangeMethod,
                reduction: Reduction.percent,
                rowUnit: units,
                note: l.perfChangeMethod),
            selected),
      ],
      _graph(
          context,
          chart,
          _trainingPoints(context, rows, selected,
              title: chart, unit: units, method: method)),
      if (comparable.length >= 2)
        _link(
            Icons.compare_arrows,
            l.perfComparison,
            () => _push(
                context,
                TrainingComparisonPage(
                  referenceId: comparable.first.recording.id,
                  comparisonId: comparable.last.recording.id,
                ))),
      if (heart) ..._paired(context, records, selected),
    ];
  }

  List<Widget> _paired(BuildContext context, List<TrainingEvidence> records,
      _MetricScope scope) {
    final l = _local(context);
    final paired = records
        .where((row) => row.speed.eligible && row.heartAverage.eligible)
        .toList();
    return [
      _heading(context, l.perfPaired),
      if (paired.isEmpty)
        _notice(l.perfUnavailable)
      else ...[
        _graph(
            context,
            l.perfSpeedTrend,
            _trainingPoints(
              context,
              _trainingRows(paired, (row) => row.speed)!,
              scope,
              title: l.perfSpeedTrend,
              unit: PerformanceUnit.kmh,
              method: l.perfSpeedMethod,
            )),
        _graph(
            context,
            l.perfHeartTrend,
            _trainingPoints(
              context,
              _trainingRows(paired, (row) => row.heartAverage)!,
              scope,
              title: l.perfHeartTrend,
              unit: PerformanceUnit.bpm,
              method: l.perfHeartMethod,
            )),
      ],
    ];
  }
}

List<_GraphPoint> _trainingPoints(
  BuildContext context,
  List<_Record> rows,
  _MetricScope scope, {
  required String title,
  required PerformanceUnit unit,
  required String method,
}) =>
    [
      for (final row in rows)
        _GraphPoint(
          '${_date(context, row.date!)} · ${row.training!.recording.name}',
          _Metric(title, unit, [row], method, note: method),
          scope,
        ),
    ];

String _category(AppLocalizations l, TrainingCategory? value) =>
    switch (value) {
      TrainingCategory.intervals => l.trainIntervals,
      TrainingCategory.speed => l.trainSpeed,
      TrainingCategory.endurance => l.trainEndurance,
      TrainingCategory.agility => l.trainAgility,
      TrainingCategory.recovery => l.trainRecovery,
      TrainingCategory.fitnessTest => l.trainFitnessTest,
      null => l.perfUnknown,
    };
