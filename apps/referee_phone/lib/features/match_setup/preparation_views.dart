import 'package:match_core/match_core.dart';
import '../../l10n/match_labels.dart';
import '../../match/client_ids.dart';
import '../../infrastructure/match_preparation/match_preparation.dart';
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../precision.dart';
import '../matches/match_icons.dart';
import '../matches/match_views.dart' as m;
import '../training/training_views.dart' as v;

enum SaveState { draft, invalid, ready, saving, failed }

Widget preparation(AppLocalizations l,
    {required m.Sides sides,
    required SaveState state,
    required String time,
    required String competition,
    required String ground,
    required String rules,
    required String role,
    required int players,
    required int officials,
    required VoidCallback more,
    required VoidCallback save,
    required ValueChanged<int> open,
    required ValueChanged<bool> team,
    bool edit = false}) {
  final (label, info, button) = switch (state) {
    SaveState.draft => (l.mViewDraft, l.mViewPrompt, l.matchSave),
    SaveState.invalid => (l.mViewDraft, l.mViewDifferent, l.mViewRequired),
    SaveState.ready => (l.mViewDraft, l.mViewReady, l.matchSave),
    SaveState.saving => (l.mViewSaving, l.mViewInProgress, l.mViewSave),
    SaveState.failed => (l.mViewNotSaved, l.mViewFailure, l.mViewRetry)
  };
  Widget slot(m.Side side, bool home) {
    final align = home ? CrossAxisAlignment.start : CrossAxisAlignment.end;
    return v.tap(
        Container(
            constraints: const BoxConstraints(minHeight: 91),
            decoration: BoxDecoration(
                border: Border.all(color: const Color(0xff50635f))),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
            child: Column(crossAxisAlignment: align, children: [
              if (side.name.isEmpty)
                symbol(Glyph.add, color: accent)
              else
                Text(side.code, style: m.condensed(22, color: m.white)),
              v.gap(7),
              v.small(
                  side.name.isEmpty
                      ? home
                          ? l.homeTeam
                          : l.awayTeam
                      : side.name,
                  pale)
            ])),
        () => team(home));
  }

  return v.Screen(
      heading: edit ? l.matchEdit : l.newMatch,
      headline: l.mViewSetup,
      more: more,
      footer: m.action(button,
          state == SaveState.saving || state == SaveState.invalid ? null : save,
          inProgress: state == SaveState.saving,
          key: const ValueKey('match-save')),
      children: [
        m.dark([
          m.caption(l.mViewIdentity, label),
          v.gap(21),
          if (sides.$1.name.isEmpty || sides.$2.name.isEmpty)
            Row(children: [
              Expanded(child: slot(sides.$1, true)),
              SizedBox(width: 34, child: Center(child: v.small('VS', pale))),
              Expanded(child: slot(sides.$2, false))
            ])
          else
            m.versus(sides, home: () => team(true), away: () => team(false)),
          v.gap(25),
          v.small(info, pale)
        ]),
        v.pad(v.stack([
          m.section('01 / ${l.mViewFixture}'),
          m.entry(l.mViewWhen, time, () => open(0), icon: Glyph.calendar),
          m.entry(l.mViewCompetition,
              competition.isEmpty ? l.mViewMissing : competition, () => open(0),
              icon: Glyph.document),
          m.entry(l.mViewGround, ground.isEmpty ? l.mViewOptional : ground,
              () => open(0),
              icon: Glyph.stadium, last: true)
        ])),
        v.gap(16),
        m.rule(),
        v.pad(v.stack([
          m.section('02 / ${l.mViewConfig}'),
          m.entry(l.mViewGameRules, rules, () => open(1), icon: Glyph.rules),
          m.entry(l.mViewTeam, role, () => open(2), icon: Glyph.crew),
          m.entry(
              l.mViewRosters,
              m.compose([
                m.count(players, l.mViewOnePlayer, l.mViewParticipants),
                l.mViewOptional
              ]),
              () => open(3),
              icon: Glyph.shirt),
          m.entry(
              l.matchTeamOfficials,
              m.compose([
                m.count(officials, l.mViewPerson, l.mViewPeople),
                l.mViewOptional
              ]),
              () => open(4),
              icon: Glyph.document,
              last: true),
          v.gap(12),
          v.small(l.mViewLocal)
        ]))
      ]);
}

Widget unsaved(AppLocalizations l, VoidCallback cancel, VoidCallback discard) =>
    Material(
        color: m.white,
        child: SingleChildScrollView(
            child: v.stack([
          m.message(l.mViewUnsaved, l.mViewUnsavedHint,
              button: l.mViewContinue, go: cancel, error: true),
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: v.tap(
                  Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(14),
                      decoration:
                          BoxDecoration(border: Border.all(color: deep)),
                      child: Text(l.mViewDiscard,
                          style: v.type(14, 18, weight: 700))),
                  discard))
        ])));

