import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../../precision.dart';
import '../../training/training_review.dart';
import '../../training/training_store.dart';
import '../../training/training_session.dart';

const inset = EdgeInsets.symmetric(horizontal: 20);
const _white = Colors.white;
const _outline = Color(0xff9caea9);
const _rule = BorderSide(color: line);
const _edge = Border(top: _rule);
const _end = Border(bottom: _rule);
const _gray = Color(0xff7c8c88);

TextStyle type(double size, double leading,
        {Color color = ink,
        int weight = 400,
        double tracking = 0,
        String? family}) =>
    TextStyle(
        fontFamily: family ?? 'FORREFOverviewInter',
        fontWeight: FontWeight.values[weight ~/ 100 - 1],
        fontSize: size,
        height: leading / size,
        color: color,
        letterSpacing: tracking,
        leadingDistribution: TextLeadingDistribution.even);
TextStyle mono(double size, {Color color = ink}) => type(size, size,
    color: color, weight: 700, tracking: -size * .08, family: 'HomeMono');
Widget gap(double h) => SizedBox(height: h);
Widget pad(Widget child) => Padding(padding: inset, child: child);
Widget stack(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: children);
Widget small(String value, [Color color = muted]) =>
    Text(value, style: type(12, 17.4, color: color));
Widget label(String value, [Color color = muted]) => Text(value.toUpperCase(),
    style: type(10, 14, color: color, weight: 700, tracking: 1.1));
Widget title(String value, {bool onDark = false}) =>
    Text(onDark ? value : value.toUpperCase(),
        style: type(onDark ? 29 : 35, onDark ? 30.2 : 36.4,
            weight: 800,
            color: onDark ? _white : ink,
            family: 'HomeCondensed',
            tracking: onDark ? -1 : -1.2));
Widget icon(String name, {double size = 24, Color? color}) =>
    Image.asset('assets/fmobile/training/$name.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        color: color,
        excludeFromSemantics: true);
Widget _fit(Widget child) => Align(
    alignment: Alignment.centerLeft,
    child: FittedBox(fit: BoxFit.scaleDown, child: child));
Widget tap(Widget child, VoidCallback? action,
    {String? hint, VoidCallback? hold, Key? key}) {
  final button = Semantics(
      button: true,
      enabled: action != null,
      child: InkWell(key: key, onTap: action, onLongPress: hold, child: child));
  return hint == null ? button : Tooltip(message: hint, child: button);
}

Widget _header(BuildContext c, String? heading, VoidCallback? more,
    VoidCallback? watch, VoidCallback? account, bool paired) {
  final l = AppLocalizations.of(c);
  Widget action(Widget child, VoidCallback? callback, String hint) => tap(
      SizedBox(
          width: 44,
          height: 49,
          child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Center(child: child))),
      callback,
      hint: hint);
  return Container(
      margin: const EdgeInsets.symmetric(horizontal: 18),
      decoration: const BoxDecoration(border: _end),
      child: Row(
          children: heading == null
              ? [
                  Expanded(
                      child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: _fit(Row(children: [
                            Image.asset('assets/fmobile/training/brand.png',
                                width: 73, semanticLabel: l.trnBrand),
                            Container(
                                margin: const EdgeInsets.only(left: 7, top: 17),
                                height: 6,
                                width: 6,
                                decoration: const BoxDecoration(
                                    shape: BoxShape.circle, color: deep))
                          ])))),
                  action(
                      Stack(children: [
                        icon('watch'),
                        Positioned(
                            top: 0,
                            right: 1,
                            child: Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: paired ? deep : muted,
                                    border: Border.all(color: paper))))
                      ]),
                      watch,
                      l.accountSync),
                  action(icon('account'), account, l.accountTitle)
                ]
              : [
                  action(icon('back'), () => Navigator.maybePop(c),
                      MaterialLocalizations.of(c).backButtonTooltip),
                  Expanded(
                      child: Text(heading.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: type(11, 15,
                              weight: 700, color: muted, tracking: 1))),
                  if (more != null)
                    action(icon('more'), more,
                        MaterialLocalizations.of(c).moreButtonTooltip)
                  else
                    const SizedBox(width: 44)
                ]));
}

