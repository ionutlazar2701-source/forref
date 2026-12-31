import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../../infrastructure/match_preparation/match_preparation.dart';
import '../../l10n/app_localizations.dart';
import '../../precision.dart';
import '../training/training_views.dart' as v;
import 'match_icons.dart';

const warning = Color(0xffa74306),
    green = Color(0xff00834d),
    white = Colors.white;
const end = Border(bottom: BorderSide(color: line)),
    outline = Color(0xff9caea9);
const dash = '—';
TextStyle condensed(double size, {Color color = ink}) =>
    v.type(size, size * 1.04,
        family: 'HomeCondensed',
        weight: 800,
        tracking: -size * .035,
        color: color);
Widget fit(Widget child, {Alignment align = Alignment.centerLeft}) => Align(
    alignment: align, child: FittedBox(fit: BoxFit.scaleDown, child: child));
Widget rule([Color color = line]) => Container(height: 1, color: color);
Widget body(String text, [Color color = ink]) =>
    Text(text, style: v.type(14, 21, color: color));
Widget heading(String text) => Text(text, style: v.type(12, 17.4, weight: 700));
Widget action(String name, VoidCallback? go,
        {bool secondary = false,
        bool inProgress = false,
        Glyph? icon,
        Key? key}) =>
    Opacity(
        opacity: go == null && !inProgress ? .55 : 1,
        child: Material(
            color: secondary ? paper : ink,
            child: v.tap(
                Container(
                    constraints: BoxConstraints(minHeight: secondary ? 46 : 48),
                    padding: EdgeInsets.symmetric(
                        horizontal: secondary ? 12 : 16, vertical: 8),
                    decoration: secondary
                        ? BoxDecoration(border: Border.all(color: outline))
                        : null,
                    child: Row(children: [
                      Expanded(
                          child: Text(name,
                              style: v.type(14, 18,
                                  weight: secondary ? 600 : 700,
                                  color: secondary ? ink : white))),
                      const SizedBox(width: 4),
                      symbol(icon ?? (secondary ? Glyph.chevron : Glyph.arrow),
                          color: secondary ? ink : accent)
                    ])),
                go,
                key: key)));
Widget tabs(List<String> labels, int index, ValueChanged<int> select,
        {bool inner = false}) =>
    Container(
        decoration: const BoxDecoration(border: end),
        child: Row(children: [
          for (final (i, t) in labels.indexed)
            Expanded(
                child: Semantics(
                    selected: index == i,
                    child: v.tap(
                        Container(
                            constraints: const BoxConstraints(minHeight: 44),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 3, vertical: 5),
                            decoration: BoxDecoration(
                                border: Border(
                                    bottom: BorderSide(
                                        width: 3,
                                        color: index == i
                                            ? deep
                                            : Colors.transparent))),
                            child: Text(t,
                                textAlign: TextAlign.center,
                                style: v.type(12, 16,
                                    weight: 700,
                                    color: index == i
                                        ? inner && i != 0
                                            ? deep
                                            : ink
                                        : muted))),
                        () => select(i))))
        ]));
Widget pair(Widget left, Widget right, {int flex = 1, int rightFlex = 1}) =>
    Row(children: [
      Expanded(flex: flex, child: left),
      const SizedBox(width: 6),
      Flexible(
          flex: rightFlex,
          child: Align(alignment: Alignment.centerRight, child: right))
    ]);
Widget section(String text, {String? hint, bool border = true}) => Container(
    decoration: BoxDecoration(border: border ? end : null),
    padding: const EdgeInsets.only(top: 16, bottom: 12),
    child: hint == null
        ? v.label(text)
        : pair(
            v.label(text),
            Text(hint,
                textAlign: TextAlign.right,
                style: v.type(12, 17.4, color: muted)),
            flex: 6,
            rightFlex: 5));
Widget entry(String title, String subtitle, VoidCallback? go,
        {Glyph? icon,
        Widget? leading,
        bool last = false,
        Widget? trailing,
        Color color = ink,
        Key? key}) =>
    v.tap(
        Container(
            decoration: BoxDecoration(border: last ? null : end),
            constraints: const BoxConstraints(minHeight: 67.2),
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              if (icon != null || leading != null) ...[
                leading ?? symbol(icon!),
                SizedBox(width: leading == null ? 9 : 12)
              ],
              Expanded(
                  child: v.stack([
                Text(title, style: v.type(15, 21, weight: 700, color: color)),
                if (subtitle.isNotEmpty) ...[v.gap(3), v.small(subtitle)]
              ])),
              if (trailing != null)
                trailing
              else if (go != null)
                symbol(Glyph.chevron)
            ])),
        go,
        key: key);