Widget choose(AppLocalizations l,
    {required bool home,
    required List<m.Side> teams,
    required String opponent,
    required String query,
    required ValueChanged<String> search,
    required VoidCallback more,
    required VoidCallback? add,
    required ValueChanged<int> pick}) {
  bool same(m.Side t) =>
      t.name.trim().toLowerCase() == opponent.trim().toLowerCase();
  final visible = teams.indexed
      .where((e) => [e.$2.name, e.$2.code]
          .any((s) => s.toLowerCase().contains(query.trim().toLowerCase())))
      .toList();
  return v.Screen(
      heading: l.mViewSelect,
      kicker: add == null
          ? null
          : home
              ? l.homeTeam
              : l.awayTeam,
      headline: l.mViewTeams,
      more: more,
      children: [
        v.gap(16),
        v.pad(v.stack([
          m.input(teams.any(same) ? l.mViewOpponent : l.mViewSearch,
              hint: l.mViewHint, change: search),
          v.gap(16),
          if (visible.isNotEmpty) m.rule(),
          for (final (i, t) in visible)
            m.entry(
                t.name,
                m.compose([t.kit?.abbreviation, if (same(t)) l.mViewSelected]),
                same(t) ? null : () => pick(i),
                leading:
                    Opacity(opacity: same(t) ? 0.5 : 1, child: m.kitBar(t.kit)),
                color: same(t) ? muted : ink,
                last: i == visible.last.$1),
          if (visible.isEmpty) ...[
            v.gap(12),
            m.message(l.mViewNoTeam, l.mViewSearchAgain,
                button: add == null ? null : l.mViewNewTeam, go: add)
          ] else if (add != null) ...[
            v.gap(16),
            m.action(l.mViewNewTeam, add, icon: Glyph.add)
          ]
        ]))
      ]);
}

Widget config(AppLocalizations l, int page,
    {required List<Widget> children,
    required VoidCallback more,
    required VoidCallback apply,
    bool invalid = false}) {
  final name = [
    l.mViewFixture,
    l.mViewRules,
    l.mViewCrew,
    l.mViewSquads,
    l.mViewOfficials
  ][page];
  return v.Screen(
      heading: name,
      kicker: page == 0 ? name : l.mViewConfig,
      headline: name,
      more: more,
      footer: m.action(
          invalid
              ? page == 0
                  ? l.mViewCheckDate
                  : l.mViewCheckRules
              : l.mViewApply,
          apply),
      children: children);
}

Widget picker(
        String title, String value, Widget icon, VoidCallback tap) =>
    m.field(
        title,
        v.tap(
            Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                constraints: const BoxConstraints(minHeight: 48),
                decoration: BoxDecoration(border: Border.all(color: m.outline)),
                child: Row(children: [Expanded(child: m.body(value)), icon])),
            tap));

List<Widget> fixture(AppLocalizations l,
        {required String date,
        required String time,
        required VoidCallback pickDate,
        required VoidCallback pickTime,
        required TextEditingController competition,
        required TextEditingController venue,
        bool invalid = false}) =>
    [
      v.gap(16),
      v.pad(v.stack([
        picker(l.mViewDate, date, symbol(Glyph.calendar, size: 14), pickDate),
        v.gap(17),
        picker(l.mViewTime, time,
            const Icon(Icons.access_time, size: 14, color: ink), pickTime),
        v.gap(16),
        m.input(l.mViewCompetition,
            hint: l.mViewExample, controller: competition),
        v.gap(16),
        Row(children: [
          symbol(Glyph.stadium, color: muted),
          const SizedBox(width: 4),
          Expanded(child: m.heading(l.mViewPlace))
        ]),
        v.gap(4),
        TextFormField(
            controller: venue,
            style: v.type(14, 20),
            decoration: m.decoration()),
        v.gap(16),
        v.small(invalid ? l.mViewInvalidDate : l.mViewRetain)
      ]))
    ];

