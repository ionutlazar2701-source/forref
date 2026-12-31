import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../precision.dart';
import '../training/training_views.dart' as v;

const scrim = Color(0x78101818);

Widget _asset(String name, [double size = 24]) =>
    Image.asset('assets/fmobile/account/$name.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true);

TextStyle get _heading =>
    v.type(26, 27, family: 'HomeCondensed', weight: 800, tracking: -.9);

Widget _hero(String label, String title, String hint) => v.dark([
      v.label(label, pale),
      v.gap(12),
      v.title(title, onDark: true),
      v.gap(13),
      v.small(hint, pale)
    ]);

Widget entry(Widget icon, String name, String hint, VoidCallback? open,
        {bool divider = true}) =>
    v.tap(
        Container(
            decoration: divider
                ? const BoxDecoration(
                    border: Border(top: BorderSide(color: line)))
                : null,
            constraints: const BoxConstraints(minHeight: 67.2),
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              SizedBox(
                  width: 22,
                  height: 24,
                  child: OverflowBox(maxWidth: 24, child: icon)),
              const SizedBox(width: 11),
              Expanded(
                  child: v.stack([
                Text(name, style: v.type(15, 21.8, weight: 700)),
                v.gap(3),
                v.small(hint),
              ])),
              if (open != null) v.icon('chevron', size: 22)
            ])),
        open);

Widget account(BuildContext context,
    {required String name,
    required String description,
    required String settings,
    required String version,
    bool needsName = false,
    bool unpaired = false,
    required VoidCallback more,
    required VoidCallback edit,
    required VoidCallback profile,
    required VoidCallback devices,
    required VoidCallback appearance,
    required VoidCallback privacy,
    required VoidCallback about}) {
  final l = AppLocalizations.of(context);
  return v.Screen(
      heading: l.accountTitle,
      headline: l.accountTitle,
      more: more,
      children: [
        v.tap(_hero(l.hubReferee, name, description), edit,
            hint: l.accountProfile),
        v.gap(16),
        v.pad(v.stack([
          entry(v.icon('account'), l.hubProfile,
              needsName ? l.hubFillName : l.hubName, profile),
          entry(v.icon('watch'), l.hubDevices,
              unpaired ? l.hubNone : l.hubDeviceHint, devices),
          entry(_asset('settings'), l.hubAppearance, settings, appearance),
          entry(_asset('lock'), l.accountPrivacy, l.hubData, privacy),
          entry(v.icon('info'), l.accountAbout, version, about),
        ]))
      ]);
}

Widget devices(BuildContext context,
    {required String name,
    required String detail,
    required String status,
    required String action,
    required String contents,
    required VoidCallback more,
    required VoidCallback? sync,
    required VoidCallback stored,
    required VoidCallback prefs,
    bool connected = false,
    String? label,
    Color? indicator}) {
  final l = AppLocalizations.of(context);
  return v.Screen(
      heading: l.hubDeviceTitle,
      headline: l.hubDeviceTitle,
      more: more,
      children: [
        v.dark([
          v.label(label ?? l.accountYourWatch, pale),
          v.gap(12),
          Row(children: [
            Expanded(
                child: v.stack([
              v.title(name, onDark: true),
              v.gap(3),
              v.small(detail, pale)
            ])),
            _asset('watch')
          ]),
          v.gap(13),
          const Divider(height: 1, thickness: 1, color: darkLine),
          v.gap(12),
          Row(children: [
            Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: indicator ??
                        (connected ? const Color(0xff197a50) : muted))),
            const SizedBox(width: 12),
            Expanded(
                child:
                    Text(status, style: v.type(14, 20.3, color: Colors.white)))
          ])
        ]),
        v.gap(16),
        v.pad(v.stack([
          Material(
              color: ink,
              child: v.tap(
                  Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      child: Row(children: [
                        Expanded(
                            child: Text(action,
                                style: v.type(14, 20.3,
                                    color: Colors.white, weight: 700))),
                        _asset('sync')
                      ])),
                  sync)),
          v.gap(12),
          entry(_asset('document'), l.hubTransfers, contents, stored,
              divider: false),
          const Divider(height: 1, thickness: 1, color: line),
          v.gap(11),
          entry(_asset('settings'), l.hubWatchPrefs, l.hubPrefsHint, prefs,
              divider: false)
        ]))
      ]);
}

/// The bottom sheet grows with text size, long translations and keyboard insets.
class Panel extends StatelessWidget {
  const Panel(
      {super.key, required this.title, required this.child, this.dismiss});
  final String title;
  final Widget child;
  final VoidCallback? dismiss;
  @override
  Widget build(BuildContext context) => Theme(
      data: precisionTheme(Brightness.light),
      child: Material(
          color: paper,
          child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                  padding: EdgeInsets.only(
                      bottom: MediaQuery.viewInsetsOf(context).bottom),
                  child: v.stack([
                    Container(height: 4, color: deep),
                    v.pad(v.stack([
                      v.gap(20),
                      Row(children: [
                        Expanded(child: Text(title, style: _heading)),
                        v.tap(
                            SizedBox(
                                width: 44,
                                height: 44,
                                child: Center(child: _asset('close'))),
                            dismiss ?? () => Navigator.maybePop(context),
                            hint: MaterialLocalizations.of(context)
                                .closeButtonLabel)
                      ]),
                      child,
                      v.gap(20)
                    ]))
                  ])))));
}