Widget message(String title, String subtitle,
        {String? button, VoidCallback? go, bool error = false}) =>
    Container(
        color: white,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 13),
        child: v.stack([
          ConstrainedBox(
              constraints:
                  BoxConstraints(minHeight: button == null && !error ? 77 : 79),
              child: v.stack([
                Text(title,
                    style: v.type(16, 22,
                        weight: 700, color: error ? warning : ink)),
                v.gap(4),
                v.small(subtitle),
                v.gap(12)
              ])),
          if (button != null)
            Material(
                color: deep,
                child: v.tap(
                    Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(8),
                        child: Text(button,
                            style: v.type(14, 18, weight: 700, color: white))),
                    go))
        ]));
Widget status(String title, String text) => Row(children: [
      symbol(Glyph.check, color: green),
      const SizedBox(width: 9),
      Expanded(
          child: v.stack([
        Text(title, style: v.type(14, 20, weight: 700, color: green)),
        v.small(text)
      ]))
    ]);
Widget dark(List<Widget> children, {double bottom = 20}) => Container(
    color: ink,
    padding: EdgeInsets.fromLTRB(20, 20, 20, bottom),
    child: Material(type: MaterialType.transparency, child: v.stack(children)));
Widget caption(String left, [String? right]) => right == null
    ? v.label(left, pale)
    : pair(
        v.label(left, pale),
        Text(right,
            textAlign: TextAlign.end,
            style: v.type(11, 15, color: const Color(0xffc7d2ce), weight: 600)),
        flex: 6,
        rightFlex: 5);
String date(DateTime value, AppLocalizations l, {bool year = true}) =>
    DateFormat(year ? 'dd MMM yyyy' : 'dd MMM', l.localeName)
        .format(value)
        .replaceAll('.', '')
        .toUpperCase();
String count(int? n, String one, String many) =>
    n == null ? dash : '$n ${n == 1 ? one : many}';
String score((int, int)? s) => s == null ? dash : '${s.$1}:${s.$2}';
String compose(Iterable<String?> values, [String separator = ' · ']) => values
    .whereType<String>()
    .where((s) => s.trim().isNotEmpty)
    .join(separator);

class Side {
  const Side(this.name, [this.kit]);
  final String name;
  final TeamKit? kit;
  String get code => kit?.abbreviation?.trim().isNotEmpty == true
      ? kit!.abbreviation!.toUpperCase()
      : name.trim().isEmpty
          ? dash
          : name;
}

typedef Sides = (Side, Side);
Color? rgb(String? hex) {
  hex = hex?.trim().replaceFirst(RegExp(r'^#'), '');
  if (hex == null || hex.length != 6) return null;
  final value = int.tryParse(hex, radix: 16);
  return value == null ? null : Color(0xff000000 | value);
}

Widget kitBar(TeamKit? kit) => SizedBox(
    width: 7,
    child: v.stack([
      for (final hex in [kit?.primary, kit?.secondary])
        if (rgb(hex) != null)
          Container(
              height: 13,
              margin: const EdgeInsets.only(bottom: 1),
              decoration: BoxDecoration(
                  color: rgb(hex),
                  border:
                      Border.all(color: const Color(0x44ffffff), width: .6)))
    ]));
Widget versus(Sides teams,
    {String? result,
    Color color = white,
    VoidCallback? home,
    VoidCallback? away,
    bool preview = false}) {
  Widget side(Side t, bool end, VoidCallback? edit) {
    final align = end ? Alignment.centerRight : Alignment.centerLeft;
    final text = t.name.isEmpty ? dash : t.name;
    return v.tap(
        v.stack([
          Row(
              textDirection: end ? TextDirection.rtl : TextDirection.ltr,
              children: [
                if (t.kit?.primary != null || t.kit?.secondary != null) ...[
                  kitBar(t.kit),
                  const SizedBox(width: 7)
                ],
                Flexible(
                    child: Align(
                        alignment: align,
                        child: t.code.length <= 6
                            ? FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(t.code,
                                    style: condensed(30, color: color)))
                            : Text(t.code,
                                textAlign:
                                    end ? TextAlign.end : TextAlign.start,
                                style: condensed(22, color: color))))
              ]),
          v.gap(3),
          Text(text,
              textAlign: end ? TextAlign.end : TextAlign.start,
              style: v.type(12, 17.4,
                  color: color == ink ? muted : const Color(0xffc0ccc8)))
        ]),
        edit);
  }

  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Expanded(child: side(teams.$1, false, home)),
    SizedBox(
        width: result == null ? 34 : 88,
        child: Padding(
            padding: EdgeInsets.only(top: result == null ? 7 : 10),
            child: Center(
                child: result == null
                    ? Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: v.small('VS', pale))
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(result,
                            style: v.mono(preview ? 26 : 32, color: color)))))),
    Expanded(child: side(teams.$2, true, away))
  ]);
}

