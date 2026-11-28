import 'package:flutter/material.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/match/client_ids.dart';
import 'package:referee_phone/match/match_session.dart';
import 'package:referee_phone/infrastructure/competition_rules/phone_competition_format_choice.dart';
import 'package:referee_phone/routing/app_router.dart';

class MatchSetupPage extends StatefulWidget {
  const MatchSetupPage({super.key, required this.matchId});

  final String matchId;

  @override
  State<MatchSetupPage> createState() => _MatchSetupPageState();
}

class _MatchSetupPageState extends State<MatchSetupPage> {
  MatchSession? _session;
  late final TextEditingController _home;
  late final TextEditingController _away;
  late final TextEditingController _competition;
  late final TextEditingController _venue;
  late final TextEditingController _half;
  late final TextEditingController _referee;
  late final TextEditingController _ar1;
  late final TextEditingController _ar2;
  late final TextEditingController _fourth;
  PhoneCompetitionFormatChoice _formatChoice =
      PhoneCompetitionFormatChoice.additionalPlayingPhaseMayApply;
  bool _penaltyShootOutAfterMatchEnd = false;

  @override
  void initState() {
    super.initState();
    _home = TextEditingController();
    _away = TextEditingController();
    _competition = TextEditingController();
    _venue = TextEditingController();
    _half = TextEditingController(text: '45');
    _referee = TextEditingController();
    _ar1 = TextEditingController();
    _ar2 = TextEditingController();
    _fourth = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<Match?> _storedMatch() async {
    if (!mounted) return null;
    try {
      final database = AppScope.of(context).database;
      return await database.getMatch(widget.matchId);
    } catch (_) {
      return null;
    }
  }

  bool _allowsEdit(Match? stored) =>
      stored != null && stored.status == MatchStatus.setup;

  Future<void> _leaveEditor() async {
    if (!mounted) return;
    void leave() {
      if (!mounted) return;
      final current = Navigator.of(context);
      if (current.canPop()) {
        current.pop();
        return;
      }
      current.pushNamedAndRemoveUntil(
        AppRouter.matches,
        (route) => false,
      );
    }

    final animation = ModalRoute.of(context)?.animation;
    final entranceBusy = animation != null &&
        animation.status != AnimationStatus.completed &&
        animation.status != AnimationStatus.dismissed;
    if (!entranceBusy) {
      leave();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => leave());
  }

  Future<void> _load() async {
    final match = await _storedMatch();
    if (!mounted) return;
    if (!_allowsEdit(match)) {
      await _leaveEditor();
      return;
    }
    final stored = match!;
    _session?.dispose();
    _home.text = stored.teams.home.name ?? '';
    _away.text = stored.teams.away.name ?? '';
    _competition.text = stored.competition ?? '';
    _venue.text = stored.venue ?? '';
    _half.text = '${stored.settings.halfDurationSeconds ~/ 60}';
    _referee.text = stored.crew.referee?.name ?? '';
    _ar1.text = stored.crew.assistant1?.name ?? '';
    _ar2.text = stored.crew.assistant2?.name ?? '';
    _fourth.text = stored.crew.fourthOfficial?.name ?? '';
    final database = AppScope.of(context).database;
    setState(() {
      _session = MatchSession(
        database: database,
        match: stored,
      );
    });
    final rulesStore = AppScope.of(context).matchCaptureContext?.rulesStore;
    if (rulesStore != null) {
      await rulesStore.ensureForMatch(widget.matchId);
      final rules = await rulesStore.loadForMatch(widget.matchId);
      if (!mounted) return;
      setState(() {
        _formatChoice = PhoneCompetitionFormatChoiceMapping.fromRules(rules);
        _penaltyShootOutAfterMatchEnd = rules.penaltyShootOutAfterMatchEnd;
      });
    }
  }

  @override
  void dispose() {
    _home.dispose();
    _away.dispose();
    _competition.dispose();
    _venue.dispose();
    _half.dispose();
    _referee.dispose();
    _ar1.dispose();
    _ar2.dispose();
    _fourth.dispose();
    _session?.dispose();
    super.dispose();
  }

  Future<bool> _persistSetup() async {
    final session = _session;
    if (session == null) return false;
    final stored = await _storedMatch();
    if (!mounted) return false;
    if (!_allowsEdit(stored)) {
      await _leaveEditor();
      return false;
    }
    final minutes = int.tryParse(_half.text.trim()) ?? 45;
    await session.replace(
      session.match.copyWith(
        updatedAt: DateTime.now().toUtc(),
        teams: Teams(
          home: session.match.teams.home.copyWith(
            name: _home.text.trim(),
            clearName: _home.text.trim().isEmpty,
          ),
          away: session.match.teams.away.copyWith(
            name: _away.text.trim(),
            clearName: _away.text.trim().isEmpty,
          ),
        ),
        competition: _competition.text.trim(),
        clearCompetition: _competition.text.trim().isEmpty,
        venue: _venue.text.trim(),
        clearVenue: _venue.text.trim().isEmpty,
        settings: session.match.settings.copyWith(
          halfDurationSeconds: minutes * 60,
        ),
        crew: Crew(
          referee: _member(_referee.text),
          assistant1: _member(_ar1.text),
          assistant2: _member(_ar2.text),
          fourthOfficial: _member(_fourth.text),
        ),
      ),
    );
    return true;
  }

  Future<void> _persistCompetitionRules() async {
    final stored = await _storedMatch();
    if (!mounted) return;
    if (!_allowsEdit(stored)) {
      await _leaveEditor();
      return;
    }
    final rulesStore = AppScope.of(context).matchCaptureContext?.rulesStore;
    if (rulesStore == null) return;
    await rulesStore.saveForMatch(
      widget.matchId,
      _formatChoice.toRulesContext(
        penaltyShootOutAfterMatchEnd: _penaltyShootOutAfterMatchEnd,
      ),
    );
  }

  CrewMember? _member(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    return CrewMember(name: trimmed);
  }

  Future<void> _saveAndClose() async {
    final saved = await _persistSetup();
    if (!mounted || !saved) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    await navigator.pushNamedAndRemoveUntil(
      AppRouter.matches,
      (route) => false,
    );
  }

  Future<void> _chooseFormat(PhoneCompetitionFormatChoice choice) async {
    final stored = await _storedMatch();
    if (!mounted) return;
    if (!_allowsEdit(stored)) {
      await _leaveEditor();
      return;
    }
    setState(() => _formatChoice = choice);
    await _persistCompetitionRules();
  }

  Future<void> _setPenaltyShootOut(bool value) async {
    final stored = await _storedMatch();
    if (!mounted) return;
    if (!_allowsEdit(stored)) {
      await _leaveEditor();
      return;
    }
    setState(() => _penaltyShootOutAfterMatchEnd = value);
    await _persistCompetitionRules();
  }

  Future<void> _addPlayer({required bool home}) async {
    final l10n = AppLocalizations.of(context);
    final number = TextEditingController();
    final name = TextEditingController();
    final added = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(l10n.addPlayer),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: number,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.playerNumber),
              ),
              TextField(
                controller: name,
                decoration: InputDecoration(labelText: l10n.playerName),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.back),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.addPlayer),
            ),
          ],
        );
      },
    );
    if (added != true || !mounted || _session == null) {
      number.dispose();
      name.dispose();
      return;
    }
    final stored = await _storedMatch();
    if (!mounted || !_allowsEdit(stored)) {
      number.dispose();
      name.dispose();
      if (mounted) await _leaveEditor();
      return;
    }
    final shirt = int.tryParse(number.text.trim());
    final player = Player(
      playerId: clientId(),
      shirtNumber: shirt,
      name: name.text.trim().isEmpty ? null : name.text.trim(),
    );
    final match = _session!.match;
    final squads = home
        ? Squads(
            home: TeamSquad(players: [...match.squads.home.players, player]),
            away: match.squads.away,
          )
        : Squads(
            home: match.squads.home,
            away: TeamSquad(players: [...match.squads.away.players, player]),
          );
    await _session!.replace(match.copyWith(squads: squads));
    number.dispose();
    name.dispose();
    setState(() {});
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
      appBar: AppBar(title: Text(l10n.setupTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _home,
            decoration: InputDecoration(labelText: l10n.homeTeam),
          ),
          TextField(
            controller: _away,
            decoration: InputDecoration(labelText: l10n.awayTeam),
          ),
          TextField(
            controller: _competition,
            decoration: InputDecoration(labelText: l10n.competition),
          ),
          TextField(
            controller: _venue,
            decoration: InputDecoration(labelText: l10n.venue),
          ),
          TextField(
            controller: _half,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: l10n.halfLength),
          ),
          const SizedBox(height: 16),
          Text(l10n.competitionFormatTitle),
          ListTile(
            title: Text(l10n.competitionFormatNoExtraTime),
            trailing: _formatChoice ==
                    PhoneCompetitionFormatChoice.noAdditionalPlayingPeriods
                ? const Icon(Icons.check)
                : null,
            onTap: () => _chooseFormat(
              PhoneCompetitionFormatChoice.noAdditionalPlayingPeriods,
            ),
          ),
          ListTile(
            title: Text(l10n.competitionFormatExtraTimeMayApply),
            trailing: _formatChoice ==
                    PhoneCompetitionFormatChoice.additionalPlayingPhaseMayApply
                ? const Icon(Icons.check)
                : null,
            onTap: () => _chooseFormat(
              PhoneCompetitionFormatChoice.additionalPlayingPhaseMayApply,
            ),
          ),
          CheckboxListTile(
            title: Text(l10n.penaltyShootOutAfterMatchEnd),
            value: _penaltyShootOutAfterMatchEnd,
            onChanged: (value) => _setPenaltyShootOut(value ?? false),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          TextField(
            controller: _referee,
            decoration: InputDecoration(labelText: l10n.crewReferee),
          ),
          TextField(
            controller: _ar1,
            decoration: InputDecoration(labelText: l10n.crewAr1),
          ),
          TextField(
            controller: _ar2,
            decoration: InputDecoration(labelText: l10n.crewAr2),
          ),
          TextField(
            controller: _fourth,
            decoration: InputDecoration(labelText: l10n.crewFourth),
          ),
          const SizedBox(height: 16),
          Text(l10n.squadHome),
          for (final player in match.squads.home.players)
            Text('#${player.shirtNumber ?? '—'} ${player.name ?? ''}'),
          TextButton(
            onPressed: () => _addPlayer(home: true),
            child: Text(l10n.addPlayer),
          ),
          Text(l10n.squadAway),
          for (final player in match.squads.away.players)
            Text('#${player.shirtNumber ?? '—'} ${player.name ?? ''}'),
          TextButton(
            onPressed: () => _addPlayer(home: false),
            child: Text(l10n.addPlayer),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: _saveAndClose,
            child: Text(l10n.setupSave),
          ),
        ),
      ),
    );
  }
}