/// The header and action stay outside the scrolling content, including when
/// the keyboard is visible. Minimum heights leave room for enlarged text.
class Screen extends StatelessWidget {
  const Screen(
      {super.key,
      this.heading,
      this.more,
      this.watch,
      this.account,
      this.paired = false,
      this.scrollable = false,
      this.headline,
      this.kicker,
      this.footer,
      required this.children});
  final String? heading, headline, kicker;
  final VoidCallback? more, watch, account;
  final bool paired, scrollable;
  final List<Widget> children;
  final Widget? footer;
  @override
  Widget build(BuildContext context) => Theme(
      data: precisionTheme(Brightness.light),
      child: Scaffold(
          backgroundColor: paper,
          body: SafeArea(
              bottom: heading != null,
              child: Column(children: [
                _header(context, heading, more, watch, account, paired),
                Expanded(
                    child: ListView(
                        physics: scrollable
                            ? const AlwaysScrollableScrollPhysics()
                            : null,
                        padding: const EdgeInsets.only(bottom: 24),
                        children: [
                      if (headline != null)
                        Padding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 17),
                            child: stack([
                              if (kicker != null) label(kicker!),
                              title(headline!)
                            ])),
                      ...children
                    ])),
                if (footer != null)
                  Container(
                      decoration: const BoxDecoration(border: _edge),
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                      child: footer)
              ]))));
}

Widget button(String text, VoidCallback? onTap,
    {bool outline = false,
    bool bright = false,
    bool retry = false,
    bool disabled = false,
    String? symbol,
    Key? key}) {
  final bg = outline
      ? paper
      : bright
          ? accent
          : retry
              ? deep
              : ink;
  return Opacity(
      opacity: disabled ? 0.5 : 1,
      child: Material(
          color: bg,
          child: tap(
              Container(
                  constraints: BoxConstraints(minHeight: outline ? 46 : 48),
                  padding: EdgeInsets.symmetric(
                      horizontal: outline ? 12 : 16, vertical: 8),
                  decoration: outline
                      ? BoxDecoration(border: Border.all(color: _outline))
                      : null,
                  child: Row(children: [
                    Expanded(
                        child: Text(text,
                            style: type(14, 18,
                                weight: outline ? 600 : 700,
                                color: outline || bright ? ink : _white))),
                    if (!retry)
                      icon(
                          symbol ??
                              (outline
                                  ? 'chevron'
                                  : bright
                                      ? 'next'
                                      : 'arrow'),
                          color: outline ? ink : null)
                  ])),
              onTap,
              key: key)));
}

Widget row(String name, String description, VoidCallback? action,
    {String symbol = 'cone', bool last = false}) {
  return tap(
      Container(
          decoration: BoxDecoration(border: last ? null : _end),
          constraints: const BoxConstraints(minHeight: 67.2),
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            icon(symbol, size: 22),
            const SizedBox(width: 11),
            Expanded(
                child: stack([
              Text(name, style: type(15, 20, weight: 700)),
              gap(4),
              small(description)
            ])),
            icon('chevron', size: 22)
          ])),
      action);
}

Widget notice(String name, String desc,
        {String? action, VoidCallback? onTap}) =>
    Container(
        color: _white,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        constraints: BoxConstraints(minHeight: action == null ? 100 : 148),
        child: stack([
          Text(name, style: type(15, 20, weight: 700)),
          gap(8),
          ConstrainedBox(
              constraints: BoxConstraints(minHeight: action == null ? 0 : 30),
              child: Text(desc, style: type(12, 15, color: muted))),
          if (action != null) ...[gap(18), button(action, onTap, retry: true)]
        ]));
Widget dark(List<Widget> children, {double min = 0}) => Container(
    color: ink,
    constraints: BoxConstraints(minHeight: min),
    padding: const EdgeInsets.all(20),
    child: stack(children));

Widget input(String name, Widget child, {String? error, bool compact = false}) {
  return stack([
    Text(name, style: type(12, 17.4, weight: 700)),
    gap(6.6),
    Container(
        constraints: const BoxConstraints(minHeight: 46),
        decoration: BoxDecoration(border: Border.all(color: _outline)),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: child),
    if (error != null) ...[
      gap(compact ? 1 : 6),
      Text(error,
          style: type(compact ? 11 : 12, compact ? 14 : 17,
              color: const Color(0xffdc1919)))
    ],
    if (error == null || !compact) gap(16.2)
  ]);
}

Widget textInput(String name, TextEditingController controller,
        ValueChanged<String> change,
        {String? error, String? example, bool number = false, Key? key}) =>
    input(
        name,
        TextFormField(
            key: key,
            controller: controller,
            style: type(14, 20),
            keyboardType: number ? TextInputType.number : TextInputType.text,
            inputFormatters: [
              if (number) FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(number ? 6 : 40)
            ],
            onChanged: change,
            decoration: InputDecoration(
                isCollapsed: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                hintText: example,
                hintStyle: type(14, 20, color: muted),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none)),
        error: error,
        compact: !number);