List<Widget> rules(AppLocalizations l,
    {required TextEditingController half,
    required int? total,
    required bool? extra,
    required bool penalties,
    required ValueChanged<bool> toggle,
    required ValueChanged<bool> shootout,
    required VoidCallback changed,
    Widget? extraField}) {
  Widget option(
          String name, String hint, bool? value, ValueChanged<bool> update) =>
      v.tap(
          Container(
              decoration: const BoxDecoration(border: m.end),
              constraints: const BoxConstraints(minHeight: 66),
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                Expanded(
                    child: v.stack([
                  Text(name, style: v.type(14, 20, weight: 700)),
                  v.gap(3),
                  v.small(hint)
                ])),
                Checkbox(
                    value: value,
                    tristate: true,
                    onChanged: (_) => update(value != true),
                    activeColor: deep,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap)
              ])),
          () => update(value != true));
  return [
    m.dark([
      m.caption(l.mViewDuration),
      v.gap(13),
      m.fit(Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(total?.toString() ?? m.dash,
                style: v.mono(48, color: m.white)),
            Text('  min', style: v.mono(14, color: m.white))
          ])),
      v.gap(12),
      v.small(l.mViewExplanation, pale)
    ]),
    v.gap(16),
    v.pad(v.stack([
      m.input(l.mViewHalf,
          controller: half, number: true, change: (_) => changed()),
      v.gap(15),
      option(l.mViewExtra, l.mViewExtraInfo, extra, toggle),
      if (extraField != null) extraField,
      option(l.mViewPenalties, l.mViewPenaltiesInfo, penalties, shootout),
      v.gap(22),
      v.small(total == null ? l.mViewInvalidHalf : l.mViewCheck)
    ]))
  ];
}

List<Widget> roster(AppLocalizations l,
        {required bool staff,
        required int index,
        required ValueChanged<int> select,
        required List<String> people,
        required ValueChanged<int> edit,
        required VoidCallback add}) =>
    [
      m.tabs([l.mViewHosts, l.mViewGuests], index, select),
      v.pad(v.stack([
        m.section(staff ? l.mViewStaff : l.mViewPlayers),
        if (people.isEmpty) ...[
          v.gap(14),
          v.small(staff ? l.mViewNoStaff : l.mViewNoPlayers),
          v.gap(13)
        ],
        for (final (i, p) in people.indexed)
          v.tap(
              Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: v.small(p)),
              () => edit(i)),
        v.gap(12),
        m.action(staff ? l.matchAddOfficial : l.mViewAddPlayer, add,
            secondary: true, icon: Glyph.add)
      ]))
    ];

Future<m.Side?> editTeam(BuildContext context,
    {required m.Side? side,
    required String opponent,
    required String otherCode,
    required Future<String?> Function(String?) colour}) async {
  final l = AppLocalizations.of(context), key = GlobalKey<FormState>();
  String name = side?.name ?? '', code = side?.kit?.abbreviation ?? '';
  final existing = side != null;
  String? primary = side?.kit?.primary, secondary = side?.kit?.secondary;
  final applied = await m.sheet<bool>(
      context,
      existing ? l.matchEdit : l.mViewNewTeam,
      (ctx) => [
            Form(
                key: key,
                child: v.stack([
                  m.input(l.mViewName,
                      key: const ValueKey('team-name'),
                      initial: name,
                      length: 80,
                      change: (s) => name = s.trim(),
                      validate: (_) => name.isEmpty
                          ? l.matchValidTeam
                          : name.toLowerCase() == opponent.trim().toLowerCase()
                              ? l.matchDifferentTeams
                              : null),
                  v.gap(12),
                  m.input(l.mViewCode,
                      initial: code,
                      length: 12,
                      change: (s) => code = s.trim(),
                      validate: (_) => code.isNotEmpty &&
                              code.toUpperCase() ==
                                  otherCode.trim().toUpperCase()
                          ? l.fmDistinct
                          : null),
                  v.gap(24),
                  StatefulBuilder(
                      builder: (ctx, update) => Row(children: [
                            for (final first in [true, false]) ...[
                              if (!first) const SizedBox(width: 12),
                              Expanded(
                                  child: m.field(
                                      l.mViewColor + (first ? ' 1' : ' 2'),
                                      v.tap(
                                          Container(
                                              height: 46,
                                              padding: const EdgeInsets.all(4),
                                              decoration: BoxDecoration(
                                                  border: Border.all(
                                                      color: m.outline)),
                                              child: ColoredBox(
                                                  color: m.rgb(first
                                                          ? primary
                                                          : secondary) ??
                                                      paper,
                                                  child: (first
                                                              ? primary
                                                              : secondary) ==
                                                          null
                                                      ? Center(
                                                          child:
                                                              symbol(Glyph.add))
                                                      : null)), () async {
                                        final value = await colour(
                                            first ? primary : secondary);
                                        if (value != null && ctx.mounted) {
                                          update(() {
                                            if (first) {
                                              primary = value;
                                            } else {
                                              secondary = value;
                                            }
                                          });
                                        }
                                      })))
                            ]
                          ])),
                  v.gap(32),
                  m.action(existing ? l.mViewApply : l.mViewAddSelect, () {
                    if (key.currentState!.validate()) {
                      Navigator.pop(ctx, true);
                    }
                  }),
                  v.gap(10),
                  m.action(l.hubCancel, () => Navigator.pop(ctx),
                      secondary: true)
                ]))
          ]);
  if (applied != true) return null;
  return m.Side(
      name, (abbreviation: code, primary: primary, secondary: secondary));
}

