import '../../physical/pages.dart';
import '../../precision.dart';
import '../../account/mobile_format.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app_scope.dart';
import '../../l10n/app_localizations.dart';
import '../../routing/app_router.dart';
import '../../training/training_session.dart';
import '../../training/training_store.dart';
import '../account/watch_status_ui.dart';
import '../training/training_pages.dart';
import '../../routing/primary_shell.dart';
import '../../routing/screen_refresh.dart';
import '../home/home_dashboard.dart' show HomeNavigation;
import 'performance_views.dart';
import 'performance_readout.dart';
import 'performance_projection.dart';
import 'performance_source.dart';

part 'performance_overview.dart';
part 'performance_training.dart';
part 'performance_officiating.dart';

class PerformancePage extends StatefulWidget {
  const PerformancePage(
      {super.key, this.initialPeriod = PerformancePeriod.fourWeeks});

  static const refinedOverview =
      bool.fromEnvironment('FORREF_M04_OVERVIEW', defaultValue: true);

  final PerformancePeriod initialPeriod;

  @override
  State<PerformancePage> createState() => _PerformancePageState();
}

class _PerformancePageState extends State<PerformancePage> {
  late final _PerformanceSettings _selection;
  late Future<PerformanceSnapshot> _data;
  late AppScope _scope;
  bool _loaded = false;
  bool _active = false;
  int _series = 0;
  final _reads = ScreenRefresh<PerformanceSnapshot>();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _active = PrimaryTabActivity.isActive(context);
    if (_loaded) {
      if (_active) _data = _reads.request(PerformanceSource(_scope).load);
      return;
    }
    _loaded = true;
    _scope = AppScope.of(context);
    _selection =
        _PerformanceSettings(_scope.storageRoot, period: widget.initialPeriod);
    _data = _reads.request(PerformanceSource(_scope).load);
    _scope.sync.trainingReceipts.addListener(_refresh);
    _scope.sync.rehearsalReceipts.addListener(_refresh);
  }

  @override
  void dispose() {
    if (_loaded) {
      _scope.sync.trainingReceipts.removeListener(_refresh);
      _scope.sync.rehearsalReceipts.removeListener(_refresh);
      _selection.dispose();
    }
    super.dispose();
  }

  void _retry() {
    _scope.trainingStore?.invalidate();
    _refresh();
  }

  void _refresh() {
    if (!mounted || !_active) return;
    final data = _reads.request(PerformanceSource(_scope).load);
    setState(() {
      _data = data;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (PerformancePage.refinedOverview) return _refined(context);
    final l = _local(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.perfTitle), actions: [
        EvolutionButton(_selection.season),
        IconButton(
            onPressed: _retry,
            icon: const Icon(Icons.refresh),
            tooltip: l.retryAction),
      ]),
      body: ListenableBuilder(
        listenable: _selection,
        builder: (context, _) => FutureBuilder(
          future: _data,
          builder: (context, snapshot) {
            final data = snapshot.data;
            final range = _selection.range;
            if (data == null) {
              return Center(
                  child: snapshot.hasError
                      ? Text(l.perfOffline)
                      : const CircularProgressIndicator());
            }
            return _list([
              _PeriodControl(settings: _selection),
              if (range == null)
                _notice(l.perfSeasonMissing)
              else
                ..._overview(context, data, range),
              _link(Icons.fitness_center, l.perfTraining,
                  () => _push(context, _TrainingPerformance(data, _selection))),
              _link(
                  Icons.sports_soccer,
                  l.perfOfficiating,
                  () => _push(
                      context, _OfficiatingPerformance(data, _selection))),
            ]);
          },
        ),
      ),
    );
  }

  Widget _refined(BuildContext context) => _PerformanceOverview(
        scope: _scope,
        settings: _selection,
        data: _data,
        refresh: _retry,
        readOverview: (data, range, series) =>
            _readOverview(context, data, range, series),
      );

  _OverviewData _readOverview(BuildContext context, PerformanceSnapshot data,
      PerformanceRange range, int series) {
    final l = _local(context);
    final training = data.independent(range);
    final datedMatches = data.officiated(range);
    final matches = data.matchesPartiallyRead && datedMatches?.isEmpty == true
        ? null
        : datedMatches;
    final trainingRecords = _trainingRows(training, (entry) => entry.duration);
    final matchRecords =
        _matchRows(matches, (_) => const Measurement.included(1));
    final warmupMatches =
        _matchRows(matches, (entry) => data.warmupPresence(entry.id));
    final measure = [l.perfDuration, l.perfSessions, l.perfMatches][series];
    final units = series == 0 ? PerformanceUnit.minutes : PerformanceUnit.count;
    final bins = (range.days == 7
            ? List.generate(7, (i) {
                final d = range.first.add(Duration(days: i));
                return PerformanceRange(d, d);
              })
            : range.weeksInRange())
        .map((bin) {
      final rows = (series == 2 ? matchRecords : trainingRecords)
          ?.where((r) => bin.includes(r.date!))
          .toList();
      return _GraphPoint(
          _rangeLabel(context, bin),
          _Metric(
            measure,
            units,
            rows,
            series == 0
                ? l.perfDurationMethod
                : series == 1
                    ? l.perfTrainingScope
                    : l.perfMatchScope,
            reduction: series == 0 ? Reduction.sum : Reduction.count,
            emptyIsZero: true,
          ),
          _MetricScope(bin));
    }).toList();
    return (
      bins: bins,
      metrics: [
        _Metric(l.perfSessions, PerformanceUnit.count, trainingRecords,
            l.perfTrainingScope,
            reduction: Reduction.count),
        _Metric(l.perfMatches, PerformanceUnit.count, matchRecords,
            l.perfMatchScope,
            reduction: Reduction.count),
        _Metric(l.perfDuration, PerformanceUnit.time, trainingRecords,
            l.perfDurationMethod,
            emptyIsZero: true),
        _Metric(l.perfWarmMatches, PerformanceUnit.count, warmupMatches,
            l.perfWarmMethod,
            reduction: Reduction.count, withholdIfUnresolved: true),
      ],
      hasPeriodRecords:
          training?.isNotEmpty == true || matches?.isNotEmpty == true,
      hasHistory: data.independent()?.isNotEmpty == true ||
          data.matches?.isNotEmpty == true,
      unavailable: training == null || matches == null,
    );
  }

  List<Widget> _overview(
      BuildContext context, PerformanceSnapshot data, PerformanceRange range) {
    final readout = _readOverview(context, data, range, _series);
    final l = _local(context);
    final view = _MetricScope(range);
    return [
      if (data.matchesPartiallyRead) _notice(l.perfUndated),
      if (readout.unavailable) _notice(l.perfOffline),
      if (!readout.hasPeriodRecords && !readout.unavailable)
        _notice(l.perfNoActivity),
      _heading(context, l.perfActivity),
      for (final metric in readout.metrics) _tile(context, metric, view),
      _heading(context, l.perfTimeline),
      _choices([l.perfMinutes, l.perfSessions, l.perfMatches], _series,
          (value) => setState(() => _series = value)),
      _graph(context, readout.bins.first.metric.title, readout.bins),
    ];
  }
}