Widget select(String name, String value, VoidCallback? action,
        {Widget? trailing, Key? key}) =>
    input(
        name,
        tap(
            ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(children: [
                  Expanded(child: Text(value, style: type(14, 19))),
                  const SizedBox(width: 6),
                  trailing ?? icon('down', size: 11, color: muted)
                ])),
            action,
            key: key));

String role(AppLocalizations l, Object? r) => switch (r) {
      'warmup' => l.trainingWarmup,
      'cooldown' => l.trainingCooldown,
      'recovery' => l.trnRecovery,
      'repeat' => l.trainIntervals,
      _ => l.trnEffort
    };
typedef Blocks = List<TrainingJson>;
String duration(Blocks blocks) {
  final ms = knownTrainingDuration(blocks);
  return ms == null ? '—' : formatTrainingClock(ms);
}

Widget strip(Blocks blocks) {
  final segments = <(int, Color)>[];
  void visit(List items) {
    for (final b in items) {
      if (b['role'] == 'repeat') {
        for (var r = 0; r < b['repetitions']; r++) {
          visit(b['blocks'] as List);
        }
      } else if (b['durationMs'] is int) {
        segments.add((
          b['durationMs'] as int,
          switch (b['role']) {
            'work' => accent,
            'recovery' => const Color(0xff3d5955),
            _ => _gray
          }
        ));
      }
    }
  }

  if (knownTrainingDuration(blocks) != null) visit(blocks);
  return Container(
      height: 27.3,
      color: segments.isEmpty ? darkLine : ink,
      child: CustomPaint(painter: _Strip(segments)));
}

class _Strip extends CustomPainter {
  _Strip(this.segments);
  final List<(int, Color)> segments;
  @override
  void paint(Canvas canvas, Size size) {
    if (segments.isEmpty) return;
    final total = segments.fold<int>(0, (n, s) => n + s.$1);
    if (total == 0) return;
    final gap = segments.length * 4 > size.width ? 0.0 : 2.0;
    final scale = (size.width - gap * (segments.length - 1)) / total;
    final paint = Paint();
    var x = 0.0;
    for (final (duration, color) in segments) {
      final width = duration * scale;
      canvas.drawRect(
          Rect.fromLTWH(x, 0, width, size.height), paint..color = color);
      x += width + gap;
    }
  }

  @override
  bool shouldRepaint(_Strip old) => old.segments != segments;
}

Widget _clock(String clock, {bool unit = false}) => _fit(Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(clock, style: mono(49, color: _white)),
          if (unit)
            Text('min',
                style:
                    type(14, 14, color: _white, family: 'FORREFOverviewMono'))
        ]));
typedef Plan = ({
  String name,
  String? day,
  Blocks blocks,
  VoidCallback open,
  bool stored
});
typedef Action = ({String title, VoidCallback go});

enum Load { ready, waiting, failed }

enum Watch { offline, active, unconfirmed, finished }