Widget banner(Sides teams, String when, String state, String role, String info,
        {String? result}) =>
    dark([
      caption(when, state),
      v.gap(21),
      versus(teams, result: result),
      v.gap(25),
      rule(darkLine),
      v.gap(13),
      ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: body(role, white)),
            const SizedBox(width: 8),
            Flexible(
                child: Align(
                    alignment: Alignment.centerRight,
                    child: result == null
                        ? SizedBox(width: 105, child: v.small(info, pale))
                        : Text(info,
                            textAlign: TextAlign.right,
                            style: v.type(11, 16, weight: 600, color: pale))))
          ]))
    ], bottom: 4);

InputDecoration decoration({String? hint, Widget? trailing}) => InputDecoration(
    isDense: true,
    filled: false,
    counterText: '',
    hintText: hint,
    hintStyle: v.type(14, 20),
    suffixIcon: trailing,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
    constraints: const BoxConstraints(minHeight: 46),
    enabledBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: outline)),
    border: const OutlineInputBorder(borderRadius: BorderRadius.zero));
Widget field(String label, Widget child) =>
    v.stack([heading(label), v.gap(6), child]);
Widget input(String label,
        {TextEditingController? controller,
        String? initial,
        String? hint,
        ValueChanged<String>? change,
        int? length,
        bool number = false,
        String? Function(String?)? validate,
        Key? key,
        FocusNode? focus}) =>
    field(
        label,
        TextFormField(
            key: key,
            controller: controller,
            focusNode: focus,
            initialValue: initial,
            style: v.type(14, 20),
            maxLength: length,
            keyboardType: number ? TextInputType.number : TextInputType.text,
            onChanged: change,
            validator: validate,
            decoration: decoration(hint: hint)));
Widget select<T>(String label, T value, Map<T, String> options,
        ValueChanged<T?> update) =>
    field(
        label,
        DropdownButtonFormField<T>(
            initialValue: value,
            isExpanded: true,
            style: v.type(14, 20),
            icon: v.icon('down', size: 14),
            decoration: decoration(),
            items: [
              for (final option in options.entries)
                DropdownMenuItem(value: option.key, child: Text(option.value))
            ],
            onChanged: update));
Widget sheetBody(BuildContext c, String title, List<Widget> children) =>
    Material(
        color: paper,
        child: Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: deep, width: 4))),
            child: v.stack([
              Row(children: [
                Expanded(child: Text(title, style: condensed(25))),
                v.tap(
                    SizedBox.square(
                        dimension: 44,
                        child: Center(child: symbol(Glyph.close))),
                    () => Navigator.pop(c),
                    hint: MaterialLocalizations.of(c).closeButtonTooltip)
              ]),
              v.gap(12),
              ...children
            ])));
Future<T?> sheet<T>(BuildContext context, String title,
        List<Widget> Function(BuildContext) children) =>
    showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        barrierColor: const Color(0x75101818),
        shape: const RoundedRectangleBorder(),
        builder: (ctx) => Theme(
            data: precisionTheme(Brightness.light),
            child: SafeArea(
                top: false,
                child: Padding(
                    padding: EdgeInsets.only(
                        bottom: MediaQuery.viewInsetsOf(ctx).bottom),
                    child: SingleChildScrollView(
                        child: Builder(
                            builder: (c) =>
                                sheetBody(c, title, children(c))))))));
Future<void> menu(BuildContext c, Map<String, VoidCallback> choices) =>
    sheet<void>(
        c,
        MaterialLocalizations.of(c).moreButtonTooltip,
        (ctx) => [
              for (final opt in choices.entries)
                entry(opt.key, '', () {
                  Navigator.pop(ctx);
                  opt.value();
                })
            ]);
