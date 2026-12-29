part of 'training_pages.dart';

class TrainingHistoryPage extends StatefulWidget {
  const TrainingHistoryPage({super.key, this.planId});
  final String? planId;

  @override
  State<TrainingHistoryPage> createState() => _TrainingHistoryPageState();
}

class _TrainingHistoryPageState extends State<TrainingHistoryPage> {
  String _query = '';
  TrainingCategory? _filter;
  DateTimeRange? _range;
  bool _calendar = false;
  DateTime _month = DateUtils.dateOnly(DateTime.now());
  String? _day;
  final _selection = <String>[];

  bool _advanced = false;
  List<TrainingRecording>? _previous;
  @override
  Widget build(BuildContext context) {
    if (_advanced) return _filters(context);
    return _refreshing(context, () => _list(),
        waiting: () => _list(waiting: true));
  }

  Widget _list({bool waiting = false}) {
    final all = waiting ? _previous : _read(() => _library(context).recordings);
    if (!waiting && all != null) _previous = all;
    final groups = <String, List<v.Item>>{};
    for (final r in all ?? const <TrainingRecording>[]) {
      if (widget.planId != null && r.planId != widget.planId) continue;
      final month =
          DateFormat('MMMM yyyy', _l(context).localeName).format(r.date);
      (groups[month] ??= []).add((
        name: r.name,
        note:
            '${_shortDate(context, r.date)} · ${_clockFor(r) ?? "—"} · ${_distance(context, r.recordedDistanceMeters)}',
        open: () => _open<void>(context, TrainingSessionPage(r.id))
      ));
    }
    return v.history(context,
        groups: [
          for (final e in groups.entries) (month: e.key, items: e.value)
        ],
        state: waiting
            ? v.Load.waiting
            : all == null
                ? v.Load.failed
                : v.Load.ready,
        importing: waiting && groups.isNotEmpty,
        more: () => setState(() => _advanced = true),
        retry: () =>
            setState(() => AppScope.of(context).trainingStore?.invalidate()),
        compare: () => _open<void>(
            context, TrainingComparisonPage(planId: widget.planId)));
  }

  Widget _filters(BuildContext context) {
    final l = _l(context);
    return Scaffold(
        appBar: AppBar(
            leading:
                BackButton(onPressed: () => setState(() => _advanced = false)),
            title: Text(l.trainingHistory)),
        body: _refreshing(context, () {
          final all = _read(() => _library(context).recordings);
          final plans = _read(() => _library(context).plans);
          if (all == null) return _body([_info(l.trainLocalError)]);
          final source = all
              .where((r) => widget.planId == null || widget.planId == r.planId)
              .toList();
          final filtered = source.where((r) {
            final day = DateUtils.dateOnly(r.date);
            return r.name.toLowerCase().contains(_query) &&
                (_filter == null ||
                    plans?[r.planId]?.categoryFor(r.execution['planHash']) ==
                        _filter) &&
                (_range == null ||
                    !day.isBefore(_range!.start) && !day.isAfter(_range!.end));
          }).toList();
          final visible = _calendar && _day != null
              ? filtered.where((r) => trainingDay(r.date) == _day).toList()
              : filtered;
          return _body([
            Text(l.trainingHistory.toUpperCase(), style: display),
            const SizedBox(height: 14),
            _search(l,
                (value) => setState(() => _query = value.trim().toLowerCase())),
            if (plans != null)
              _categoryPicker(
                  l, _filter, (category) => setState(() => _filter = category),
                  filter: true)
            else
              _info(l.trainUnknownCategory),
            ListTile(
              title: Text(l.trainDateRange),
              subtitle: _range == null
                  ? null
                  : Text(
                      '${_date(context, _range!.start)} – ${_date(context, _range!.end)}'),
              leading: const Icon(Icons.date_range_outlined),
              trailing: _range == null
                  ? null
                  : IconButton(
                      tooltip: l.trainingRemove,
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _range = null)),
              onTap: () async {
                final range = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2200, 12, 31),
                    initialDateRange: _range);
                if (mounted && range != null) {
                  setState(() {
                    _range = range;
                    _month = range.start;
                    _day = null;
                  });
                }
              },
            ),
            Wrap(spacing: 8, runSpacing: 4, children: [
              ChoiceChip(
                  label: Text(l.trainList),
                  selected: !_calendar,
                  onSelected: (_) => setState(() => _calendar = false)),
              ChoiceChip(
                  label: Text(l.trainCalendar),
                  selected: _calendar,
                  onSelected: (_) => setState(() => _calendar = true)),
              FilledButton.tonal(
                  onPressed: _selection.length == 2
                      ? () => _open<void>(
                          context,
                          TrainingComparisonPage(
                              referenceId: _selection.first,
                              comparisonId: _selection.last))
                      : null,
                  child: Text('${l.trainCompare} (${_selection.length}/2)')),
            ]),
            if (_selection.isNotEmpty)
              for (final id in _selection)
                if (_library(context).byId[id] case final r?)
                  InputChip(
                      label: Text('${r.name} · ${_date(context, r.date)}'),
                      onDeleted: () => setState(() => _selection.remove(id))),
            if (_calendar) _historyCalendar(context, filtered),
            if (visible.isEmpty)
              _info(source.isEmpty ? l.trainNoRecord : l.trainNoResults),
            for (final record in visible)
              _RecordingTile(
                record: record,
                onTap: () =>
                    _open<void>(context, TrainingSessionPage(record.id)),
                trailing: Checkbox(
                  semanticLabel: l.trainSelectCompare,
                  value: _selection.contains(record.id),
                  onChanged:
                      _selection.length >= 2 && !_selection.contains(record.id)
                          ? null
                          : (selected) => setState(() {
                                if (selected == true) {
                                  _selection.add(record.id);
                                } else {
                                  _selection.remove(record.id);
                                }
                              }),
                ),
              ),
          ]);
        }));
  }

  Widget _historyCalendar(
      BuildContext context, List<TrainingRecording> records) {
    final l = _l(context);
    final material = MaterialLocalizations.of(context);
    final first = DateTime(_month.year, _month.month);
    final offset = (first.weekday % 7 - material.firstDayOfWeekIndex + 7) % 7;
    final days = DateUtils.getDaysInMonth(first.year, first.month);
    final found = <String, int>{};
    for (final record in records) {
      final key = trainingDay(record.date);
      found[key] = (found[key] ?? 0) + 1;
    }
    return Column(children: [
      ListTile(
        title:
            Text(material.formatMonthYear(first), textAlign: TextAlign.center),
        leading: IconButton(
            tooltip: l.trainPrevious,
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() {
                  _month = DateTime(first.year, first.month - 1);
                  _day = null;
                })),
        trailing: IconButton(
            tooltip: l.trainNextMonth,
            icon: const Icon(Icons.chevron_right),
            onPressed: () => setState(() {
                  _month = DateTime(first.year, first.month + 1);
                  _day = null;
                })),
      ),
      Row(children: [
        for (var i = 0; i < 7; i++)
          Expanded(
              child: Center(
                  child: Text(material.narrowWeekdays[
                      (material.firstDayOfWeekIndex + i) % 7]))),
      ]),
      for (var row = 0; row * 7 - offset < days; row++)
        Row(children: [
          for (var col = 0; col < 7; col++)
            Expanded(
                child: _calendarCell(
                    context, first, row * 7 + col - offset + 1, days, found)),
        ]),
    ]);
  }

  Widget _calendarCell(BuildContext context, DateTime first, int day, int days,
      Map<String, int> found) {
    if (day < 1 || day > days) return const SizedBox(height: 48);
    final date = DateTime(first.year, first.month, day);
    final key = trainingDay(date);
    final count = found[key];
    return Semantics(
      label:
          '${_date(context, date)} · ${count ?? 0} ${_l(context).trainRecorded}',
      selected: _day == key,
      child: TextButton(
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: _day == key
              ? Theme.of(context).colorScheme.secondaryContainer
              : null,
        ),
        onPressed: () => setState(() => _day = _day == key ? null : key),
        child: ExcludeSemantics(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('$day'),
          if (count != null)
            Text('• $count', style: Theme.of(context).textTheme.labelSmall),
        ])),
      ),
    );
  }
}

