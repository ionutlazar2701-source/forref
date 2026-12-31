import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/features/home/home_dashboard.dart';
import 'package:referee_phone/features/matches/match_views.dart' as m;
import 'package:referee_phone/features/matches/match_review.dart';
import 'package:referee_phone/features/match_setup/preparation_views.dart' as p;
import 'package:referee_phone/features/match_summary/report_views.dart' as r;
import 'package:referee_phone/infrastructure/match_preparation/match_preparation.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/precision.dart';
import 'home_visual_test.dart' show loadFonts;

// Fixture values from frames on 3:3 and 3:7. No database or watch changes.
m.Side side(String name, String code, String a, String b) =>
    m.Side(name, (abbreviation: code, primary: a, secondary: b));
final clubs = [
  side('Borussia Dortmund', 'BVB', 'E8CB31', '232323'),
  side('Real Madrid', 'RMA', 'FFFFFF', '7D8BB9'),
  side('Arsenal', 'ARS', 'DC4448', 'FFFFFF'),
  side('Chelsea', 'CHE', '3266AC', 'FFFFFF'),
  side('Politehnica Iași', 'POL', '277ACB', 'FFFFFF'),
  side('Vaslui', 'VAS', 'DDC135', '157E50')
];
final pairs = [
  for (final n in [0, 2, 4]) (clubs[n], clubs[n + 1])
];
void noop() {}
const competition = 'Meci de campionat';
const fixture = '26 DEC 2026 / 16:00';
const heights = {17: 1005, 18: 917, 19: 1096, 20: 901, 21: 966, 22: 955};

