import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/features/home/home_dashboard.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/precision.dart';

// H01–H45 are presentation fixtures. They never enter AppScope or persistence.
HomePanel panelFor(int i, AppLocalizations l) {
  const plan = 'Interval conditioning';
  if ([2, 8, 10, 33, 34].contains(i)) {
    final manual = i == 10 || i == 33;
    return PlanPanel(
        i == 33
            ? l.dashTrainingDraft
            : i == 34
                ? l.dashTrainingStored
                : l.dashNextTraining,
        i == 33 ? l.dashNewPlan : plan,
        i == 33 ? l.dashEdit : l.dashOpenTraining,
        manual ? null : '45:00',
        manual
            ? []
            : [
                (role: 'warmup', milliseconds: 600000),
                for (int r = 0; r < 5; r++) ...[
                  (role: 'work', milliseconds: 240000),
                  (role: 'recovery', milliseconds: 120000)
                ],
                (role: 'cooldown', milliseconds: 300000)
              ],
        i == 33 ? l.dashSteps(0) : l.dashMissingPlan);
  }
  if ([4, 14, 15, 16, 17, 18, 30, 36, 37, 38].contains(i)) {
    return ProgressPanel(l, (
      matches: i == 38
          ? null
          : i == 16
              ? 0
              : 2,
      training: i == 38
          ? null
          : i == 17
              ? 0
              : 4
    ));
  }
  if (i == 5 || i == 6) {
    return MessagePanel(
        l.dashFirst, l.dashFirstTitle, l.newMatch, l.dashFirstHint,
        first: true);
  }
  if (i == 22) {
    return MessagePanel(l.dashLoading, l.dashLoadTitle, null, l.dashLoadHint);
  }
  if (i == 23) {
    return MessagePanel(
        l.dashError, l.dashErrorTitle, l.retryAction, l.dashErrorHint);
  }
  if (i == 44) {
    return MessagePanel('Offline', 'Date locale indisponibile.', l.retryAction,
        'Conectează-te pentru a verifica datele.');
  }
  if ([12, 41, 42].contains(i)) {
    return TrainingStatusPanel(
        l.dashSnapshot,
        plan,
        i == 42 ? 'Sincronizează rezultatele' : l.dashOpenTraining,
        i == 12
            ? 'Antrenament în curs'
            : i == 41
                ? l.dashStale
                : l.dashFinished,
        l.dashUpdated(i == 42 ? '16:30' : '15:43'),
        i == 42
            ? 'Rezultatele apar după importul de pe ceas.'
            : i == 41
                ? l.dashDisconnected
                : l.dashNotLive);
  }
  const home = (
    name: 'Borussia Dortmund',
    code: 'BVB',
    colors: [Color(0xffe7cc28), Color(0xff222222)]
  );
  const away = (
    name: 'Real Madrid',
    code: 'RMA',
    colors: [Colors.white, Color(0xff7888b9)]
  );
  final missing = (name: l.dashMissingTeam, code: '—', colors: <Color>[]);
  if ([3, 11, 13].contains(i)) {
    return FixturePanel(
        l.dashSnapshot,
        null,
        i == 13 ? l.dashSyncMatch : l.homeMatchStatus,
        home,
        away,
        i == 13
            ? l.dashFinished
            : i == 11
                ? l.dashStale
                : l.dashRunning,
        l.dashUpdated(i == 13 ? '17:50' : '15:43'),
        note: i == 13
            ? l.dashImportMatch
            : i == 11
                ? l.dashDisconnected
                : l.dashNotLive);
  }
  final draft = i == 31 || i == 45;
  return FixturePanel(
      draft
          ? l.dashMatchDraft
          : i == 40
              ? l.dashPast
              : l.dashNextMatch,
      draft
          ? l.dashNoDate
          : i == 9
              ? '26 DEC / —'
              : i == 40
                  ? '22 DEC / 16:00'
                  : '26 DEC / 16:00',
      draft
          ? l.dashContinue
          : i == 32 || i == 40
              ? l.homeViewMatch
              : l.dashPrepare,
      i == 45 ? missing : home,
      i == 45 ? missing : away,
      i == 9 || i == 45 ? l.dashMissingRole : l.perfMainRole,
      draft
          ? l.dashDraft
          : i == 32
              ? l.dashStored
              : i == 40
                  ? l.dashUnknown
                  : l.dashScheduled);
}