class _RecordingTile extends StatelessWidget {
  const _RecordingTile(
      {required this.record, required this.onTap, this.trailing});
  final TrainingRecording record;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final measures = record.measures;
    return Card(
        child: ListTile(
      leading: Icon(record.completed
          ? Icons.check_circle_outline
          : Icons.stop_circle_outlined),
      title: Text(record.name),
      subtitle: Text([
        _stamp(context, record.date),
        record.completed ? l.trainingCompleted : l.trainingEndedEarly,
        l.trainingRecorded(formatTrainingClock(record.recorded)),
        if (record.recordedDistanceMeters case final distance?)
          '${l.perfDistance} ${formatMobileDistance(context, distance)}',
        if (record.recordedDistanceMeters != null &&
            record.fullyCoveredMovement == null)
          l.trainPartial,
        if (measures.heartRateAverage case final hr?)
          '${l.trainHeartAvg} ${formatMobileHeartRate(context, hr)}',
        l.trainSource,
      ].join(' · ')),
      trailing: trailing ?? const Icon(Icons.chevron_right),
      onTap: onTap,
    ));
  }
}

String _distance(BuildContext context, num? meters) {
  final unit = formatMobileDistance(context, 0).split(' ').last;
  if (meters == null) return '— $unit';
  final raw = formatMobileDistance(context, meters, digits: 1);
  return meters != 0 && raw == formatMobileDistance(context, 0, digits: 1)
      ? formatMobileDistance(context, meters)
      : raw;
}

String? _clockFor(TrainingRecording r) =>
    r.blocks.any((b) => b.activeMs != null)
        ? formatTrainingClock(r.recorded)
        : null;
v.Reading _values(BuildContext c, TrainingRecording r) {
  final hr = r.measures.heartRateAverage;
  final meters = r.recordedDistanceMeters;
  return (
    distance: meters == null ? null : _distance(c, meters).split(' ').first,
    heart: hr == null ? null : formatMobileHeartRate(c, hr).split(' ').first
  );
}

class TrainingSessionPage extends StatelessWidget {
  const TrainingSessionPage(this.executionId, {super.key});
  final String executionId;

