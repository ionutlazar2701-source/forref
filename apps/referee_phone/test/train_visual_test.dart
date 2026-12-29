import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/features/home/home_dashboard.dart';
import 'package:referee_phone/features/training/training_views.dart' as v;
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/precision.dart';
import 'home_visual_test.dart' show loadFonts;

// Figma T01–T52. Synthetic readings never enter the application store.
void noop() {}
Widget fixture(
    BuildContext c, int i, TextEditingController Function(String) field) {
  final l = AppLocalizations.of(c);
  const name = 'Interval conditioning';
  const names = [
    name,
    'Repeated sprints',
    'Aerobic endurance',
    'Match warm-up'
  ];
  const minutes = [45, 35, 50, 20];
  final blocks = <Map<String, Object?>>[
    {'name': l.trainingWarmup, 'role': 'warmup', 'durationMs': 600000},
    {
      'name': l.trainIntervals,
      'role': 'repeat',
      'repetitions': 5,
      'blocks': [
        {'name': l.trnEffort, 'role': 'work', 'durationMs': 240000},
        {'name': l.trnRecovery, 'role': 'recovery', 'durationMs': 120000}
      ]
    },
    {'name': l.trainingCooldown, 'role': 'cooldown', 'durationMs': 300000},
  ];
  final v.Plan plan = (
    name: name,
    day: i == 22 ? null : '24 DEC 2026',
    blocks: blocks,
    open: noop,
    stored: false
  );
  if (i <= 8) {
    return Scaffold(
        body: v.Training(
            plans: [
              if (i > 1)
                for (final (j, n) in names.indexed)
                  (
                    name: n,
                    day: null,
                    blocks: [
                      {
                        ...blocks.first,
                        'durationMs': (minutes[j] - 35) * 60000
                      },
                      blocks[1],
                      blocks.last
                    ],
                    stored: j == 3,
                    open: noop
                  )
            ],
            next: i == 5 ? plan : null,
            paired: true,
            state: i == 3
                ? v.Load.waiting
                : i == 4
                    ? v.Load.failed
                    : v.Load.ready,
            watchState: i >= 5 ? v.Watch.values[i - 5] : null,
            lastTime: '15:43',
            create: noop,
            library: noop,
            history: noop,
            catalog: noop,
            retry: noop,
            watch: noop,
            account: noop),
        bottomNavigationBar: HomeNavigation(selected: 2, select: (_) {}));
  }
  if (i <= 13) {
    return v.builder(c,
        name: field(i <= 10 ? '' : name),
        date: i == 9
            ? 'mm/dd/yyyy'
            : i == 11
                ? '—'
                : '12/24/2026',
        blocks: i == 9 ? [] : blocks,
        pickDate: noop,
        add: noop,
        more: noop,
        save: noop,
        edit: (_) {},
        options: (_) {},
        move: (_, j) {},
        change: (_) {},
        missing: i == 10,
        saving: i == 12,
        failure: i == 13 ? l.trainingNotSaved : null);
  }
  if (i <= 21) {
    final kind = [
      'warmup',
      'recovery',
      'cooldown',
      'work',
      'repeat',
      'repeat',
      'work',
      'repeat'
    ][i - 14];
    return v.editor(c,
        kind: kind,
        editing: i >= 20,
        more: noop,
        pick: noop,
        apply: noop,
        fields: kind == 'repeat'
            ? [
                field(i == 18 ? '0' : '5'),
                field(i == 19 ? '0' : '240'),
                field('120')
              ]
            : [
                field(switch (i) {
                  14 => '600',
                  15 => '120',
                  16 => '300',
                  17 => '0',
                  _ => '240'
                })
              ],
        change: (_) {});
  }
  if (i <= 28) {
    return v.plan(c,
        data: plan,
        status: v.Transfer.values[i - 22],
        more: noop,
        send: noop,
        history: noop);
  }
  if (i <= 31) {
    return v.templates(c,
        more: noop,
        retry: noop,
        create: noop,
        items: [],
        state: v.Load.values[i - 29]);
  }
  if (i <= 36) {
    return v.history(c,
        more: noop,
        retry: noop,
        compare: noop,
        importing: i == 36,
        state: i <= 34 ? v.Load.values[i - 32] : v.Load.ready,
        groups: [
          if (i > 34)
            (
              month: 'DECEMBRIE 2026',
              items: [
                for (final j in [0, 1, 2, 3])
                  (
                    name: j == 1 ? name : names[j],
                    note: '${[
                      22,
                      15,
                      21,
                      20
                    ][j]} DEC · ${j == 1 ? 45 : minutes[j]}:00 · ${i == 35 && j.isEven ? "—" : [
                        6.4,
                        6.1,
                        7.8,
                        2.1
                      ][j]} km',
                    open: noop
                  )
              ]
            )
        ]);
  }
  if (i <= 43) {
    final hr = ![38, 39, 41].contains(i);
    final gps = ![37, 39, 41].contains(i);
    // A dense synthetic series exercises the real gap-aware painter.
    const rates = [110, 128, 145, 154, 149, 161, 143, 152, 135, 116];
    final points = [
      for (int j = 0; j <= 540; j++)
        (
          elapsedMs: j * 5000,
          bpm: j == 540
              ? rates.last
              : (rates[j ~/ 60] +
                      (rates[j ~/ 60 + 1] - rates[j ~/ 60]) * (j % 60) / 60)
                  .round()
        )
    ];
    return v.session(c,
        more: noop,
        sync: noop,
        details: noop,
        compare: noop,
        original: i == 42 ? null : noop,
        name: i == 43 ? null : name,
        date: '22 DEC 2026',
        clock: i == 40
            ? null
            : i == 41
                ? '18:24'
                : '45:00',
        values: (distance: gps ? '6.4' : null, heart: hr ? '149' : null),
        interrupted: i == 41,
        chart: hr ? v.pulseChart(points, 2700000, {}) : null);
  }
  final state = switch (i) {
    44 => v.PairState.select,
    45 => v.PairState.insufficient,
    46 => v.PairState.same,
    49 => v.PairState.incompatible,
    50 => v.PairState.waiting,
    51 => v.PairState.failed,
    _ => v.PairState.ready
  };
  return v.comparison(c,
      more: noop,
      pickA: noop,
      pickB: noop,
      state: state,
      a: i == 44
          ? null
          : (
              caption: '$name · 22 DEC',
              values: (distance: '6.4', heart: '149')
            ),
      b: i < 46
          ? null
          : (
              caption: '$name · ${i == 46 ? 22 : 15} DEC',
              values: (
                distance: i == 47
                    ? null
                    : i == 52
                        ? '6.4'
                        : '6.1',
                heart: i == 48 ? null : '151'
              )
            ),
      difference: i == 47
          ? null
          : i == 52
              ? '0.0'
              : '−0.3',
      comparableHeart: i != 48);
}