Widget frame(BuildContext c, int i, List<TextEditingController> fields) {
  final l = AppLocalizations.of(c);
  TextEditingController input([String value = '']) {
    final result = TextEditingController(text: value);
    fields.add(result);
    return result;
  }

  if (i == 0 || i >= 23 && i <= 32) {
    final tab = switch (i) { 24 || 26 => 1, 25 || 27 => 2, _ => 0 };
    return Scaffold(
        body: m.register(l,
            paired: true,
            filter: tab,
            loading: i == 28,
            failed: i == 30,
            offline: i == 29,
            selectTab: (_) {},
            create: noop,
            watch: noop,
            account: noop,
            search: noop,
            reload: () async {},
            matches: [
              if (![23, 26, 27, 28, 30].contains(i))
                for (final n in [
                  if (tab != 2) 0,
                  if (tab != 1 && i != 32) ...[1, 2]
                ])
                  (
                    day: DateTime(2026, 12, [26, 20, 16][n]),
                    teams: pairs[n],
                    result: [m.dash, '2:1', '1:0'][n],
                    info: '$competition · ${16 - n}:00',
                    status: i == 31
                        ? [l.mViewOnWatch, l.mViewReviewed, l.mViewApproved][n]
                        : i == 32
                            ? l.mViewWaiting
                            : n == 0
                                ? l.mViewPlanned
                                : l.mViewReport,
                    recorded: n > 0,
                    go: noop
                  )
            ]),
        bottomNavigationBar: HomeNavigation(selected: 1, select: (_) {}));
  }
  if ([1, 14, 17, 21, 33, 34, 35, 36, 37].contains(i)) {
    final empty = [1, 17, 33].contains(i);
    return p.preparation(l,
        sides: empty ? const (m.Side(''), m.Side('')) : pairs.first,
        state: switch (i) {
          33 => p.SaveState.invalid,
          34 => p.SaveState.ready,
          35 => p.SaveState.saving,
          36 => p.SaveState.failed,
          _ => p.SaveState.draft
        },
        time: empty ? l.mViewSelectDate : '26 DEC 2026 · 16:00',
        competition: empty ? '' : competition,
        ground: '',
        rules: '45 min / repriză · Fără prelungiri',
        role: l.mViewMain,
        players: 0,
        officials: 0,
        more: noop,
        save: noop,
        open: (_) {},
        team: (_) {});
  }
  if ([2, 38, 39, 79].contains(i)) {
    return p.choose(l,
        home: true,
        teams: i == 38 ? [] : clubs,
        opponent: i == 39 ? clubs.first.name : '',
        query: '',
        search: (_) {},
        more: noop,
        add: noop,
        pick: (_) {});
  }
  if (i >= 3 && i <= 7 || i >= 40 && i <= 45 || i == 80 || i == 81) {
    final n = switch (i) {
      3 || 40 || 41 => 0,
      4 || 42 => 1,
      5 || 43 => 2,
      6 || 44 || 80 => 3,
      _ => 4
    };
    return p.config(l, n,
        more: noop,
        apply: noop,
        invalid: i == 41 || i == 42,
        children: switch (n) {
          0 => p.fixture(l,
              date: i == 40 ? '26/12/2026' : 'zz/ll/aaaa',
              time: i == 40 ? '16:00' : '--:--',
              pickDate: noop,
              pickTime: noop,
              competition: input(i == 40 ? 'Liga a IV-a' : ''),
              venue: input(),
              invalid: i == 41),
          1 => p.rules(l,
              half: input(i == 42 ? '0' : '45'),
              total: i == 42 ? null : 90,
              extra: false,
              penalties: false,
              toggle: (_) {},
              shootout: (_) {},
              changed: noop),
          2 => p.crewFields(
              l,
              RefereeRole.referee,
              {
                for (final role in RefereeRole.values)
                  role: input(i == 43
                      ? [
                          'Arbitru exemplu',
                          'Asistent A',
                          'Asistent B',
                          ''
                        ][role.index]
                      : '')
              },
              (role) =>
                  [l.mViewMain, l.crewAr1, l.crewAr2, l.crewFourth][role.index],
              (_) {}),
          _ => p.roster(l,
              staff: n == 4,
              index: 0,
              select: (_) {},
              people: [
                if (i == 44) 'Nr. 9 · Jucător exemplu',
                if (i == 45) 'Antrenor · Oficial exemplu'
              ],
              edit: (_) {},
              add: noop)
        });
  }
  if ([8, 16, 18, 22, 82].contains(i) || i >= 46 && i <= 51) {
    return r.details(l,
        sides: pairs.first,
        day: '26 DEC / 16:00',
        date: fixture,
        competition: competition,
        role: l.mViewMain,
        duration: 45,
        players: 0,
        officials: 0,
        transfer: switch (i) {
          16 || 22 => r.Transfer.stored,
          46 => r.Transfer.sending,
          47 => r.Transfer.offline,
          48 => r.Transfer.failed,
          49 => r.Transfer.waiting,
          50 => r.Transfer.acknowledged,
          51 => r.Transfer.changed,
          _ => r.Transfer.local
        },
        more: noop,
        status: noop,
        view: (_) {},
        edit: noop,
        send: i == 46 ? null : noop,
        warmup: noop);
  }
  if (i == 9 || i >= 52 && i <= 60) {
    return r.lastStatus(l,
        sides: pairs.first,
        source: switch (i) {
          56 => l.mViewNoStatus,
          57 => 'Ultima sincronizare · ieri',
          _ => '${l.mViewReceived} · 15:43'
        },
        phase: switch (i) {
          53 => l.mViewBreak,
          54 => l.mViewSuspended,
          55 => l.mViewEnded,
          56 => l.mViewUnknown,
          58 => l.mViewReceiving,
          59 => l.mViewInterrupted,
          60 => l.mViewConflict,
          _ => l.mViewPlaying
        },
        time: i == 53
            ? '45:00'
            : i >= 55 && i != 57
                ? m.dash
                : '32:18',
        explanation: switch (i) {
          55 => l.mViewPending,
          56 => l.mViewUnknownHint,
          57 => l.mViewOld,
          58 => l.mViewMemory,
          59 => l.mViewNotValidated,
          60 => l.mViewVerify,
          _ => l.mViewSnapshot
        },
        more: noop,
        back: noop,
        button: switch (i) {
          59 => l.mViewRetrySync,
          60 => l.mViewDetails,
          _ => null
        });
  }
  const goal = ReviewEventKind.goal;
  final small = i == 15 || i == 67;
  final r.Summary data = (
    teams: pairs[small ? 2 : 1],
    score: small
        ? '1:0'
        : i == 61
            ? m.dash
            : i == 62
                ? '0:0'
                : '2:1',
    date: small ? '16 DEC 2026' : '20 DEC 2026',
    role: l.mViewMain,
    competition: competition,
    moments: [
      if (small)
        (
          time: '43′',
          title: l.goal,
          description: 'POL · Nr. 8',
          kind: goal,
          open: noop
        )
      else if (![61, 62, 63].contains(i)) ...[
        (
          time: '18′',
          title: l.goal,
          description: 'ARS · Nr. 9',
          kind: goal,
          open: noop
        ),
        (
          time: '34′',
          title: l.mViewCaution,
          description: i == 68 ? 'CHE · ${l.mViewAnonymous}' : 'CHE · Nr. 6',
          kind: ReviewEventKind.yellow,
          open: noop
        ),
        (
          time: '51′',
          title: l.goal,
          description: 'CHE · Nr. 11',
          kind: goal,
          open: noop
        ),
        (
          time: '62′',
          title: l.mViewSub,
          description: 'ARS · Nr. 7 → Nr. 14',
          kind: ReviewEventKind.substitution,
          open: noop
        ),
        (
          time: '76′',
          title: l.goal,
          description: 'ARS · Nr. 10',
          kind: goal,
          open: noop
        ),
        (
          time: '78′',
          title: l.mViewRed,
          description: 'CHE · Nr. 4',
          kind: ReviewEventKind.red,
          open: noop
        )
      ]
    ]
  );
  if ([11, 71, 72].contains(i)) {
    return r.review(l, data,
        notes: input(i == 71 ? 'Observație a arbitrului.' : ''),
        eligible: i != 72,
        approved: false,
        busy: false,
        more: noop,
        change: (_) {},
        next: noop,
        save: noop,
        dirty: false);
  }
  if ([12, 73, 74, 75].contains(i)) {
    return r.approval(l, data,
        notes: '',
        state: i == 74
            ? r.Operation.working
            : i == 75
                ? r.Operation.failed
                : r.Operation.idle,
        more: noop,
        approve: noop,
        eligible: i != 12);
  }
  if ([13, 20, 76, 77, 78].contains(i)) {
    return r.preview(l, data,
        notes: '',
        approved: i == 76,
        state: i == 77
            ? r.Operation.working
            : i == 78
                ? r.Operation.failed
                : r.Operation.idle,
        more: noop,
        export: noop);
  }
  return r.report(l, data,
      measures: (
        distance: i == 69 || i == 70
            ? null
            : small
                ? '9.6'
                : '10.8',
        pulse: i == 69
            ? null
            : small
                ? '147'
                : '152',
        minutes: i == 69
            ? null
            : small
                ? '94'
                : '96',
        unit: 'km'
      ),
      more: noop,
      physical: noop,
      sources: noop,
      review: noop,
      filter: switch (i) { 64 => 1, 65 || 67 => 2, 66 => 3, _ => 0 },
      select: (_) {},
      verifiedEmpty: i != 63,
      approved: small,
      partial: i == 61);
}