  @override
  Widget build(BuildContext context) {
    void sync() => Navigator.of(context).pushNamed(AppRouter.devicesSyncPath);
    void details() => _open<void>(context, _SessionDetails(executionId));
    void compare() =>
        _open<void>(context, TrainingComparisonPage(referenceId: executionId));
    return _refreshing(context, () {
      final r = _read(() => _library(context).byId[executionId]);
      if (r == null) {
        return v.session(context,
            more: sync, sync: sync, compare: compare, details: details);
      }
      final plan = _read(() => _library(context).plans[r.planId]);
      final current = plan != null &&
          !plan.archived &&
          trainingHash(plan.plan) == r.execution['planHash'];
      final l = _l(context);
      return v.session(context,
          more: () => _options(context, [
                (
                  title: l.matchPhysical,
                  go: () =>
                      _open<void>(context, PhysicalSession(Session.training(r)))
                ),
                (title: l.trainDetails, go: details)
              ]),
          sync: sync,
          details: details,
          compare: compare,
          original: current
              ? () => _open<void>(context, TrainingPlanPage(r.planId))
              : r.blocks.isEmpty
                  ? null
                  : () => _open<void>(
                      context,
                      v.Screen(heading: l.fmOriginal, children: [
                        v.pad(v.stack(_timeline(
                            context, r.blocks.map((b) => b.step).toList())))
                      ])),
          name: r.name,
          date: _shortDate(context, r.date, year: true),
          clock: _clockFor(r),
          values: _values(context, r),
          unit: _distance(context, null).split(' ').last,
          interrupted: !r.completed,
          partial: r.execution['pulsePartial'] == true,
          chart: _overviewPulse(r));
    },
        waiting: () => v.session(context,
            more: sync,
            sync: sync,
            details: details,
            compare: compare,
            state: v.Load.waiting));
  }
}

Widget? _overviewPulse(TrainingRecording r) {
  final data = r.execution['pulseV1'];
  if (data is! String || data.isEmpty) return null;
  final series = trainingPulseChanges(data).toList();
  if (series.isEmpty) return null;
  final wall =
      math.max(1, ((r.execution['end'] as Map)['atUtc'] as int) - r.start);
  final breaks = {
    for (final pause in (r.execution['pauses'] as List).cast<Map>())
      (pause['atUtc'] as int) - r.start
  };
  return v.pulseChart(series, wall, breaks);
}