void main() {
  testWidgets(
      'Training T01–T52 on reference, small with enlarged text and wide screens',
      (t) async {
    final output = Platform.environment['TRAIN_SCREENSHOTS'];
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
      for (int i = 1; i <= 52; i++) {
        final controllers = <TextEditingController>[];
        TextEditingController field(String text) {
          final ctrl = TextEditingController(text: text);
          controllers.add(ctrl);
          return ctrl;
        }

        final id = "T${i.toString().padLeft(2, '0')}";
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
                            child: fixture(c, i, field)))))));
        await t.pumpAndSettle();
        if (i == 1) {
          final ctx = t.element(find.byType(v.Training));
          await t.runAsync(() async {
            for (final f in Directory('assets/fmobile/training')
                .listSync()
                .whereType<File>()) {
              if (f.path.endsWith('.png')) {
                await precacheImage(AssetImage(f.path), ctx);
              }
            }
          });
          await t.pumpAndSettle();
        }
        expect(t.takeException(), isNull, reason: '$id $size');
        expect(find.byType(v.Screen), findsOneWidget);
        if (output != null && size.width == 390) {
          await t.runAsync(() async {
            final boundary = key.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$output/$id.png')
                .writeAsBytesSync(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        if (size.width == 320) {
          await t.drag(find.byType(ListView).first, const Offset(0, -1100));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: '$id after scroll');
        }
        if (controllers.isNotEmpty) {
          await t.pumpWidget(const SizedBox.shrink());
          for (final ctrl in controllers) {
            ctrl.dispose();
          }
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 20)));
}
