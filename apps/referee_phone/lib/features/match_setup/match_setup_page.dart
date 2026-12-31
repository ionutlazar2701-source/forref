import '../matches/match_views.dart' as m;
import '../training/training_views.dart' as v;
import 'preparation_views.dart' as ui;
import 'package:intl/intl.dart';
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
  bool _dirty = false, _invalid = false, _failed = false;
  bool _datePicked = false;
  void _changed() => setState(() {
        _dirty = true;
        _invalid = false;
        _failed = false;
      });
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
    final error = _validateTeam(_home.name.text) ??
        _validateTeam(_away.name.text) ??
        _validateMinutes(_half.text) ??
        (_format == core.AdditionalPlayingPhaseDisposition.noneRequired
            ? null
            : _validateMinutes(_extra.text)) ??
        _validateColor(_home.primary.text) ??
        _validateColor(_home.secondary.text) ??
        _validateColor(_away.primary.text) ??
        _validateColor(_away.secondary.text);
    if (error != null) {
      setState(() => _invalid = true);
      _notify(error);
      return;
    }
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
          _failed = true;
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
  Future<LibraryTeam?> _chooseTeam({_TeamDraft? forSide}) async {
    final l = _l10n;
    List<LibraryTeam> teams;
    try {
      teams = _library?.readTeams() ?? [];
    } catch (_) {
      _notify(l.dataUncertain);
      teams = [];
    }
    if (forSide == null && teams.isEmpty) {
      _notify(l.matchLibraryEmpty);
      return null;
    }
    var query = '';
    final isHome = forSide == _home;
    final opponent = forSide == null ? '' : (isHome ? _away : _home).name.text;
    return Navigator.push<LibraryTeam>(
        context,
        MaterialPageRoute(
            builder: (c) => StatefulBuilder(builder: (c, update) {
                  Future<void> edit(bool existing) async {
                    if (forSide == null) {
                      Navigator.pop(c);
                      return;
                    }
                    if (await _teamSheet(forSide, existing, opponent) &&
                        c.mounted) {
                      Navigator.pop(c);
                    }
                  }

                  return ui.choose(l,
                      home: isHome,
                      teams: [
                        for (final item in teams) m.Side(item.name, item.kit)
                      ],
                      opponent: opponent,
                      query: query,
                      search: (x) => update(() => query = x),
                      more: () => m.menu(c, {
                            if (forSide != null) ...{
                              l.mViewNewTeam: () => edit(false),
                              if (forSide.name.text.isNotEmpty) ...{
                                l.matchEdit: () => edit(true),
                                if (_library != null)
                                  l.matchSaveLibraryTeam: () =>
                                      _saveTeam(forSide)
                              }
                            },
                            l.back: () => Navigator.pop(c)
                          }),
                      add: forSide == null ? null : () => edit(false),
                      pick: (i) => Navigator.pop(c, teams[i]));
                })));
  }

  Future<void> _selectTeam(bool home) async {
    final team = home ? _home : _away;
    final item = await _chooseTeam(forSide: team);
    if (!mounted || item == null) return;
    team.name.text = item.name;
    team.libraryId = item.id;
    team.applyKit(item.kit);
    _changed();
  }

  Future<bool> _teamSheet(
      _TeamDraft team, bool existing, String opponent) async {
    final edited = await ui.editTeam(context,
        side: existing ? m.Side(team.name.text, team.kit) : null,
        opponent: opponent,
        otherCode: (team == _home ? _away : _home).abbreviation.text,
        colour: _colour);
    if (edited == null || !mounted) return false;
    team.name.text = edited.name;
    team.applyKit(edited.kit!);
    if (!existing) team.libraryId = null;
    _changed();
    return true;
  }

  Future<String?> _colour(String? initial) async {
    final controller = TextEditingController(text: initial),
        key = GlobalKey<FormState>();
    final l = _l10n;
    ModalRoute<Object?>? route;
    final selected = await m.sheet<String>(context, l.matchColourHex, (ctx) {
      route = ModalRoute.of(ctx);
      return [
        Form(
            key: key,
            child: m.input(l.matchColourHex,
                controller: controller, validate: _validateColor)),
        _palette(controller, l.mViewColor),
        m.action(l.mViewApply, () {
          if (key.currentState!.validate()) {
            Navigator.pop(ctx, controller.text);
          }
        })
      ];
    });
    // The sheet is still painted while the close animation runs.
    await route?.completed;
    controller.dispose();
    return selected;
  }

  Future<void> _editPlayer(_TeamDraft team,
      {Player? original, Player? seed}) async {
    final result = await ui.editPlayer(context, team.players,
        original: original,
        seed: seed,
        remove: (ctx) => _remove(ctx, () => team.players.remove(original)));
    if (!mounted || result == null) return;
    if (original == null) {
      team.players.add(result);
    } else {
      team.players[team.players.indexOf(original)] = result;
    }
    _changed();
  }

  Widget _remove(BuildContext ctx, VoidCallback remove) => TextButton(
      onPressed: () {
        remove();
        _changed();
        Navigator.pop(ctx);
      },
      child: Text(MaterialLocalizations.of(ctx).deleteButtonTooltip));
  Future<void> _editOfficial(_TeamDraft team,
      {TeamOfficial? original, TeamOfficial? seed}) async {
    final result = await ui.editOfficial(context, team.officials,
        original: original,
        seed: seed,
        remove: (ctx) => _remove(ctx, () => team.officials.remove(original)));
    if (!mounted || result == null) return;
    if (original == null) {
      team.officials.add(result);
    } else {
      team.officials[team.officials.indexOf(original)] = result;
    }
    _changed();
  }

  String _roleLabel(RefereeRole? role) => role == null
      ? _l10n.matchUnspecified
      : role == RefereeRole.referee
          ? _l10n.mViewMain
          : refereeRoleLabel(role, _l10n);
  Future<void> _open(int page) async {
    final l = _l10n, staff = page == 4;
    var index = 0,
        expanded = _crew[RefereeRole.fourthOfficial]!.text.isNotEmpty;
    final before = (_date, _datePicked, _kickoff, _role, _format, _penalties);
    final fields = {
      for (final f in [_competition, _venue, _half, _extra, ..._crew.values])
        f: f.text
    };
    const extra = core
            .AdditionalPlayingPhaseDisposition.additionalPlayingPhaseRequired,
        none = core.AdditionalPlayingPhaseDisposition.noneRequired;
    final applied = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (c) => StatefulBuilder(builder: (c, update) {
                  final team = index == 0 ? _home : _away;
                  void refresh() {
                    if (c.mounted) update(() {});
                  }

                  Future<void> edit([int? i]) async {
                    if (staff) {
                      await _editOfficial(team,
                          original: i == null ? null : team.officials[i]);
                    } else {
                      await _editPlayer(team,
                          original: i == null ? null : team.players[i]);
                    }
                    refresh();
                  }

                  final invalid = page == 1 &&
                      (_validateMinutes(_half.text) != null ||
                          _format != none &&
                              _validateMinutes(_extra.text) != null);
                  final menus = <String, VoidCallback>{
                    if (page == 0)
                      l.matchClear: () => update(() => _kickoff = null),
                    if (page == 1) ...{
                      for (final option
                          in core.AdditionalPlayingPhaseDisposition.values)
                        formatLabel(option, l): () =>
                            update(() => _format = option),
                      l.matchRuleset: () => m.info(
                          c,
                          l.matchRuleset,
                          _rules!.rulesetId == 'ifab'
                              ? 'IFAB'
                              : l.matchUnknownRules),
                      if (_format != none)
                        l.matchExtraTimeLength: () =>
                            update(() => expanded = true)
                    },
                    if (page == 2) ...{
                      l.crewFourth: () => update(() => expanded = true),
                      if (_library != null && _role != null)
                        l.matchSelectMyself: () async {
                          await _useProfile();
                          refresh();
                        }
                    },
                    if (page > 2 && _library != null) ...{
                      if (staff)
                        l.matchLibraryOfficial: () async {
                          await _chooseOfficial(team);
                          refresh();
                        }
                      else
                        l.matchLibraryPlayer: () async {
                          await _choosePlayer(team);
                          refresh();
                        },
                      l.matchSaveLibraryTeam: () => _saveTeam(team)
                    },
                    l.back: () => Navigator.maybePop(c)
                  };
                  return ui.config(l, page,
                      invalid: invalid,
                      more: () => m.menu(c, menus),
                      apply: () {
                        if (invalid) {
                          ScaffoldMessenger.of(c).showSnackBar(
                              SnackBar(content: Text(l.matchValidDuration)));
                          return;
                        }
                        Navigator.pop(c, true);
                      },
                      children: switch (page) {
                        0 => ui.fixture(l,
                              date: DateFormat('dd/MM/yyyy', l.localeName)
                                  .format(_date),
                              time: _kickoff == null
                                  ? '--:--'
                                  : formatMobileTime(c, _kickoff!),
                              competition: _competition,
                              venue: _venue, pickDate: () async {
                            final min = DateTime(1900), max = DateTime(2200);
                            final next = await showDatePicker(
                                context: c,
                                initialDate: _date.isBefore(min)
                                    ? min
                                    : _date.isAfter(max)
                                        ? max
                                        : _date,
                                firstDate: min,
                                lastDate: max);
                            if (next != null && c.mounted) {
                              update(() {
                                _date = next;
                                _datePicked = true;
                              });
                            }
                          }, pickTime: () async {
                            final next = await pickMobileTime(c,
                                initial: _kickoff ?? TimeOfDay.now());
                            if (next != null && c.mounted) {
                              update(() => _kickoff = next);
                            }
                          }),
                        1 => ui.rules(l,
                            half: _half,
                            total: _validateMinutes(_half.text) == null
                                ? int.parse(_half.text.trim()) * 2
                                : null,
                            extra: _format == none
                                ? false
                                : _format == extra
                                    ? true
                                    : null,
                            penalties: _penalties,
                            changed: refresh,
                            toggle: (b) =>
                                update(() => _format = b ? extra : none),
                            shootout: (b) => update(() => _penalties = b),
                            extraField:
                                _format == extra || expanded && _format != none
                                    ? v.stack([
                                        v.gap(12),
                                        m.input(l.matchExtraTimeLength,
                                            controller: _extra,
                                            number: true,
                                            change: (_) => refresh()),
                                        v.small(l.matchExtraTimeLocal)
                                      ])
                                    : null),
                        2 => ui.crewFields(l, _role, _crew, _roleLabel,
                            (r) => update(() => _role = r),
                            expanded: expanded),
                        _ => ui.roster(l,
                            staff: staff,
                            index: index,
                            select: (i) => update(() => index = i),
                            people: staff
                                ? [
                                    for (final o in team.officials)
                                      m.compose([o.role, o.name])
                                  ]
                                : [
                                    for (final p in team.players)
                                      m.compose([
                                        if (p.shirtNumber != null)
                                          '${l.mViewNo} ${p.shirtNumber}',
                                        p.name,
                                        if (p.role != null)
                                          playerRoleLabel(p.role!, l)
                                      ])
                                  ],
                            edit: edit,
                            add: () => edit())
                      });
                })));
    if (!mounted || page >= 3) return;
    if (applied != true) {
      _date = before.$1;
      _datePicked = before.$2;
      _kickoff = before.$3;
      _role = before.$4;
      _format = before.$5;
      _penalties = before.$6;
      for (final e in fields.entries) {
        e.key.text = e.value;
      }
    } else if (before !=
            (_date, _datePicked, _kickoff, _role, _format, _penalties) ||
        fields.entries.any((e) => e.key.text != e.value)) {
      _changed();
    }
  }

  Future<void> _leave() async {
    if (_saving) return;
    final ok = await showDialog<bool>(
        barrierColor: const Color(0x7d000000),
        context: context,
        builder: (ctx) => Dialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            shape: const RoundedRectangleBorder(),
            child: ui.unsaved(_l10n, () => Navigator.pop(ctx, false),
                () => Navigator.pop(ctx, true))));
    if (mounted && ok == true) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = _l10n;
    if (_loading || !_editable) {
      return v.Screen(heading: l.newMatch, headline: l.mViewSetup, children: [
        if (_loading)
          const LinearProgressIndicator()
        else
          v.pad(m.body(_error ?? l.matchLocked))
      ]);
    }
    final editing = _snapshot!.preparation != null;
    final complete =
        _home.name.text.trim().isNotEmpty && _away.name.text.trim().isNotEmpty;
    final rules = switch (_format) {
      core.AdditionalPlayingPhaseDisposition.noneRequired => l.mViewNoExtra,
      core.AdditionalPlayingPhaseDisposition.additionalPlayingPhaseRequired =>
        l.mViewExtra,
      _ => formatLabel(_format, l)
    };
    return PopScope(
        canPop: !_dirty && !_saving,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: AbsorbPointer(
            absorbing: _saving,
            child: ui.preparation(l,
                sides: (
                  m.Side(_home.name.text, _home.kit),
                  m.Side(_away.name.text, _away.kit)
                ),
                state: _saving
                    ? ui.SaveState.saving
                    : _failed
                        ? ui.SaveState.failed
                        : _invalid
                            ? ui.SaveState.invalid
                            : complete
                                ? ui.SaveState.ready
                                : ui.SaveState.draft,
                time: _kickoff == null && !editing && !_datePicked
                    ? l.mViewSelectDate
                    : m.compose([
                        m.date(_date, l),
                        if (_kickoff != null)
                          formatMobileTime(context, _kickoff!)
                      ]),
                competition: _competition.text,
                ground: _venue.text,
                rules: m.compose(['${_half.text} ${l.mViewHalfShort}', rules]),
                role: _roleLabel(_role),
                players: _home.players.length + _away.players.length,
                officials: _home.officials.length + _away.officials.length,
                edit: editing,
                open: _open,
                team: _selectTeam,
                save: () => _save(confirmed: true),
                more: () => m.menu(context, {
                      l.matchSaveDraft: () => _save(confirmed: false),
                      for (final t in [_home, _away])
                        if (t.name.text.isNotEmpty)
                          m.compose([l.matchEdit, t.name.text]): () =>
                              _teamSheet(t, true,
                                  (t == _home ? _away : _home).name.text),
                      l.accountSync: () => Navigator.pushNamed(
                          context, AppRouter.devicesSyncPath)
                    }))));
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