class _SessionDetails extends StatelessWidget {
  const _SessionDetails(this.executionId);
  final String executionId;
  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    return Scaffold(
        appBar: AppBar(title: Text(l.trainDetails), actions: [
          IconButton(
              tooltip: l.matchPhysical,
              icon: const Icon(Icons.monitor_heart_outlined),
              onPressed: () {
                final record = _read(() => _library(context).byId[executionId]);
                if (record != null) {
                  Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) =>
                          PhysicalSession(Session.training(record))));
                }
              })
        ]),
        body: _refreshing(context, () {
          final record = _read(() => _library(context).byId[executionId]);
          if (record == null) return _body([_info(l.trainingUncertain)]);
          final assignments = _read(() => _library(context).assignments);
          final warmup = assignments
              ?.where((w) => w.executionId == executionId)
              .firstOrNull;
          final linkageUncertain = assignments == null ||
              warmup != null && !warmup.matchesPlan(record.execution);
          final measure = record.measures;
          final sampled = record.observedMovement;
          final meters = record.recordedDistanceMeters;
          final intervals = record.blocks
              .where((block) =>
                  block.step['role'] == 'work' ||
                  block.step['role'] == 'recovery')
              .toList();
          return _body([
            PrecisionPanel(label: _stamp(context, record.date), children: [
              Text(record.name, style: display.copyWith(fontSize: 27)),
              Text(formatTrainingClock(record.recorded), style: metric),
              const SizedBox(height: 12),
              Wrap(spacing: 24, runSpacing: 10, children: [
                if (meters != null)
                  Text(formatMobileDistance(context, meters),
                      style: metric.copyWith(fontSize: 24)),
                if (measure.heartRateAverage != null)
                  Text(
                      formatMobileHeartRate(context, measure.heartRateAverage!),
                      style: metric.copyWith(fontSize: 24))
              ])
            ]),
            _heading(context, l.trainHeart),
            _pulseChart(context, record),
            _sessionActions(context, record),
            _info(
                '${_stamp(context, record.date)} · ${record.completed ? l.trainingCompleted : l.trainingEndedEarly}'),
            _heading(context, l.trainOverview),
            _info(l.trainingSnapshot),
            ExpansionTile(title: Text(l.perfMethodology), children: [
              for (final line in [
                l.perfDurationMethod,
                l.perfDistanceMethod,
                l.perfHeartMethod,
                l.trainRouteScope
              ])
                _info(line)
            ]),
            _value(l.trainPlanned, _duration(l, record.planned)),
            _value(l.trainRecorded, formatTrainingClock(record.recorded)),
            _info(meters == null
                ? l.trainingDistanceUnavailable
                : '${l.perfDistance} ${formatMobileDistance(context, meters)}'),
            _info(sampled == null
                ? l.trainingSpeedUnavailable
                : '${l.trainSampledSpeed} ${formatMobileSpeed(context, sampled.speedKmh)}'),
            if (sampled != null && sampled.meters > 0)
              _value(
                  l.accountPace,
                  formatMobilePace(
                      context, sampled.meters, sampled.observedMs)),
            if (linkageUncertain)
              _value(l.trainAssociatedMatch, l.dataUncertain)
            else if (warmup != null)
              FutureBuilder(
                future: AppScope.of(context).database.getMatch(warmup.matchId),
                builder: (context, snapshot) {
                  final match = snapshot.data;
                  return _entry(
                      Icons.sports_soccer,
                      l.trainAssociatedMatch,
                      () => Navigator.of(context).pushNamed(
                          AppRouter.matchSummary,
                          arguments: warmup.matchId),
                      subtitle: match == null
                          ? warmup.matchId
                          : '${homeLabel(match, l)} – ${awayLabel(match, l)}');
                },
              ),
            _heading(context, l.trainExecution),
            _info('${l.trainRepeatRecorded} ${record.recordedRepetitions}'),
            for (var i = 0; i < record.blocks.length; i++)
              _observedTile(context, record, record.blocks[i], i + 1),
            _heading(context, l.trainMovement),
            if (record.track.hasFixes) ...[
              _info(l.trainRouteScope),
              _gaps(context, record),
              if (record.track.partial ||
                  meters != null && record.fullyCoveredMovement == null)
                _info(l.trainPartial),
              _map(context, record.track, heat: false),
              _map(context, record.track, heat: true),
            ] else
              _info(l.trainingRouteUnavailable),
            _info(measure.topSpeedMps == null
                ? l.trainingSpeedUnavailable
                : '${l.accountTopSpeed} ${formatMobileSpeed(context, measure.topSpeedMps! * 3.6)}'),
            _heading(context, l.trainIntervalsAnalysis),
            if (intervals.isEmpty) _info(l.trainNoIntervals),
            for (var i = 0; i < intervals.length; i++)
              _observedTile(context, record, intervals[i], i + 1,
                  interval: true),
            if (intervals.isNotEmpty)
              _intervalCharts(context, record, intervals),
            _value(
                l.trainHeartAvg,
                measure.heartRateAverage == null
                    ? l.dataUnavailable
                    : formatMobileHeartRate(
                        context, measure.heartRateAverage!)),
            _value(
                l.trainHeartMax,
                measure.hrMax == null
                    ? l.dataUnavailable
                    : formatMobileHeartRate(context, measure.hrMax!)),
            _heading(context, l.trainCoverage),
            _value(l.trainSource,
                '${record.name} · ${l.trainVersion} ${record.execution['planRevision']}'),
            _info(l.trainGpsCoverage),
            if (record.track.partial) _info(l.trainPartial),
            if (!record.track.hasFixes) _info(l.trainingRouteUnavailable),
            if (measure.heartRateAverage == null)
              _info(l.trainingHeartUnavailable),
          ]);
        }));
  }
}

Widget _observedTile(BuildContext context, TrainingRecording record,
    RecordedTrainingBlock block, int number,
    {bool interval = false}) {
  final l = _l(context);
  final planned = block.step['durationMs'] as int?;
  final measured = block.activeMs;
  final sampled = interval ? record.movementFor(block) : null;
  final repeat = block.step['repeatIndex'];
  return ExpansionTile(
    tilePadding: EdgeInsets.zero,
    title: Text(
        '$number. ${_role(l, block.step['role'])} · ${block.step['name']}'),
    subtitle: Text(
        '${block.completed ? l.trainingCompleted : measured == null ? l.trainUnobserved : l.trainingEndedEarly}'
        '${repeat == null ? '' : ' · ${l.trainingRepetitions} $repeat/${block.step['repeatTotal']}'}'),
    children: [
      _value(l.trainPlanned,
          planned == null ? l.trainingManual : formatTrainingClock(planned)),
      _value(l.trainRecorded,
          measured == null ? l.dataUnavailable : formatTrainingClock(measured)),
      if (block.step['instruction'] case final String notes
          when notes.isNotEmpty)
        _value(l.trainingInstruction, notes),
      if (interval) ...[
        _value(
            l.trainSampledDistance,
            sampled == null
                ? l.dataUnavailable
                : formatMobileDistance(context, sampled.meters)),
        _value(
            l.trainSampledSpeed,
            sampled == null
                ? l.dataUnavailable
                : formatMobileSpeed(context, sampled.speedKmh)),
        _value(l.trainHeartAvg, l.dataUnavailable),
      ],
    ],
  );
}

