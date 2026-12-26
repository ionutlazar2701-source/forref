part of 'match_summary_page.dart';

String _duration(int ms) {
  final seconds = ms ~/ 1000;
  return '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
}

String _score(WatchScore score) => '${score.$1} – ${score.$2}';

String _period(AppLocalizations l, int number) => [
      l.watchPeriod1,
      l.watchPeriod2,
      l.watchPeriod3,
      l.watchPeriod4
    ][number - 1];

extension _WatchReview on _MatchSummaryPageState {
  List<Widget> _watchResult(MatchReview review, AppLocalizations l) {
    final report = review.watch!;
    final theme = Theme.of(context);
    return [
      Card(
        color: theme.colorScheme.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Text(report.interrupted ? l.watchScoreAtStop : l.matchFinalScore),
            Row(children: [
              Expanded(
                  child: Text(homeLabel(review.match, l),
                      textAlign: TextAlign.center)),
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(_score(report.score),
                      style: theme.textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.bold))),
              Expanded(
                  child: Text(awayLabel(review.match, l),
                      textAlign: TextAlign.center)),
            ]),
            const Divider(),
            for (final p in report.periods)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(_period(l, p.number)),
                subtitle: Text(p.elapsedMs == null
                    ? l.dataUncertain
                    : [
                        _duration(p.elapsedMs!),
                        if (p.elapsedMs! > p.plannedMs)
                          '${l.watchStoppage} ${_duration(p.elapsedMs! - p.plannedMs)}',
                      ].join(' · ')),
                trailing:
                    Text(_score(p.score), style: theme.textTheme.titleMedium),
              ),
          ]),
        ),
      ),
      if (report.playingMs != null)
        _fact(l.matchRecordedDuration, _duration(report.playingMs!), l),
      _notice(l.watchJournal),
    ];
  }

  (String, List<String>) _watchText(
      Match match, ReviewEvent event, AppLocalizations l) {
    final e = event.watch!;
    final title = switch (e.action) {
      'SELECT_KICKOFF' => l.watchSelectKick,
      'CHANGE_KICKOFF' => l.watchChangeKick,
      'KICK_OFF' || 'START_GAME' => l.matchStarted,
      'START_SECOND_HALF' => l.matchRecordPeriodStart,
      'END_FIRST_HALF' || 'END_FIRST_HALF_AT_LIMIT' => l.matchRecordPeriodEnd,
      'PAUSE' => l.watchPaused,
      'RESUME' || 'RESUME_GAME' => l.watchResumed,
      'SUSPEND_GAME' => l.matchSuspended,
      'START_EXTRA_TIME' => l.watchStartExtra,
      'FULL_TIME' ||
      'FULL_TIME_AT_LIMIT' =>
        e.period == 4 ? l.watchEndExtra : l.watchEndRegulation,
      'FINISH' => l.matchEndedTerminal,
      'EMERGENCY_FINISH' => l.watchInterrupted,
      _ => _eventTitle(event, l),
    };
    final phase = switch (e.phase) {
      'PRE' => l.watchBefore,
      'BREAK' => l.watchInterval,
      'FT' => l.watchAfter,
      _ => _period(l, e.period!),
    };
    final clock = e.clockMs;
    final at = e.at?.toLocal();
    final details = [
      [
        phase,
        if (clock != null)
          clock > e.limitMs
              ? "${e.limitMs ~/ 60000}′+${_duration(clock - e.limitMs)}"
              : _duration(clock),
        if (at != null)
          '${l.watchLocalTime} ${formatMobileTime(context, TimeOfDay.fromDateTime(at))}',
      ].join(' · '),
      [
        if (e.teamId != null) teamLabel(match, e.teamId!, l),
        if (e.teamOfficial) l.watchOfficial,
        if (e.incoming.isNotEmpty)
          '${l.watchPlayerOff} ${e.player}'
        else if (e.player.isNotEmpty)
          e.player
        else if (!e.teamOfficial &&
            (e.action == 'GOAL' || e.action == 'DISCIPLINE'))
          l.watchUnlisted,
        if (e.incoming.isNotEmpty) '${l.watchPlayerOn} ${e.incoming}',
      ].join(' · '),
      if (e.reason != null && !event.secondCaution) l.watchReason(e.reason!),
      if (e.observation != null)
        e.observation!.split('/').map(l.watchReason).join(' · '),
      if (e.durationMs != null)
        '${e.action.startsWith("START_") ? l.watchInterval : l.matchRecordedDuration} ${_duration(e.durationMs!)}',
    ].where((s) => s.isNotEmpty).toList();
    return (title, details);
  }

  Widget _watchEvent(Match match, ReviewEvent event, AppLocalizations l) {
    final e = event.watch!;
    final (title, details) = _watchText(match, event, l);
    final color = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: switch (event.kind) {
        ReviewEventKind.yellow => const Icon(Icons.style, color: Colors.amber),
        ReviewEventKind.red => const Icon(Icons.style, color: Colors.red),
        ReviewEventKind.goal => Icon(Icons.sports_soccer, color: color.primary),
        ReviewEventKind.substitution =>
          Icon(Icons.swap_vert, color: color.primary),
        ReviewEventKind.incident =>
          Icon(Icons.flag_outlined, color: color.primary),
        ReviewEventKind.lifecycle =>
          Icon(Icons.timer_outlined, color: color.outline),
      },
      title: Text(title),
      subtitle: Text(details.join('\n')),
      trailing: event.kind == ReviewEventKind.goal
          ? Text(_score(e.score),
              style: Theme.of(context).textTheme.titleMedium)
          : null,
    );
  }

  List<Widget> _watchStatistics(MatchReview review, AppLocalizations l) {
    final report = review.watch!;
    final match = review.match;
    Widget row(String title, String left, String right) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Expanded(
                flex: 2,
                child: Text(left,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleSmall)),
            Expanded(flex: 3, child: Text(title, textAlign: TextAlign.center)),
            Expanded(
                flex: 2,
                child: Text(right,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleSmall)),
          ]),
        );
    return [
      for (final period in [null, ...report.periods.map((p) => p.number)]) ...[
        _heading(period == null ? l.integrityMatchTotal : _period(l, period)),
        row('', homeLabel(match, l), awayLabel(match, l)),
        const Divider(),
        for (final kind in _MatchSummaryPageState._statisticKinds)
          row(
              _kind(kind, l),
              report
                  .count(kind.name,
                      teamId: match.teams.home.teamId, period: period)
                  .toString(),
              report
                  .count(kind.name,
                      teamId: match.teams.away.teamId, period: period)
                  .toString()),
        if (period == null)
          _fact(l.watchIncidents, report.count('other').toString(), l),
      ],
    ];
  }

  List<Widget> _physical(MatchReview review, AppLocalizations l) {
    final report = review.watch;
    if (report == null) return [_notice(l.matchNoPhysical)];
    final activity = report.activity;
    if (activity == null) {
      return [
        _notice(
            report.activityDamaged ? l.watchActivityDamaged : l.watchNoActivity)
      ];
    }
    return [
      _notice(l.watchMeasuresMethod),
      _heading(l.watchSource),
      _measureCard(context, activity.total, l),
      for (final p in report.periods)
        if (activity.minutes.any((row) => row.first == p.number)) ...[
          _heading(_period(l, p.number)),
          _measureCard(context, activity.period(p.number), l),
          _MinuteChart(key: ValueKey(p.number), period: p, activity: activity),
        ],
    ];
  }
}