class _PerformanceSettings extends ChangeNotifier {
  _PerformanceSettings(Directory? root, {required this.period})
      : _file = root == null
            ? null
            : File('${root.path}/forref_performance_settings_v1.json') {
    try {
      final file = _file;
      if (file == null || !file.existsSync()) return;
      final data = jsonDecode(file.readAsStringSync());
      if (data is! Map) return;
      _legacyUnits = data['imperial'];
      final first = DateTime.tryParse('${data['seasonFirst']}');
      final last = DateTime.tryParse('${data['seasonLast']}');
      if (first != null && last != null && !last.isBefore(first)) {
        season = PerformanceRange(first, last);
      }
    } on Exception {
      preferencesUnavailable = true;
    }
  }

  final File? _file;
  final _today = DateTime.now();
  PerformancePeriod period;
  PerformanceRange? season;
  Object? _legacyUnits;
  bool preferencesUnavailable = false;
  PerformanceRole? refereeRole;
  String? competition;
  String? planId;
  TrainingEvidence? trainingStructure;

  PerformanceRange? get range => period == PerformancePeriod.season
      ? season
      : PerformanceRange.recent(period, _today);

  void select(PerformancePeriod selection) {
    period = selection;
    notifyListeners();
  }

  void setSeason(DateTimeRange value) {
    season = PerformanceRange(value.start, value.end);
    _save();
  }

