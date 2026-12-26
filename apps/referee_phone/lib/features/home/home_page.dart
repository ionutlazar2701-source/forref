import '../match_summary/match_summary_page.dart';
import '../match_summary/report_document.dart';
import '../../precision.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../account/mobile_format.dart';
import '../../app_scope.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/match_labels.dart';
import '../../officiate/watch_sync_coordinator.dart';
import '../../routing/app_router.dart';
import '../../routing/primary_shell.dart';
import '../../routing/screen_refresh.dart';
import '../../training/training_review.dart';
import '../../training/training_session.dart';
import '../account/account_page.dart';
import '../account/watch_status_ui.dart';
import '../matches/match_review.dart';
import '../matches/matches_page.dart';
import '../matches/new_match.dart';
import '../performance/performance_projection.dart';
import '../training/training_pages.dart';
import 'home_projection.dart';
import 'home_source.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.onSelect});
  final ValueChanged<PrimaryDestination> onSelect;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  Future<HomeData>? _data;
  final _reads = ScreenRefresh<HomeData>();
  bool _active = false;
  late AppScope _scope;
  WatchSyncCoordinator? _sync;
  DateTime _now = DateTime.now();
  DateTime? _day;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    if (_sync != scope.sync) {
      _detach();
      _sync = scope.sync;
      _sync!.addListener(_statusChanged);
      _sync!.trainingReceipts.addListener(_refresh);
      _sync!.matchUpdates.addListener(_refresh);
    }
    _scope = scope;
    _active = PrimaryTabActivity.isActive(context);
    if (_active) {
      _now = DateTime.now();
      _data = _reads.request(HomeSource(scope).load);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _sync != null) _refresh();
  }

  @override
  void dispose() {
    _detach();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _detach() {
    _sync?.removeListener(_statusChanged);
    _sync?.trainingReceipts.removeListener(_refresh);
    _sync?.matchUpdates.removeListener(_refresh);
  }

  void _statusChanged() {
    if (mounted && _active) setState(() {});
  }

  Future<MatchReview?>? _lastReport;
  HomeData? _lastData;
  Future<MatchReview?> _reportFor(HomeData data, String id) {
    if (!identical(data, _lastData)) {
      _lastData = data;
      _lastReport = MatchReview.detail(_scope, id);
    }
    return _lastReport!;
  }

  Future<void> _retry() {
    _scope.trainingStore?.invalidate();
    return _refresh();
  }

  Future<void> _refresh() async {
    if (!mounted || !_active || _sync == null) return;
    final future = _reads.request(HomeSource(_scope).load);
    setState(() {
      _now = DateTime.now();
      _data = future;
    });
    try {
      await future;
    } catch (_) {
      // The FutureBuilder renders the read failure.
    }
  }

  Future<void> _named(String route, {Object? arguments}) async {
    final version = _scope.trainingStore?.revision;
    await Navigator.of(context).pushNamed(route, arguments: arguments);
    if (!mounted) return;
    if (version != _scope.trainingStore?.revision ||
        route == AppRouter.matches) {
      await _refresh();
    } else {
      _statusChanged();
    }
  }

  Future<void> _open(Widget page) async {
    final version = _scope.trainingStore?.revision;
    await Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => page));
    if (!mounted) return;
    if (version != _scope.trainingStore?.revision) {
      await _refresh();
    } else {
      _statusChanged();
    }
  }

  Future<void> _createMatch() async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      await openNewMatchSetup(context);
      await _refresh();
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final watch = mobileWatchStatus(_scope);
    final status = mobileWatchLabel(l, watch);
    return Scaffold(
      appBar: brandBar(
        context,
        logo: true,
        actions: [
          IconButton(
            tooltip: l.accountSync,
            icon: Badge(
                isLabelVisible: watch == MobileWatchStatus.attention,
                child: Icon(switch (watch) {
                  MobileWatchStatus.unconfigured => Icons.watch_outlined,
                  MobileWatchStatus.limited => Icons.watch,
                  MobileWatchStatus.attention => Icons.watch_off_outlined,
                })),
            onPressed: () => _named(AppRouter.devicesSyncPath),
          ),
          IconButton(
            tooltip: l.accountTitle,
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => _named(AppRouter.accountPath),
          ),
        ],
      ),
      body: FutureBuilder(
          future: _data,
          builder: (context, snapshot) {
            final data = snapshot.data;
            final name = _firstName();
            final greeting = switch (homeGreeting(_now)) {
              HomeGreeting.morning => l.homeMorning,
              HomeGreeting.afternoon => l.homeAfternoon,
              HomeGreeting.evening => l.homeEvening,
            };
            return RefreshIndicator(
                onRefresh: _retry,
                child: ListView(
                  key: const PageStorageKey('home-content'),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    Text(name == null ? greeting : '$greeting, $name',
                        style: Theme.of(context).textTheme.headlineSmall),
                    Text(
                        MaterialLocalizations.of(context).formatFullDate(_now)),
                    Text(status, style: Theme.of(context).textTheme.bodySmall),
                    if (data == null) ...[
                      if (snapshot.hasError)
                        ListTile(
                            title: Text(l.homeSourcesUnavailable),
                            trailing: TextButton(
                                onPressed: _retry, child: Text(l.retryAction)))
                      else
                        const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: CircularProgressIndicator())),
                      _quickActions(l, watch, name == null),
                    ] else
                      ..._content(context, l, data, watch, name == null),
                  ],
                ));
          }),
    );
  }

  String? _firstName() {
    try {
      return _scope.account?.store
          ?.readProfile(year: _now.year)
          ?.firstName
          .trim();
    } on Exception {
      return null;
    }
  }

  List<Widget> _content(BuildContext context, AppLocalizations l, HomeData data,
      MobileWatchStatus watch, bool setup) {
    final projection = HomeProjection.build(
        now: _now,
        active: data.active,
        scheduled: data.scheduled,
        recorded: data.recorded);
    final primary = projection.primary;
    final primaryIsRecent = primary != null &&
        !primary.isScheduled &&
        primary.kind != HomeActivityKind.matchInProgress;
    final additionalActive = projection.upcoming
        .where((item) => item.kind == HomeActivityKind.matchInProgress);
    final upcoming =
        projection.upcoming.where((item) => item.isScheduled).take(4);
    final recent = projection.recent
        .where((item) => item.identity != primary?.identity)
        .take(5);
    final last = projection.recent
        .where((item) => item.kind == HomeActivityKind.recordedMatch)
        .firstOrNull;
    final draft = data.matches.values
        .where((review) =>
            !review.prepared &&
            review.canEdit &&
            !review.isRecorded &&
            review.hasDocumentScope)
        .firstOrNull;
    return [
      if (primary != null) ...[
        _section(context, primaryIsRecent ? l.homeRecent : l.homePrimary),
        _card(context, l, data, primary, primary: true),
      ] else if (upcoming.isEmpty) ...[
        _section(context, l.homePrimary),
        Card(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(data.incomplete
                        ? l.homeSourcesUnavailable
                        : l.homeNone),
                    _quickActions(l, watch, setup),
                  ],
                ))),
      ],
      if (additionalActive.isNotEmpty) ...[
        _section(context, l.homeUnfinished),
        for (final item in additionalActive) _card(context, l, data, item),
      ],
      if (last != null && _scope.storageRoot != null)
        FutureBuilder(
            future: _reportFor(data, last.id),
            builder: (ctx, snap) {
              final review = snap.data;
              if (review == null) return const SizedBox.shrink();
              String state = l.fmDraft;
              try {
                final saved = ReportStore(_scope.storageRoot!, last.id).read();
                if (canApprove(review) && saved.matches(reportKey(review))) {
                  state = l.fmApproved;
                }
              } catch (_) {
                state = l.dataUncertain;
              }
              return ListTile(
                  title: Text(l.fmLatest),
                  subtitle: Text('${_title(l, data, last)} · $state'),
                  trailing: const Icon(Icons.north_east),
                  onTap: () => _open(
                      MatchSummaryPage(matchId: last.id, openReport: true)));
            }),
      _section(context, l.homeUpcoming),
      if (upcoming.isEmpty && primary?.isScheduled != true)
        Text(data.incomplete ? l.homeSourcesUnavailable : l.homeNoUpcoming),
      for (final item in upcoming) _card(context, l, data, item),
      Wrap(spacing: 8, children: [
        TextButton(
            onPressed: () =>
                _named(AppRouter.matches, arguments: MatchListFilter.upcoming),
            child: Text(l.homeViewUpcoming)),
        TextButton(
            onPressed: () => widget.onSelect(PrimaryDestination.train),
            child: Text(l.homeTrain)),
      ]),
      ..._week(context, l, data, projection),
      if (!primaryIsRecent || recent.isNotEmpty) ...[
        _section(context, l.homeRecent),
        if (recent.isEmpty)
          Text(data.incomplete ? l.homeSourcesUnavailable : l.homeNoRecent),
        for (final item in recent) _card(context, l, data, item),
      ],
      Wrap(spacing: 8, children: [
        TextButton(
            onPressed: () =>
                _named(AppRouter.matches, arguments: MatchListFilter.recorded),
            child: Text(l.recordedMatches)),
        TextButton(
            onPressed: () => _named(AppRouter.trainingHistoryPath),
            child: Text(l.trainingHistory)),
      ]),
      if (data.issues.isNotEmpty ||
          draft != null ||
          watch == MobileWatchStatus.attention ||
          data.incomplete) ...[
        _section(context, l.accountAttention),
        if (watch == MobileWatchStatus.attention)
          ListTile(
              leading: const Icon(Icons.watch_outlined),
              title: Text(l.homeWatchStatus),
              subtitle: Text(l.accountAttention),
              onTap: () => _named(AppRouter.devicesSyncPath)),
        if (data.incomplete)
          ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(l.homeSourcesUnavailable),
              onTap: () => _open(const DiagnosticsPage())),
        if (draft != null)
          ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l.homeSetup),
              subtitle: Text(_matchName(l, draft)),
              onTap: () =>
                  _named(AppRouter.matchSetup, arguments: draft.match.matchId)),
        for (final issue in data.issues.take(5))
          _issue(context, l, data, issue),
      ],
    ];
  }

  Widget _quickActions(
          AppLocalizations l, MobileWatchStatus watch, bool setup) =>
      Wrap(spacing: 8, runSpacing: 4, children: [
        FilledButton.tonal(
            onPressed: _creating ? null : _createMatch,
            child: Text(l.newMatch)),
        FilledButton.tonal(
            onPressed: () => _named(AppRouter.trainingEditPath),
            child: Text(l.trainingNew)),
        TextButton(
            onPressed: () => _open(const FieldGuidePage()),
            child: Text(l.accountGuide)),
        if (setup)
          TextButton(
              onPressed: () => _open(const RefereeProfilePage()),
              child: Text(l.accountSetUp)),
        if (watch == MobileWatchStatus.unconfigured)
          TextButton(
              onPressed: () => _named(AppRouter.devicesSyncPath),
              child: Text(l.accountAddDevice)),
      ]);

  Widget _section(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      );

  Widget _card(BuildContext context, AppLocalizations l, HomeData data,
      HomeActivity item,
      {bool primary = false}) {
    final meta = _meta(context, l, data, item);
    final title = _title(l, data, item);
    final match = item.isMatch ? data.matches[item.id] : null;
    final score = item.kind == HomeActivityKind.matchInProgress
        ? match?.activeScore
        : match?.displayScore;
    final chips = primary && match != null ? match.preparation : null;
    final visualScore = score == null ? null : '${score.$1} – ${score.$2}';
    if (primary) {
      final plan = data.plans[item.id];
      return PrecisionPanel(
          label: meta.firstOrNull ?? l.homePrimary,
          children: [
            Text(title, style: display.copyWith(fontSize: 27)),
            if (visualScore != null) Text(visualScore, style: metric),
            if (plan != null) DurationStrip(plan.plan['blocks'] as List),
            for (final detail in meta.skip(1)) Text(detail),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: () => _activate(item, contextual: true),
                child: Row(children: [
                  Expanded(child: Text(_actionLabel(l, item))),
                  const Icon(Icons.arrow_forward)
                ]))
          ]);
    }
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Icon(_icon(item)),
        title: Text(visualScore == null ? title : '$title · $visualScore'),
        subtitle:
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (chips != null &&
              (chips.homeKit.primary != null || chips.awayKit.primary != null))
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (chips.homeKit.primary case final color?)
                Tooltip(
                    message: homeLabel(match!.match, l),
                    child: KitColour(value: color)),
              if (chips.awayKit.primary case final color?)
                Tooltip(
                    message: awayLabel(match!.match, l),
                    child: KitColour(value: color)),
            ]),
          for (final line in meta) Text(line),
          if (primary)
            TextButton(
              onPressed: () => _activate(item, contextual: true),
              child: Text(_actionLabel(l, item)),
            ),
        ]),
        trailing: primary ? null : const Icon(Icons.chevron_right),
        onTap: primary ? null : () => _activate(item),
      ),
    );
  }

  List<String> _meta(BuildContext context, AppLocalizations l, HomeData data,
      HomeActivity item) {
    final match = item.isMatch ? data.matches[item.id] : null;
    if (match != null) {
      final kickoff = item.kickoffMinutes;
      final date = item.day;
      final observed = item.observedAt;
      if (item.kind == HomeActivityKind.matchInProgress) {
        final temporal = match.temporal;
        final state = temporal.formallySuspended
            ? l.matchSuspended
            : temporal.intervalActive
                ? l.statusHalfTime
                : temporal.bothOrdinaryPeriodsEnded
                    ? l.homeFullTime
                    : temporal.activePeriod == null
                        ? l.homeUnfinished
                        : l.homeInProgress;
        final phase = switch (temporal.activePeriod?.index) {
          1 => l.period1h,
          2 => l.period2h,
          3 => l.periodEt1,
          4 => l.periodEt2,
          _ => null,
        };
        return [
          if (phase == null) state else '$state · $phase',
          if (observed != null)
            '${l.homeLatestEvidence} · ${_timestamp(context, observed)}',
          l.homeWatchSnapshot,
        ];
      }
      final prep = match.preparation;
      final role = prep?.role;
      if (item.kind == HomeActivityKind.scheduledMatch) {
        final assignment = data.assignments[item.id];
        return [
          [
            l.homeScheduleMatch,
            if (date != null) _date(context, date),
            if (kickoff != null)
              formatMobileTime(
                  context, TimeOfDay(hour: kickoff ~/ 60, minute: kickoff % 60))
          ].join(' · '),
          [
            if (match.match.competition case final competition?) competition,
            if (role != null) refereeRoleLabel(role, l),
            if (match.match.venue case final venue?) venue
          ].where((x) => x.trim().isNotEmpty).join(' · '),
          switch (match.transfer) {
            MatchTransferStatus.issued => l.accountPreparedReply,
            MatchTransferStatus.stored => l.matchWatchStored,
            MatchTransferStatus.legacyReceipt => l.matchWatchLegacyReceipt,
            MatchTransferStatus.offered => l.accountOfferPending,
            MatchTransferStatus.uncertain => l.dataUncertain,
            MatchTransferStatus.unconfirmed =>
              match.prepared ? l.matchPrepared : l.matchDraft,
          },
          if (assignment != null)
            '${l.matchWarmup} · ${assignment.plan['name']}',
        ].where((x) => x.isNotEmpty).toList();
      }
      return [
        if (observed != null)
          _timestamp(context, observed)
        else if (date != null)
          '${l.date} · ${_date(context, date)}'
        else
          l.homeResultDateUnavailable,
        [
          match.usesWatch
              ? reviewStatus(match, l)
              : match.abandoned
                  ? l.matchRecordAbandoned
                  : match.temporal.matchNormallyEnded
                      ? l.matchEndedTerminal
                      : match.officialHistory
                          ? l.homeUnfinished
                          : l.perfArchiveSource,
          if (role != null) refereeRoleLabel(role, l)
        ].join(' · '),
      ];
    }
    if (item.kind == HomeActivityKind.scheduledTraining) {
      final plan = data.plans[item.id]!;
      final blocks = plan.plan['blocks'] as List;
      final duration = knownTrainingDuration(blocks);
      return [
        [
          l.homeScheduleTrain,
          if (item.day case final date?) _date(context, date),
          trainingCategoryLabel(l, plan.category)
        ].join(' · '),
        l.homeDayOnly,
        duration == null
            ? l.trainUnknownDuration
            : l.trainingPlanned(formatTrainingClock(duration)),
        trainingPlanPreview(plan.plan),
        switch (data.transferStates[plan.id]) {
          'stored' => l.trainingStored,
          'offered' => l.accountOfferPending,
          'outdated' => l.trainOutdated,
          _ => l.trainingOnPhone,
        },
      ];
    }
    final record = data.recordings[item.id]!.recording;
    final associated = data.matches[data.warmupMatches[item.id]];
    final meters = record.recordedDistanceMeters;
    return [
      if (associated != null) '${l.matchWarmup} · ${_matchName(l, associated)}',
      _timestamp(context, record.date),
      [
        record.completed ? l.trainingCompleted : l.trainingEndedEarly,
        l.trainingRecorded(formatTrainingClock(record.recorded)),
        if (item.kind != HomeActivityKind.recordedWarmup && meters != null)
          formatMobileDistance(context, meters),
        if (item.kind != HomeActivityKind.recordedWarmup &&
            meters != null &&
            record.fullyCoveredMovement == null)
          l.trainPartial
      ].join(' · '),
    ];
  }

  List<Widget> _week(BuildContext context, AppLocalizations l, HomeData data,
      HomeProjection projection) {
    final week = PerformanceRange.currentWeek(_now);
    final calendar = projection.calendar;
    final days = List.generate(7, (i) => week.first.add(Duration(days: i)));
    final day =
        _day != null && week.includes(_day!) ? _day! : calendarDay(_now);
    final source = data.performance;
    final matches = source.officiated(week);
    final independent = source.independent(week);
    final knownMatches =
        matches == null || matches.isEmpty && source.matchesPartiallyRead
            ? null
            : matches;
    final measurements = independent?.map((row) => row.distance).toList();
    final available = measurements == null ? null : coverageOf(measurements);
    final distance = measurements == null
        ? null
        : reduceMeasurements(measurements, Reduction.sum);
    final elapsed = independent?.fold<int>(
        0, (total, row) => total + row.recording.recorded);
    final warmups =
        knownMatches?.map((match) => source.warmupPresence(match.id)).toList();
    final warmupCount = warmups == null ||
            warmups.any((measure) => measure.state == MeasurementState.pending)
        ? null
        : reduceMeasurements(warmups, Reduction.count);
    final entries = calendar.where((item) => calendarDay(item.day!) == day);
    final weekday = DateFormat.E(l.localeName);
    final none = knownMatches?.isEmpty == true && independent?.isEmpty == true;
    return [
      _section(context, l.homeWeek),
      Text('${_date(context, week.first)} – ${_date(context, week.last)}'),
      if (source.matchesPartiallyRead) Text(l.perfUndated),
      if (!none)
        Card(
            child: Column(children: [
          _weeklyMetric(l.perfMatches,
              knownMatches?.length.toString() ?? l.dataUnavailable),
          _weeklyMetric(l.homeIndependent,
              independent?.length.toString() ?? l.dataUnavailable),
          _weeklyMetric(
              l.perfDuration,
              elapsed == null
                  ? l.dataUnavailable
                  : formatTrainingClock(elapsed)),
          if (warmupCount == null || warmupCount > 0)
            _weeklyMetric(l.homeRecordedWarmup,
                warmupCount?.toString() ?? l.dataUnavailable),
          if (available != null && available.known > 0)
            _weeklyMetric('${l.perfTotalDistance} · ${l.trainingTitle}',
                '${distance == null ? l.dataUnavailable : formatMobileDistance(context, distance)} · ${l.homePartialMeasurements} ${available.eligible}/${available.known}'),
        ])),
      Wrap(spacing: 6, runSpacing: 4, children: [
        for (final value in days)
          _dayChoice(context, l, value, day, weekday, calendar),
      ]),
      if (entries.isEmpty)
        Text(data.incomplete ? l.homeSourcesUnavailable : l.homeNoDayActivity)
      else
        for (final entry in entries) _card(context, l, data, entry),
      TextButton(
          onPressed: () => _named(AppRouter.performancePath,
              arguments: PerformancePeriod.currentWeek),
          child: Text(l.homeViewProgress)),
    ];
  }

  Widget _dayChoice(BuildContext context, AppLocalizations l, DateTime value,
      DateTime selected, DateFormat label, List<HomeActivity> calendar) {
    final acts =
        calendar.where((item) => calendarDay(item.day!) == value).toList();
    final planned = acts.where((item) => item.isScheduled).length;
    return ChoiceChip(
      label: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${label.format(value)} ${value.day}'),
        if (acts.isNotEmpty)
          Text(
              '${l.homeScheduled} $planned · ${l.homeRecorded} ${acts.length - planned}',
              style: Theme.of(context).textTheme.labelSmall),
      ]),
      selected: value == selected,
      onSelected: (_) => setState(() => _day = value),
    );
  }

  Widget _weeklyMetric(String title, String value) => ListTile(
        dense: true,
        title: Text(title),
        subtitle: Text(value),
        onTap: () => _named(AppRouter.performancePath,
            arguments: PerformancePeriod.currentWeek),
      );

  Widget _issue(BuildContext context, AppLocalizations l, HomeData data,
      HomeIssue issue) {
    final activity = issue.activity;
    final title = switch (issue.kind) {
      HomeIssueKind.transferPending => l.accountOfferPending,
      HomeIssueKind.transferUncertain => l.dataUncertain,
      HomeIssueKind.updatedTraining => l.trainOutdated,
      HomeIssueKind.recordConflict => l.perfConflict,
    };
    return ListTile(
      leading: const Icon(Icons.info_outline),
      title: Text(title),
      subtitle: Text(_title(l, data, activity)),
      onTap: () => _activate(activity, contextual: true),
    );
  }

  void _activate(HomeActivity item, {bool contextual = false}) {
    if (item.isMatch) {
      _named(
          contextual && item.action == HomeAction.matchSetup
              ? AppRouter.matchSetup
              : AppRouter.matchSummary,
          arguments: item.id);
    } else if (item.isScheduled) {
      final prepare = contextual && item.action != HomeAction.trainingPlan;
      _open(prepare
          ? TrainingPreparationPage(item.id)
          : TrainingPlanPage(item.id));
    } else {
      _open(TrainingSessionPage(item.id));
    }
  }
}

