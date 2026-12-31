import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/features/account/account_views.dart' as hub;
import 'package:referee_phone/features/training/training_views.dart' as v;
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/precision.dart';
import 'home_visual_test.dart' show loadFonts;

// Fixture content is deliberately isolated from the evidence and storage layers.
// This exercises the same responsive layouts even for unavailable radio events.
void noop() {}
Widget fixture(BuildContext c, String id, Map<String, String> data,
    TextEditingController first, TextEditingController last) {
  final l = AppLocalizations.of(c);
  final n = int.parse(id.substring(1));
  if (id.startsWith('S')) {
    if (n < 16) {
      return hub.transfer(c,
          heading: data['heading']!,
          headline: data['headline']!,
          label: data['label']!,
          title: data['name']!,
          description: data['detail']!,
          instruction: data['instruction']!,
          hint: data['hint']!,
          waiting: n <= 5 ? l.hubWaiting : null,
          working: n > 5,
          cancel: [11, 12, 14].contains(n) ? null : noop,
          more: noop);
    }
    return hub.result(c,
        icon: n <= 23 || n == 37
            ? hub.ResultIcon.done
            : [30, 31, 32, 34, 35].contains(n)
                ? hub.ResultIcon.info
                : hub.ResultIcon.warning,
        title: data['title']!,
        description: data['detail']!,
        hint: data['hint']!,
        action: data['action']!,
        proceed: noop,
        more: noop);
  }
  final device = id.startsWith('D') || n >= 6 && n <= 15;
  final sheet = !device && n > 15;
  final behindDevice = sheet && n >= 21 && n <= 27;
  final base = device || behindDevice
      ? hub.devices(c,
          name: data['name'] ?? 'Amazfit Bip 6',
          detail: behindDevice ? 'Dispozitiv demonstrativ' : data['detail']!,
          status: behindDevice
              ? (n == 24 ? 'Deconectat' : 'Disponibil în simulare')
              : data['status']!,
          action: data['action'] ?? 'Sincronizează rezultatele',
          contents: data['contents'] ?? 'Meciuri și planuri salvate',
          label: behindDevice ? 'Ceasul tău · Exemplu' : null,
          indicator: behindDevice ? accent : null,
          connected: data['status'] == 'Conectat',
          more: noop,
          sync: noop,
          stored: noop,
          prefs: noop)
      : hub.account(c,
          name: data['name'] ?? (n == 20 ? 'Alex Popescu' : 'Arbitru FORREF'),
          description: sheet ? l.hubSpace : data['detail']!,
          settings: 'Light · Română',
          version: 'Prototip Athletic Precision 01',
          needsName: id == 'A01',
          unpaired: id == 'A01',
          more: noop,
          edit: noop,
          profile: noop,
          devices: noop,
          appearance: noop,
          privacy: noop,
          about: noop);
  if (!sheet) return base;
  final panel = n <= 20
      ? hub.profile(c,
          input: hub.names(c, first, last, changed: (_) {}, readOnly: n == 18),
          action: n == 18
              ? l.trnSaving
              : n == 19
                  ? l.trnRetry
                  : l.hubSave,
          save: n == 16 || n == 18 ? null : noop,
          disabled: n == 16 || n == 18,
          error: n == 16
              ? l.hubNeedName
              : n == 19
                  ? l.hubKept
                  : null)
      : n == 24
          ? hub.Panel(
              title: l.hubStored,
              child: hub.entry(
                  v.icon('cone'), data['title']!, data['detail']!, noop))
          : n <= 25
              ? hub.storageNotice(c, data['title']!, data['detail']!)
              : hub.information(c, data['title']!, data['detail']!,
                  min: n == 26
                      ? 96
                      : n >= 30
                          ? 75
                          : 62);
  return Stack(children: [
    base,
    const Positioned.fill(child: ColoredBox(color: hub.scrim)),
    Align(alignment: Alignment.bottomCenter, child: panel)
  ]);
}

void main() {
  testWidgets('Account A01–A32, Devices D01–D08 and Sync S01–S38', (t) async {
    final fixtures =
        jsonDecode(File('test/fixtures/account_visual.json').readAsStringSync())
            as Map;
    expect(fixtures.length, 78);
    final out = Platform.environment['ACCOUNT_SCREENSHOTS'];
    final key = GlobalKey();
    await t.runAsync(loadFonts);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final size in [
      const Size(390, 844),
      const Size(320, 568),
      const Size(430, 932)
    ]) {
      t.view.physicalSize = size;
      for (final row in fixtures.entries) {
        final id = row.key as String;
        final data = (row.value as Map).cast<String, String>();
        final first = TextEditingController(text: id == 'A16' ? '' : 'Alex');
        final last = TextEditingController(text: id == 'A16' ? '' : 'Popescu');
        await t.pumpWidget(RepaintBoundary(
            key: key,
            child: MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: Locale(size.width == 430 ? 'en' : 'ro'),
                debugShowCheckedModeBanner: false,
                theme: precisionTheme(Brightness.light),
                home: Builder(
                    builder: (c) => MediaQuery(
                        data: MediaQuery.of(c).copyWith(
                            textScaler:
                                TextScaler.linear(size.width == 320 ? 1.6 : 1)),
                        child: KeyedSubtree(
                            key: ValueKey(id),
                            child: fixture(c, id, data, first, last)))))));
        await t.pumpAndSettle();
        if (id == 'A01') {
          final ctx = t.element(find.byType(v.Screen));
          await t.runAsync(() async {
            for (final folder in ['account', 'training']) {
              for (final f in Directory('assets/fmobile/$folder')
                  .listSync()
                  .whereType<File>()) {
                if (f.path.endsWith('.png')) {
                  await precacheImage(AssetImage(f.path), ctx);
                }
              }
            }
          });
          await t.pumpAndSettle();
        }
        expect(t.takeException(), isNull, reason: '$id $size');
        expect(find.byType(v.Screen), findsOneWidget);
        if (size.width == 390 && out != null) {
          await t.runAsync(() async {
            final boundary = key.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final bytes =
                await image.toByteData(format: ui.ImageByteFormat.png);
            File('$out/$id.png').writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        if (size.width == 320) {
          await t.dragFrom(const Offset(155, 350), const Offset(0, -800));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: '$id scrolled');
        }
        if (['A16', 'A17', 'A18', 'A19', 'A20'].contains(id)) {
          await t.pumpWidget(const SizedBox.shrink());
        }
        first.dispose();
        last.dispose();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 20)));
}
