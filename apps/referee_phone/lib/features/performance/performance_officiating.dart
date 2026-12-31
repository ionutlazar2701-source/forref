part of 'performance_page.dart';

class _OfficiatingPerformance extends StatefulWidget {
  const _OfficiatingPerformance(this.data, this.settings, {this.category});
  final EventCategory? category;
  final PerformanceSnapshot data;
  final _PerformanceSettings settings;

  @override
  State<_OfficiatingPerformance> createState() =>
      _OfficiatingPerformanceState();
}

class _OfficiatingPerformanceState extends State<_OfficiatingPerformance> {
  late int _section = widget.category == null ? 0 : 1;
  int _physical = 0;
  late EventCategory _event = widget.category ?? EventCategory.goal;

  @override
  Widget build(BuildContext context) {
    final l = _local(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.perfOfficiating)),
      body: ListenableBuilder(
        listenable: widget.settings,
        builder: (context, _) {
          final range = widget.settings.range;
          final all = range == null ? null : widget.data.officiated(range);
          final alternatives = widget.data.matches
                  ?.map((row) => row.competition ?? '')
                  .toSet()
                  .toList() ??
              [];
          alternatives.sort();
          final choice = widget.settings.competition;
          final role = widget.settings.refereeRole;
          final known = range == null
              ? null
              : widget.data.officiated(range,
                  role: role,
                  competition: choice,
                  unknownCompetition: choice == '');
          final contextLabel = [
            _roleLabel(l, role),
            choice == null
                ? l.perfAllCompetitions
                : _competitionLabel(l, choice),
          ].join(' · ');
          final scope =
              range == null ? null : _MetricScope(range, filters: contextLabel);
          return _list([
            _PeriodControl(settings: widget.settings),
            DropdownButtonFormField<PerformanceRole>(
              initialValue: role,
              decoration: InputDecoration(labelText: l.perfRole),
              hint: Text(l.perfAllRoles),
              items: [
                DropdownMenuItem(child: Text(l.perfAllRoles)),
                for (final role in PerformanceRole.values)
                  DropdownMenuItem(
                      value: role, child: Text(_roleLabel(l, role))),
              ],
              onChanged: (value) =>
                  setState(() => widget.settings.refereeRole = value),
            ),
            DropdownButtonFormField<String>(
              key: ValueKey(choice),
              initialValue: choice,
              isExpanded: true,
              decoration: InputDecoration(labelText: l.competition),
              hint: Text(l.perfAllCompetitions),
              items: [
                DropdownMenuItem(child: Text(l.perfAllCompetitions)),
                for (final competition in alternatives)
                  DropdownMenuItem(
                      value: competition,
                      child: Text(_competitionLabel(l, competition),
                          overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (value) =>
                  setState(() => widget.settings.competition = value),
            ),
            _choices([
              l.perfActivity,
              l.perfEvents,
              l.perfPhysical,
              l.perfPreparation
            ], _section, (value) => setState(() => _section = value)),
            if (widget.data.matchesPartiallyRead) _notice(l.perfUndated),
            if (scope == null)
              _notice(l.perfSeasonMissing)
            else if (known == null)
              _notice(l.perfOffline)
            else if (known.isEmpty)
              _notice(widget.data.matchesPartiallyRead
                  ? l.perfOffline
                  : all?.isEmpty == true
                      ? l.perfNoActivity
                      : l.perfNoMatches)
            else
              ...switch (_section) {
                0 => _activity(context, known, scope),
                1 => _events(context, known, scope),
                2 => _physicalData(context, known, scope),
                _ => _preparation(context, known, scope),
              },
          ]);
        },
      ),
    );
  }

  List<Widget> _activity(
      BuildContext context, List<MatchEvidence> known, _MetricScope scope) {
    final l = _local(context);
    final rows = _matchRows(known, (_) => const Measurement.included(1))!;
    final competitions = known.map((match) => match.competition).toSet();
    final knownCompetition = _matchRows(
        known,
        (match) => match.competition == null
            ? const Measurement.unavailable()
            : const Measurement.included(1));
    return [
      _tile(
          context,
          _Metric(l.perfMatches, PerformanceUnit.count, rows, l.perfMatchScope,
              reduction: Reduction.count),
          scope),
      _tile(
          context,
          _Metric(
              l.perfPlaying,
              PerformanceUnit.time,
              _matchRows(
                  known,
                  (match) => match.playingMs != null
                      ? Measurement.included(match.playingMs!)
                      : _noTemporal(match)),
              l.watchPlayingMethod,
              note: l.perfPlayingMissing),
          scope),
      _tile(
          context,
          _Metric(l.perfCompetitionCount, PerformanceUnit.count,
              knownCompetition, l.perfCompetitionMethod,
              summary: () => competitions.whereType<String>().length),
          scope),
      _graph(context, l.perfMonthly, [
        for (final bin in scope.range.monthsInRange())
          _GraphPoint(
              _rangeLabel(context, bin),
              _Metric(
                l.perfMatches,
                PerformanceUnit.count,
                rows.where((row) => bin.includes(row.date!)).toList(),
                l.perfMatchScope,
                reduction: Reduction.count,
              ),
              _MetricScope(bin, filters: scope.filters)),
      ]),
      _graph(context, l.perfRoleSplit, [
        for (final role in PerformanceRole.values)
          _GraphPoint(
              _roleLabel(l, role),
              _Metric(
                l.perfMatches,
                PerformanceUnit.count,
                rows.where((r) => r.match!.role == role).toList(),
                l.perfMatchScope,
                reduction: Reduction.count,
              ),
              _MetricScope(scope.range,
                  filters: '${scope.filters} · ${_roleLabel(l, role)}')),
      ]),
      _graph(context, l.perfCompetitionSplit, [
        for (final competition in competitions)
          _GraphPoint(
              _competitionLabel(l, competition),
              _Metric(
                l.perfMatches,
                PerformanceUnit.count,
                rows.where((r) => r.match!.competition == competition).toList(),
                l.perfMatchScope,
                reduction: Reduction.count,
              ),
              _MetricScope(scope.range,
                  filters:
                      '${scope.filters} · ${_competitionLabel(l, competition)}')),
      ]),
    ];
  }

  List<Widget> _events(
      BuildContext context, List<MatchEvidence> matches, _MetricScope scope) {
    final l = _local(context);
    final selected = _MetricScope(scope.range,
        filters: '${scope.filters} · ${_eventLabel(l, _event)}');
    final known = _matchRows(matches, (row) => row.event(_event).known)!;
    final verified = _matchRows(matches, (row) => row.event(_event).verified)!;
    return [
      DropdownButtonFormField<EventCategory>(
        initialValue: _event,
        decoration: InputDecoration(labelText: l.perfEvents),
        items: [
          for (final value in EventCategory.values)
            DropdownMenuItem(value: value, child: Text(_eventLabel(l, value)))
        ],
        onChanged: (value) {
          if (value != null) setState(() => _event = value);
        },
      ),
      _notice(l.perfKnownVsVerified),
      _tile(
          context,
          _Metric(l.perfKnownEvents, PerformanceUnit.count, known,
              l.perfEventsMethod,
              note: l.perfNoVerification),
          selected),
      _tile(
          context,
          _Metric(l.perfVerifiedEvents, PerformanceUnit.count, verified,
              l.perfEventsMethod,
              note: l.perfNoVerification),
          selected),
      _tile(
          context,
          _Metric(l.perfMeanEvents, PerformanceUnit.rate, verified,
              l.perfEventsMethod,
              reduction: Reduction.mean,
              note: l.perfNoVerification,
              rowUnit: PerformanceUnit.count),
          selected),
      _tile(
          context,
          _Metric(l.perfEventCoverage, PerformanceUnit.count, verified,
              l.perfKnownVsVerified,
              reduction: Reduction.count, note: l.perfNoVerification),
          selected),
    ];
  }

  List<Widget> _physicalData(
      BuildContext context, List<MatchEvidence> matches, _MetricScope scope) {
    final l = _local(context);
    final unit = [
      PerformanceUnit.meters,
      PerformanceUnit.kmh,
      PerformanceUnit.bpm
    ][_physical];
    final names = [
      [l.perfTotalDistance, l.perfMeanMatchDistance],
      [l.perfMatchSpeed, l.perfMatchTopSpeed],
      [l.perfMatchHeart, l.perfMatchPeak],
    ][_physical];
    Measurement measure(MatchEvidence match, bool peak) {
      final activity = match.activity;
      final value = switch (_physical) {
        0 => activity?.meters,
        1 => peak ? activity?.peak : activity?.speed,
        _ => peak ? activity?.high : activity?.bpm,
      };
      return value == null
          ? const Measurement.unavailable()
          : Measurement.included(value);
    }

    final available = matches.any((match) => measure(match, false).eligible);
    return [
      _choices([l.perfDistance, l.perfSpeed, l.perfHeart], _physical,
          (value) => setState(() => _physical = value)),
      _notice(available ? l.watchMeasuresMethod : l.perfPhysicalMissing),
      for (final (index, title) in names.indexed)
        _tile(
            context,
            _Metric(
                title,
                unit,
                _matchRows(matches, (row) => measure(row, index == 1)),
                l.watchMeasuresMethod,
                reduction: _physical == 0
                    ? (index == 0 ? Reduction.sum : Reduction.mean)
                    : (index == 0 ? Reduction.mean : Reduction.maximum),
                note: l.perfPhysicalMissing),
            scope),
    ];
  }

  List<Widget> _preparation(
      BuildContext context, List<MatchEvidence> matches, _MetricScope scope) {
    final l = _local(context);
    final data = widget.data;
    final known = _matchRows(matches, (_) => const Measurement.included(1));
    final presence = _matchRows(matches, (row) => data.warmupPresence(row.id));
    final duration = _matchRows(
        matches,
        (row) =>
            data.warmupFor(row.id)?.duration ?? data.warmupPresence(row.id));
    final associations = matches.reversed
        .map((match) => (match, data.warmupFor(match.id)))
        .where((pair) => pair.$2 != null)
        .toList();
    return [
      _tile(
          context,
          _Metric(l.perfMatches, PerformanceUnit.count, known, l.perfMatchScope,
              reduction: Reduction.count),
          scope),
      _tile(
          context,
          _Metric(l.perfWarmMatches, PerformanceUnit.count, presence,
              l.perfWarmMethod,
              reduction: Reduction.count,
              withholdIfUnresolved: true,
              note: l.perfNoWarmupLink),
          scope),
      _tile(
          context,
          _Metric(l.perfWarmCount, PerformanceUnit.count, presence,
              l.perfWarmMethod,
              reduction: Reduction.count,
              withholdIfUnresolved: true,
              note: l.perfNoWarmupLink),
          scope),
      _tile(
          context,
          _Metric(l.perfWarmDuration, PerformanceUnit.time, duration,
              l.perfWarmMethod,
              note: l.perfNoWarmupLink),
          scope),
      _tile(
          context,
          _Metric(l.perfWarmAverage, PerformanceUnit.time, duration,
              l.perfWarmPolicy,
              summary: () => null, note: l.perfWarmPolicy),
          scope),
      _notice(l.perfWarmMissing),
      _heading(context, l.perfWarmRecent),
      if (associations.isEmpty) _notice(l.perfNoWarmupLink),
      for (final (match, entry) in associations)
        Card(
            child: Column(children: [
          _MatchLink(match, subtitle: _date(context, match.date!)),
          ListTile(
            title: Text(entry!.recording.name),
            subtitle: Text('${formatTrainingClock(entry.recording.recorded)} · '
                '${entry.recording.completed ? l.trainingCompleted : l.trainingEndedEarly}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                _push(context, TrainingSessionPage(entry.recording.id)),
          ),
        ])),
    ];
  }
}

Measurement _noTemporal(MatchEvidence evidence) => evidence.conflicted
    ? const Measurement.conflict()
    : evidence.official
        ? const Measurement.pending()
        : const Measurement.unavailable();

String _roleLabel(AppLocalizations l, PerformanceRole? role) => switch (role) {
      PerformanceRole.referee => l.perfMainRole,
      PerformanceRole.assistant => l.perfAssistantRole,
      PerformanceRole.other => l.perfOtherRole,
      PerformanceRole.unknown => l.perfUnknownRole,
      null => l.perfAllRoles,
    };

String _competitionLabel(AppLocalizations l, String? competition) =>
    competition == null || competition.isEmpty
        ? l.perfUnknownCompetition
        : competition;

String _eventLabel(AppLocalizations l, EventCategory category) =>
    switch (category) {
      EventCategory.goal => l.perfGoals,
      EventCategory.yellow => l.perfYellow,
      EventCategory.red => l.perfRed,
      EventCategory.substitution => l.perfSubstitutions,
      EventCategory.other => l.perfOtherEvents,
    };

class _MatchLink extends StatelessWidget {
  const _MatchLink(this.match, {required this.subtitle});
  final MatchEvidence match;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final l = _local(context);
    final home = match.homeName ?? l.homeTeam;
    final away = match.awayName ?? l.awayTeam;
    return ListTile(
      title: Text('$home – $away'),
      subtitle: Text([
        subtitle,
        _roleLabel(l, match.role),
        _competitionLabel(l, match.competition),
        match.fromWatch
            ? l.watchSource
            : match.official
                ? l.perfOfficial
                : l.perfArchiveSource,
        if (!match.completed) l.perfIncomplete,
        if (match.conflicted) l.perfConflict,
      ].join(' · ')),
      onTap: () => Navigator.of(context)
          .pushNamed(AppRouter.matchSummary, arguments: match.id),
    );
  }
}