Widget _intervalCharts(BuildContext context, TrainingRecording record,
    List<RecordedTrainingBlock> intervals) {
  final l = _l(context);
  final work = intervals.where((b) => b.step['role'] == 'work').toList();
  final speeds =
      work.map((block) => record.movementFor(block)?.speedKmh).toList();
  final maxSpeed = speeds.whereType<double>().fold<double>(0, math.max);
  final maxDuration = intervals
      .expand((b) => [b.step['durationMs'] as int?, b.activeMs])
      .whereType<int>()
      .fold<int>(0, math.max);
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    ExpansionTile(title: Text(l.trainDurationChart), children: [
      for (var i = 0; i < intervals.length; i++) ...[
        _info(
            '${i + 1}. ${_role(l, intervals[i].step['role'])} · ${intervals[i].step['name']}'),
        _bar(context, l.trainPlanned, intervals[i].step['durationMs'] as int?,
            maxDuration, (value) => formatTrainingClock(value.toInt()),
            secondary: true),
        _bar(context, l.trainRecorded, intervals[i].activeMs, maxDuration,
            (value) => formatTrainingClock(value.toInt())),
      ],
    ]),
    if (work.isNotEmpty)
      ExpansionTile(title: Text(l.trainSpeedChart), children: [
        for (var i = 0; i < work.length; i++)
          _bar(context, '${i + 1}. ${work[i].step['name']}', speeds[i],
              maxSpeed, (value) => formatMobileSpeed(context, value)),
      ]),
  ]);
}

Widget _bar(BuildContext context, String label, num? value, num max,
    String Function(num) format,
    {bool secondary = false}) {
  final colors = Theme.of(context).colorScheme;
  return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              '$label · ${value == null ? _l(context).dataUnavailable : format(value)}'),
          if (value != null && max > 0)
            LinearProgressIndicator(
              value: (value / max).clamp(0, 1),
              color: secondary ? colors.secondary : colors.primary,
            ),
        ],
      ));
}

Widget _map(BuildContext context, TrainingTrack track, {required bool heat}) {
  final label = heat ? _l(context).trainHeatmap : _l(context).trainRoute;
  final colors = Theme.of(context).colorScheme;
  return ExpansionTile(title: Text(label), children: [
    Semantics(
        label: label,
        image: true,
        child: SizedBox(
          height: 240,
          width: double.infinity,
          child: CustomPaint(painter: _TrackPainter(track, colors, heat: heat)),
        )),
  ]);
}

class _TrackPainter extends CustomPainter {
  _TrackPainter(this.track, this.colors, {required this.heat});
  final TrainingTrack track;
  final ColorScheme colors;
  final bool heat;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
        Offset.zero & size, Paint()..color = colors.surfaceContainer);
    final fixes = track.segments.expand((segment) => segment).toList();
    if (fixes.isEmpty || size.width < 32 || size.height < 32) return;
    final origin = fixes.first;
    final longitudeScale = math.cos(origin.latitude * math.pi / 180).abs();
    Offset xy(TrainingFix fix) => Offset(
          ((fix.longitude - origin.longitude + 540) % 360 - 180) *
              longitudeScale,
          origin.latitude - fix.latitude,
        );
    final points = fixes.map(xy).toList();
    final x = points.map((p) => p.dx);
    final y = points.map((p) => p.dy);
    final minX = x.reduce(math.min);
    final minY = y.reduce(math.min);
    final width = x.reduce(math.max) - minX;
    final height = y.reduce(math.max) - minY;
    final scale = math.min((size.width - 30) / math.max(width, .000001),
        (size.height - 30) / math.max(height, .000001));
    Offset project(Offset p) => Offset(
          (size.width - width * scale) / 2 + (p.dx - minX) * scale,
          (size.height - height * scale) / 2 + (p.dy - minY) * scale,
        );
    if (!heat) {
      final paint = Paint()
        ..color = colors.primary
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      for (final segment in track.segments) {
        final positions = segment.map((p) => project(xy(p))).toList();
        if (positions.length == 1) {
          canvas.drawCircle(positions.single, 3, paint);
        }
        for (var i = 1; i < positions.length; i++) {
          canvas.drawLine(positions[i - 1], positions[i], paint);
        }
      }
      return;
    }
    const grid = 16.0;
    final bins = <(int, int), int>{};
    for (final point in points.map(project)) {
      final cell = ((point.dx / grid).floor(), (point.dy / grid).floor());
      bins[cell] = (bins[cell] ?? 0) + 1;
    }
    final peak = bins.values.reduce(math.max);
    for (final MapEntry(key: (col, row), value: count) in bins.entries) {
      final fill =
          colors.primary.withValues(alpha: .28 + .72 * math.sqrt(count / peak));
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(col * grid, row * grid, grid - 1, grid - 1),
              const Radius.circular(3)),
          Paint()..color = fill);
    }
  }

  @override
  bool shouldRepaint(_TrackPainter oldDelegate) =>
      oldDelegate.track != track ||
      oldDelegate.colors != colors ||
      oldDelegate.heat != heat;
}

class TrainingComparisonPage extends StatefulWidget {
  const TrainingComparisonPage(
      {super.key, this.referenceId = '', this.comparisonId = '', this.planId});
  final String referenceId;
  final String comparisonId;
  final String? planId;

  @override
  State<TrainingComparisonPage> createState() => _TrainingComparisonPageState();
}

class _TrainingComparisonPageState extends State<TrainingComparisonPage> {
  late String _reference = widget.referenceId;
  late String _comparison = widget.comparisonId;

  Future<void> _select(List<TrainingRecording> records,
      {required bool reference}) async {
    final l = _l(context);
    final current = reference ? _comparison : _reference;
    final selected = await _pickRecording(
        context,
        records.where((r) => r.id != current).toList(),
        reference ? l.trainReferenceSelect : l.trainComparisonSelect);
    if (!mounted || selected == null) return;
    setState(() {
      if (reference) {
        _reference = selected.id;
      } else {
        _comparison = selected.id;
      }
    });
  }