  void _save() {
    final file = _file;
    if (file != null) {
      try {
        final next = File('${file.path}.tmp');
        next.writeAsStringSync(
            jsonEncode({
              if (_legacyUnits is bool) 'imperial': _legacyUnits,
              'seasonFirst': season?.first.toIso8601String(),
              'seasonLast': season?.last.toIso8601String(),
            }),
            flush: true);
        next.renameSync(file.path);
        preferencesUnavailable = false;
      } on FileSystemException {
        preferencesUnavailable = true;
      }
    }
    notifyListeners();
  }
}

class _PeriodControl extends StatelessWidget {
  const _PeriodControl({required this.settings});
  final _PerformanceSettings settings;

  @override
  Widget build(BuildContext context) {
    final l = _local(context);
    final range = settings.range;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _choices(
          [l.perfFour, l.perfEight, l.perfSeason, l.homeWeek, l.fmMonth],
          settings.period.index,
          (index) => settings.select(PerformancePeriod.values[index])),
      if (range != null)
        _notice('${l.perfScope} · ${_rangeLabel(context, range)}'),
      if (settings.period == PerformancePeriod.season)
        OutlinedButton.icon(
          icon: const Icon(Icons.date_range_outlined),
          label: Text(l.perfSeasonDates),
          onPressed: () => _pickSeason(context, settings),
        ),
      if (settings.preferencesUnavailable) _notice(l.perfOffline),
    ]);
  }
}

Future<void> _pickSeason(
    BuildContext context, _PerformanceSettings settings) async {
  final season = settings.season;
  final result = await showDateRangePicker(
    context: context,
    firstDate: DateTime(1900),
    lastDate: DateTime(2200, 12, 31),
    initialDateRange: season == null
        ? null
        : DateTimeRange(
            start: DateTime(
                season.first.year, season.first.month, season.first.day),
            end:
                DateTime(season.last.year, season.last.month, season.last.day)),
  );
  if (context.mounted && result != null) settings.setSeason(result);
}

AppLocalizations _local(BuildContext context) => AppLocalizations.of(context);

Future<void> _push(BuildContext context, Widget page) => Navigator.of(context)
    .push<void>(MaterialPageRoute<void>(builder: (context) => page));

Widget _list(List<Widget> items) => ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
      children: items,
    );

Widget _notice(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(text),
    );

Widget _heading(BuildContext context, String label) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(label, style: Theme.of(context).textTheme.titleLarge),
    );

Widget _link(IconData icon, String name, VoidCallback open) => ListTile(
      leading: Icon(icon),
      title: Text(name),
      trailing: const Icon(Icons.chevron_right),
      onTap: open,
    );

Widget _choices(List<String> labels, int selected, ValueChanged<int> change) =>
    Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (var i = 0; i < labels.length; i++)
          ChoiceChip(
              label: Text(labels[i]),
              selected: selected == i,
              onSelected: (_) => change(i)),
      ],
    );