void overlay(BuildContext c, int i) {
  final l = AppLocalizations.of(c);
  if (i == 37) {
    showDialog<void>(
        barrierColor: const Color(0x7d000000),
        context: c,
        builder: (_) => Dialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            shape: const RoundedRectangleBorder(),
            child: p.unsaved(l, noop, noop)));
  }
  if (i == 79) {
    p.editTeam(c,
        side: null, opponent: '', otherCode: '', colour: (_) async => null);
  }
  if (i == 80) {
    p.editPlayer(c, []);
  }
  if (i == 81) {
    p.editOfficial(c, []);
  }
  if (i == 82) {
    m.info(c, l.mViewInfo, '$fixture · $competition · ${l.mViewNoGround}');
  }
}

void main() {
  test('scores distinguish explicit zero from no evidence', () {
    expect(m.score((0, 0)), '0:0');
    expect(m.score(null), m.dash);
    expect(m.count(null, 'participant', 'participants'), m.dash);
    expect(m.count(0, 'participant', 'participants'), '0 participants');
  });
  testWidgets('Matches frames, narrow scroll, sheets and large English type',
      (t) async {
    final output = Platform.environment['MATCHES_SCREENSHOTS'];
    final boundary = GlobalKey();
    await t.runAsync(() async {
      await loadFonts();
      final icons = FontLoader('MaterialIcons');
      icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    });
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final width in [390, 320, 430]) {
      for (var i = 0; i < 83; i++) {
        final fields = <TextEditingController>[];
        final id = '$width/$i';
        t.view.physicalSize = Size(
            width.toDouble(),
            width == 320
                ? 568
                : width == 430
                    ? 932
                    : (heights[i] ?? 844).toDouble());
        final key = GlobalKey();
        await t.pumpWidget(RepaintBoundary(
            key: boundary,
            child: MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: Locale(width == 430 ? 'en' : 'ro'),
                debugShowCheckedModeBanner: false,
                theme: precisionTheme(Brightness.light),
                home: Builder(
                    builder: (c) => MediaQuery(
                        data: MediaQuery.of(c).copyWith(
                            textScaler:
                                TextScaler.linear(width == 430 ? 1.5 : 1)),
                        child: Builder(
                            key: key,
                            builder: (ctx) => frame(ctx, i, fields)))))));
        await t.pumpAndSettle();
        final c = key.currentContext!;
        if (i == 0 && width == 390) {
          await t.runAsync(() async {
            for (final path in ['training', 'account']) {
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
        if (c.mounted) {
          overlay(c, i);
        }
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: id);
        final l = AppLocalizations.of(key.currentContext!);
        if (i == 35 || i == 46) {
          final button =
              find.byKey(ValueKey(i == 35 ? 'match-save' : 'match-send'));
          expect(t.widget<InkWell>(button).onTap, isNull, reason: id);
        }
        if (i == 49) {
          expect(find.text(l.mViewUnconfirmed), findsOneWidget);
          expect(find.text(l.mViewStored), findsNothing);
        }
        if (i == 62 || i == 63) {
          expect(find.text(i == 62 ? l.mViewNoneVerified : l.mViewNotZero),
              findsOneWidget);
          expect(find.text(i == 62 ? l.mViewNotZero : l.mViewNoneVerified),
              findsNothing);
        }
        if (i == 72 || i == 74) {
          final button = find.ancestor(
              of: find.text(i == 72 ? l.mViewNoApproval : l.mViewProgress),
              matching: find.byType(InkWell));
          expect(t.widget<InkWell>(button).onTap, isNull, reason: id);
        }
        if (output != null && width != 430) {
          await t.runAsync(() async {
            final render = boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final image = await render.toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$output/$id.png')
              ..createSync(recursive: true)
              ..writeAsBytesSync(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        if (i == 37 || i >= 79) {
          Navigator.of(key.currentContext!).pop();
          await t.pumpAndSettle();
        }
        if (width != 390) {
          final scrollable = t.state<ScrollableState>(find
              .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable))
              .first);
          for (var j = 0; j < 10 && scrollable.position.extentAfter > 0; j++) {
            scrollable.position.jumpTo(scrollable.position.pixels +
                scrollable.position.extentAfter.clamp(0, 320));
            await t.pumpAndSettle();
            expect(t.takeException(), isNull, reason: '$id after scroll');
          }
        }
        await t.pumpWidget(const SizedBox.shrink());
        for (final field in fields) {
          field.dispose();
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 12)));
}
