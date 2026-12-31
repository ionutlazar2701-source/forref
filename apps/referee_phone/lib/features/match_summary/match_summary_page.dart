import '../../physical/pages.dart';
import '../../physical/session.dart';
import '../account/account_page.dart' show TransferMonitor;
import 'package:printing/printing.dart';
import '../training/training_views.dart' as v;
import '../matches/match_views.dart' as m;
import 'report_views.dart' as ui;
import '../../account/account_store.dart' show MeasurementUnits;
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
    if (_offering) return;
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
  Widget build(BuildContext context) => FutureBuilder(
      future: _loading,
      builder: (c, s) {
        final r = s.data, l = _l10n;
        if (r == null) {
          return v.Screen(
              heading: l.matchDetails,
              headline: l.matchDetails,
              children: [
                if (s.connectionState != ConnectionState.done)
                  const LinearProgressIndicator()
                else if (s.hasError)
                  v.pad(m.message(l.matchLoadError, l.dataUnavailable,
                      error: true, button: l.retryAction, go: _refresh))
                else
                  v.pad(m.body(l.matchNotFound))
              ]);
        }
        if (r.isRecorded) return _report(r, l);
        return _details(r, l);
      });
  Future<void> _devices() async {
    await Navigator.of(context).pushNamed(AppRouter.devicesSyncPath);
    _refresh();
  }

  Future<void> _page(
          String heading, List<Widget> Function(StateSetter) children) =>
      Navigator.push<void>(
          context,
          MaterialPageRoute(
              builder: (_) => StatefulBuilder(
                  builder: (c, update) => v.Screen(
                          heading: heading,
                          headline: heading,
                          children: [
                            for (final w in children(update)) v.pad(w)
                          ]))));
  void _warm(MatchReview r) => _page(
      _l10n.matchWarmup,
      (_) => [
            MatchTrainingWarmup(
                matchId: r.match.matchId,
                canAssign: !r.isRecorded &&
                    r.prepared &&
                    r.hasDocumentScope &&
                    !r.uncertainHistory)
          ]);
  void _physicalPage(MatchReview r) {
    final l = _l10n;
    Navigator.push<void>(
        context,
        MaterialPageRoute(
            builder: (_) => PhysicalSession(Session.match(r.match.matchId,
                '${homeLabel(r.match, l)} – ${awayLabel(r.match, l)}', r.watch,
                date: DateTime.tryParse(r.match.date),
                role: r.preparation?.role?.name,
                level: r.match.competition))));
  }

  void _sources(MatchReview r) {
    final l = _l10n;
    _page(
        l.mViewSources,
        (_) => [
              _coverage(r, l),
              for (final line in [
                l.perfEventsMethod,
                l.watchPlayingMethod,
                l.watchMeasuresMethod,
                l.perfWarmMethod
              ])
                _notice(line),
              if (r.watch != null && !r.usesWatch) ...[
                _heading(l.watchSource),
                _notice(l.watchJournal),
                ..._watchResult(r, l),
                for (final event in r.watch!.events)
                  _watchEvent(r.match, watchReviewEvent(event), l)
              ],
              if (r.watch?.activity != null)
                _measureCard(context, r.watch!.activity!.total, l)
            ]);
  }

  Map<String, VoidCallback> _menu(MatchReview r, AppLocalizations l) => {
        l.matchOverview: () => _page(l.matchOverview, (_) => _overview(r, l)),
        l.mViewMatchStatus: () => Navigator.push<void>(
            context, MaterialPageRoute(builder: (_) => _LastStatus(r))),
        if (r.isRecorded) ...{
          l.matchEvents: () =>
              _page(l.matchEvents, (update) => _events(r, l, update)),
          l.matchStatistics: () =>
              _page(l.matchStatistics, (_) => _statistics(r, l)),
          l.matchPhysical: () => _page(
              l.matchPhysical,
              (_) => [
                    m.action(l.mViewAnalysis, () => _physicalPage(r)),
                    ..._physical(r, l)
                  ]),
          l.matchWarmup: () => _warm(r)
        },
        l.accountSync: _devices,
        l.retryAction: _refresh
      };

  Widget _details(MatchReview r, AppLocalizations l) {
    final match = r.match, prep = r.preparation, kick = prep?.kickoffMinutes;
    final date = DateTime.tryParse(match.date);
    String fixture(bool year) => m.compose([
          if (date != null) m.date(date, l, year: year) else m.dash,
          kick == null
              ? m.dash
              : formatMobileTime(
                  context, TimeOfDay(hour: kick ~/ 60, minute: kick % 60))
        ], ' / ');
    final stored = r.transfer == MatchTransferStatus.stored;
    final inventory = AppScope.of(context).sync.inventory?.snapshot;
    final listed = (inventory?['matches'] as List? ?? const [])
        .any((entry) => entry['id'] == match.matchId);
    final canSend = !_offering &&
        (r.prepared || stored || r.transfer == MatchTransferStatus.issued) &&
        r.transfer != MatchTransferStatus.uncertain;
    final mode = _offering
        ? ui.Transfer.sending
        : _offerResult == 'offline' ||
                _offerResult?.startsWith('association') == true
            ? ui.Transfer.offline
            : _offerResult != null
                ? ui.Transfer.failed
                : stored
                    ? listed
                        ? ui.Transfer.stored
                        : ui.Transfer.acknowledged
                    : r.transfer == MatchTransferStatus.unconfirmed
                        ? ui.Transfer.local
                        : ui.Transfer.waiting;
    final notice = switch (_offerResult) {
      'association' ||
      'association-absent' ||
      'association-mismatch' ||
      'association-revoked' ||
      'association-pending' =>
        l.watchDocumentAssociation,
      'capacity' => l.watchDocumentCapacity,
      'recipient' => l.watchDocumentRecipient,
      'offline' => l.watchLinkOffline,
      null => !r.prepared && r.canEdit
          ? l.matchWatchSaveFirst
          : r.transfer == MatchTransferStatus.uncertain
              ? l.dataUncertain
              : null,
      _ => l.matchWatchUnavailable
    };
    final crew = match.crew;
    final rules = r.rules;
    final names = [
      for (final entry in [
        (l.mViewMain, crew.referee),
        (l.crewAr1, crew.assistant1),
        (l.crewAr2, crew.assistant2),
        (l.crewFourth, crew.fourthOfficial)
      ])
        if (entry.$2 != null) m.compose([entry.$1, entry.$2!.name])
    ];
    final facts = [
      m.compose(
          [fixture(true), match.competition, match.venue ?? l.mViewNoGround]),
      m.compose([
        l.mViewRules,
        '${match.settings.halfDurationSeconds ~/ 60} ${l.mViewMinutes}',
        if (rules is CompetitionRulesFound) ...[
          formatLabel(rules.rules.additionalPlayingPhase, l),
          if (rules.rules.penaltyShootOutAfterMatchEnd) l.mViewPenalties
        ] else
          l.matchUnknownRules
      ]),
      m.compose([l.mViewCrew, _role(r, l), ...names], '\n'),
      m.compose([
        for (final pair in [
          (homeLabel(match, l), match.squads.home.players),
          (awayLabel(match, l), match.squads.away.players)
        ])
          m.compose([
            pair.$1,
            if (pair.$2.isEmpty) m.dash,
            ...pair.$2.map(playerLabel)
          ])
      ], '\n'),
      m.compose([
        for (final pair in [
          (homeLabel(match, l), prep?.homeOfficials),
          (awayLabel(match, l), prep?.awayOfficials)
        ])
          m.compose([
            pair.$1,
            if (pair.$2?.isNotEmpty != true) m.dash,
            if (pair.$2 != null)
              for (final person in pair.$2!)
                m.compose([person.role, person.name])
          ])
      ], '\n')
    ];
    void last() => Navigator.push<void>(
        context, MaterialPageRoute(builder: (_) => _LastStatus(r)));
    return ui.details(l,
        sides: _sides(r, l),
        day: fixture(false),
        date: fixture(true),
        competition: match.competition ?? m.dash,
        role: _role(r, l),
        duration: match.settings.halfDurationSeconds ~/ 60,
        players:
            match.squads.home.players.length + match.squads.away.players.length,
        officials: prep == null
            ? null
            : prep.homeOfficials.length + prep.awayOfficials.length,
        transfer: mode,
        notice: notice,
        scope: r.hasDocumentScope,
        draft: !r.prepared,
        more: () => m.menu(context, {
              ..._menu(r, l),
              if (canSend && r.hasDocumentScope) l.matchPrepareForWatch: _offer
            }),
        status: last,
        view: (i) => m.info(context, l.mViewInfo, facts[i]),
        edit: r.hasDocumentScope && r.canEdit && !_offering ? _edit : null,
        send: mode == ui.Transfer.offline
            ? _devices
            : mode == ui.Transfer.waiting || mode == ui.Transfer.acknowledged
                ? () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            TransferMonitor(matchId: widget.matchId)))
                : canSend
                    ? _offer
                    : null,
        warmup: () => _warm(r));
  }

  ui.Moment _moment(MatchReview r, ReviewEvent event, AppLocalizations l) {
    final w = event.watch, sides = _sides(r, l);
    String identity(String player) =>
        int.tryParse(player) == null ? player : '${l.mViewNo} $player';
    final label = event.teamId == r.match.teams.home.teamId
        ? sides.$1.code
        : event.teamId == r.match.teams.away.teamId
            ? sides.$2.code
            : null;
    return (
      kind: event.kind,
      time: event.minute == null ? m.dash : '${event.minute}′',
      title: event.secondCaution
          ? l.matchSecondCautionDismissal
          : switch (event.kind) {
              ReviewEventKind.yellow => l.mViewCaution,
              ReviewEventKind.red => l.mViewRed,
              ReviewEventKind.substitution => l.mViewSub,
              _ => _eventTitle(event, l)
            },
      description: m.compose([
        label,
        if (w != null) ...[
          if (w.teamOfficial) l.watchOfficial,
          if (w.player.isNotEmpty || w.incoming.isNotEmpty)
            m.compose([
              if (w.player.isNotEmpty) identity(w.player),
              if (w.incoming.isNotEmpty) identity(w.incoming)
            ], ' → ')
          else if (event.kind != ReviewEventKind.incident)
            l.mViewAnonymous,
          if (w.phase == 'PRE') l.watchBefore
        ] else
          ...event.details,
        if (event.incomplete) l.incomplete
      ]),
      open: () => m.info(context, l.matchEvents, _line(r.match, event, l))
    );
  }

  Widget _report(MatchReview r, AppLocalizations l) {
    final root = AppScope.of(context).storageRoot;
    final store = root == null ? null : ReportStore(root, r.match.matchId);
    PersonalReport? current;
    try {
      current = store?.read();
    } on Exception {
      current = null;
    }
    final saved = current;
    final approved = saved?.approved != null &&
        canApprove(r) &&
        saved!.matches(reportKey(r));
    final day = DateTime.tryParse(r.match.date);
    final uncertain = r.uncertainHistory || r.recordConflict;
    final ui.Summary data = (
      teams: _sides(r, l),
      score: m.score(uncertain || r.abandoned ? null : r.displayScore),
      role: _role(r, l),
      competition: r.match.competition ?? m.dash,
      date: day == null ? m.dash : m.date(day, l),
      moments: [
        for (final e in r.events)
          if (e.kind != ReviewEventKind.lifecycle) _moment(r, e, l)
      ]
    );
    Future<void> open(bool preview) async {
      if (store == null || saved == null) return;
      await Navigator.push<void>(
          context,
          MaterialPageRoute(
              builder: (_) => _ReviewPage(
                  r,
                  [for (final e in r.events) _line(r.match, e, l)],
                  store,
                  saved,
                  data,
                  preview)));
      _refresh();
    }

    final measures = r.watch?.activity?.total;
    final meters = measures?.meters;
    // This is elapsed time recorded by FWatch, never the planned duration.
    // Suppress it in the activity strip if neither signal was observed.
    final playing =
        meters == null && measures?.bpm == null ? null : r.watch?.playingMs;
    final distance = meters == null
        ? null
        : formatMobileDistance(context, meters,
                digits: meters > 0 && meters < 100 ? null : 1)
            .split(' ');
    final hasResult = r.displayScore != null && !uncertain && !r.abandoned;
    final verifiedEmpty = hasResult &&
        (r.usesWatch && canApprove(r) ||
            _reportFilter == 1 &&
                r.eventStatistics[EventCategory.goal]?.verified.amount == 0);
    final canRead = store != null && saved != null;
    return ui.report(l, data,
        measures: (
          distance: distance?.first,
          unit: distance?.last ??
              (AppScope.of(context).presentation.units ==
                      MeasurementUnits.metric
                  ? 'km'
                  : 'mi'),
          pulse: measures?.bpm?.toString(),
          minutes: playing == null
              ? null
              : playing > 0 && playing < 60000
                  ? '<1'
                  : '${playing ~/ 60000}'
        ),
        more: () => m.menu(context, {
              ..._menu(r, l),
              if (canRead) ...{
                l.fmReview: () => open(false),
                l.mViewPreviewAction: () => open(true)
              }
            }),
        physical: () => _physicalPage(r),
        sources: () => _sources(r),
        review: canRead ? () => open(approved) : null,
        filter: _reportFilter,
        select: (i) => setState(() => _reportFilter = i),
        verifiedEmpty: verifiedEmpty,
        approved: approved,
        partial: !hasResult && data.moments.isEmpty,
        state: hasResult ? null : reviewStatus(r, l),
        coverage: r.usesWatch
            ? null
            : r.officialHistory
                ? l.perfKnownEvents
                : l.matchLegacyEvents,
        sync: _devices);
  }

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
      if (!review.isRecorded) ...[
        _notice(l10n.fmExtra),
        Text(l10n.matchLocalOnlyFields),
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

  List<Widget> _events(
      MatchReview review, AppLocalizations l10n, StateSetter update) {
    final match = review.match;
    return [
      _coverage(review, l10n),
      if (review.events.isNotEmpty) ...[
        if (review.officialHistory) _notice(l10n.integrityEventLog),
        DropdownButtonFormField<ReviewEventKind?>(
          isExpanded: true,
          initialValue: _eventKind,
          decoration: InputDecoration(labelText: l10n.matchEventType),
          items: [
            DropdownMenuItem(value: null, child: Text(l10n.matchAllEvents)),
            for (final kind in ReviewEventKind.values)
              DropdownMenuItem(value: kind, child: Text(_kind(kind, l10n))),
          ],
          onChanged: (kind) => update(() => _eventKind = kind),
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
            onChanged: (period) => update(() => _eventPeriod = period),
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
          onChanged: (team) => update(() => _eventTeam = team),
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
}