String _date(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatCompactDate(date);

String _rangeLabel(BuildContext context, PerformanceRange range) =>
    '${_date(context, range.first)} – ${_date(context, range.last)}';

class _MetricScope {
  const _MetricScope(this.range, {this.filters = ''});
  final PerformanceRange range;
  final String filters;

  String value(BuildContext context, num? value, PerformanceUnit unit) {
    if (value == null) return _local(context).perfUnavailable;
    final localized = NumberFormat.decimalPatternDigits(
      locale: _local(context).localeName,
      decimalDigits: unit == PerformanceUnit.count ? 0 : 1,
    );
    return switch (unit) {
      PerformanceUnit.time => formatTrainingClock(value.round()),
      PerformanceUnit.minutes =>
        '${localized.format(value / 60000)} ${_local(context).perfMinutes.toLowerCase()}',
      PerformanceUnit.count || PerformanceUnit.rate => localized.format(value),
      PerformanceUnit.meters => formatMobileDistance(context, value),
      PerformanceUnit.kmh => formatMobileSpeed(context, value),
      PerformanceUnit.bpm => formatMobileHeartRate(context, value),
      PerformanceUnit.percent => '${localized.format(value)}%',
    };
  }
}

class _Record {
  const _Record.training(this.training, this.measure) : match = null;
  const _Record.match(this.match, this.measure) : training = null;
  final TrainingEvidence? training;
  final MatchEvidence? match;
  final Measurement measure;

  DateTime? get date => training?.recording.date ?? match?.date;
}

List<_Record>? _trainingRows(List<TrainingEvidence>? source,
        Measurement Function(TrainingEvidence) read) =>
    source?.map((row) => _Record.training(row, read(row))).toList();

List<_Record>? _matchRows(List<MatchEvidence>? source,
        Measurement Function(MatchEvidence) read) =>
    source?.map((row) => _Record.match(row, read(row))).toList();

class _Metric {
  const _Metric(
    this.title,
    this.unit,
    this.rows,
    this.method, {
    this.reduction = Reduction.sum,
    this.divisor = 1,
    this.emptyIsZero = false,
    this.withholdIfUnresolved = false,
    this.summary,
    this.rowUnit,
    this.note,
  });
  final String title;
  final PerformanceUnit unit;
  final List<_Record>? rows;
  final String method;
  final Reduction reduction;
  final double divisor;
  final bool emptyIsZero;
  final bool withholdIfUnresolved;
  final num? Function()? summary;
  final PerformanceUnit? rowUnit;
  final String? note;

  ReducedCoverage? get coverage =>
      rows == null ? null : coverageOf(rows!.map((row) => row.measure));

  num? get value {
    final source = rows;
    if (source == null) return null;
    if (withholdIfUnresolved &&
        source.any((row) =>
            row.measure.state == MeasurementState.conflict ||
            row.measure.state == MeasurementState.pending)) {
      return null;
    }
    if (summary != null) return summary!();
    if (source.isEmpty && emptyIsZero) return 0;
    final total =
        reduceMeasurements(source.map((row) => row.measure), reduction);
    if (total == null) return null;
    return divisor == 1 ? total : total / divisor;
  }
}

String _coverageLine(AppLocalizations l, ReducedCoverage? coverage) {
  if (coverage == null) return l.perfOffline;
  return '${l.perfCoverage} · ${coverage.eligible} / ${coverage.known}';
}

Widget _tile(BuildContext context, _Metric metric, _MetricScope scope) {
  final l = _local(context);
  return Card(
      child: ListTile(
    title: Text(metric.title),
    subtitle: Text(
        '${scope.value(context, metric.value, metric.unit)} · ${_coverageLine(l, metric.coverage)}'),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => _push(context, _MetricDetails(metric, scope)),
  ));
}

class _GraphPoint {
  const _GraphPoint(this.label, this.metric, this.scope);
  final String label;
  final _Metric metric;
  final _MetricScope scope;
}

Widget _graph(BuildContext context, String title, List<_GraphPoint> points) {
  final l = _local(context);
  final maximum = points.fold<num>(
      0, (highest, point) => math.max(highest, point.metric.value ?? 0));
  return Card(
      child: Padding(
    padding: const EdgeInsets.all(12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      if (points.isEmpty) _notice(l.perfNoActivity),
      for (final point in points)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(point.label),
          subtitle:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(point.scope
                .value(context, point.metric.value, point.metric.unit)),
            if (maximum > 0 && point.metric.value != null)
              LinearProgressIndicator(
                  value: (point.metric.value! / maximum).clamp(0, 1)),
          ]),
          trailing: const Icon(Icons.chevron_right),
          onTap: () =>
              _push(context, _MetricDetails(point.metric, point.scope)),
        ),
    ]),
  ));
}