HomeDashboard fixture(int i, AppLocalizations l) {
  final report = switch (i) {
    5 || 6 => null,
    7 || 8 || 16 => HomeReport(l.dashNoReports),
    14 => HomeReport(l.dashReportLoading, detail: l.dashReportSoon),
    15 => HomeReport(l.dashReportError, detail: l.dashReportSaved),
    22 => HomeReport(l.dashLoadReport),
    23 => HomeReport(l.dashReportError, detail: l.dashReportRetry),
    44 => const HomeReport('Raport indisponibil offline',
        detail: 'Nicio copie locală disponibilă.'),
    _ => HomeReport(
        i == 30
            ? l.dashApproved
            : i == 37
                ? l.dashPartialReport
                : l.dashReportReady,
        date: '20 DEC',
        home: 'ARS',
        away: 'CHE',
        score: '2:1')
  };
  final empty = i >= 5 && i <= 8;
  final unavailable = [21, 22, 23, 44].contains(i);
  final week = HomeWeek(
      (
        matches: unavailable || empty
            ? null
            : i == 17
                ? 1
                : 0,
        training: unavailable || empty
            ? null
            : i == 17 || i == 18
                ? 0
                : 2
      ),
      empty
          ? l.dashNone
          : unavailable
              ? i == 22
                  ? l.dashLoadWeek
                  : l.dashUnavailable
              : i == 18
                  ? l.dashZero
                  : i == 19
                      ? l.dashNoDistance
                      : i == 20
                          ? l.dashPartial(1, 2)
                          : l.dashMeasured,
      distance: unavailable || empty || i == 18 || i == 19
          ? null
          : i == 17
              ? '9.3'
              : i == 20
                  ? '7.1'
                  : '14.2',
      days: unavailable || i == 19
          ? null
          : [
              empty || i == 18 ? null : 7.8,
              empty || i == 18 || i == 17 || i == 20 ? null : 6.4,
              null,
              null,
              null,
              null,
              null
            ]);
  final banner = {
    6: l.dashUnpaired,
    24: l.dashRefresh,
    25: 'Offline · Date salvate pe telefon',
    26: l.dashLocal,
    27: l.dashSyncing,
    28: l.dashSyncFailed,
    29: l.dashSyncSuccess,
    35: l.dashUnconfirmed,
    36: l.dashPlanning,
    38: l.dashHistory,
    39: l.dashConnecting,
    43: l.dashWaiting
  }[i];
  return HomeDashboard(
      now: DateTime(2026, 12, 23),
      panel: panelFor(i, l),
      week: week,
      report: report,
      watchLabel: l.accountSync,
      paired: ![6, 11, 22, 23, 26, 39, 41, 43, 44].contains(i),
      refresh: () async {},
      onWatch: () {},
      onAccount: () {},
      onPrimary: () {},
      onMatch: () {},
      onTraining: () {},
      onReport: () {},
      onWeek: () {},
      banner: banner,
      success: i == 29);
}

Future<void> loadFonts() async {
  for (final entry in {
    'BarlowCondensed': ['BarlowCondensed-Bold.ttf'],
    'HomeCondensed': ['BarlowCondensed-ExtraBold.ttf'],
    'HomeInter': ['inter-800.ttf', 'inter-900.ttf'],
    'HomeMono': ['roboto-mono-bold.ttf'],
    'FORREFOverviewInter': [
      'inter-regular.ttf',
      'inter-semibold.ttf',
      'inter-bold.ttf'
    ],
    'FORREFOverviewMono': ['roboto-mono.ttf']
  }.entries) {
    final font = FontLoader(entry.key);
    for (final file in entry.value) {
      font.addFont(rootBundle.load('assets/performance/$file'));
    }
    await font.load();
  }
}

void main() {
  testWidgets('H01–H45 at 390 × 844, compact with enlarged text and wide',
      (t) async {
    final output = Platform.environment['HOME_SCREENSHOTS'];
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
      for (int i = 1; i <= 45; i++) {
        final id = 'H${i.toString().padLeft(2, '0')}';
        await t.pumpWidget(RepaintBoundary(
            key: key,
            child: MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: Locale(size.width == 430 ? 'en' : 'ro'),
                debugShowCheckedModeBanner: false,
                theme: precisionTheme(
                    size.width == 320 ? Brightness.dark : Brightness.light),
                home: Builder(
                    builder: (context) => MediaQuery(
                        data: MediaQuery.of(context).copyWith(
                            textScaler:
                                TextScaler.linear(size.width == 320 ? 1.6 : 1)),
                        child: Scaffold(
                            body: fixture(i, AppLocalizations.of(context)),
                            bottomNavigationBar:
                                HomeNavigation(select: (_) {})))))));
        await t.pumpAndSettle();
        if (i == 1) {
          final ctx = t.element(find.byType(HomeDashboard));
          await t.runAsync(() async {
            for (final name in [
              'watch',
              'account',
              'open',
              'arrow',
              'add',
              'detail',
              'home',
              'matches',
              'training',
              'performance',
              'next'
            ]) {
              await precacheImage(
                  AssetImage('assets/fmobile/home/$name.png'), ctx);
            }
          });
          await t.pumpAndSettle();
        }
        expect(t.takeException(), isNull, reason: '$id $size');
        expect(find.byType(HomeDashboard), findsOneWidget);
        expect(t.getBottomRight(find.byType(HomeNavigation)).dy, size.height);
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
      }
    }
  }, timeout: const Timeout(Duration(minutes: 8)));
}