  bool _advanced = false;
  @override
  Widget build(BuildContext context) {
    if (_advanced) return _details(context);
    return _refreshing(context, () => _view(),
        waiting: () => _view(waiting: true));
  }

  Widget _view({bool waiting = false}) {
    final library = waiting ? null : _read(() => _library(context));
    final all = library == null
        ? null
        : _read(() => library.recordings
            .where((r) => widget.planId == null || r.planId == widget.planId)
            .toList());
    final a = all == null ? null : library!.byId[_reference];
    final b = all == null ? null : library!.byId[_comparison];
    bool eligible(TrainingRecording x, TrainingRecording y) =>
        x.id != y.id && x.planId == y.planId && x.hasSameStructure(y);
    final anchor = a ?? b;
    final status = waiting
        ? v.PairState.waiting
        : all == null
            ? v.PairState.failed
            : a != null && b != null
                ? a.id == b.id
                    ? v.PairState.same
                    : eligible(a, b)
                        ? v.PairState.ready
                        : v.PairState.incompatible
                : all.length < 2 ||
                        anchor != null && !all.any((r) => eligible(anchor, r))
                    ? v.PairState.insufficient
                    : v.PairState.select;
    v.Selection? choice(TrainingRecording? r) => r == null
        ? null
        : (
            caption: '${r.name} · ${_shortDate(context, r.date)}',
            values: _values(context, r)
          );
    String? difference;
    bool hearts = false;
    if (status == v.PairState.ready &&
        a != null &&
        b != null &&
        a.completed &&
        b.completed) {
      final m1 = a.execution['metrics'], m2 = b.execution['metrics'];
      hearts = m1 is Map &&
          m2 is Map &&
          m1['hrSamples'] == m2['hrSamples'] &&
          a.measures.heartRateAverage != null &&
          b.measures.heartRateAverage != null;
      final first = a.fullyCoveredMovement, second = b.fullyCoveredMovement;
      if (first != null &&
          second != null &&
          a.recordedDistanceMeters != null &&
          b.recordedDistanceMeters != null) {
        final delta = second.meters - first.meters;
        difference = (delta > 0
                ? '+'
                : delta < 0
                    ? '−'
                    : '') +
            _distance(context, delta.abs()).split(' ').first;
      }
    }
    void pick(bool first) {
      if (all == null) return;
      final other = first ? b : a;
      _select(
          other == null
              ? all
              : all.where((item) => eligible(item, other)).toList(),
          reference: first);
    }

    return v.comparison(context,
        state: status,
        a: choice(a),
        b: choice(b),
        difference: difference,
        comparableHeart: hearts,
        unit: _distance(context, null).split(' ').last,
        pickA: () => pick(true),
        pickB: () => pick(false),
        more: () {
          if (a != null && b != null && a.id != b.id) {
            setState(() => _advanced = true);
          } else if (all == null) {
            setState(() => AppScope.of(context).trainingStore?.invalidate());
          } else {
            _options(context, [
              (title: _l(context).trainReferenceSelect, go: () => pick(true)),
              (title: _l(context).trainComparisonSelect, go: () => pick(false))
            ]);
          }
        });
  }

