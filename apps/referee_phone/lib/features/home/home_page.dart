import '../match_summary/match_summary_page.dart';
import '../match_summary/report_document.dart';
import '../../account/account_store.dart';
import 'package:flutter/material.dart';

import '../../account/mobile_format.dart';
import '../../app_scope.dart';
import '../../l10n/app_localizations.dart';

import '../../officiate/watch_sync_coordinator.dart';
import '../../routing/app_router.dart';
import '../../routing/primary_shell.dart';
import '../../routing/screen_refresh.dart';

import '../account/watch_status_ui.dart';
import '../matches/match_review.dart';
import '../matches/new_match.dart';
import '../performance/performance_projection.dart';
import '../training/training_pages.dart';
import 'home_dashboard.dart';
import 'home_presenter.dart';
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
  HomeData? _cache;
  final _feedback = HomeSyncFeedback();
  Map<String, dynamic>? _inventory;

  void _observe({bool baseline = false}) {
    final store = _scope.sync.inventory;
    _inventory = store?.snapshot;
    _feedback.observe(store?.peer.associationId, _inventory,
        baseline: baseline);
  }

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
      _cache = null;
      _lastData = null;
      _sync = scope.sync;
      _sync!.addListener(_statusChanged);
      _sync!.trainingReceipts.addListener(_refresh);
      _sync!.matchUpdates.addListener(_refresh);
    }
    if (_sync != null &&
        _cache != null &&
        (_scope.database != scope.database ||
            _scope.storageRoot?.path != scope.storageRoot?.path)) {
      _cache = null;
      _lastData = null;
    }
    _scope = scope;
    final wasActive = _active;
    _active = PrimaryTabActivity.isActive(context);
    if (_active) _observe(baseline: !wasActive);
    if (_active) {
      _now = DateTime.now();
      _data = _read();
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
    if (mounted && _active) setState(_observe);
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

  Future<HomeData> _read() {
    final scope = _scope;
    return _reads.request(() async {
      final data = await HomeSource(scope).load(previous: _cache);
      if (mounted && identical(scope, _scope) && !data.emptyReadFailure) {
        _cache = data;
      }
      return data;
    });
  }

  Future<void> _retry() {
    _scope.trainingStore?.invalidate();
    return _refresh();
  }

  Future<void> _refresh() async {
    if (!mounted || !_active || _sync == null) return;
    _observe();
    final future = _read();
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
    _feedback.result = null;
    final version = _scope.trainingStore?.revision;
    await Navigator.of(context).pushNamed(route, arguments: arguments);
    if (!mounted) return;
    if (version != _scope.trainingStore?.revision ||
        route == AppRouter.matches ||
        route == AppRouter.matchSummary ||
        route == AppRouter.matchSetup ||
        route == AppRouter.devicesSyncPath) {
      await _refresh();
    } else {
      _statusChanged();
    }
  }

  Future<void> _open(Widget page) async {
    _feedback.result = null;
    final version = _scope.trainingStore?.revision;
    await Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => page));
    if (!mounted) return;
    if (version != _scope.trainingStore?.revision || page is MatchSummaryPage) {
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

  void _watch() => _named(AppRouter.devicesSyncPath);
  void _train() => _named(AppRouter.trainingEditPath);
  void _week() => _named(AppRouter.performancePath,
      arguments: PerformancePeriod.currentWeek);
  void _match(String id) => _named(AppRouter.matchSummary, arguments: id);

  String? _profile() {
    try {
      return _scope.account?.store?.readDisplayName(year: _now.year);
    } on Exception {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<HomeData>(
      future: _data,
      builder: (context, snapshot) {
        final l = AppLocalizations.of(context);
        final watch = mobileWatchStatus(_scope);
        final data = _cache;
        final waiting = snapshot.connectionState != ConnectionState.done;
        if (data == null) {
          return HomeDashboard(
              now: _now,
              profile: _profile(),
              watchLabel: mobileWatchLabel(l, watch),
              paired: false,
              refresh: _retry,
              panel: waiting
                  ? MessagePanel(
                      l.dashLoading, l.dashLoadTitle, null, l.dashLoadHint)
                  : MessagePanel(l.dashError, l.dashErrorTitle, l.retryAction,
                      l.dashErrorHint),
              report: waiting
                  ? HomeReport(l.dashLoadReport)
                  : HomeReport(l.dashReportError, detail: l.dashReportRetry),
              week: HomeWeek((matches: null, training: null),
                  waiting ? l.dashLoadWeek : l.dashUnavailable,
                  unit: _scope.presentation.units == MeasurementUnits.metric
                      ? 'km'
                      : 'mi'),
              onAccount: () => _named(AppRouter.accountPath),
              onWatch: _watch,
              onPrimary: _retry,
              onMatch: _createMatch,
              onTraining: _train,
              onReport: _retry,
              onWeek: _week);
        }
        return _content(l, data, watch, waiting, snapshot.hasError);
      });

  Widget _content(AppLocalizations l, HomeData data, MobileWatchStatus watch,
      bool refreshing, bool failed) {
    final sync = _scope.sync;
    final observed = watchObservations(data, _inventory);
    final projection = HomeProjection.build(
        now: _now,
        active: [
          ...data.active,
          for (final entry in observed.entries)
            HomeActivity(HomeActivityKind.matchInProgress, entry.key,
                observedAt: entry.value.received,
                action: HomeAction.matchStatus)
        ],
        scheduled: data.scheduled
            .where((a) => !a.isMatch || !observed.containsKey(a.id)),
        recorded: data.recorded);
    final last = projection.recent
        .where(
            (item) => item.isMatch && !data.active.any((a) => a.id == item.id))
        .firstOrNull;
    final primary = projection.primary;
    final upcoming = primary != null &&
            (primary.isScheduled ||
                primary.kind == HomeActivityKind.matchInProgress)
        ? primary
        : projection.upcoming.firstOrNull;
    final draft = data.matches.values
        .where((r) =>
            !r.prepared &&
            r.canEdit &&
            !r.isRecorded &&
            !r.usesWatch &&
            r.hasDocumentScope)
        .firstOrNull;
    final past = data.scheduled
        .where((a) => a.isMatch && !observed.containsKey(a.id))
        .toList()
      ..sort((a, b) => b.day!.compareTo(a.day!));
    final disconnected =
        sync.link == 'offline' || sync.visualPairing?.status == 'offline';
    final counts = historyCounts(data.performance);
    final history = data.recorded.isNotEmpty;
    late HomePanel panel;
    late VoidCallback action;
    if (upcoming != null && !upcoming.isMatch) {
      final plan = data.plans[upcoming.id]!;
      panel = planPanel(l, plan.plan,
          stored: data.transferStates[upcoming.id] == 'stored');
      action = () => _open(TrainingPlanPage(plan.id));
    } else if (upcoming != null || past.isNotEmpty) {
      final item = upcoming ?? past.first;
      final review = data.matches[item.id]!;
      final observation = observed[item.id];
      final kickoff = item.kickoffMinutes;
      final clock = kickoff == null
          ? '—'
          : formatMobileTime(
              context, TimeOfDay(hour: kickoff ~/ 60, minute: kickoff % 60));
      final at = observation?.received ?? item.observedAt;
      final updated = at == null
          ? null
          : formatMobileTime(context, TimeOfDay.fromDateTime(at.toLocal()));
      final phase = observation?.phase;
      final fixture = fixturePanel(l, review,
          date: '${homeDate(l, item.day)} / $clock',
          past: upcoming == null,
          phase: phase,
          updated: updated,
          disconnected: disconnected);
      // A local historical record is not a watch observation.
      panel =
          observation == null && item.kind == HomeActivityKind.matchInProgress
              ? FixturePanel(
                  l.homeLatestEvidence,
                  null,
                  l.homeMatchStatus,
                  fixture.home,
                  fixture.away,
                  review.temporal.formallySuspended
                      ? l.matchSuspended
                      : review.temporal.intervalActive
                          ? l.statusHalfTime
                          : l.homeUnfinished,
                  l.dashUpdated(updated ?? '—'),
                  note: l.dashNotLive)
              : fixture;
      action = phase == 'FINISH' ? _watch : () => _match(item.id);
    } else if (draft != null) {
      panel = fixturePanel(l, draft, draft: true);
      action =
          () => _named(AppRouter.matchSetup, arguments: draft.match.matchId);
    } else if (data.draft case final plan?) {
      panel = planPanel(l, plan, draft: true);
      action = () => _named(AppRouter.trainingEditPath,
          arguments: TrainingEditRequest(
              planId: plan['draftKey'] as String, fromDraft: true));
    } else if (history || data.historyUnavailable || data.planningUnavailable) {
      panel = ProgressPanel(l, counts);
      action = () => widget.onSelect(PrimaryDestination.performance);
    } else {
      panel = MessagePanel(
          l.dashFirst, l.dashFirstTitle, l.newMatch, l.dashFirstHint,
          first: true);
      action = _createMatch;
    }
    final result = sync.transferBridge?.transferResult;
    final transfer =
        upcoming?.isMatch == true && result?.matchId == upcoming?.id
            ? result
            : null;
    final phase = transfer?.code ??
        (upcoming?.isMatch == true ? sync.phaseFor(upcoming!.id) : '');
    final connecting =
        sync.link == 'reconnecting' || sync.visualPairing?.status == 'checking';
    final pending =
        data.issues.any((i) => i.kind == HomeIssueKind.transferPending);
    final uncertain = data.issues
            .any((i) => i.kind == HomeIssueKind.transferUncertain) ||
        (upcoming?.isMatch == true &&
            data.matches[upcoming?.id]?.transfer == MatchTransferStatus.issued);
    final success = phase == 'verified' &&
        transfer != null &&
        data.matches[transfer.matchId]?.transfer ==
            MatchTransferStatus.legacyReceipt;
    final unavailable =
        failed || data.historyUnavailable || data.planningUnavailable;
    String? notice() {
      if (refreshing) return l.dashRefresh;
      if (failed) return l.dashReportSaved;
      if (data.historyUnavailable) return l.dashHistory;
      if (data.planningUnavailable) return l.dashPlanning;
      if (disconnected) {
        return panel is FixturePanel && panel.note != null ? null : l.dashLocal;
      }
      if (connecting) return l.dashConnecting;
      if (phase == 'syncing') return l.dashSyncing;
      if (phase == 'retry' || _feedback.result == false) {
        return l.dashSyncFailed;
      }
      if (phase == 'waiting' || pending) return l.dashWaiting;
      if (uncertain) return l.dashUnconfirmed;
      if (success || _feedback.result == true) return l.dashSyncSuccess;
      if (panel is MessagePanel && watch == MobileWatchStatus.unconfigured) {
        return l.dashUnpaired;
      }
      return null;
    }

    final banner = notice();
    final week = homeWeek(l, data.performance, _now, _scope.presentation.units);
    Widget screen(HomeReport? report) => HomeDashboard(
        now: _now,
        panel: panel,
        report: report,
        week: week,
        profile: _profile(),
        watchLabel: mobileWatchLabel(l, watch),
        paired: watch == MobileWatchStatus.limited &&
            !connecting &&
            !disconnected &&
            banner != l.dashWaiting,
        banner: banner,
        success: banner == l.dashSyncSuccess,
        onBanner: unavailable ? _retry : _watch,
        refresh: _retry,
        onWatch: _watch,
        onAccount: () => _named(AppRouter.accountPath),
        onMatch: _createMatch,
        onTraining: _train,
        onPrimary: action,
        onWeek: _week,
        onDay: (day) => _dayActivities(l, data, projection, day),
        onReport: () =>
            _open(MatchSummaryPage(matchId: last!.id, openReport: true)));
    if (last == null) {
      return screen(
          data.matchReadFailed || data.performance.matchesPartiallyRead
              ? HomeReport(l.dashReportError, detail: l.dashReportSaved)
              : panel is MessagePanel
                  ? null
                  : HomeReport(l.dashNoReports));
    }
    return FutureBuilder<MatchReview?>(
        key: ValueKey(last.id),
        future: _reportFor(data, last.id),
        builder: (ctx, snap) {
          final review = snap.data;
          if (review == null) {
            if (snap.connectionState != ConnectionState.done) {
              return screen(
                  HomeReport(l.dashReportLoading, detail: l.dashReportSoon));
            }
            return screen(
                HomeReport(l.dashReportError, detail: l.dashReportSaved));
          }
          final score = review.recordConflict || review.uncertainHistory
              ? null
              : review.displayScore;
          String code(String? abbreviation, String? name) {
            final value = abbreviation?.trim() ?? '';
            if (value.isNotEmpty) return value;
            return name?.trim().isNotEmpty == true ? name!.trim() : '—';
          }

          var message =
              canApprove(review) ? l.dashReportReady : l.dashPartialReport;
          final root = _scope.storageRoot;
          if (root != null && canApprove(review)) {
            try {
              if (ReportStore(root, last.id)
                  .read()
                  .matches(reportKey(review))) {
                message = l.dashApproved;
              }
            } catch (_) {
              message = l.dashPartialReport;
            }
          }
          return screen(HomeReport(message,
              date: homeDate(l, last.day),
              home: code(review.preparation?.homeKit.abbreviation,
                  review.match.teams.home.name),
              away: code(review.preparation?.awayKit.abbreviation,
                  review.match.teams.away.name),
              score: score == null ? null : '${score.$1}:${score.$2}'));
        });
  }

  void _dayActivities(AppLocalizations l, HomeData data,
      HomeProjection projection, int offset) {
    final day =
        PerformanceRange.currentWeek(_now).first.add(Duration(days: offset));
    final rows = projection.calendar.where((a) => calendarDay(a.day!) == day);
    showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        builder: (ctx) => SafeArea(
                child: ListView(shrinkWrap: true, children: [
              ListTile(
                  title:
                      Text(MaterialLocalizations.of(ctx).formatFullDate(day))),
              if (rows.isEmpty)
                ListTile(
                    title: Text(data.incomplete
                        ? l.homeSourcesUnavailable
                        : l.homeNoDayActivity)),
              for (final item in rows)
                ListTile(
                    title: Text(item.isMatch
                        ? '${data.matches[item.id]!.match.teams.home.name} – ${data.matches[item.id]!.match.teams.away.name}'
                        : item.isScheduled
                            ? data.plans[item.id]!.name
                            : data.recordings[item.id]!.recording.name),
                    subtitle: Text(
                        item.isScheduled ? l.homeScheduled : l.homeRecorded),
                    onTap: () {
                      Navigator.pop(ctx);
                      if (item.isMatch) {
                        _match(item.id);
                      } else {
                        _open(item.isScheduled
                            ? TrainingPlanPage(item.id)
                            : TrainingSessionPage(item.id));
                      }
                    })
            ])));
  }
}