class Training extends StatelessWidget {
  const Training(
      {super.key,
      required this.plans,
      this.next,
      this.drafts = const [],
      this.state = Load.ready,
      this.watchState,
      this.lastTime,
      required this.create,
      required this.library,
      required this.history,
      required this.catalog,
      required this.retry,
      required this.watch,
      required this.account,
      this.paired = false});
  final List<Plan> plans;
  final List<Action> drafts;
  final Plan? next;
  final Load state;
  final Watch? watchState;
  final String? lastTime;
  final bool paired;
  final VoidCallback create, library, history, catalog, retry, watch, account;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final plan = next;
    final message = switch (state) {
      Load.waiting => (l.trnReading, l.trnNotYet),
      Load.failed => (l.trnUnavailable, l.trnScheduleError),
      _ => switch (watchState) {
          Watch.active when lastTime != null => (
              l.trnActive,
              l.trnLast(lastTime!)
            ),
          Watch.unconfirmed => (l.trnUnconfirmed, l.trnDisconnected),
          Watch.finished => (l.trnFinished, l.trnAfter),
          _ =>
            plans.isEmpty ? (l.trnFirst, l.trnStart) : (l.trnNone, l.trnRemain)
        }
    };
    final scheduled = plan != null &&
        state == Load.ready &&
        (watchState == null || watchState == Watch.offline);
    return Screen(watch: watch, account: account, paired: paired, children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: stack([
            Row(children: [
              Expanded(child: title(l.trnTitle)),
              tap(
                  SizedBox(
                      width: 44, height: 44, child: Center(child: icon('add'))),
                  create,
                  hint: l.trnNew)
            ]),
            gap(5),
            small(watchState == Watch.offline ? l.trnOffline : l.trnTag)
          ])),
      if (!scheduled)
        dark([
          Text(message.$1, style: type(18, 23, weight: 700, color: _white)),
          gap(14),
          Text(message.$2, style: type(14, 18, color: _white))
        ], min: 125)
      else
        dark([
          label(l.trnNext, pale),
          gap(12),
          small(plan.day!, pale),
          gap(12),
          title(plan.name, onDark: true),
          gap(12),
          _clock(duration(plan.blocks), unit: true),
          gap(12),
          strip(plan.blocks),
          gap(12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (final name in [
              if (plan.blocks.any((b) => b['role'] == 'warmup'))
                l.trainingWarmup,
              if (plan.blocks
                  .any((b) => b['role'] == 'repeat' || b['role'] == 'work'))
                '${l.trainIntervals} / ${l.trnEffort.toLowerCase()}',
              if (plan.blocks.any((b) => b['role'] == 'cooldown'))
                l.trainingCooldown
            ])
              Flexible(child: Text(name, style: type(10, 14.5, color: pale)))
          ]),
          gap(12),
          button(l.trnView, plan.open, bright: true)
        ]),
      tap(
          Container(
              constraints: const BoxConstraints(minHeight: 68),
              decoration: const BoxDecoration(border: _end),
              padding: const EdgeInsets.symmetric(horizontal: 25),
              child: Row(children: [
                icon('add'),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(l.trnNew, style: type(14, 19, weight: 700))),
                icon('open')
              ])),
          create),
      if (state != Load.ready)
        Container(
            constraints: const BoxConstraints(minHeight: 327),
            padding: const EdgeInsets.fromLTRB(20, 7, 20, 16),
            alignment: Alignment.topCenter,
            child: state == Load.waiting
                ? notice(l.trnListLoading, l.trnListPending)
                : notice(l.trnPlanError, l.trnRetained,
                    action: l.trnRetry, onTap: retry))
      else
        pad(stack([
          tap(
              Container(
                  constraints: const BoxConstraints(minHeight: 43),
                  alignment: Alignment.centerLeft,
                  decoration:
                      BoxDecoration(border: plans.isEmpty ? null : _end),
                  child: label(l.trnPlans)),
              catalog),
          if (plans.isEmpty) ...[
            gap(4),
            Text(l.trnEmpty, style: type(14, 20, color: muted)),
            gap(16)
          ],
          for (final p in plans)
            row(
                p.name,
                '${duration(p.blocks)} min · ${p.blocks.length} ${l.trnStages}${p.stored ? " · ${l.trnOnWatch}" : ""}',
                p.open,
                last: identical(p, plans.last)),
          for (final d in drafts) row(l.trainResume, d.title, d.go),
          gap(16)
        ])),
      Container(
          decoration: const BoxDecoration(border: _edge),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
          child: stack([
            const SizedBox(height: 1, child: ColoredBox(color: line)),
            row(l.trnLibrary, l.trnModels, library, symbol: 'library'),
            row(l.trnHistory, l.trnRecords, history,
                symbol: 'history', last: true)
          ]))
    ]);
  }
}

typedef Item = ({String name, String note, VoidCallback open});
typedef Month = ({String month, List<Item> items});
Widget templates(BuildContext c,
    {required VoidCallback more,
    required VoidCallback retry,
    required VoidCallback create,
    required List<Item> items,
    Load state = Load.ready,
    List<Widget> filters = const [],
    ValueChanged<int>? preview}) {
  final l = AppLocalizations.of(c);
  return Screen(
      heading: l.trnBook,
      headline: l.trnBook,
      kicker: l.trnTemplates,
      more: more,
      children: [
        ...filters,
        if (state != Load.ready || items.isEmpty)
          pad(stack([
            gap(8),
            switch (state) {
              Load.failed => notice(l.trnBadTemplates, l.trnLibraryError,
                  action: l.trnRetry, onTap: retry),
              Load.waiting => notice(l.trnLoadingTemplates, l.trnChecking),
              _ => notice(l.trnNoTemplate, l.trnCustom,
                  action: l.trnNew, onTap: create)
            }
          ]))
        else
          pad(stack([
            gap(16),
            Text(l.trnAdapt, style: type(14, 19)),
            gap(12),
            small(l.trnExamples),
            gap(14),
            for (final (i, item) in items.indexed)
              Container(
                  constraints: const BoxConstraints(minHeight: 81),
                  decoration: const BoxDecoration(border: _edge),
                  child: Row(children: [
                    Expanded(
                        child: tap(
                            stack([
                              Text(item.name, style: type(14, 19, weight: 700)),
                              gap(2),
                              small(item.note)
                            ]),
                            preview == null ? item.open : () => preview(i))),
                    tap(
                        Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(children: [
                              Text(l.trnUse,
                                  style:
                                      type(14, 20, weight: 700, color: deep)),
                              const SizedBox(width: 6),
                              icon('add', size: 20)
                            ])),
                        item.open)
                  ]))
          ]))
      ]);
}

