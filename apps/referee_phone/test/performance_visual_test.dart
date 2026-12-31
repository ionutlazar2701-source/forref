import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/account/account_store.dart';
import 'package:referee_phone/features/home/home_dashboard.dart';
import 'package:referee_phone/features/performance/performance_projection.dart';
import 'package:referee_phone/features/performance/performance_readout.dart';
import 'package:referee_phone/features/performance/performance_views.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/precision.dart';
import 'home_visual_test.dart' show loadFonts;

// Figma samples only. No fake platform, permission or activity data in lib/.
final _december =
    PerformanceRange.recent(PerformancePeriod.month, DateTime(2026, 12));
final _bars = DistanceSeries(
    PerformanceRange(DateTime(2026, 12), DateTime(2026, 12, 28)), [
  for (final (day, m) in [(16, 28500), (24, 14300)])
    (
      date: DateTime(2026, 12, day),
      meters: m,
      id: '$day',
      title: '',
      source: DistanceSource.training,
      partial: false
    )
]);

PerformanceReadout _fixture(int i) {
  if ([3, 20, 28].contains(i)) {
    return const PerformanceReadout(load: PerformanceLoad.loading);
  }
  if ([4, 21, 29].contains(i)) {
    return const PerformanceReadout(load: PerformanceLoad.error);
  }
  if ([1, 13, 38].contains(i)) {
    return const PerformanceReadout(noHistory: true, matches: 0, sessions: 0);
  }
  if ([2, 19].contains(i)) {
    return const PerformanceReadout(
        emptyPeriod: true, matches: 0, sessions: 0, minutes: 0, frequency: 0);
  }
  if (i == 23) {
    return const PerformanceReadout(matches: 0, main: 0, assistant: 0);
  }
  final missingEvents = [25, 27, 31, 37].contains(i);
  final missingRoles = [26, 31].contains(i);
  return PerformanceReadout(
      load: [5, 22, 30].contains(i)
          ? PerformanceLoad.offline
          : i == 6
              ? PerformanceLoad.refreshing
              : PerformanceLoad.ready,
      distance: _bars,
      gps: [7, 8, 9, 14, 17, 32].contains(i)
          ? SignalCoverage.missing
          : [10, 33].contains(i)
              ? SignalCoverage.partial
              : SignalCoverage.available,
      heart: [15, 34].contains(i)
          ? SignalCoverage.missing
          : [18, 35].contains(i)
              ? SignalCoverage.partial
              : SignalCoverage.available,
      matches: i == 11
          ? null
          : i == 8
              ? 0
              : 2,
      sessions: i == 11
          ? null
          : i == 7
              ? 0
              : 4,
      main: missingRoles
          ? null
          : i == 27
              ? 0
              : 2,
      assistant: missingRoles
          ? null
          : i == 27
              ? 2
              : 0,
      cautions: missingEvents
          ? null
          : i == 24
              ? 0
              : 1,
      sendOffs: missingEvents
          ? null
          : i == 24
              ? 0
              : 1,
      goals: missingEvents
          ? null
          : i == 24
              ? 0
              : 4,
      incompleteImport: i == 31,
      minutes: [7, 8, 12, 16, 17, 36].contains(i) ? null : 350,
      frequency: [7, 8, 11].contains(i) ? null : 1.5,
      pulse: [15, 17, 34].contains(i) ? null : 148);
}

Widget _screen(int i, ValueChanged<PerformanceAction> open) {
  final facts = _fixture(i == -1 || i == -2 ? 0 : i);
  if (i >= 39) return PerformanceInsight(hasEligible: i != 41, more: () {});
  if (i >= 32) return PerformanceSources(facts: facts, open: open, more: () {});
  final section = i == -1
      ? PerformanceSection.physical
      : i == -2
          ? PerformanceSection.officiating
          : i <= 12
              ? PerformanceSection.overview
              : i <= 22
                  ? PerformanceSection.physical
                  : PerformanceSection.officiating;
  return Scaffold(
      body: PerformanceDashboard(
          section: section,
          select: (_) {},
          open: open,
          facts: facts,
          period: PerformancePeriod.month,
          range: _december,
          units: MeasurementUnits.metric,
          paired: true),
      bottomNavigationBar: HomeNavigation(selected: 3, select: (_) {}));
}

void main() {
  testWidgets(
      'P01–P42 and scroll frames in Romanian and English, narrow to wide',
      (t) async {
    final output = Platform.environment['PERFORMANCE_SCREENSHOTS'];
    final boundary = GlobalKey();
    await t.runAsync(() async {
      await loadFonts();
      final icons = FontLoader('MaterialIcons');
      icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    });
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final size in [
      const Size(390, 844),
      const Size(390, 1314),
      const Size(390, 1276),
      const Size(390, 905),
      const Size(320, 568),
      const Size(430, 932)
    ]) {
      t.view.physicalSize = size;
      final full = size.height != 844 && size.width == 390;
      for (final i in full
          ? [
              size.height == 1314
                  ? 0
                  : size.height == 1276
                      ? -1
                      : -2
            ]
          : List.generate(42, (j) => j + 1)) {
        final id = full
            ? 'scroll-${size.height.toInt()}'
            : 'P${i.toString().padLeft(2, '0')}';
        final actions = <PerformanceAction>[];
        await t.pumpWidget(RepaintBoundary(
            key: boundary,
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
                            child: _screen(i, actions.add)))))));
        await t.pumpAndSettle();
        if (i == 1 && size.width == 390) {
          final c = t.element(find.byType(PerformanceDashboard));
          await t.runAsync(() async {
            for (final path in ['training', 'account', 'performance']) {
              for (final f in Directory('assets/fmobile/$path')
                  .listSync()
                  .whereType<File>()) {
                if (f.path.endsWith('.png')) {
                  await precacheImage(AssetImage(f.path), c);
                }
              }
            }
          });
          await t.pumpAndSettle();
        }
        if (i >= 39) {
          final box = find.byKey(const ValueKey('insight-check'));
          if (size.width == 320) {
            await t.drag(find.byType(ListView).first, const Offset(0, -460));
            await t.pumpAndSettle();
          }
          await t.ensureVisible(box);
          await t.pumpAndSettle();
          expect(box.hitTestable(), findsOneWidget, reason: '$id $size');
          if (i >= 40) await t.tap(box);
          if (i == 42) {
            await t.pumpAndSettle();
            await t.tap(box);
          }
          await t.pumpAndSettle();
          final simulate =
              t.widget<InkWell>(find.byKey(const ValueKey('insight-simulate')));
          expect(simulate.onTap != null, i == 40, reason: '$id $size');
        }
        expect(t.takeException(), isNull, reason: '$id $size');
        if (output != null && size.width == 390) {
          await t.runAsync(() async {
            final render = boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final image = await render.toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$output/$id.png')
                .writeAsBytesSync(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        if (size.width == 320) {
          await t.drag(find.byType(ListView).first, const Offset(0, -1600));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: '$id after scroll');
        }
        if (full && i == 0) {
          await t.tap(find.text('Compară sesiuni'));
          await t.tap(find.text('Istoric activități'));
          await t.tap(find.text('Surse și metodologie'));
          await t.tap(find.text('Explorează conceptul AI'));
          expect(actions, [
            PerformanceAction.compare,
            PerformanceAction.history,
            PerformanceAction.sources,
            PerformanceAction.insight
          ]);
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