Widget _measureCard(BuildContext context, WatchMeasures m, AppLocalizations l) {
  Widget line(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 8),
          Flexible(
              child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(value,
                      textAlign: TextAlign.end,
                      style: Theme.of(context).textTheme.titleSmall))),
        ]),
      );
  return Card(
      child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            if (m.bpm != null) ...[
              line(l.watchPulse, formatMobileHeartRate(context, m.bpm!)),
              line(l.watchRange,
                  '${m.low} – ${formatMobileHeartRate(context, m.high!)}'),
              line(l.watchSamples, m.samples.toString()),
            ] else
              line(l.watchPulse, l.dataUnavailable),
            const Divider(),
            if (m.meters != null) ...[
              line(l.watchDistance,
                  formatMobileDistance(context, m.meters!, digits: 3)),
              line(l.watchMovement, _duration(m.gpsMs)),
              line(l.watchSpeed, formatMobileSpeed(context, m.speed!)),
              line(l.watchPeakSpeed, formatMobileSpeed(context, m.peak!)),
            ] else
              line(l.watchDistance, l.dataUnavailable),
          ])));
}

class _MinuteChart extends StatefulWidget {
  const _MinuteChart({super.key, required this.period, required this.activity});
  final WatchPeriod period;
  final WatchActivity activity;
  @override
  State<_MinuteChart> createState() => _MinuteChartState();
}