Future<void> info(BuildContext c, String title, String description) =>
    sheet<void>(
        c,
        title,
        (ctx) => [
              v.gap(14),
              body(description),
              v.gap(8),
              action(MaterialLocalizations.of(c).closeButtonLabel,
                  () => Navigator.pop(ctx),
                  secondary: true)
            ]);

typedef RegisterRow = ({
  DateTime? day,
  Sides teams,
  String result,
  String info,
  String status,
  bool recorded,
  VoidCallback go
});

Widget register(AppLocalizations l,
    {required List<RegisterRow> matches,
    required int filter,
    required ValueChanged<int> selectTab,
    required VoidCallback? create,
    required VoidCallback search,
    required VoidCallback watch,
    required VoidCallback account,
    required Future<void> Function() reload,
    Widget? searchBox,
    bool paired = false,
    bool offline = false,
    bool loading = false,
    bool failed = false}) {
  final empty = matches.isEmpty;
  final (title, hint) = loading
      ? (l.mViewLoading, l.mViewLoadingInfo)
      : failed
          ? (l.mViewError, l.mViewErrorInfo)
          : searchBox != null || filter == 3
              ? (l.mViewNoResults, l.searchMatches)
              : switch (filter) {
                  1 => (l.mViewNoNext, l.mViewNoNextInfo),
                  2 => (l.mViewNoFinal, l.mViewNoFinalInfo),
                  _ => (l.mViewNone, l.mViewNoneInfo)
                };
  return RefreshIndicator(
      onRefresh: reload,
      child: v.Screen(
          paired: paired,
          watch: watch,
          account: account,
          scrollable: true,
          children: [
            v.gap(16),
            v.pad(Row(children: [
              Expanded(child: v.title(l.matchesTitle)),
              v.tap(
                  SizedBox.square(
                      dimension: 44,
                      child: Center(child: symbol(Glyph.add, color: deep))),
                  create,
                  hint: l.newMatch)
            ])),
            v.gap(5),
            v.pad(v.small(offline ? l.mViewOffline : l.mViewSubtitle)),
            v.gap(16),
            tabs([
              l.mViewAll,
              l.mViewScheduled,
              l.fmFinished,
              if (filter == 3) l.recordedMatches
            ], filter, selectTab),
            v.pad(v.tap(
                section(l.mViewRegister,
                    hint: loading || failed && empty
                        ? dash
                        : count(matches.length, l.mViewSingle,
                            l.matchesTitle.toLowerCase()),
                    border: !empty),
                search,
                hint: l.searchMatches,
                key: const ValueKey('match-search'))),
            if (searchBox != null) v.pad(searchBox),
            if (failed || empty) ...[
              v.gap(4),
              v.pad(message(title, hint,
                  error: failed,
                  button: loading || (!failed && filter == 2)
                      ? null
                      : failed
                          ? l.retryAction
                          : l.newMatch,
                  go: failed ? reload : create))
            ],
            for (final (i, row) in matches.indexed)
              v.pad(_fixture(row, i == matches.length - 1)),
            if (!empty) v.pad(action(l.newMatch, create, icon: Glyph.add))
          ]));
}

Widget _fixture(RegisterRow r, bool last) => Builder(builder: (c) {
      final day = r.day, l = AppLocalizations.of(c);
      Widget name(String text) => Text(text, style: condensed(20));
      return v.tap(
          Container(
              decoration: BoxDecoration(border: last ? null : end),
              constraints: const BoxConstraints(minHeight: 99.2),
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(children: [
                SizedBox(
                    width: 59,
                    child: v.stack([
                      Text(day == null ? dash : '${day.day}',
                          style: condensed(26)),
                      v.gap(3),
                      Text(
                          day == null
                              ? dash
                              : DateFormat.MMM(l.localeName)
                                  .format(day)
                                  .replaceAll('.', '')
                                  .toUpperCase(),
                          style: v.type(10, 14, color: muted))
                    ])),
                Container(
                    width: 3,
                    height: 48,
                    color: r.recorded ? const Color(0xff899892) : deep),
                const SizedBox(width: 13),
                Expanded(
                    child: v.stack([
                  Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 7,
                      children: [
                        name(r.teams.$1.code),
                        Text(r.result, style: v.mono(18)),
                        name(r.teams.$2.code)
                      ]),
                  v.gap(3),
                  if (r.info.isNotEmpty) v.small(r.info),
                  v.small(r.status)
                ])),
                symbol(Glyph.chevron)
              ])),
          r.go);
    });