Widget history(BuildContext c,
    {required VoidCallback more,
    required VoidCallback retry,
    required VoidCallback compare,
    required List<Month> groups,
    Load state = Load.ready,
    bool importing = false}) {
  final l = AppLocalizations.of(c);
  return Screen(
      heading: l.trnHistory,
      kicker: l.trnRecords,
      headline: l.trnHistory,
      more: more,
      children: [
        pad(stack([
          if (groups.isEmpty) ...[
            gap(8),
            switch (state) {
              Load.waiting => notice(l.trnLoadingHistory, l.trnNotYet),
              Load.failed => notice(l.trnHistoryError, l.trnBadSessions,
                  action: l.trnRetry, onTap: retry),
              _ => notice(l.trnNoSessions, l.trnImport)
            }
          ] else ...[
            for (final group in groups) ...[
              gap(16),
              label(group.month),
              gap(12),
              const SizedBox(height: 1, child: ColoredBox(color: line)),
              for (final r in group.items)
                row(r.name, r.note, r.open,
                    last: identical(group.items.last, r))
            ],
            gap(12),
            button(l.trnCompare, compare, outline: true)
          ],
          if (importing) ...[gap(16), notice(l.trnImporting, l.trnKept)]
        ]))
      ]);
}

enum Transfer {
  local,
  sending,
  offline,
  failed,
  pending,
  stored,
  changed,
  archived
}

Widget plan(BuildContext c,
    {required Plan data,
    required Transfer status,
    required VoidCallback more,
    required VoidCallback send,
    required VoidCallback history,
    List<Widget> review = const [],
    bool enabled = true}) {
  final l = AppLocalizations.of(c);
  final (state, action) = switch (status) {
    Transfer.local => (l.trnLocal, l.trnSend),
    Transfer.sending => (l.trnSending, l.trnBusy),
    Transfer.offline => (l.trnNoWatch, l.trnConnect),
    Transfer.failed => (l.trnFailed, l.trnResend),
    Transfer.pending => (l.trnPending, l.trnSync),
    Transfer.stored => (l.trnStored, l.trnAgain),
    Transfer.changed => (l.trnChanged, l.trnUpdate),
    Transfer.archived => (l.trainArchived, '')
  };
  final archive = status == Transfer.archived;
  final busy = status == Transfer.sending;
  return Screen(
      heading: l.trnDetails,
      headline: l.trnPlan,
      more: more,
      footer: archive
          ? null
          : button(action, !enabled || busy ? null : send,
              disabled: !enabled && !busy),
      children: [
        dark([
          label(data.day ?? l.trnUnscheduled, pale),
          gap(12),
          title(data.name, onDark: true),
          gap(12),
          _clock(duration(data.blocks)),
          gap(12),
          strip(data.blocks),
          gap(12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Flexible(flex: 2, child: small(l.trnPlanned, pale)),
            const SizedBox(width: 8),
            Flexible(
                flex: 3,
                child: Text(state,
                    textAlign: TextAlign.end,
                    style: type(11, 15,
                        weight: 600, color: const Color(0xffc7d4d0))))
          ])
        ]),
        pad(stack([
          ...review,
          gap(16),
          label(l.trnStages),
          gap(12),
          for (final b in data.blocks)
            Container(
                constraints: const BoxConstraints(minHeight: 59),
                decoration: const BoxDecoration(border: _edge),
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(children: [
                  Expanded(
                      child: stack([
                    Text(b['name'] as String, style: type(14, 20, weight: 700)),
                    if (b['blocks'] case final List children)
                      small(
                          "${b['repetitions']} × ${children.map((stage) => "${role(l, stage['role'])} ${duration([
                                    stage as TrainingJson
                                  ])}").join(' / ')}"),
                    if ((b['instruction'] as String?)?.isNotEmpty == true)
                      small(b['instruction'] as String)
                  ])),
                  const SizedBox(width: 6),
                  Text(duration([b]), style: mono(14))
                ])),
          if (!archive) ...[
            gap(12),
            button(l.trnEdit, data.open, outline: true)
          ],
          gap(12),
          row(l.trnExecutions, l.trnSeparate, history,
              symbol: 'history', last: true)
        ]))
      ]);
}

