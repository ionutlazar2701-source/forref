import 'package:referee_phone/officiate/rehearsal_receipt_notice.dart';
import 'package:flutter/material.dart';
import 'package:match_core/match_core.dart';
import 'package:forref_match_core/forref_match_core.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/l10n/match_labels.dart';
import 'package:referee_phone/match/match_session.dart';
import 'package:referee_phone/match/new_match.dart';
import 'package:referee_phone/routing/app_router.dart';

class MatchSummaryPage extends StatefulWidget {
  const MatchSummaryPage({super.key, required this.matchId});

  final String matchId;

  @override
  State<MatchSummaryPage> createState() => _MatchSummaryPageState();
}

class _MatchSummaryPageState extends State<MatchSummaryPage> {
  MatchSession? _session;
  ScoreProjection? _scoreProjection;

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
    final scope = AppScope.of(context);
    ScoreProjection? scoreProjection;
    final boundary = scope.matchApplication;
    final identity = scope.captureIdentity;
    if (boundary != null && identity != null) {
      try {
        scoreProjection = await boundary.readScoreProjection(
          matchId: widget.matchId,
          evaluatedAuthorityGeneration:
              PhoneCaptureIdentity.initialAuthorityGeneration,
          homeTeamId: MatchTeamId(match.teams.home.teamId),
          awayTeamId: MatchTeamId(match.teams.away.teamId),
        );
      } catch (_) {
        scoreProjection = const ScoreUnavailable();
      }
    }
    if (!mounted) return;
    setState(() {
      _session = session;
      _scoreProjection = scoreProjection;
    });
  }

  @override
  void dispose() {
    _session?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = _session;
    if (session == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final match = session.match;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.summary)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          RehearsalReceiptNotice(matchId: widget.matchId),
          if (_summaryScoreHeadline(context, match, l10n) != null)
            _summaryScoreHeadline(context, match, l10n)!,
          Text(matchStatusLabel(match, l10n)),
          Text(formatMatchClock(session.displayedElapsed())),
          const SizedBox(height: 12),
          for (final event in match.events.reversed)
            ListTile(
              title: Text(
                '${formatMatchClock(event.matchTime)}  ${eventTypeLabel(event.type, l10n)}'
                '${event.status == EventStatus.incomplete ? ' · ${l10n.incomplete}' : ''}',
              ),
            ),
          const SizedBox(height: 16),
          Text(l10n.awaitingWatch),
          TextButton(
            onPressed: () => Navigator.of(context).pushNamed(
              AppRouter.liveMatch,
              arguments: widget.matchId,
            ),
            child: Text(l10n.backToMatch),
          ),
        ],
      ),
    );
  }

  Widget? _summaryScoreHeadline(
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
    );
  }
}