Future<Player?> editPlayer(BuildContext context, List<Player> players,
    {Player? original, Player? seed, Widget Function(BuildContext)? remove}) {
  final initial = original ?? seed,
      l = AppLocalizations.of(context),
      key = GlobalKey<FormState>();
  String name = initial?.name ?? '',
      shirt = initial?.shirtNumber?.toString() ?? '';
  PlayerRole? role = initial?.role;
  return m.sheet<Player>(
      context,
      l.mViewPlayer,
      (ctx) => [
            Form(
                key: key,
                child: v.stack([
                  m.input(l.mViewNumber,
                      initial: shirt,
                      number: true,
                      change: (s) => shirt = s.trim(),
                      validate: (_) {
                        if (shirt.isEmpty) return null;
                        final n = int.tryParse(shirt);
                        if (n == null || n < 1 || n > 99) {
                          return l.matchValidNumber;
                        }
                        return players.any((p) =>
                                p.playerId != original?.playerId &&
                                p.shirtNumber == n)
                            ? l.matchDuplicateNumber
                            : null;
                      }),
                  v.gap(12),
                  m.input(l.mViewOptionalName,
                      initial: name,
                      length: 80,
                      change: (s) => name = s.trim(),
                      validate: (_) => name.isEmpty && shirt.isEmpty
                          ? l.matchPlayerRequired
                          : null),
                  v.gap(12),
                  m.select<PlayerRole?>(
                      l.mViewStatus,
                      role,
                      {
                        null: l.matchUnspecified,
                        for (final r in PlayerRole.values)
                          r: playerRoleLabel(r, l)
                      },
                      (x) => role = x),
                  v.gap(20),
                  m.action(original == null ? l.mViewAdd : l.mViewApply, () {
                    if (key.currentState!.validate()) {
                      Navigator.pop(
                          ctx,
                          Player(
                              playerId: original?.playerId ?? clientId(),
                              shirtNumber: int.tryParse(shirt),
                              name: name.isEmpty ? null : name,
                              role: role));
                    }
                  }),
                  if (original != null) remove!(ctx)
                ]))
          ]);
}

Future<TeamOfficial?> editOfficial(
    BuildContext context, List<TeamOfficial> officials,
    {TeamOfficial? original,
    TeamOfficial? seed,
    Widget Function(BuildContext)? remove}) {
  final initial = original ?? seed,
      l = AppLocalizations.of(context),
      key = GlobalKey<FormState>();
  String name = initial?.name ?? '', role = initial?.role ?? '';
  return m.sheet<TeamOfficial>(
      context,
      l.mViewOfficial,
      (ctx) => [
            Form(
                key: key,
                child: v.stack([
                  m.input(l.mViewName,
                      initial: name,
                      length: 80,
                      change: (s) => name = s.trim(),
                      validate: (_) => name.isEmpty
                          ? l.matchOfficialRequired
                          : officials.any((o) =>
                                  o.id != original?.id &&
                                  o.name.toLowerCase() == name.toLowerCase() &&
                                  o.role.toLowerCase() == role.toLowerCase())
                              ? l.matchDuplicateOfficial
                              : null),
                  v.gap(12),
                  m.input(l.mViewJob,
                      initial: role,
                      length: 80,
                      change: (s) => role = s.trim(),
                      validate: (_) =>
                          role.isEmpty ? l.matchOfficialRequired : null),
                  v.gap(20),
                  m.action(original == null ? l.mViewAdd : l.mViewApply, () {
                    if (key.currentState!.validate()) {
                      Navigator.pop(ctx,
                          TeamOfficial(original?.id ?? clientId(), name, role));
                    }
                  }),
                  if (original != null) remove!(ctx)
                ]))
          ]);
}

List<Widget> crewFields(
        AppLocalizations l,
        RefereeRole? role,
        Map<RefereeRole, TextEditingController> crew,
        String Function(RefereeRole) roleLabel,
        ValueChanged<RefereeRole?> onRole,
        {bool expanded = false}) =>
    [
      v.gap(16),
      v.pad(v.stack([
        m.select<RefereeRole?>(
            l.mViewRole,
            role,
            {
              null: l.matchUnspecified,
              for (final r in RefereeRole.values) r: roleLabel(r)
            },
            onRole),
        for (final r in RefereeRole.values)
          if (r != RefereeRole.fourthOfficial || expanded) ...[
            v.gap(16),
            m.input(roleLabel(r),
                hint: l.mViewName, controller: crew[r], length: 80)
          ],
        v.gap(16),
        v.small(l.mViewAuthority)
      ]))
    ];