class _MinuteChartState extends State<_MinuteChart> {
  int metric = 0;
  int? selected;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final period = widget.period;
    final byMinute = {
      for (final row in widget.activity.minutes)
        if (row.first == period.number) row[1]: WatchMeasures([row])
    };
    num? value(WatchMeasures? m) => switch (metric) {
          0 => m?.bpm,
          1 => m?.meters,
          _ => m?.speed,
        };
    final available = byMinute.keys.where((i) => value(byMinute[i]) != null);
    final lastObserved = byMinute.keys.last;
    final count = ((period.elapsedMs ?? 0) / period.bucketMs)
        .ceil()
        .clamp(lastObserved + 1, 120);
    final maximum = available.fold<num>(
        1, (n, i) => value(byMinute[i])! > n ? value(byMinute[i])! : n);
    final current =
        (selected ?? available.firstOrNull ?? 0).clamp(0, count - 1);
    final colors = Theme.of(context).colorScheme;
    final metrics = [l.perfHeart, l.perfDistance, l.perfSpeed];
    final sample = byMinute[current];
    final start = current * period.bucketMs;
    final end = (start + period.bucketMs)
        .clamp(start, period.elapsedMs ?? (start + period.bucketMs));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(period.bucketMs == 60000 ? l.watchMinute : l.watchIntervals,
          style: Theme.of(context).textTheme.titleMedium),
      Wrap(spacing: 6, children: [
        for (final (index, label) in metrics.indexed)
          ChoiceChip(
              label: Text(label),
              selected: metric == index,
              onSelected: (_) => setState(() {
                    metric = index;
                    selected = null;
                  })),
      ]),
      if (available.isEmpty)
        Text(l.dataUnavailable)
      else ...[
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (tap) {
            final width = context.size!.width;
            setState(() => selected = (tap.localPosition.dx * count / width)
                .floor()
                .clamp(0, count - 1));
          },
          child: SizedBox(
              height: 90,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < count; i++)
                  Expanded(
                      child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 0.6),
                          child: ColoredBox(
                              color: i == current
                                  ? colors.primaryContainer
                                  : Colors.transparent,
                              child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: FractionallySizedBox(
                                    widthFactor: 1,
                                    heightFactor:
                                        (value(byMinute[i]) ?? 0) / maximum,
                                    child: ColoredBox(
                                        color: current == i
                                            ? colors.primary
                                            : colors.secondary),
                                  ))))),
              ])),
        ),
        if (count > 1)
          Slider(
              value: current.toDouble(),
              max: count - 1.0,
              divisions: count - 1,
              label: '${(end / 60000).ceil()}′',
              onChanged: (v) => setState(() => selected = v.round())),
        Text(
            '${_period(l, period.number)} · ${_duration(start)} – ${_duration(end)}',
            textAlign: TextAlign.center),
        if (sample != null)
          _measureCard(context, sample, l)
        else
          Text(l.dataUnavailable, textAlign: TextAlign.center),
      ],
    ]);
  }
}