Widget builder(BuildContext c,
    {required TextEditingController name,
    required String date,
    required Blocks blocks,
    required VoidCallback pickDate,
    required VoidCallback add,
    required VoidCallback more,
    required VoidCallback save,
    required ValueChanged<int> edit,
    required ValueChanged<int> options,
    required void Function(int, int) move,
    required ValueChanged<String> change,
    bool saving = false,
    bool missing = false,
    String? failure}) {
  final l = AppLocalizations.of(c);
  final invalid = blocks.isEmpty || name.text.trim().isEmpty;
  final submit = saving
      ? l.trnSaving
      : invalid
          ? l.trnCheck
          : failure != null
              ? l.trnSaveAgain
              : l.trnSave;
  return Screen(
      heading: l.trnBuilder,
      headline: l.trnBuilder,
      more: more,
      footer:
          button(submit, saving ? null : save, disabled: invalid && !saving),
      children: [
        dark([
          label(l.trnPlanned, pale),
          gap(12),
          _clock(duration(blocks)),
          gap(12),
          strip(blocks),
          gap(12),
          small(
              '${blocks.length} ${failure == null ? l.trnMain : l.trnDraftError}',
              pale)
        ]),
        pad(stack([
          gap(16),
          textInput(l.trnName, name, change,
              example: missing ? null : l.trnExample,
              error: missing ? l.trnMissing : null,
              key: const Key('train-name')),
          select(l.trnDate, date, pickDate,
              trailing: icon('history', size: 14)),
          gap(2),
          Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [label(l.trnStructure), small(l.trnTap)]),
          if (blocks.isEmpty) ...[gap(16), small(l.trnAddFirst), gap(20)],
          for (final (i, b) in blocks.indexed) ...[
            Container(
                decoration:
                    BoxDecoration(border: i == blocks.length - 1 ? null : _end),
                child: Row(children: [
                  Expanded(
                      child: tap(
                          Container(
                              padding: const EdgeInsets.only(left: 12),
                              decoration: const BoxDecoration(
                                  border: Border(
                                      left:
                                          BorderSide(width: 4, color: _gray))),
                              constraints: const BoxConstraints(minHeight: 42),
                              child: Row(children: [
                                Expanded(
                                    child: stack([
                                  Text(b['name'] as String,
                                      style: type(14, 20, weight: 700)),
                                  small(b['role'] == 'repeat'
                                      ? "${b['repetitions']} ${l.trnRepeats}"
                                      : '${l.trnStage} ${i + 1}')
                                ])),
                                const SizedBox(width: 4),
                                Text(duration([b]), style: mono(19))
                              ])),
                          () => edit(i),
                          hold: () => options(i))),
                  Column(children: [
                    for (final direction in [-1, 1])
                      tap(
                          SizedBox(
                              width: 44,
                              height: 34,
                              child: Center(
                                  child: icon(direction < 0 ? 'up' : 'down',
                                      size: 20))),
                          i + direction >= 0 && i + direction < blocks.length
                              ? () => move(i, i + direction)
                              : null,
                          hint: direction < 0 ? l.trainMoveUp : l.trainMoveDown)
                  ])
                ])),
            if (b['blocks'] case final List children)
              tap(
                  Container(
                      margin: const EdgeInsets.fromLTRB(6, 12, 0, 12),
                      padding: const EdgeInsets.only(left: 12),
                      decoration: const BoxDecoration(
                          border:
                              Border(left: BorderSide(width: 2, color: deep))),
                      child: stack([
                        for (final s in children)
                          Container(
                              constraints: const BoxConstraints(minHeight: 34),
                              child: Row(children: [
                                Expanded(
                                    child: Text(s['name'] as String,
                                        style: type(14, 19))),
                                Text(duration([s as TrainingJson]),
                                    style: mono(14))
                              ]))
                      ])),
                  () => edit(i))
          ],
          gap(12),
          button(l.trnAdd, blocks.length >= 12 ? null : add,
              outline: true, symbol: 'add', disabled: blocks.length >= 12),
          if (failure != null) ...[gap(8), small(failure)]
        ]))
      ]);
}

