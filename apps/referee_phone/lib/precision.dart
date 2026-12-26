import 'package:flutter/material.dart';
import 'l10n/app_localizations.dart';
import 'routing/app_router.dart';

const ink = Color(0xff101818);
const paper = Color(0xfff4f4f0);
const accent = Color(0xff3fc3be);
const deep = Color(0xff197a76);
const muted = Color(0xff575f5d);
const pale = Color(0xffa9bcb7);
const line = Color(0xffc6ccc7);
const darkLine = Color(0xff354441);
const display = TextStyle(
    fontFamily: 'BarlowCondensed',
    fontSize: 32,
    height: 1.04,
    fontWeight: FontWeight.w700,
    letterSpacing: -.6);
const metric = TextStyle(
    fontFamily: 'FORREFOverviewMono',
    fontSize: 40,
    letterSpacing: -2,
    height: 1.2,
    fontWeight: FontWeight.w500);
const eyebrow =
    TextStyle(fontSize: 10, letterSpacing: 1.15, fontWeight: FontWeight.w700);

ThemeData precisionTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final background = dark ? ink : paper;
  final text = dark ? Colors.white : ink;
  final border = dark ? darkLine : line;
  final scheme = ColorScheme.fromSeed(seedColor: deep, brightness: brightness)
      .copyWith(
          primary: dark ? accent : deep,
          onPrimary: dark ? ink : Colors.white,
          surface: background,
          onSurface: text,
          onSurfaceVariant: dark ? pale : muted,
          secondaryContainer: dark ? darkLine : const Color(0xffdce3dd),
          onSecondaryContainer: text,
          outlineVariant: border,
          surfaceTint: Colors.transparent);
  final theme = ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      fontFamily: 'FORREFOverviewInter');
  const shape = RoundedRectangleBorder();
  return theme.copyWith(
      textTheme: theme.textTheme.copyWith(
          headlineLarge: display.copyWith(color: text),
          headlineSmall: display.copyWith(fontSize: 26, color: text),
          titleLarge: display.copyWith(fontSize: 22, color: text),
          titleMedium: TextStyle(
              fontFamily: "FORREFOverviewInter",
              color: text,
              fontSize: 15,
              fontWeight: FontWeight.w700)),
      appBarTheme: AppBarTheme(
          backgroundColor: background,
          foregroundColor: text,
          centerTitle: true,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: eyebrow.copyWith(
              fontSize: 12,
              color: dark ? pale : muted,
              fontFamily: 'FORREFOverviewInter'),
          shape: Border(bottom: BorderSide(color: border))),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              shape: shape,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              backgroundColor: dark ? accent : ink,
              foregroundColor: dark ? ink : Colors.white,
              textStyle: const TextStyle(
                  fontFamily: 'FORREFOverviewInter',
                  fontSize: 14,
                  fontWeight: FontWeight.w700))),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(shape: shape, foregroundColor: text)),
      inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.zero)),
      cardTheme: CardThemeData(
          color: background,
          margin: EdgeInsets.zero,
          elevation: 0,
          shape: Border(bottom: BorderSide(color: border))),
      dividerTheme: DividerThemeData(color: border, thickness: 1),
      listTileTheme: ListTileThemeData(
          iconColor: text,
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          titleTextStyle: TextStyle(
              fontFamily: 'FORREFOverviewInter',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: text),
          subtitleTextStyle: TextStyle(
              fontFamily: 'FORREFOverviewInter',
              fontSize: 12,
              color: dark ? pale : muted)),
      chipTheme: theme.chipTheme.copyWith(shape: shape, side: BorderSide.none),
      navigationBarTheme: NavigationBarThemeData(
          height: 66,
          backgroundColor: background,
          indicatorColor: Colors.transparent,
          elevation: 0,
          labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: states.contains(WidgetState.selected)
                  ? scheme.primary
                  : scheme.onSurfaceVariant))));
}

PreferredSizeWidget brandBar(BuildContext context,
    {bool logo = false,
    List<Widget>? actions,
    String? section,
    VoidCallback? add}) {
  final l = AppLocalizations.of(context);
  return AppBar(
      automaticallyImplyLeading: false,
      centerTitle: false,
      toolbarHeight: 50,
      bottom: section == null
          ? null
          : PreferredSize(
              preferredSize: const Size.fromHeight(64),
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 12, 8),
                  child: Row(children: [
                    Expanded(
                        child: Text(section,
                            style: display.copyWith(
                                color:
                                    Theme.of(context).colorScheme.onSurface))),
                    if (add != null)
                      IconButton(
                          onPressed: add,
                          tooltip: l.newMatch,
                          icon: const Icon(Icons.add))
                  ]))),
      titleSpacing: 20,
      title: logo
          ? Image.asset('assets/fmobile/signal.png',
              width: 40, height: 40, semanticLabel: 'FORREF')
          : Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'FORREF'),
                TextSpan(
                    text: ' .',
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.primary))
              ]),
              style: display.copyWith(
                  fontSize: 27,
                  color: Theme.of(context).colorScheme.onSurface)),
      actions: actions ??
          [
            IconButton(
                tooltip: l.accountSync,
                icon: const Icon(Icons.watch_outlined),
                onPressed: () =>
                    Navigator.pushNamed(context, AppRouter.devicesSyncPath)),
            IconButton(
                tooltip: l.accountTitle,
                icon: const Icon(Icons.person_outline),
                onPressed: () =>
                    Navigator.pushNamed(context, AppRouter.accountPath))
          ]);
}

class PrecisionPanel extends StatelessWidget {
  const PrecisionPanel(
      {super.key, required this.label, required this.children});
  final String label;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Material(
      color: ink,
      child: Padding(
          padding: const EdgeInsets.all(20),
          child: Theme(
              data: precisionTheme(Brightness.dark),
              child: DefaultTextStyle(
                  style: const TextStyle(
                      fontFamily: 'FORREFOverviewInter',
                      color: Colors.white,
                      fontSize: 14),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(label.toUpperCase(),
                            style: eyebrow.copyWith(color: pale)),
                        const SizedBox(height: 14),
                        ...children
                      ])))));
}

class DurationStrip extends StatelessWidget {
  const DurationStrip(this.blocks, {super.key});
  final List<dynamic> blocks;
  @override
  Widget build(BuildContext context) {
    final parts = <Widget>[];
    var manual = false;
    void collect(List<dynamic> list) {
      for (final block in list) {
        if (block['role'] == 'repeat') {
          for (int i = 0; i < block['repetitions']; i++) {
            collect(block['blocks'] as List);
          }
        } else if (block['durationMs'] case final int duration
            when duration > 0) {
          parts.add(Expanded(
              flex: duration,
              child: Container(
                  margin: const EdgeInsets.only(right: 1),
                  color: switch (block['role']) {
                    'work' => accent,
                    'recovery' => const Color(0xff3e5855),
                    _ => const Color(0xff80918b)
                  })));
        } else {
          manual = true;
        }
      }
    }

    collect(blocks);
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (parts.isNotEmpty)
            SizedBox(height: 27, child: Row(children: parts)),
          if (manual) Text(AppLocalizations.of(context).trainingManual)
        ]));
  }
}