Widget information(BuildContext context, String title, String message,
        {double min = 62}) =>
    Panel(
        title: title,
        child: v.stack([
          v.gap(12),
          ConstrainedBox(
              constraints: BoxConstraints(minHeight: min),
              child: Text(message, style: v.type(14, 20.3))),
          v.gap(10),
          v.button(AppLocalizations.of(context).hubClose,
              () => Navigator.maybePop(context),
              outline: true)
        ]));

Widget storageNotice(BuildContext context, String title, String message) =>
    Panel(
        title: AppLocalizations.of(context).hubStored,
        child: v.stack([
          v.gap(12),
          Text(title, style: v.type(15, 21.8, weight: 700)),
          v.gap(6),
          v.small(message),
          v.gap(33)
        ]));

Widget profile(BuildContext context,
    {required Widget input,
    required String action,
    required VoidCallback? save,
    VoidCallback? close,
    String? error,
    bool disabled = false}) {
  final l = AppLocalizations.of(context);
  return Panel(
      title: l.hubProfile,
      dismiss: close,
      child: v.stack([
        v.gap(12),
        Text(l.hubName, style: v.type(12, 17.4, weight: 700)),
        v.gap(6),
        Container(
            constraints: const BoxConstraints(minHeight: 46.3),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
                border: Border.all(color: const Color(0xffa8b3ad))),
            child: input),
        if (error != null) ...[
          v.gap(5),
          Text(error, style: v.type(12, 17.4, color: const Color(0xffdc1919))),
          v.gap(5)
        ],
        v.gap(20),
        Opacity(opacity: disabled ? 0.45 : 1, child: v.button(action, save))
      ]));
}

Widget transfer(BuildContext context,
    {required String heading,
    required String headline,
    required String label,
    required String title,
    required String description,
    required String instruction,
    required String hint,
    required VoidCallback more,
    String? waiting,
    bool working = false,
    VoidCallback? cancel,
    String? cancelLabel}) {
  final l = AppLocalizations.of(context);
  return v.Screen(heading: heading, headline: headline, more: more, children: [
    _hero(label, title, description),
    v.gap(34),
    Image.asset('assets/fmobile/account/${working ? 'working' : 'waiting'}.png',
        width: 126,
        height: 154,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true),
    v.gap(working ? 19 : 33),
    v.pad(v.stack([
      ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child:
              Text(instruction, textAlign: TextAlign.center, style: _heading)),
      if (waiting != null) ...[
        v.gap(6),
        Text(waiting,
            textAlign: TextAlign.center, style: v.type(12, 17.4, color: muted))
      ],
      v.gap(working ? 14 : 11),
      Text(hint,
          textAlign: TextAlign.center,
          style: v.type(working ? 12 : 11, working ? 17.4 : 16, color: muted)),
      if (cancel != null) ...[
        v.gap(44),
        v.tap(
            Container(
                alignment: Alignment.centerLeft,
                constraints: const BoxConstraints(minHeight: 48),
                child: Text(cancelLabel ?? l.hubCancel,
                    style: v.type(14, 20.3, weight: 700, color: deep))),
            cancel)
      ]
    ]))
  ]);
}

enum ResultIcon { done, info, warning }

Widget result(BuildContext context,
    {required ResultIcon icon,
    required String title,
    required String description,
    required String hint,
    required String action,
    required VoidCallback proceed,
    required VoidCallback more}) {
  final l = AppLocalizations.of(context);
  return v.Screen(
      heading: l.hubOutcome,
      headline: l.hubSyncTitle,
      more: more,
      footer: v.button(action, proceed),
      children: [
        v.gap(30),
        Center(child: _asset(icon.name, 44)),
        v.gap(16),
        v.pad(v.stack([
          Text(title, style: _heading, textAlign: TextAlign.center),
          v.gap(16),
          Text(description,
              style: v.type(14, 20.3), textAlign: TextAlign.center),
          v.gap(12),
          Text(hint,
              style: v.type(12, 17.4, color: muted),
              textAlign: TextAlign.center)
        ]))
      ]);
}

Widget names(
    BuildContext c, TextEditingController first, TextEditingController last,
    {required ValueChanged<String> changed, bool readOnly = false}) {
  final l = AppLocalizations.of(c);
  Widget field(TextEditingController controller, String hint,
          TextInputAction action) =>
      Semantics(
          label: hint,
          child: TextField(
              controller: controller,
              style: v.type(14, 20.3),
              textCapitalization: TextCapitalization.words,
              readOnly: readOnly,
              onChanged: changed,
              textInputAction: action,
              decoration: InputDecoration(
                  hintText: controller.text.isEmpty ? hint : null,
                  hintStyle: v.type(14, 20.3, color: muted),
                  isCollapsed: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12))));
  return LayoutBuilder(builder: (c, box) {
    final start = field(first, l.accountFirst, TextInputAction.next);
    final end = field(last, l.accountLast, TextInputAction.done);
    if (box.maxWidth < 240 || MediaQuery.textScalerOf(c).scale(14) > 18) {
      return v.stack([start, end]);
    }
    return Row(children: [
      ConstrainedBox(
          constraints: BoxConstraints(
              minWidth: first.text.isEmpty ? 44 : 30,
              maxWidth: box.maxWidth * .49),
          child: IntrinsicWidth(child: start)),
      const SizedBox(width: 4),
      Expanded(child: end)
    ]);
  });
}