String _stateLabel(AppLocalizations l, Measurement measure) =>
    switch (measure.state) {
      MeasurementState.included =>
        measure.amount == 0 ? l.perfVerifiedZero : l.perfIncluded,
      MeasurementState.partial => l.perfPartial,
      MeasurementState.unavailable => l.perfUnavailable,
      MeasurementState.pending => l.perfPending,
      MeasurementState.conflict => l.perfConflict,
    };

class _MetricDetails extends StatefulWidget {
  const _MetricDetails(this.metric, this.scope);
  final _Metric metric;
  final _MetricScope scope;

  @override
  State<_MetricDetails> createState() => _MetricDetailsState();
}

class _MetricDetailsState extends State<_MetricDetails> {
  bool _includedOnly = false;

  @override
  Widget build(BuildContext context) {
    final l = _local(context);
    final metric = widget.metric;
    final scope = widget.scope;
    final coverage = metric.coverage;
    final selected = metric.rows
        ?.where((row) => !_includedOnly || row.measure.eligible)
        .toList();
    final percent = coverage == null ? null : coveragePercentage(coverage);
    return Scaffold(
        appBar: AppBar(title: Text(metric.title)),
        body: _list([
          _heading(context, scope.value(context, metric.value, metric.unit)),
          _notice(_rangeLabel(context, scope.range)),
          if (scope.filters.isNotEmpty)
            _notice('${l.perfFilterContext} · ${scope.filters}'),
          _notice(metric.method),
          _heading(context, l.perfRecords),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l.perfIncludedOnly),
            value: _includedOnly,
            onChanged: (value) => setState(() => _includedOnly = value),
          ),
          if (selected == null)
            _notice(l.perfOffline)
          else if (selected.isEmpty)
            _notice(_includedOnly ? l.perfNoMatches : l.perfNoActivity),
          for (final row in selected ?? <_Record>[])
            _recordTile(context, row, scope, metric),
          _heading(context, l.perfCoverage),
          _notice(_coverageLine(l, coverage)),
          if (coverage != null)
            _notice(
                '${l.perfPartial} ${coverage.partial} · ${l.perfUnavailable} ${coverage.unavailable} · '
                '${l.perfPending} ${coverage.pending} · ${l.perfConflict} ${coverage.conflict}'
                '${percent == null ? '' : ' · ${scope.value(context, percent, PerformanceUnit.percent)}'}'),
          _notice(l.perfCoveredMeaning),
          _heading(context, l.perfMethodology),
          _notice(l.perfMethodVersion),
          _notice(metric.method),
          if (metric.note case final note?) _notice(note),
        ]));
  }
}

Widget _recordTile(
    BuildContext context, _Record row, _MetricScope scope, _Metric metric) {
  final l = _local(context);
  final date = row.date;
  final amount = row.measure.amount;
  final summary = [
    date == null ? l.perfUnknownDate : _date(context, date),
    _stateLabel(l, row.measure),
    if (amount != null)
      scope.value(context, amount, metric.rowUnit ?? metric.unit),
    if (!row.measure.eligible && metric.note != null) metric.note!,
  ].join(' · ');
  if (row.training case final training?) {
    final record = training.recording;
    return ListTile(
      title: Text(record.name),
      subtitle: Text(
          '$summary\n${l.trainSource} · ${record.completed ? l.trainingCompleted : l.trainingEndedEarly}'),
      onTap: () => _push(context, TrainingSessionPage(record.id)),
    );
  }
  final match = row.match!;
  return _MatchLink(match, subtitle: summary);
}