  Widget _details(BuildContext context) {
    final l = _l(context);
    return Scaffold(
        appBar: AppBar(
            leading:
                BackButton(onPressed: () => setState(() => _advanced = false)),
            title: Text(l.trainCompare)),
        body: _refreshing(context, () {
          final all = _read(() => _library(context).recordings);
          if (all == null) return _body([_info(l.trainLocalError)]);
          final a = _library(context).byId[_reference];
          final b = _library(context).byId[_comparison];
          if (a == null || b == null || a.id == b.id) {
            return _body([_info(l.trainSelectTwo)]);
          }
          final compatible = a.planId == b.planId && a.hasSameStructure(b);
          final fullPair = a.completed && b.completed && compatible;
          final firstSamples = a.execution['metrics'];
          final secondSamples = b.execution['metrics'];
          final sampledHearts = fullPair &&
              firstSamples is Map &&
              secondSamples is Map &&
              firstSamples['hrSamples'] == secondSamples['hrSamples'];
          final firstMovement = a.fullyCoveredMovement;
          final secondMovement = b.fullyCoveredMovement;
          String seconds(num v) => '${v.toStringAsFixed(1)} s';
          String speed(num v) => formatMobileSpeed(context, v);
          String distance(num v) => formatMobileDistance(context, v);
          String beats(num v) => formatMobileHeartRate(context, v);
          String count(num v) => '${v.toInt()}';
          return _body([
            Text(l.trainCompare.toUpperCase(), style: display),
            const SizedBox(height: 14),
            PrecisionPanel(label: l.perfDistance, children: [
              Wrap(spacing: 18, children: [
                for (final rec in [a, b])
                  Text(
                      rec.recordedDistanceMeters == null
                          ? l.dataUnavailable
                          : distance(rec.recordedDistanceMeters!),
                      style: metric.copyWith(fontSize: 23))
              ]),
              if (fullPair && firstMovement != null && secondMovement != null)
                Text(distance(secondMovement.meters - firstMovement.meters),
                    style: metric.copyWith(fontSize: 22)),
              Text(l.fmFormula)
            ]),
            _heading(context, l.trainReference),
            _RecordingTile(
                record: a,
                onTap: () => _open<void>(context, TrainingSessionPage(a.id))),
            TextButton(
                onPressed: () => _select(all, reference: true),
                child: Text(l.trainReferenceSelect)),
            _heading(context, l.trainComparison),
            _RecordingTile(
                record: b,
                onTap: () => _open<void>(context, TrainingSessionPage(b.id))),
            TextButton(
                onPressed: () => _select(all, reference: false),
                child: Text(l.trainComparisonSelect)),
            _info(
                compatible ? l.trainSameStructure : l.trainDifferentStructure),
            _comparisonMetric(
                context,
                l.trainPlanned,
                a.planned == null ? null : a.planned! / 1000,
                b.planned == null ? null : b.planned! / 1000,
                seconds),
            _comparisonMetric(context, l.trainRecorded, a.recorded / 1000,
                b.recorded / 1000, seconds),
            _comparisonMetric(context, l.trainRepeatRecorded,
                a.recordedRepetitions, b.recordedRepetitions, count,
                comparable: compatible),
            _comparisonMetric(context, l.trainSampledDistance,
                firstMovement?.meters, secondMovement?.meters, distance,
                comparable: fullPair),
            _comparisonMetric(context, l.trainSampledSpeed,
                firstMovement?.speedKmh, secondMovement?.speedKmh, speed,
                comparable: fullPair),
            _comparisonMetric(context, l.trainHeartAvg,
                a.measures.heartRateAverage, b.measures.heartRateAverage, beats,
                comparable: sampledHearts),
            _comparisonMetric(context, l.trainHeartMax, a.measures.hrMax,
                b.measures.hrMax, beats,
                comparable: sampledHearts),
            if (compatible)
              ExpansionTile(title: Text(l.trainIntervalsAnalysis), children: [
                for (var i = 0; i < a.blocks.length; i++)
                  if (a.blocks[i].step['role'] == 'work' ||
                      a.blocks[i].step['role'] == 'recovery')
                    _compareInterval(context, a, b, i),
              ]),
          ]);
        }));
  }
}

Widget _compareInterval(
    BuildContext context, TrainingRecording a, TrainingRecording b, int i) {
  final l = _l(context);
  final first = a.blocks[i];
  final second = b.blocks[i];
  final pair = first.completed && second.completed;
  final aGps = a.movementFor(first);
  final bGps = b.movementFor(second);
  final covered = pair &&
      aGps?.observedMs == first.activeMs &&
      bGps?.observedMs == second.activeMs;
  final max = math.max(aGps?.speedKmh ?? 0, bGps?.speedKmh ?? 0);
  String speed(num v) => formatMobileSpeed(context, v);
  return Card(
      child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _info(
                  '${i + 1}. ${_role(l, first.step['role'])} · ${first.step['name']}'),
              _comparisonMetric(
                  context,
                  l.trainRecorded,
                  first.activeMs == null ? null : first.activeMs! / 1000,
                  second.activeMs == null ? null : second.activeMs! / 1000,
                  (value) => '${value.toStringAsFixed(1)} s',
                  comparable: pair),
              if (covered) ...[
                _bar(context, l.trainReference, aGps?.speedKmh, max, speed),
                _bar(context, l.trainComparison, bGps?.speedKmh, max, speed,
                    secondary: true),
              ],
              _comparisonMetric(context, l.trainSampledSpeed, aGps?.speedKmh,
                  bGps?.speedKmh, speed,
                  comparable: covered),
            ],
          )));
}

Widget _comparisonMetric(BuildContext context, String label, num? a, num? b,
    String Function(num) format,
    {bool comparable = true}) {
  final l = _l(context);
  final delta = comparable ? trainingDifference(a, b) : null;
  return Card(
      child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: Theme.of(context).textTheme.titleSmall),
              Row(children: [
                Expanded(
                    child: _value(l.trainReference,
                        a == null ? l.dataUnavailable : format(a))),
                Expanded(
                    child: _value(l.trainComparison,
                        b == null ? l.dataUnavailable : format(b))),
              ]),
              Text(delta == null
                  ? l.trainNotComparable
                  : '${l.trainDifference} ${delta.absolute > 0 ? '+' : ''}${format(delta.absolute)} · '
                      '${delta.percent == null ? l.trainPercentUnavailable : '${delta.percent! > 0 ? '+' : ''}${delta.percent!.toStringAsFixed(1)}%'}'),
            ],
          )));
}

Future<TrainingRecording?> _pickRecording(
        BuildContext context, List<TrainingRecording> records, String title) =>
    _open<TrainingRecording>(
        context,
        Builder(
            builder: (context) => Scaffold(
                  appBar: AppBar(title: Text(title)),
                  body: _body([
                    for (final record in records)
                      _RecordingTile(
                          record: record,
                          onTap: () => Navigator.pop(context, record)),
                  ]),
                )));

