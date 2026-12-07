import 'package:referee_phone/officiate/rehearsal_receipt_notice.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/features/live_match/live_match_terminal_ui.dart';
import 'package:referee_phone/infrastructure/competition_rules/phone_match_capture_context.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/l10n/match_labels.dart';
import 'package:forref_match_core/forref_match_core.dart';
import 'package:referee_phone/match/match_session.dart';
import 'package:referee_phone/infrastructure/temporal/phone_temporal_evidence_store.dart';
import 'package:referee_phone/match_application/match_started_read_model.dart';
import 'package:referee_phone/match/new_match.dart';
import 'package:referee_phone/routing/app_router.dart';

class LiveMatchPage extends StatefulWidget {
  const LiveMatchPage({super.key, required this.matchId});

  final String matchId;

  @override
  State<LiveMatchPage> createState() => _LiveMatchPageState();
}

class _LiveMatchPageState extends State<LiveMatchPage> {
  MatchSession? _session;
  bool _matchStarted = false;
  NormalMatchEndEligibility? _terminalEligibility;
  PeriodIdentity? _activePeriod;
  PeriodIdentity? _endedPeriod;
  bool _intervalActive = false;
  bool _temporallyIncomplete = false;
  ActivePeriodElapsedProjection _elapsed =
      ActivePeriodElapsedProjection.unavailable;
  TemporalMatchProjection _temporal = TemporalMatchProjection.empty;
  MatchProjectionState? _projection;
  ScoreProjection? _scoreProjection;
  List<MatchRecord> _records = const [];
  TemporalEvidence? _anchor;
  TemporalEvidence? _suspensionBoundary;
  TemporalEvidence? _resumptionAnchor;
  List<TemporalEvidence> _recordedEvidence = const [];
  Timer? _clockTicker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final match = await AppScope.of(context).database.getMatch(widget.matchId);
    if (!mounted || match == null) return;
    _session?.dispose();
    final session = MatchSession(
      database: AppScope.of(context).database,
      match: match,
    );
    session.addListener(() {
      if (mounted) setState(() {});
    });
    setState(() => _session = session);
    await _refreshTemporal();
  }

  Future<void> _refreshTemporal() async {
    final scope = AppScope.of(context);
    final boundary = scope.matchApplication;
    final identity = scope.captureIdentity;
    if (boundary == null || identity == null) return;
    final match = _session?.match;
    try {
      final projection = await boundary.project(
        widget.matchId,
        evaluatedAuthorityGeneration:
            identity.contextFor(widget.matchId).projectionAuthorityGeneration,
      );
      final records = await boundary.durableStore.readCommittedForMatch(
        widget.matchId,
      );
      final started = MatchStartedReadModel.from(
        projection: projection,
        records: records,
      );
      final temporal = TemporalMatchProjection.derive(
        projection: projection,
        records: records,
      );
      final evidence = scope.temporalEvidence;
      final anchorId = _periodAnchorId(records, temporal.activePeriod);
      final anchor = evidence == null || anchorId == null
          ? null
          : await evidence.resolve(anchorId);
      final suspensionId =
          _suspensionEvidenceId(records, temporal.activePeriod);
      final suspensionBoundary = evidence == null || suspensionId == null
          ? null
          : await evidence.resolve(suspensionId);
      final resumptionId =
          _resumptionEvidenceId(records, temporal.activePeriod);
      final resumptionAnchor = evidence == null || resumptionId == null
          ? null
          : await evidence.resolve(resumptionId);
      final recordedEvidence =
          await _resolveRecordedEvidence(evidence, records);
      final current = evidence?.currentObservation();
      final elapsed = deriveActivePeriodElapsed(
        temporal: temporal,
        projection: projection,
        records: records,
        anchor: anchor,
        current: current,
        suspensionBoundary: suspensionBoundary,
        resumptionAnchor: resumptionAnchor,
        recordedEvidence: recordedEvidence,
      );
      NormalMatchEndEligibility? terminalEligibility;
      final matchCapture = scope.matchCaptureContext;
      if (matchCapture != null && started.authoritativelyStarted) {
        terminalEligibility = await assessStoredNormalMatchEndEligibility(
          capture: matchCapture,
          matchId: widget.matchId,
          records: records,
        );
      }
      ScoreProjection? scoreProjection;
      if (match != null) {
        scoreProjection = await boundary.readScoreProjection(
          matchId: widget.matchId,
          evaluatedAuthorityGeneration:
              identity.contextFor(widget.matchId).projectionAuthorityGeneration,
          homeTeamId: MatchTeamId(match.teams.home.teamId),
          awayTeamId: MatchTeamId(match.teams.away.teamId),
        );
      }
      if (!mounted) return;
      setState(() {
        _matchStarted = started.authoritativelyStarted;
        _activePeriod = started.activePeriod;
        _endedPeriod = temporal.endedPeriod;
        _intervalActive = temporal.intervalActive;
        _temporallyIncomplete = started.temporallyIncomplete;
        _elapsed = elapsed;
        _temporal = temporal;
        _projection = projection;
        _scoreProjection = scoreProjection;
        _records = records;
        _anchor = anchor;
        _suspensionBoundary = suspensionBoundary;
        _resumptionAnchor = resumptionAnchor;
        _recordedEvidence = recordedEvidence;
        _terminalEligibility = terminalEligibility;
      });
      _syncClockTicker();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _scoreProjection = const ScoreUnavailable();
      });
    }
  }

  void _syncClockTicker() {
    final ticking = _activePeriod != null &&
        _elapsed.precisionSafeToShow &&
        !_elapsed.formalSuspensionActive;
    if (ticking && _clockTicker == null) {
      _clockTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        _onClockTick();
      });
    } else if (!ticking && _clockTicker != null) {
      _clockTicker!.cancel();
      _clockTicker = null;
    }
  }

  /// Recomputes the display from cached authority and the live sample.
  ///
  /// Does not commit a Match Record and does not persist elapsed seconds.
  void _onClockTick() {
    final evidence = AppScope.of(context).temporalEvidence;
    final projection = _projection;
    if (!mounted || evidence == null || projection == null) return;
    setState(() {
      _elapsed = deriveActivePeriodElapsed(
        temporal: _temporal,
        projection: projection,
        records: _records,
        anchor: _anchor,
        current: evidence.currentObservation(),
        suspensionBoundary: _suspensionBoundary,
        resumptionAnchor: _resumptionAnchor,
        recordedEvidence: _recordedEvidence,
      );
    });
  }

  @override
  void dispose() {
    _clockTicker?.cancel();
    _session?.dispose();
    super.dispose();
  }

  String _cutOverClockLabel(AppLocalizations l10n) {
    final elapsed = _elapsed;
    if (elapsed.precisionSafeToShow && elapsed.exactElapsed != null) {
      return formatMatchClock(elapsed.exactElapsed!.inSeconds);
    }
    if (elapsed.continuity == TemporalContinuityStatus.boundedContinuity &&
        elapsed.elapsedLowerBound != null &&
        elapsed.elapsedUpperBound != null) {
      return '${formatMatchClock(elapsed.elapsedLowerBound!.inSeconds)}–'
          '${formatMatchClock(elapsed.elapsedUpperBound!.inSeconds)}';
    }
    return l10n.elapsedUnavailable;
  }

  String _continuityLabel(AppLocalizations l10n) {
    return switch (_elapsed.continuity) {
      TemporalContinuityStatus.exactContinuity => l10n.continuityExact,
      TemporalContinuityStatus.boundedContinuity => l10n.continuityBounded,
      TemporalContinuityStatus.continuityUnresolved => l10n.elapsedUnavailable,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = _session;
    if (session == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final match = session.match;
    final addedMinutes = match.currentState.addedTimeSeconds ~/ 60;
    final cutOverClock = _activePeriod != null || _endedPeriod != null;
    final clock = cutOverClock
        ? _cutOverClockLabel(l10n)
        : formatMatchClock(session.displayedElapsed());
    final temporalLabel = _temporal.matchNormallyEnded
        ? l10n.matchEndedTerminal
        : _activePeriod != null
            ? l10n.activePeriodIndex(_activePeriod!.index)
            : _intervalActive
                ? l10n.interval
                : _endedPeriod != null
                    ? l10n.periodEnded(_endedPeriod!.index)
                    : _temporallyIncomplete
                        ? l10n.periodStartIncomplete
                        : '${periodLabel(match.currentState.periodId, l10n)}  ${matchStatusLabel(match, l10n)}';
    final terminalBlockedMessage = showTerminalBlockedReason(
      eligibility: _terminalEligibility,
      matchNormallyEnded: _temporal.matchNormallyEnded,
      matchStarted: _matchStarted,
    )
        ? terminalEligibilityMessage(l10n, _terminalEligibility!)
        : null;
    final recent = match.events.reversed.take(7).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.liveMatch),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pushNamed(
              AppRouter.matchSetup,
              arguments: widget.matchId,
            ),
            child: Text(l10n.setupTitle),
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              RehearsalReceiptNotice(matchId: widget.matchId),
              Text(
                '$clock  $temporalLabel',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (_intervalActive && _endedPeriod != null) ...[
                Text(l10n.periodEndedInterval(_endedPeriod!.index)),
                Text(l10n.noActivePlayingPeriod),
              ],
              if (_temporal.matchNormallyEnded) ...[
                Text(
                  l10n.matchEndedTerminal,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(l10n.noActivePlayingPeriod),
              ] else if (_temporal.bothOrdinaryPeriodsEnded)
                Text(l10n.noActivePlayingPeriod),
              if (terminalBlockedMessage != null) Text(terminalBlockedMessage),
              if (cutOverClock &&
                  !_intervalActive &&
                  _elapsed.continuity !=
                      TemporalContinuityStatus.continuityUnresolved)
                Text(_continuityLabel(l10n)),
              if (_elapsed.formalSuspensionActive) ...[
                Text(l10n.matchSuspended),
                if (_elapsed.suspensionDurationOpen)
                  Text(l10n.suspensionOngoing),
              ],
              if (_activePeriod == null &&
                  _endedPeriod == null &&
                  addedMinutes > 0)
                Text(l10n.clockWithAdded(clock, addedMinutes)),
              const SizedBox(height: 8),
              Text(l10n.awaitingWatch),
              if (match.status == MatchStatus.fullTime)
                TextButton(
                  onPressed: () => Navigator.of(context).pushNamed(
                    AppRouter.matchSummary,
                    arguments: widget.matchId,
                  ),
                  child: Text(l10n.summary),
                ),
              ...() {
                final headline = _buildScoreHeadline(context, match, l10n);
                if (headline == null) return <Widget>[];
                return [headline];
              }(),
              const SizedBox(height: 16),
              for (final event in recent)
                ListTile(
                  title: Text(
                    '${formatMatchClock(event.matchTime)}  ${eventTypeLabel(event.type, l10n)}'
                    '${event.status == EventStatus.incomplete ? ' · ${l10n.incomplete}' : ''}',
                  ),
                  subtitle: Text(
                    event.data.teamId == null
                        ? ''
                        : teamLabel(match, event.data.teamId!, l10n),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// MATCH_MEMORY score: omit numerals when projection is not [KnownScore].
  Widget? _buildScoreHeadline(
    BuildContext context,
    Match match,
    AppLocalizations l10n,
  ) {
    final boundary = AppScope.of(context).matchApplication;
    if (boundary == null) {
      return Text(
        l10n.scoreLine(
          homeLabel(match, l10n),
          match.score.home,
          match.score.away,
          awayLabel(match, l10n),
        ),
        style: Theme.of(context).textTheme.headlineMedium,
        textAlign: TextAlign.center,
      );
    }
    final projection = _scoreProjection;
    if (projection == null || projection is! KnownScore) {
      return null;
    }
    final homeId = MatchTeamId(match.teams.home.teamId);
    final awayId = MatchTeamId(match.teams.away.teamId);
    final homeScore = projection.goalsByTeam[homeId];
    final awayScore = projection.goalsByTeam[awayId];
    if (homeScore == null || awayScore == null) return null;
    return Text(
      l10n.scoreLine(
        homeLabel(match, l10n),
        homeScore,
        awayScore,
        awayLabel(match, l10n),
      ),
      style: Theme.of(context).textTheme.headlineMedium,
      textAlign: TextAlign.center,
    );
  }

  Future<List<TemporalEvidence>> _resolveRecordedEvidence(
    PhoneTemporalEvidenceStore? evidence,
    List<MatchRecord> records,
  ) async {
    if (evidence == null) return const [];
    final ids = <String>{};
    for (final record in records) {
      ids.addAll(record.temporalContext?.evidenceIds ?? const <String>[]);
    }
    final resolved = <TemporalEvidence>[];
    for (final id in ids) {
      final item = await evidence.resolve(id);
      if (item != null) resolved.add(item);
    }
    return resolved;
  }

  String? _resumptionEvidenceId(
    List<MatchRecord> records,
    PeriodIdentity? period,
  ) {
    final ids = findFormalSuspensionStart(
          records: records,
          activePeriod: period,
        ).end?.temporalContext?.evidenceIds ??
        const <String>[];
    if (ids.isEmpty) return null;
    return ids.first;
  }

  String? _suspensionEvidenceId(
    List<MatchRecord> records,
    PeriodIdentity? period,
  ) {
    final ids = findFormalSuspensionStart(
          records: records,
          activePeriod: period,
        ).record?.temporalContext?.evidenceIds ??
        const <String>[];
    if (ids.isEmpty) return null;
    return ids.first;
  }

  String? _periodAnchorId(List<MatchRecord> records, PeriodIdentity? period) {
    if (period == null) return null;
    final ids =
        anchoredPeriodStart(records, period)?.temporalContext?.evidenceIds ??
            const <String>[];
    if (ids.isEmpty) return null;
    return ids.first;
  }
}