Widget editor(BuildContext c,
    {required String kind,
    required bool editing,
    required VoidCallback more,
    required VoidCallback pick,
    required VoidCallback apply,
    required List<TextEditingController> fields,
    required ValueChanged<String> change}) {
  final l = AppLocalizations.of(c);
  final repeats = kind == 'repeat';
  final labels = repeats
      ? [l.trnRepeat, l.trnWorkSeconds, l.trnRestSeconds]
      : [l.trnSeconds];
  String? error(int i) {
    final n = int.tryParse(fields[i].text) ?? 0;
    if (repeats && i == 0) {
      return n <= 0
          ? l.trnRepeatPositive
          : n < 2 || n > 30
              ? l.trnRepeatRange
              : null;
    }
    if (n > 10800) return l.trnRange;
    if (n > 0) return null;
    return repeats ? (i == 1 ? l.trnWorkError : l.trnRestError) : l.trnPositive;
  }

  final problem =
      labels.indexed.map((pair) => error(pair.$1)).nonNulls.firstOrNull;
  final invalid = problem != null;
  return Screen(
      heading: l.trnEditor,
      headline: !editing
          ? l.trnAdd
          : repeats
              ? l.trnEditRepeat
              : l.trnEditStage,
      more: more,
      footer: button(invalid ? l.trnCheck : l.trnApply, invalid ? null : apply,
          disabled: invalid),
      children: [
        pad(stack([
          gap(16),
          select(l.trnType, role(l, kind), pick, key: const Key('train-role')),
          for (final (i, name) in labels.indexed)
            textInput(name, fields[i], change,
                number: true, error: repeats ? null : error(i)),
          if (repeats) ...[gap(8), small(problem ?? l.trnAlternating)]
        ]))
      ]);
}

typedef Reading = ({String? distance, String? heart});
typedef Selection = ({String caption, Reading values});
Widget _number(String? value, String unit,
    {bool light = true, double size = 28}) {
  final color = light ? _white : ink;
  return _fit(Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        ConstrainedBox(
            constraints: BoxConstraints(minWidth: size * 2.15),
            child: Text(value ?? '—', style: mono(size, color: color))),
        Text(unit,
            style: type(14, 14,
                weight: 500, family: 'FORREFOverviewMono', color: color))
      ]));
}

Widget _pair(String a, String b, Widget left, Widget right,
    {bool light = true}) {
  Widget box(String name, Widget child) => Expanded(
          child: stack([
        child,
        gap(5),
        Text(name, style: type(11, 16, color: light ? pale : muted))
      ]));
  return IntrinsicHeight(
      child: Row(children: [
    box(a, left),
    const SizedBox(width: 10),
    VerticalDivider(color: light ? darkLine : line, width: 21, thickness: 1),
    box(b, right)
  ]));
}

Widget session(BuildContext c,
    {required VoidCallback more,
    required VoidCallback sync,
    required VoidCallback details,
    required VoidCallback compare,
    VoidCallback? original,
    String? name,
    String? date,
    String? clock,
    Reading values = (distance: null, heart: null),
    String unit = 'km',
    bool interrupted = false,
    Widget? chart,
    bool partial = false,
    Load state = Load.ready}) {
  final l = AppLocalizations.of(c);
  final hr = values.heart != null || chart != null;
  final gps = values.distance != null;
  return Screen(
      heading: l.trnRecorded,
      kicker: l.trnExecution,
      headline: interrupted ? l.trnInterrupted : l.trnSession,
      more: more,
      children: [
        if (state == Load.waiting)
          pad(stack([gap(24), notice(l.trnLoadingHistory, l.trnNotYet)]))
        else if (name == null)
          pad(stack([
            gap(24),
            notice(l.trnInvalid, l.trnInvalidReason,
                action: l.trnSync, onTap: sync)
          ]))
        else ...[
          dark([
            label(date ?? '—', pale),
            gap(12),
            title(name, onDark: true),
            gap(12),
            _clock(clock ?? '—'),
            gap(12),
            _pair(l.trnDistance, l.trnPulse, _number(values.distance, unit),
                _number(values.heart, 'bpm'))
          ]),
          pad(stack([
            gap(16),
            label(l.trnPhysical),
            gap(12),
            ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 150),
                child: Align(
                    alignment: Alignment.topCenter,
                    child: chart ??
                        notice(
                            l.trnNoProfile,
                            interrupted
                                ? l.trnInsufficient
                                : gps || hr
                                    ? l.trnNoPulse
                                    : l.trnNoData))),
            small(chart == null
                ? l.trnNoEstimate
                : partial
                    ? l.trainPartial
                    : l.trnChart),
            gap(12),
            const SizedBox(height: 1, child: ColoredBox(color: line)),
            row(l.trnOriginal, original == null ? l.trnLost : l.trnSee,
                original),
            row(
                l.trnSources,
                interrupted
                    ? l.trnPartial
                    : gps
                        ? (hr ? l.trnFromWatch : l.trnNoHr)
                        : hr
                            ? l.trnNoGps
                            : l.trnNeither,
                details,
                symbol: 'info',
                last: true),
            gap(12),
            button(l.trnCompareWith, compare, outline: true)
          ]))
        ]
      ]);
}