Widget _sessionActions(BuildContext context, TrainingRecording record) {
  final l = _l(context);
  final library = _library(context);
  final plan = _read(() => library.plans[record.planId]);
  final peers = library.byPlan[record.planId]
          ?.where((r) => r.id != record.id && r.hasSameStructure(record))
          .toList() ??
      [];
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    if (plan != null &&
        trainingHash(plan.plan) == record.execution['planHash'] &&
        !plan.archived)
      _entry(Icons.list_alt, l.trainPlanDetails,
          () => _open<void>(context, TrainingPlanPage(record.planId)))
    else
      ExpansionTile(
          title: Text(l.fmOriginal),
          children:
              _timeline(context, record.blocks.map((r) => r.step).toList())),
    OutlinedButton(
        onPressed: peers.isEmpty
            ? null
            : () async {
                final other = await _pickRecording(
                    context, peers, l.trainComparisonSelect);
                if (context.mounted && other != null) {
                  await _open<void>(
                      context,
                      TrainingComparisonPage(
                          referenceId: record.id, comparisonId: other.id));
                }
              },
        child: Text(l.trainCompare)),
  ]);
}

Widget _gaps(BuildContext context, TrainingRecording record) {
  final l = _l(context);
  final segments = record.track.segments;
  final count = segments.fold<int>(0, (n, s) => n + s.length);
  final metrics = record.execution['metrics'];
  final gapLabels = <String>[];
  for (int i = 1; i < segments.length; i++) {
    gapLabels.add(
        '${formatTrainingClock(segments[i - 1].last.time)} – ${formatTrainingClock(segments[i].first.time)}');
  }
  return ExpansionTile(
      title: Text('${l.fmGpsFixes} · $count'),
      subtitle: Text('${l.fmGpsGaps} · ${gapLabels.length}'),
      children: [
        if (record.observedMovement case final movement?)
          Text(
              '${l.trainRoute} · ${formatTrainingClock(movement.observedMs)} / ${formatTrainingClock(record.recorded)}'),
        Text(l.fmGpsLegend),
        if (metrics is Map && metrics['trackTruncated'] == true)
          Text(
              '${l.fmGpsEnd} · ${formatTrainingClock(segments.last.last.time)}'),
        if (gapLabels.isNotEmpty) SelectableText(gapLabels.join('   /   ')),
      ]);
}

typedef _Pulse = ({int elapsedMs, int bpm});
Widget _pulseChart(BuildContext context, TrainingRecording record) {
  final l = _l(context);
  final data = record.execution['pulseV1'];
  if (data is! String || data.isEmpty) return _info(l.fmNoPulse);
  final series = trainingPulseChanges(data).toList();
  final span = (record.execution['end'] as Map)['atUtc'] as int;
  final wall = math.max(1, span - record.start);
  final pauses = (record.execution['pauses'] as List).cast<Map>();
  final breaks = <int>{
    for (final pause in pauses) (pause['atUtc'] as int) - record.start
  };
  final color = Theme.of(context).colorScheme.primary;
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    if (record.execution['pulsePartial'] == true) _info(l.trainPartial),
    Row(children: [
      const Column(children: [
        Text('230'),
        SizedBox(height: 42),
        Text('130'),
        SizedBox(height: 42),
        Text('30')
      ]),
      const SizedBox(width: 8),
      Expanded(
          child: Column(children: [
        SizedBox(
            height: 138,
            width: double.infinity,
            child: CustomPaint(
                painter: _PulsePainter(series, wall, breaks, color))),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('00:00'),
          Text(formatTrainingClock(wall ~/ 2)),
          Text(formatTrainingClock(wall))
        ])
      ]))
    ]),
    _info(l.trainHeartScope),
    ExpansionTile(title: Text('${l.fmPulse} · ${series.length}'), children: [
      SizedBox(
          height: 180,
          child: ListView.builder(
              itemCount: series.length,
              itemBuilder: (context, i) => ListTile(
                  dense: true,
                  title: Text(formatTrainingClock(series[i].elapsedMs)),
                  trailing:
                      Text(formatMobileHeartRate(context, series[i].bpm)))))
    ])
  ]);
}

class _PulsePainter extends CustomPainter {
  _PulsePainter(this.series, this.wall, this.breaks, this.color);
  final List<_Pulse> series;
  final int wall;
  final Set<int> breaks;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()..color = line;
    for (int y = 0; y <= 2; y++) {
      for (double x = 0; x < size.width - 3; x += 7) {
        canvas.drawLine(Offset(x, y * size.height / 2),
            Offset(x + 3, y * size.height / 2), pen);
      }
    }
    pen
      ..color = color
      ..strokeWidth = 2;
    Offset? last;
    int previous = 0;
    for (final sample in series) {
      final current = Offset(size.width * sample.elapsedMs / wall,
          size.height * (230 - sample.bpm) / 200);
      if (last != null &&
          sample.elapsedMs - previous <= 5000 &&
          !breaks.any((p) => p >= previous && p <= sample.elapsedMs)) {
        canvas.drawLine(last, current, pen);
      }
      canvas.drawCircle(current, series.length < 80 ? 3 : 1.5, pen);
      last = current;
      previous = sample.elapsedMs;
    }
  }

  @override
  bool shouldRepaint(_PulsePainter old) =>
      old.series != series || old.color != color;
}
