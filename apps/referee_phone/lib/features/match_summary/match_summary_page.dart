import '../../physical/pages.dart';
import '../../physical/session.dart';
import '../account/account_page.dart' show TransferMonitor;
import 'package:printing/printing.dart';
import '../../precision.dart';
import 'report_document.dart';
import '../../account/mobile_format.dart';
import 'package:flutter/material.dart';
import 'package:forref_match_core/forref_match_core.dart' as core;
import 'package:match_core/match_core.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/match_preparation/match_preparation.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/l10n/match_labels.dart';
import 'package:referee_phone/routing/app_router.dart';

import '../../officiate/watch_match_report.dart';
import '../../routing/screen_refresh.dart';
import '../matches/match_review.dart';
import '../matches/matches_page.dart' show KitColour;
import '../performance/performance_projection.dart';
import '../training/training_pages.dart' show MatchTrainingWarmup;

part 'watch_report_view.dart';
part 'report_review.dart';

class MatchSummaryPage extends StatefulWidget {
  const MatchSummaryPage(
      {super.key, required this.matchId, this.openReport = false});
  final bool openReport;

  final String matchId;

  @override
  State<MatchSummaryPage> createState() => _MatchSummaryPageState();
}

class _MatchSummaryPageState extends State<MatchSummaryPage> {
  Future<MatchReview?>? _loading;
  final _reads = ScreenRefresh<MatchReview?>();
  bool _offering = false;
  String? _offerResult;
  ReviewEventKind? _eventKind;
  String? _eventTeam;
  int? _eventPeriod;
  Listenable? _matchUpdates;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final updates = AppScope.of(context).sync.matchUpdates;
    if (!identical(_matchUpdates, updates)) {
      _matchUpdates?.removeListener(_changed);
      _matchUpdates = updates..addListener(_changed);
      _loading = _read();
    }
  }

  @override
  void dispose() {
    _matchUpdates?.removeListener(_changed);
    super.dispose();
  }

  Future<MatchReview?> _read() {
    final scope = AppScope.of(context);
    final id = widget.matchId;
    return _reads.request(() => MatchReview.detail(scope, id));
  }

  void _changed() {
    final changed = AppScope.of(context).sync.changedMatch;
    if (changed == null || changed == widget.matchId) _refresh();
  }

  void _refresh() {
    if (!mounted) return;
    final loading = _read();
    setState(() {
      _loading = loading;
    });
  }

  Future<void> _edit() async {
    // Successful edits notify matchUpdates. Closing the editor is read-only.
    await Navigator.of(context)
        .pushNamed(AppRouter.matchSetup, arguments: widget.matchId);
  }

  Future<void> _offer() async {
    final scope = AppScope.of(context);
    setState(() => _offering = true);
    String result;
    try {
      result = await scope.sync.offerMatchDocument(widget.matchId);
    } catch (_) {
      result = 'storage';
    }
    if (!mounted) return;
    setState(() {
      _offerResult = result == 'offered' ? null : result;
      _offering = false;
      _loading = _read();
    });
    if (result == 'offered') {
      await Navigator.push<void>(
          context,
          MaterialPageRoute(
              builder: (_) => TransferMonitor(matchId: widget.matchId)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder(
      future: _loading,
      builder: (context, snapshot) {
        final review = snapshot.data;
        if (review == null) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.matchDetails)),
            body: Center(
              child: switch (snapshot.connectionState) {
                ConnectionState.none ||
                ConnectionState.waiting =>
                  const CircularProgressIndicator(),
                _ when snapshot.hasError => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l10n.matchLoadError),
                      TextButton(
                        onPressed: _refresh,
                        child: Text(l10n.retryAction),
                      ),
                    ],
                  ),
                _ => Text(l10n.matchNotFound),
              },
            ),
          );
        }
        final tabs = review.isRecorded
            ? [
                l10n.matchOverview,
                l10n.matchEvents,
                l10n.matchStatistics,
                l10n.matchPhysical,
                l10n.matchWarmup,
                l10n.matchReport,
              ]
            : [l10n.matchOverview, l10n.matchWarmup];
        return DefaultTabController(
          key: ValueKey(tabs.length),
          initialIndex:
              widget.openReport && review.isRecorded ? tabs.length - 1 : 0,
          length: tabs.length,
          child: Scaffold(
            appBar: AppBar(
              title: Text(l10n.matchDetails),
              actions: [
                if (!review.isRecorded)
                  IconButton(
                    tooltip: l10n.accountSync,
                    onPressed: () async {
                      await Navigator.of(context)
                          .pushNamed(AppRouter.devicesSyncPath);
                      _refresh();
                    },
                    icon: const Icon(Icons.watch_outlined),
                  ),
                IconButton(
                  tooltip: l10n.retryAction,
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
              bottom: TabBar(
                isScrollable: true,
                tabs: [for (final label in tabs) Tab(text: label)],
              ),
            ),
            body: TabBarView(children: [
              _list(_overview(review, l10n)),
              if (review.isRecorded) ...[
                Builder(builder: (_) => _list(_events(review, l10n))),
                Builder(builder: (_) => _list(_statistics(review, l10n))),
                Builder(
                    builder: (_) => _list([
                          OutlinedButton.icon(
                              icon: const Icon(Icons.monitor_heart_outlined),
                              label: Text(l10n.matchPhysical),
                              onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) => PhysicalSession(Session.match(
                                          review.match.matchId,
                                          '${homeLabel(review.match, l10n)} – ${awayLabel(review.match, l10n)}',
                                          review.watch,
                                          date: DateTime.tryParse(
                                              review.match.date),
                                          role: review.preparation?.role?.name,
                                          level: review.match.competition))))),
                          ..._physical(review, l10n)
                        ])),
              ],
              _list([
                MatchTrainingWarmup(
                  matchId: widget.matchId,
                  canAssign: !review.isRecorded &&
                      review.prepared &&
                      review.hasDocumentScope &&
                      !review.uncertainHistory,
                ),
              ]),
              if (review.isRecorded)
                Builder(builder: (_) => _list(_report(review, l10n))),
            ]),
          ),
        );
      },
    );
  }

  Widget _list(List<Widget> children) =>
      ListView(padding: const EdgeInsets.all(16), children: children);

  Widget _heading(String label) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(label, style: Theme.of(context).textTheme.titleLarge),
      );

  Widget _notice(String label) => Card(
        child: Padding(padding: const EdgeInsets.all(16), child: Text(label)),
      );

  Widget _fact(String label, String? value, AppLocalizations l10n) => ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        subtitle: Text(
          value == null || value.isEmpty
              ? l10n.matchOptionalNotSupplied
              : value,
        ),
      );

  List<Widget> _fixture(MatchReview review, AppLocalizations l10n) {
    final match = review.match;
    final prep = review.preparation;
    final date = DateTime.tryParse(match.date);
    final minutes = prep?.kickoffMinutes;
    return [
      _team(homeLabel(match, l10n), prep?.homeKit),
      _team(awayLabel(match, l10n), prep?.awayKit),
      _fact(l10n.competition, match.competition, l10n),
      _fact(
        l10n.date,
        date == null
            ? null
            : MaterialLocalizations.of(context).formatFullDate(date),
        l10n,
      ),
      _fact(
        l10n.matchKickoffTime,
        minutes == null
            ? null
            : formatMobileTime(
                context, TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60)),
        l10n,
      ),
      _fact(l10n.venue, match.venue, l10n),
      _heading(l10n.matchCrew),
      _fact(
        l10n.matchMyRole,
        prep?.role == null ? null : refereeRoleLabel(prep!.role!, l10n),
        l10n,
      ),
      _fact(l10n.crewReferee, match.crew.referee?.name, l10n),
      _fact(l10n.crewAr1, match.crew.assistant1?.name, l10n),
      _fact(l10n.crewAr2, match.crew.assistant2?.name, l10n),
      _fact(l10n.crewFourth, match.crew.fourthOfficial?.name, l10n),
    ];
  }

  Widget _team(String name, TeamKit? kit) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(name, style: Theme.of(context).textTheme.titleLarge),
        subtitle: kit?.abbreviation == null ? null : Text(kit!.abbreviation!),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (kit?.primary case final primary?)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Tooltip(
                  message: _l10n.matchPrimaryKit,
                  child: KitColour(value: primary),
                ),
              ),
            if (kit?.secondary case final secondary?)
              Tooltip(
                message: _l10n.matchSecondaryKit,
                child: KitColour(value: secondary),
              ),
          ],
        ),
      );

  AppLocalizations get _l10n => AppLocalizations.of(context);

  List<Widget> _result(MatchReview review, AppLocalizations l10n) {
    if (review.usesWatch) return _watchResult(review, l10n);
    final score = review.finalScore;
    final rules = review.rules;
    return [
      _fact(
        l10n.matchFinalScore,
        score == null
            ? l10n.matchResultUnverified
            : '${score.$1} – ${score.$2}',
        l10n,
      ),
      _fact(l10n.matchRecordedDuration, l10n.dataUnavailable, l10n),
      _fact(l10n.matchHalfTimeScore, l10n.dataUnavailable, l10n),
      if (rules is CompetitionRulesFound &&
          rules.rules.additionalPlayingPhase !=
              core.AdditionalPlayingPhaseDisposition.noneRequired)
        _fact(l10n.matchExtraTimeResult, l10n.dataUnavailable, l10n),
      if (rules is CompetitionRulesFound &&
          rules.rules.penaltyShootOutAfterMatchEnd)
        _fact(l10n.matchShootoutResult, l10n.dataUnavailable, l10n),
      if (!review.officialHistory || review.uncertainHistory)
        _notice(
          review.uncertainHistory
              ? l10n.dataUncertain
              : review.rehearsal
                  ? l10n.matchRehearsalOnly
                  : l10n.matchOfficialRecordsMissing,
        ),
    ];
  }

  List<Widget> _overview(MatchReview review, AppLocalizations l10n) {
    final match = review.match;
    final prep = review.preparation;
    final rulesEvidence = review.rules;
    final rules =
        rulesEvidence is CompetitionRulesFound ? rulesEvidence.rules : null;
    return [
      PrecisionPanel(label: reviewStatus(review, l10n), children: [
        Text('${homeLabel(match, l10n)}  –  ${awayLabel(match, l10n)}',
            style: display.copyWith(fontSize: 26)),
        Text(match.date)
      ]),
      if (!review.isRecorded) ...[
        _LastStatus(review),
        _notice(l10n.fmExtra),
      ],
      if (review.isRecorded) ..._result(review, l10n),
      ..._fixture(review, l10n),
      _heading(l10n.competitionFormatTitle),
      _fact(
        l10n.matchRuleset,
        rules?.rulesetId == 'ifab' ? 'IFAB' : l10n.matchUnknownRules,
        l10n,
      ),
      _fact(
        l10n.matchConfiguredDuration,
        '${match.settings.halfDurationSeconds ~/ 60}′',
        l10n,
      ),
      if (rules != null) ...[
        _fact(
          l10n.competitionFormatTitle,
          formatLabel(rules.additionalPlayingPhase, l10n),
          l10n,
        ),
        if (rules.additionalPlayingPhase !=
            core.AdditionalPlayingPhaseDisposition.noneRequired)
          _fact(
            l10n.matchExtraTimeLength,
            '${match.settings.extraTimeHalfDurationSeconds ~/ 60}′',
            l10n,
          ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.penaltyShootOutAfterMatchEnd),
          subtitle: Text(rules.penaltyShootOutAfterMatchEnd
              ? l10n.matchRulesEnabled
              : l10n.matchRulesDisabled),
        ),
      ],
      _roster(
        l10n.squadHome,
        match.squads.home.players,
        prep?.homeOfficials ?? const [],
        l10n,
      ),
      _roster(
        l10n.squadAway,
        match.squads.away.players,
        prep?.awayOfficials ?? const [],
        l10n,
      ),
      _heading(l10n.matchPreparation),
      _fact(
        l10n.matchWatchTransfer,
        transferLabel(review.transfer, l10n),
        l10n,
      ),
      if (_offerResult != null)
        _notice(switch (_offerResult) {
          'association' ||
          'association-absent' ||
          'association-mismatch' ||
          'association-revoked' ||
          'association-pending' =>
            l10n.watchDocumentAssociation,
          'capacity' => l10n.watchDocumentCapacity,
          'recipient' => l10n.watchDocumentRecipient,
          'offline' => l10n.watchLinkOffline,
          _ => l10n.matchWatchUnavailable,
        }),
      if (!review.isRecorded && review.hasDocumentScope) ...[
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (review.canEdit)
            OutlinedButton(
              onPressed: _offering ? null : _edit,
              child: Text(l10n.matchEdit),
            )
          else
            Text(l10n.matchLocked),
          FilledButton.icon(
            onPressed: !_offering &&
                    (review.prepared ||
                        review.transfer == MatchTransferStatus.stored ||
                        review.transfer == MatchTransferStatus.issued) &&
                    review.transfer != MatchTransferStatus.uncertain
                ? _offer
                : null,
            icon: const Icon(Icons.watch_outlined),
            label: Text(l10n.matchPrepareForWatch),
          )
        ]),
        if (!review.prepared && review.canEdit) Text(l10n.matchWatchSaveFirst),
        Text(l10n.matchLocalOnlyFields),
        const SizedBox(height: 8),
      ],
    ];
  }

  Widget _roster(
    String title,
    List<Player> players,
    List<TeamOfficial> officials,
    AppLocalizations l10n,
  ) =>
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(title),
        children: [
          if (players.isEmpty)
            ListTile(title: Text(l10n.matchOptionalNotSupplied)),
          for (final player in players)
            ListTile(
              title: Text(
                playerLabel(player).isEmpty
                    ? l10n.matchUnspecified
                    : playerLabel(player),
              ),
              subtitle: player.role == null
                  ? null
                  : Text(playerRoleLabel(player.role!, l10n)),
            ),
          ListTile(title: Text(l10n.matchTeamOfficials)),
          if (officials.isEmpty)
            ListTile(title: Text(l10n.matchOptionalNotSupplied)),
          for (final official in officials)
            ListTile(title: Text(official.name), subtitle: Text(official.role)),
        ],
      );

  String _kind(ReviewEventKind kind, AppLocalizations l10n) => switch (kind) {
        ReviewEventKind.goal => l10n.goal,
        ReviewEventKind.yellow => l10n.yellow,
        ReviewEventKind.red => l10n.red,
        ReviewEventKind.substitution => l10n.sub,
        ReviewEventKind.incident => l10n.matchRecordIncident,
        ReviewEventKind.lifecycle => l10n.matchRecordLifecycle,
      };

  String _eventTitle(ReviewEvent event, AppLocalizations l10n) =>
      switch (event.transition) {
        core.V1SemanticTypeCode.matchStarted => l10n.matchStarted,
        core.V1SemanticTypeCode.matchEnded => l10n.matchEndedTerminal,
        core.V1SemanticTypeCode.matchAbandoned => l10n.matchRecordAbandoned,
        core.V1SemanticTypeCode.periodStarted => l10n.matchRecordPeriodStart,
        core.V1SemanticTypeCode.periodEnded => l10n.matchRecordPeriodEnd,
        core.V1SemanticTypeCode.temporarySuspensionStarted =>
          l10n.matchSuspended,
        core.V1SemanticTypeCode.temporarySuspensionEnded => l10n.statusLive,
        _ => event.secondCaution
            ? l10n.matchSecondCautionDismissal
            : _kind(event.kind, l10n),
      };

  Widget _eventTile(Match match, ReviewEvent event, AppLocalizations l10n) =>
      event.watch != null
          ? _watchEvent(match, event, l10n)
          : ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_eventTitle(event, l10n)),
              subtitle: Text(
                [
                  event.minute == null
                      ? l10n.matchUncertainMinute
                      : '${event.minute}′',
                  if (event.teamId == match.teams.home.teamId ||
                      event.teamId == match.teams.away.teamId)
                    teamLabel(match, event.teamId!, l10n),
                  ...event.details,
                  if (event.incomplete) l10n.incomplete,
                ].join(' · '),
              ),
            );

  Widget _coverage(MatchReview review, AppLocalizations l10n) =>
      review.usesWatch
          ? _notice(l10n.watchJournal)
          : _notice(
              review.uncertainHistory
                  ? l10n.dataUncertain
                  : review.officialHistory
                      ? l10n.matchCoverage
                      : review.events.isNotEmpty
                          ? l10n.matchLegacyEvents
                          : review.rehearsal
                              ? l10n.matchRehearsalOnly
                              : l10n.matchOfficialRecordsMissing,
            );

  List<Widget> _events(MatchReview review, AppLocalizations l10n) {
    final match = review.match;
    return [
      _coverage(review, l10n),
      if (review.events.isNotEmpty) ...[
        if (review.officialHistory) _notice(l10n.integrityEventLog),
        DropdownButtonFormField<ReviewEventKind?>(
          initialValue: _eventKind,
          decoration: InputDecoration(labelText: l10n.matchEventType),
          items: [
            DropdownMenuItem(value: null, child: Text(l10n.matchAllEvents)),
            for (final kind in ReviewEventKind.values)
              DropdownMenuItem(value: kind, child: Text(_kind(kind, l10n))),
          ],
          onChanged: (kind) => setState(() => _eventKind = kind),
        ),
        if (review.usesWatch)
          DropdownButtonFormField<int?>(
            isExpanded: true,
            initialValue: _eventPeriod,
            decoration: InputDecoration(labelText: l10n.watchFilterPeriod),
            items: [
              DropdownMenuItem(value: null, child: Text(l10n.matchAllEvents)),
              for (final period in review.watch!.periods)
                DropdownMenuItem(
                    value: period.number,
                    child: Text(_period(l10n, period.number))),
            ],
            onChanged: (period) => setState(() => _eventPeriod = period),
          ),
        DropdownButtonFormField<String?>(
          isExpanded: true,
          initialValue: _eventTeam,
          decoration: InputDecoration(labelText: l10n.matchEventTeam),
          items: [
            DropdownMenuItem(value: null, child: Text(l10n.matchAllEvents)),
            for (final team in [match.teams.home, match.teams.away])
              DropdownMenuItem(
                value: team.teamId,
                child: Text(teamLabel(match, team.teamId, l10n)),
              ),
          ],
          onChanged: (team) => setState(() => _eventTeam = team),
        ),
      ],
      if (!review.events.any(_matchesFilter))
        _fact(l10n.matchEvents, l10n.matchNoEvents, l10n),
      for (final event in review.events.where(_matchesFilter))
        _eventTile(match, event, l10n),
    ];
  }

  bool _matchesFilter(ReviewEvent event) =>
      (_eventKind == null || event.kind == _eventKind) &&
      (_eventPeriod == null ||
          event.watch == null ||
          event.watch!.period == _eventPeriod) &&
      (_eventTeam == null || event.teamId == _eventTeam);

  List<Widget> _statistics(MatchReview review, AppLocalizations l10n) => [
        _coverage(review, l10n),
        if (review.usesWatch)
          ..._watchStatistics(review, l10n)
        else if (review.events.isNotEmpty || review.finalScore != null) ...[
          if (!review.officialHistory) _notice(l10n.matchCoverage),
          if (review.officialHistory) ...[
            _heading(l10n.integrityMatchTotal),
            for (final kind in _statisticKinds)
              _fact(_kind(kind, l10n), _statistic(review, null, kind, l10n),
                  l10n),
          ],
          for (final team in [
            review.match.teams.home,
            review.match.teams.away,
          ]) ...[
            _heading(teamLabel(review.match, team.teamId, l10n)),
            for (final kind in _statisticKinds)
              _fact(_kind(kind, l10n), _statistic(review, team, kind, l10n),
                  l10n),
          ],
        ],
      ];

  static const _statisticKinds = [
    ReviewEventKind.goal,
    ReviewEventKind.yellow,
    ReviewEventKind.red,
    ReviewEventKind.substitution,
  ];

  String _statistic(
    MatchReview review,
    Team? team,
    ReviewEventKind kind,
    AppLocalizations l10n,
  ) {
    if (review.officialHistory || review.uncertainHistory) {
      final category = switch (kind) {
        ReviewEventKind.goal => EventCategory.goal,
        ReviewEventKind.yellow => EventCategory.yellow,
        ReviewEventKind.red => EventCategory.red,
        ReviewEventKind.substitution => EventCategory.substitution,
        _ => null,
      };
      final statistics = team == null
          ? review.eventStatistics
          : review.teamStatistics[team.teamId];
      final total = statistics?[category];
      final value = total?.verified.amount ?? total?.known.amount;
      if (value != null) {
        final coverage = total?.verified.amount != null
            ? l10n.perfVerifiedEvents
            : l10n.perfKnownEvents;
        return '${value.toInt()} · $coverage';
      }
      if (review.recordConflict ||
          total?.known.state == MeasurementState.conflict) {
        return l10n.dataUncertain;
      }
      return l10n.dataUnavailable;
    }
    final count = review.events
        .where((event) => event.teamId == team?.teamId && event.kind == kind)
        .length;
    return count == 0 ? l10n.dataUnavailable : '$count';
  }

  int _reportFilter = 0;
  bool _include(ReviewEvent e) => switch (_reportFilter) {
        1 => e.kind == ReviewEventKind.goal,
        2 => e.kind == ReviewEventKind.yellow || e.kind == ReviewEventKind.red,
        3 => e.kind == ReviewEventKind.substitution,
        _ => true
      };
  String _line(Match m, ReviewEvent event, AppLocalizations l) {
    if (event.watch != null) {
      final (title, details) = _watchText(m, event, l);
      return [title, ...details, if (event.incomplete) l.incomplete]
          .join(' · ');
    }
    return [
      _eventTitle(event, l),
      if (event.minute != null) '${event.minute}′' else l.matchUncertainMinute,
      if (event.teamId != null) teamLabel(m, event.teamId!, l),
      ...event.details,
      if (event.incomplete) l.incomplete
    ].join(' · ');
  }

  List<Widget> _report(MatchReview review, AppLocalizations l10n) => [
        _heading(l10n.matchReport),
        PrecisionPanel(label: review.match.date, children: [
          Text(
              '${homeLabel(review.match, l10n)}  ${review.displayScore == null ? '–' : _score(review.displayScore!)}  ${awayLabel(review.match, l10n)}',
              style: display.copyWith(fontSize: 26)),
          const SizedBox(height: 12),
          Text(reviewStatus(review, l10n))
        ]),
        _ReviewLink(review: review, lines: [
          for (final e in review.events) _line(review.match, e, l10n)
        ]),
        ExpansionTile(
            title: Text(l10n.matchDetails),
            children: [..._fixture(review, l10n), ..._result(review, l10n)]),
        ExpansionTile(title: Text(l10n.perfMethodology), children: [
          for (final line in [
            l10n.perfEventsMethod,
            l10n.watchPlayingMethod,
            l10n.watchMeasuresMethod,
            l10n.perfWarmMethod
          ])
            _notice(line)
        ]),
        _heading(l10n.matchEvents),
        _coverage(review, l10n),
        Wrap(children: [
          for (final entry in [
            l10n.matchAllEvents,
            _kind(ReviewEventKind.goal, l10n),
            l10n.fmDiscipline,
            _kind(ReviewEventKind.substitution, l10n)
          ].indexed)
            ChoiceChip(
                label: Text(entry.$2),
                selected: _reportFilter == entry.$1,
                onSelected: (_) => setState(() => _reportFilter = entry.$1))
        ]),
        if (!review.events.any(_include)) _notice(l10n.matchNoEvents),
        for (final event in review.events.where(_include))
          _eventTile(review.match, event, l10n),
        Builder(
            builder: (ctx) => TextButton(
                onPressed: () => DefaultTabController.of(ctx).animateTo(3),
                child: Text(l10n.matchPhysical))),
        if (review.watch != null && !review.usesWatch) ...[
          _heading(l10n.watchSource),
          _notice(l10n.watchJournal),
          ..._watchResult(review, l10n),
          for (final event in review.watch!.events)
            _watchEvent(review.match, watchReviewEvent(event), l10n),
        ],
        if (review.watch?.activity != null) ...[
          _heading(l10n.matchPhysical),
          _measureCard(context, review.watch!.activity!.total, l10n),
        ],
      ];
}