enum PairState {
  ready,
  waiting,
  failed,
  select,
  insufficient,
  same,
  incompatible
}

Widget comparison(BuildContext c,
    {required VoidCallback more,
    required VoidCallback pickA,
    required VoidCallback pickB,
    required PairState state,
    Selection? a,
    Selection? b,
    String? difference,
    String unit = 'km',
    bool comparableHeart = false}) {
  final l = AppLocalizations.of(c);
  final first = '${l.trnSessionLabel} A', second = '${l.trnSessionLabel} B';
  return Screen(
      heading: l.trnComparison,
      headline: l.trnCompare,
      more: more,
      children: [
        pad(stack([
          gap(16),
          select(first, a?.caption ?? '${l.trnSelect} A', pickA,
              key: const Key('train-a')),
          select(
              second,
              b?.caption ??
                  (state == PairState.insufficient
                      ? l.trnNoOther
                      : '${l.trnSelect} B'),
              pickB,
              key: const Key('train-b')),
          gap(16)
        ])),
        if (state != PairState.ready)
          pad(stack([
            gap(21),
            switch (state) {
              PairState.waiting => notice(l.trnLoadingPair, l.trnWait),
              PairState.failed => notice(l.trnUnavailable, l.trnBadPair),
              PairState.same => notice(l.trnDistinct, l.trnSame),
              PairState.insufficient => notice(l.trnNotEnough, l.trnTwo),
              PairState.incompatible => notice(l.trnIncompatible, l.trnMethod),
              _ => notice(l.trnChoose, l.trnBoth)
            }
          ]))
        else ...[
          dark([
            label(l.trnMeasured, pale),
            gap(12),
            _pair(first, second, _number(a?.values.distance, unit),
                _number(b?.values.distance, unit)),
            gap(12),
            _number(difference, unit, size: 32),
            gap(12),
            small(difference == null ? l.trnNoDelta : l.trnDelta, pale)
          ]),
          pad(stack([
            gap(16),
            label(l.trnPulse),
            gap(12),
            _pair(first, second, _number(a?.values.heart, 'bpm', light: false),
                _number(b?.values.heart, 'bpm', light: false),
                light: false),
            gap(20),
            small(comparableHeart ? l.trnContext : l.trnNoHearts)
          ]))
        ]
      ]);
}

typedef Pulse = ({int elapsedMs, int bpm});
Widget pulseChart(List<Pulse> series, int wall, Set<int> pauses) {
  final max = series.fold<int>(0, (n, p) => p.bpm > n ? p.bpm : n) + 10;
  Widget tick(int value) => Text('$value', style: type(10, 14, color: muted));
  return Padding(
      padding: const EdgeInsets.only(top: 17, right: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Column(children: [
          tick(max),
          gap(29),
          tick((max / 2).round()),
          gap(29),
          tick(0)
        ]),
        const SizedBox(width: 16),
        Expanded(
            child: stack([
          gap(7),
          SizedBox(
              height: 86,
              child: CustomPaint(painter: _Chart(series, wall, pauses, max))),
          gap(7),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            tick(0),
            tick((wall / 120000).round()),
            tick((wall / 60000).round())
          ])
        ]))
      ]));
}

class _Chart extends CustomPainter {
  _Chart(this.series, this.wall, this.pauses, this.max);
  final List<Pulse> series;
  final int wall, max;
  final Set<int> pauses;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (int y = 0; y < 3; y++) {
      for (double x = 0; x < size.width - 3; x += 7) {
        canvas.drawLine(Offset(x, y * size.height / 2),
            Offset(x + 3, y * size.height / 2), pen);
      }
    }
    pen
      ..color = deep
      ..strokeWidth = 2.5;
    Offset? last;
    int previous = 0;
    for (final p in series) {
      final current = Offset(
          size.width * p.elapsedMs / wall, size.height * (max - p.bpm) / max);
      if (last != null &&
          p.elapsedMs - previous <= 5000 &&
          !pauses.any((t) => t >= previous && t <= p.elapsedMs)) {
        canvas.drawLine(last, current, pen);
      }
      canvas.drawCircle(current, series.length < 80 ? 3 : 1.5, pen);
      last = current;
      previous = p.elapsedMs;
    }
  }

  @override
  bool shouldRepaint(_Chart old) =>
      old.series != series || old.wall != wall || old.pauses != pauses;
}
