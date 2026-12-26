import '../../precision.dart';
import '../../account/account_store.dart';
import '../../account/mobile_format.dart';
import '../../routing/app_router.dart';
import '../account/account_page.dart';

import 'package:flutter/material.dart';
import 'package:forref_match_core/forref_match_core.dart' as core;
import 'package:match_core/match_core.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/match_memory/configuration_frozen.dart';
import 'package:referee_phone/infrastructure/match_preparation/match_preparation.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/l10n/match_labels.dart';
import 'package:referee_phone/match/client_ids.dart';

class MatchSetupPage extends StatefulWidget {
  const MatchSetupPage({super.key, required this.matchId});

  final String matchId;

  @override
  State<MatchSetupPage> createState() => _MatchSetupPageState();
}

class _MatchSetupPageState extends State<MatchSetupPage> {
  final _form = GlobalKey<FormState>();
  final _home = _TeamDraft();
  final _away = _TeamDraft();
  final _competition = TextEditingController();
  final _venue = TextEditingController();
  final _half = TextEditingController();
  final _extra = TextEditingController();
  final _crew = {
    for (final role in RefereeRole.values) role: TextEditingController(),
  };
  MatchPreparationSnapshot? _snapshot;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _confirming = false;
  bool _editable = false;
  late DateTime _date;
  TimeOfDay? _kickoff;
  RefereeRole? _role;
  core.CompetitionRulesContext? _rules;
  core.AdditionalPlayingPhaseDisposition _format =
      core.AdditionalPlayingPhaseDisposition.unresolved;
  bool _penalties = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final db = AppScope.of(context).database;
    try {
      final snapshot = await db.readPreparationSnapshot(widget.matchId);
      final match = snapshot?.match;
      final saved = snapshot?.preparation;
      final rules = snapshot?.rules;
      final editable = match != null && await db.canEditPreparation(match);
      if (!mounted) return;
      if (match == null) {
        setState(() {
          _loading = false;
          _error = _l10n.matchNotFound;
        });
        return;
      }
      _snapshot = snapshot;
      final prep = saved ?? const MatchPreparation();
      _date = DateTime.tryParse(match.date) ??
          DateUtils.dateOnly(match.createdAt.toLocal());
      final minutes = prep.kickoffMinutes;
      if (minutes != null) {
        _kickoff = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
      }
      _role = prep.role;
      _home.load(
        match.teams.home,
        prep.homeKit,
        match.squads.home.players,
        prep.homeOfficials,
      );
      _away.load(
        match.teams.away,
        prep.awayKit,
        match.squads.away.players,
        prep.awayOfficials,
      );
      _competition.text = match.competition ?? '';
      _venue.text = match.venue ?? '';
      _half.text = '${match.settings.halfDurationSeconds ~/ 60}';
      _extra.text = '${match.settings.extraTimeHalfDurationSeconds ~/ 60}';
      _crew[RefereeRole.referee]!.text = match.crew.referee?.name ?? '';
      _crew[RefereeRole.assistant1]!.text = match.crew.assistant1?.name ?? '';
      _crew[RefereeRole.assistant2]!.text = match.crew.assistant2?.name ?? '';
      _crew[RefereeRole.fourthOfficial]!.text =
          match.crew.fourthOfficial?.name ?? '';
      if (rules is CompetitionRulesFound) {
        _rules = rules.rules;
        _format = rules.rules.additionalPlayingPhase;
        _penalties = rules.rules.penaltyShootOutAfterMatchEnd;
      }
      setState(() {
        _editable = editable && _rules != null;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _l10n.matchLoadError;
        });
      }
    }
  }

  @override
  void dispose() {
    _home.dispose();
    _away.dispose();
    for (final controller in [
      _competition,
      _venue,
      _half,
      _extra,
      ..._crew.values,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _validateTeam(String? value) {
    final name = value?.trim() ?? '';
    if (name.length > 80 || (_confirming && name.isEmpty)) {
      return _l10n.matchValidTeam;
    }
    if (name.isNotEmpty &&
        _home.name.text.trim().toLowerCase() ==
            _away.name.text.trim().toLowerCase()) {
      return _l10n.matchDifferentTeams;
    }
    return null;
  }

  String? _validateMinutes(String? value) {
    final minutes = int.tryParse(value?.trim() ?? '');
    return minutes == null || minutes < 1 || minutes > 1440
        ? _l10n.matchValidDuration
        : null;
  }

  String? _validateColor(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty || RegExp(r'^#?[a-fA-F0-9]{6}$').hasMatch(text)
        ? null
        : _l10n.matchValidColour;
  }

  Future<void> _save({required bool confirmed}) async {
    final snapshot = _snapshot;
    if (_saving || !_editable || snapshot == null) return;
    final code = _home.abbreviation.text.trim().toUpperCase();
    if (confirmed &&
        code.isNotEmpty &&
        code == _away.abbreviation.text.trim().toUpperCase()) {
      _notify(_l10n.fmDistinct);
      return;
    }
    _confirming = confirmed;
    if (!_form.currentState!.validate()) return;
    final scope = AppScope.of(context);
    final db = scope.database;
    final match = snapshot.match;
    final kickoff = _kickoff;
    String? text(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    CrewMember? member(RefereeRole role) {
      final name = text(_crew[role]!);
      return name == null ? null : CrewMember(name: name);
    }

    final rules = core.CompetitionRulesContext(
      rulesetId: _rules!.rulesetId,
      additionalPlayingPhase: _format,
      penaltyShootOutAfterMatchEnd: _penalties,
    );
    final config = match.copyWith(
      updatedAt: DateTime.now().toUtc(),
      date: _date.toIso8601String().split('T').first,
      competition: text(_competition),
      clearCompetition: text(_competition) == null,
      venue: text(_venue),
      clearVenue: text(_venue) == null,
      teams: Teams(
        home: match.teams.home.copyWith(
          name: text(_home.name),
          clearName: text(_home.name) == null,
        ),
        away: match.teams.away.copyWith(
          name: text(_away.name),
          clearName: text(_away.name) == null,
        ),
      ),
      settings: match.settings.copyWith(
        halfDurationSeconds: int.parse(_half.text.trim()) * 60,
        extraTimeEnabled: _format ==
            core.AdditionalPlayingPhaseDisposition
                .additionalPlayingPhaseRequired,
        extraTimeHalfDurationSeconds: (int.tryParse(_extra.text.trim()) ??
                match.settings.extraTimeHalfDurationSeconds ~/ 60) *
            60,
      ),
      crew: Crew(
        referee: member(RefereeRole.referee),
        assistant1: member(RefereeRole.assistant1),
        assistant2: member(RefereeRole.assistant2),
        fourthOfficial: member(RefereeRole.fourthOfficial),
      ),
      squads: Squads(
        home: TeamSquad(players: List.of(_home.players)),
        away: TeamSquad(players: List.of(_away.players)),
      ),
    );
    final prep = MatchPreparation(
      confirmed: confirmed,
      kickoffMinutes:
          kickoff == null ? null : kickoff.hour * 60 + kickoff.minute,
      role: _role,
      homeKit: _home.kit,
      awayKit: _away.kit,
      homeOfficials: List.of(_home.officials),
      awayOfficials: List.of(_away.officials),
    );
    setState(() => _saving = true);
    try {
      await scope.sync.saveMatchPreparation(
        () => db.savePreparation(config, prep, rules, expected: snapshot),
        config.matchId,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      final editable =
          await db.canEditPreparation(match).onError((_, __) => false);
      if (mounted) {
        setState(() {
          _editable = editable;
          _saving = false;
        });
        _notify(
            error is ConfigurationFrozen && error.reason == 'preparation-stale'
                ? _l10n.integrityStaleMatch
                : editable
                    ? _l10n.matchSaveFailed
                    : _l10n.matchLocked);
      }
    }
  }

  void _notify(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  PreparationLibrary? get _library {
    final root = AppScope.of(context).storageRoot;
    return root == null ? null : PreparationLibrary(root);
  }

  Future<T?> _choose<T>(
    String title,
    List<T> choices,
    String Function(T) label,
  ) {
    if (choices.isEmpty) return Future.value();
    return showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView.builder(
          itemCount: choices.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) return ListTile(title: Text(title));
            final item = choices[index - 1];
            return ListTile(
              title: Text(label(item)),
              onTap: () => Navigator.pop(context, item),
            );
          },
        ),
      ),
    );
  }

  Future<LibraryTeam?> _chooseTeam() async {
    try {
      final choices = _library?.readTeams() ?? [];
      if (choices.isEmpty) {
        _notify(_l10n.matchLibraryEmpty);
        return null;
      }
      var query = '';
      return await showModalBottomSheet<LibraryTeam>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (ctx) => StatefulBuilder(
              builder: (ctx, update) => Padding(
                  padding: EdgeInsets.fromLTRB(
                      20, 18, 20, MediaQuery.viewInsetsOf(ctx).bottom),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_l10n.matchTeamLibrary,
                        style: Theme.of(ctx).textTheme.headlineSmall),
                    TextField(
                        decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            labelText: _l10n.fmTeamSearch),
                        onChanged: (v) =>
                            update(() => query = v.trim().toLowerCase())),
                    Flexible(
                        child: ListView(shrinkWrap: true, children: [
                      for (final team in choices)
                        if ([team.name, team.kit.abbreviation ?? '']
                            .any((v) => v.toLowerCase().contains(query)))
                          ListTile(
                              title: Text(team.name),
                              subtitle: Text(team.kit.abbreviation ?? ''),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => Navigator.pop(ctx, team))
                    ]))
                  ]))));
    } catch (_) {
      _notify(_l10n.dataUncertain);
      return null;
    }
  }

  Future<void> _selectTeam(_TeamDraft team) async {
    final selected = await _chooseTeam();
    if (!mounted || selected == null) return;
    setState(() {
      team.libraryId = selected.id;
      team.name.text = selected.name;
      team.applyKit(selected.kit);
    });
  }

  void _saveTeam(_TeamDraft team) {
    final library = _library;
    if (library == null) return;
    final name = team.name.text.trim();
    if (name.isEmpty || name.length > 80) {
      _notify(_l10n.matchValidTeam);
      return;
    }
    final invalid = _validateColor(team.primary.text) ??
        _validateColor(team.secondary.text);
    if (invalid != null) {
      _notify(invalid);
      return;
    }
    try {
      final id = team.libraryId ?? clientId();
      library.saveTeam(
        LibraryTeam(
          id: id,
          name: name,
          kit: team.kit,
          players: team.players,
          officials: team.officials,
        ),
      );
      team.libraryId = id;
      _notify(_l10n.matchLibrarySaved);
    } catch (_) {
      _notify(_l10n.matchSaveFailed);
    }
  }

  Future<void> _choosePlayer(_TeamDraft team) async {
    final source = await _chooseTeam();
    if (!mounted || source == null) return;
    if (source.players.isEmpty) {
      _notify(_l10n.matchLibraryNoEntries);
      return;
    }
    final selection = await _choose(
      _l10n.matchLibraryPlayer,
      source.players,
      playerLabel,
    );
    if (mounted && selection != null) await _editPlayer(team, seed: selection);
  }

  Future<void> _chooseOfficial(_TeamDraft team) async {
    final source = await _chooseTeam();
    if (!mounted || source == null) return;
    if (source.officials.isEmpty) {
      _notify(_l10n.matchLibraryNoEntries);
      return;
    }
    final selection = await _choose(
      _l10n.matchLibraryOfficial,
      source.officials,
      (official) => official.name,
    );
    if (mounted && selection != null) {
      await _editOfficial(team, seed: selection);
    }
  }

  Future<void> _editPlayer(
    _TeamDraft team, {
    Player? original,
    Player? seed,
  }) async {
    final initial = original ?? seed;
    final l10n = _l10n;
    final form = GlobalKey<FormState>();
    String name = initial?.name ?? '';
    String shirt = initial?.shirtNumber?.toString() ?? '';
    PlayerRole? role = initial?.role;
    final result = await showDialog<Player>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.addPlayer),
        content: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: name,
                  maxLength: 80,
                  decoration: InputDecoration(labelText: l10n.playerName),
                  onChanged: (value) => name = value.trim(),
                  validator: (_) => name.isEmpty && shirt.isEmpty
                      ? l10n.matchPlayerRequired
                      : null,
                ),
                TextFormField(
                  initialValue: shirt,
                  decoration: InputDecoration(labelText: l10n.playerNumber),
                  keyboardType: TextInputType.number,
                  onChanged: (value) => shirt = value.trim(),
                  validator: (_) {
                    if (shirt.isEmpty) return null;
                    final value = int.tryParse(shirt);
                    if (value == null || value < 1 || value > 99) {
                      return l10n.matchValidNumber;
                    }
                    if (team.players.any(
                      (p) =>
                          p.playerId != original?.playerId &&
                          p.shirtNumber == value,
                    )) {
                      return l10n.matchDuplicateNumber;
                    }
                    return null;
                  },
                ),
                DropdownButtonFormField<PlayerRole?>(
                  initialValue: role,
                  decoration: InputDecoration(labelText: l10n.matchRoleLeft),
                  items: [
                    DropdownMenuItem(
                      value: null,
                      child: Text(l10n.matchUnspecified),
                    ),
                    for (final item in PlayerRole.values)
                      DropdownMenuItem(
                        value: item,
                        child: Text(playerRoleLabel(item, l10n)),
                      ),
                  ],
                  onChanged: (value) => role = value,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.back),
          ),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              Navigator.pop(
                context,
                Player(
                  playerId: original?.playerId ?? clientId(),
                  shirtNumber: int.tryParse(shirt),
                  name: name.isEmpty ? null : name,
                  role: role,
                ),
              );
            },
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      if (original == null) {
        team.players.add(result);
      } else {
        team.players[team.players.indexOf(original)] = result;
      }
    });
  }

  Future<void> _editOfficial(
    _TeamDraft team, {
    TeamOfficial? original,
    TeamOfficial? seed,
  }) async {
    final initial = original ?? seed;
    final l10n = _l10n;
    final form = GlobalKey<FormState>();
    String name = initial?.name ?? '';
    String role = initial?.role ?? '';
    final result = await showDialog<TeamOfficial>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.matchAddOfficial),
        content: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: name,
                  maxLength: 80,
                  decoration: InputDecoration(labelText: l10n.playerName),
                  onChanged: (value) => name = value.trim(),
                  validator: (_) {
                    if (name.isEmpty) return l10n.matchOfficialRequired;
                    if (team.officials.any(
                      (o) =>
                          o.id != original?.id &&
                          o.name.toLowerCase() == name.toLowerCase() &&
                          o.role.toLowerCase() == role.toLowerCase(),
                    )) {
                      return l10n.matchDuplicateOfficial;
                    }
                    return null;
                  },
                ),
                TextFormField(
                  initialValue: role,
                  maxLength: 80,
                  decoration: InputDecoration(
                    labelText: l10n.matchOfficialRole,
                  ),
                  onChanged: (value) => role = value.trim(),
                  validator: (_) =>
                      role.isEmpty ? l10n.matchOfficialRequired : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.back),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(
                  context,
                  TeamOfficial(original?.id ?? clientId(), name, role),
                );
              }
            },
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      if (original == null) {
        team.officials.add(result);
      } else {
        team.officials[team.officials.indexOf(original)] = result;
      }
    });
  }

  Future<void> _useProfile() async {
    final selected = _role;
    final scope = AppScope.of(context);
    final root = scope.storageRoot;
    if (selected == null || root == null) return;
    final l10n = _l10n;
    try {
      final store = scope.account?.store ?? AccountStore(root);
      var name = store.readDisplayName(year: DateTime.now().year);
      name ??=
          await Navigator.of(context).push<String>(MaterialPageRoute<String>(
        builder: (context) => const RefereeProfilePage(forMatch: true),
      ));
      if (!mounted || name == null || selected != _role) return;
      _crew[selected]!.text = name;
    } on Exception {
      if (mounted) _notify(l10n.accountReadFailed);
    }
  }

  Widget _heading(String label) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(label, style: Theme.of(context).textTheme.titleLarge),
      );

  Widget _field(
    TextEditingController controller,
    String label, {
    String? Function(String?)? validator,
    int? length,
    bool number = false,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextFormField(
          controller: controller,
          enabled: !_saving,
          maxLength: length,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
          validator: validator,
        ),
      );

  Widget _palette(TextEditingController field, String label) =>
      ValueListenableBuilder(
          valueListenable: field,
          builder: (context, value, _) => Wrap(children: [
                for (final hex in [
                  '101818',
                  'FFFFFF',
                  '3FC3BE',
                  'BB3439',
                  'D9AD17',
                  '197A50',
                  '164BA0',
                  '68218D'
                ])
                  IconButton(
                      tooltip: '$label #$hex',
                      onPressed: _saving ? null : () => field.text = '#$hex',
                      icon: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                              color: Color(int.parse('ff$hex', radix: 16)),
                              border: Border.all(
                                  color:
                                      Theme.of(context).colorScheme.outline)),
                          child: value.text.toUpperCase().replaceAll('#', '') ==
                                  hex
                              ? Icon(Icons.check,
                                  size: 20,
                                  color: ['FFFFFF', '3FC3BE', 'D9AD17']
                                          .contains(hex)
                                      ? Colors.black
                                      : Colors.white)
                              : null))
              ]));
  List<Widget> _teamFields(_TeamDraft team, String label) => [
        _field(team.name, label, validator: _validateTeam, length: 80),
        _field(team.abbreviation, _l10n.matchAbbreviation, length: 12),
        _field(
          team.primary,
          '${_l10n.matchPrimaryKit} · ${_l10n.matchColourHex}',
          validator: _validateColor,
        ),
        _palette(team.primary, _l10n.matchPrimaryKit),
        _field(
          team.secondary,
          '${_l10n.matchSecondaryKit} · ${_l10n.matchColourHex}',
          validator: _validateColor,
        ),
        _palette(team.secondary, _l10n.matchSecondaryKit),
        if (_library != null)
          Wrap(
            children: [
              TextButton(
                onPressed: _saving ? null : () => _selectTeam(team),
                child: Text(_l10n.matchUseLibraryTeam),
              ),
              TextButton(
                onPressed: _saving ? null : () => _saveTeam(team),
                child: Text(_l10n.matchSaveLibraryTeam),
              ),
            ],
          ),
      ];

  List<Widget> _roster(_TeamDraft team, String label) => [
        _heading(label),
        for (final player in team.players)
          ListTile(
            title: Text(playerLabel(player)),
            subtitle: player.role == null
                ? null
                : Text(playerRoleLabel(player.role!, _l10n)),
            onTap: _saving ? null : () => _editPlayer(team, original: player),
            trailing: IconButton(
              tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
              onPressed: _saving
                  ? null
                  : () => setState(() => team.players.remove(player)),
              icon: const Icon(Icons.remove_circle_outline),
            ),
          ),
        Wrap(
          children: [
            TextButton(
              onPressed: _saving ? null : () => _editPlayer(team),
              child: Text(_l10n.addPlayer),
            ),
            if (_library != null)
              TextButton(
                onPressed: _saving ? null : () => _choosePlayer(team),
                child: Text(_l10n.matchLibraryPlayer),
              ),
          ],
        ),
        _heading(_l10n.matchTeamOfficials),
        for (final official in team.officials)
          ListTile(
            title: Text(official.name),
            subtitle: Text(official.role),
            onTap:
                _saving ? null : () => _editOfficial(team, original: official),
            trailing: IconButton(
              tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
              onPressed: _saving
                  ? null
                  : () => setState(() => team.officials.remove(official)),
              icon: const Icon(Icons.remove_circle_outline),
            ),
          ),
        Wrap(
          children: [
            TextButton(
              onPressed: _saving ? null : () => _editOfficial(team),
              child: Text(_l10n.matchAddOfficial),
            ),
            if (_library != null)
              TextButton(
                onPressed: _saving ? null : () => _chooseOfficial(team),
                child: Text(_l10n.matchLibraryOfficial),
              ),
          ],
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    if (_loading || !_editable) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.setupTitle)),
        body: Center(
          child: _loading
              ? const CircularProgressIndicator()
              : Text(_error ?? l10n.matchLocked),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.setupTitle), actions: [
        IconButton(
            tooltip: l10n.accountSync,
            icon: const Icon(Icons.watch_outlined),
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRouter.devicesSyncPath)),
      ]),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.setupTitle.toUpperCase(), style: display),
              const SizedBox(height: 16),
              ListenableBuilder(
                  listenable: Listenable.merge([_home.name, _away.name]),
                  builder: (ctx, _) =>
                      PrecisionPanel(label: l10n.matchFixture, children: [
                        Row(children: [
                          for (final pair in [
                            (_home, l10n.homeTeam),
                            (_away, l10n.awayTeam)
                          ])
                            Expanded(
                                child: OutlinedButton(
                                    onPressed: _library == null || _saving
                                        ? null
                                        : () => _selectTeam(pair.$1),
                                    child: Text(
                                        pair.$1.name.text.isEmpty
                                            ? pair.$2
                                            : pair.$1.name.text,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis)))
                        ])
                      ])),
              _heading(l10n.matchFixture),
              ..._teamFields(_home, l10n.homeTeam),
              const Divider(),
              ..._teamFields(_away, l10n.awayTeam),
              _field(_competition, l10n.competition),
              _field(_venue, l10n.venue),
              ListTile(
                title: Text(l10n.date),
                subtitle: Text(
                  MaterialLocalizations.of(context).formatFullDate(_date),
                ),
                trailing: const Icon(Icons.calendar_today_outlined),
                onTap: _saving
                    ? null
                    : () async {
                        final min = DateTime(1900);
                        final max = DateTime(2200);
                        final initial = _date.isBefore(min)
                            ? min
                            : _date.isAfter(max)
                                ? max
                                : _date;
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: initial,
                          firstDate: min,
                          lastDate: max,
                        );
                        if (mounted && picked != null) {
                          setState(() => _date = picked);
                        }
                      },
              ),
              ListTile(
                title: Text(l10n.matchKickoffTime),
                subtitle: Text(
                  _kickoff == null
                      ? l10n.matchOptionalNotSupplied
                      : formatMobileTime(context, _kickoff!),
                ),
                trailing: _kickoff == null
                    ? const Icon(Icons.schedule)
                    : IconButton(
                        tooltip: l10n.matchClear,
                        onPressed: _saving
                            ? null
                            : () => setState(() => _kickoff = null),
                        icon: const Icon(Icons.clear),
                      ),
                onTap: _saving
                    ? null
                    : () async {
                        final picked = await pickMobileTime(
                          context,
                          initial: _kickoff ?? TimeOfDay.now(),
                        );
                        if (mounted && picked != null) {
                          setState(() => _kickoff = picked);
                        }
                      },
              ),
              _heading(l10n.competitionFormatTitle),
              ListTile(
                title: Text(l10n.matchRuleset),
                subtitle: Text(
                  _rules!.rulesetId == 'ifab' ? 'IFAB' : l10n.matchUnknownRules,
                ),
              ),
              _field(
                _half,
                l10n.halfLength,
                validator: _validateMinutes,
                number: true,
              ),
              DropdownButtonFormField<core.AdditionalPlayingPhaseDisposition>(
                initialValue: _format,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l10n.competitionFormatTitle,
                ),
                items: [
                  for (final value
                      in core.AdditionalPlayingPhaseDisposition.values)
                    DropdownMenuItem(
                      value: value,
                      child: Text(formatLabel(value, l10n)),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _format = value!),
              ),
              if (_format !=
                  core.AdditionalPlayingPhaseDisposition.noneRequired) ...[
                const SizedBox(height: 12),
                _field(
                  _extra,
                  l10n.matchExtraTimeLength,
                  validator: _validateMinutes,
                  number: true,
                ),
                Text(l10n.matchExtraTimeLocal),
              ],
              CheckboxListTile(
                title: Text(l10n.penaltyShootOutAfterMatchEnd),
                value: _penalties,
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _penalties = value ?? false),
              ),
              _heading(l10n.matchCrew),
              DropdownButtonFormField<RefereeRole?>(
                initialValue: _role,
                decoration: InputDecoration(labelText: l10n.matchMyRole),
                items: [
                  DropdownMenuItem(
                    value: null,
                    child: Text(l10n.matchUnspecified),
                  ),
                  for (final role in RefereeRole.values)
                    DropdownMenuItem(
                      value: role,
                      child: Text(refereeRoleLabel(role, l10n)),
                    ),
                ],
                onChanged:
                    _saving ? null : (value) => setState(() => _role = value),
              ),
              if (_library != null)
                TextButton(
                  onPressed: _role == null || _saving ? null : _useProfile,
                  child: Text(l10n.matchSelectMyself),
                ),
              const SizedBox(height: 12),
              for (final role in RefereeRole.values)
                _field(_crew[role]!, refereeRoleLabel(role, l10n), length: 80),
              ..._roster(_home, l10n.squadHome),
              ..._roster(_away, l10n.squadAway),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(12),
        child: Row(
          children: [
            TextButton(
              onPressed: _saving ? null : () => _save(confirmed: false),
              child: Text(l10n.matchSaveDraft),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: _saving ? null : () => _save(confirmed: true),
                child: Text(l10n.matchSave),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamDraft {
  final name = TextEditingController();
  final abbreviation = TextEditingController();
  final primary = TextEditingController();
  final secondary = TextEditingController();
  String? libraryId;
  final players = <Player>[];
  final officials = <TeamOfficial>[];

  TeamKit get kit => (
        abbreviation:
            abbreviation.text.trim().isEmpty ? null : abbreviation.text.trim(),
        primary: _color(primary.text),
        secondary: _color(secondary.text),
      );

  static String? _color(String value) {
    final text = value.trim().replaceFirst('#', '').toUpperCase();
    return text.isEmpty ? null : text;
  }

  void load(
    Team team,
    TeamKit kit,
    List<Player> squad,
    List<TeamOfficial> teamOfficials,
  ) {
    name.text = team.name ?? '';
    applyKit(kit);
    players.addAll(squad);
    officials.addAll(teamOfficials);
  }

  void applyKit(TeamKit kit) {
    abbreviation.text = kit.abbreviation ?? '';
    primary.text = kit.primary ?? '';
    secondary.text = kit.secondary ?? '';
  }

  void dispose() {
    for (final controller in [name, abbreviation, primary, secondary]) {
      controller.dispose();
    }
  }
}