String _title(AppLocalizations l, HomeData data, HomeActivity item) =>
    item.isMatch
        ? _matchName(l, data.matches[item.id]!)
        : item.isScheduled
            ? data.plans[item.id]!.name
            : data.recordings[item.id]!.recording.name;

String _matchName(AppLocalizations l, MatchReview match) =>
    '${homeLabel(match.match, l)} – ${awayLabel(match.match, l)}';

String _date(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatMediumDate(date);

String _timestamp(BuildContext context, DateTime date) {
  final local = date.toLocal();
  return '${_date(context, local)} · ${formatMobileTime(context, TimeOfDay.fromDateTime(local))}';
}

IconData _icon(HomeActivity item) => item.isMatch
    ? Icons.sports_soccer
    : item.kind == HomeActivityKind.recordedWarmup
        ? Icons.directions_run_outlined
        : Icons.fitness_center;

String _actionLabel(AppLocalizations l, HomeActivity item) =>
    switch (item.action) {
      HomeAction.matchStatus => l.homeMatchStatus,
      HomeAction.match => l.homeViewMatch,
      HomeAction.matchSetup => l.homeSetup,
      HomeAction.prepareMatch => l.matchPrepareForWatch,
      HomeAction.reviewTransfer => l.homeReviewTransfer,
      HomeAction.trainingPlan => l.trainViewPlan,
      HomeAction.prepareTraining => l.trainPrepare,
      HomeAction.updateTraining => l.trainPrepareUpdated,
      HomeAction.result => switch (item.kind) {
          HomeActivityKind.recordedMatch => l.homeReviewMatch,
          HomeActivityKind.recordedWarmup => l.homeReviewWarmup,
          _ => l.homeReviewTraining,
        },
    };
