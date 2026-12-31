import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forref_match_core/forref_match_core.dart' as core;
import 'package:match_core/match_core.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/features/home/home_dashboard.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/match_preparation/match_preparation.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';
import 'package:referee_phone/precision.dart';
import 'package:referee_phone/routing/primary_shell.dart';
import 'package:referee_phone/training/training_review.dart';
import 'home_visual_test.dart' show loadFonts;
import 'training_session_test.dart' show acceptancePlan;

void main() {
  testWidgets(
      'Real Home refreshes from local storage, preserves data offline and opens no sporting record',
      (t) async {
    final dir = Directory.systemTemp.createTempSync('forref-home-local-');
    final db = LocalMatchDatabase.memory()
      ..bindConfigurationCommit((_, save) => save(),
          preparation: (_, __, save) => save());
    final sync = WatchSyncCoordinator();
    final locale = ValueNotifier<Locale?>(const Locale('ro'));
    addTearDown(() async {
      t.view.reset();
      sync.close();
      locale.dispose();
      await db.close();
      dir.deleteSync(recursive: true);
    });
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    final key = GlobalKey();
    final scope = AppScope(
        database: db,
        storageRoot: dir,
        sync: sync,
        locale: locale,
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: locale.value,
            theme: precisionTheme(Brightness.light),
            home: RepaintBoundary(key: key, child: const PrimaryShell())));
    await t.runAsync(() async {
      await loadFonts();
      await db.listForReview();
      await t.pumpWidget(scope);
      await db.listForReview();
    });
    await t.pumpAndSettle();
    HomeDashboard current() =>
        t.widget<HomeDashboard>(find.byType(HomeDashboard));
    final output = Platform.environment['HOME_LOCAL_SCREENSHOTS'];
    Future<void> check(String name, String label) async {
      await t.runAsync(() async {
        final read = current().refresh();
        await t.pump();
        await read;
      });
      await t.pumpAndSettle();
      expect(find.text(label), findsWidgets,
          reason:
              '${current().panel.label} · ${current().banner} · ${current().watchLabel}');
      expect(current().paired, isFalse);
      if (output == null) return;
      await t.runAsync(() async {
        for (final icon in [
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
              AssetImage('assets/fmobile/home/$icon.png'), key.currentContext!);
        }
      });
      await t.pumpAndSettle();
      await t.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$output/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }

    await check('01-home', 'Niciun ceas asociat · Asociază un ceas');
    expect(current().week.counts, (matches: null, training: null));
    final now = DateTime.now();
    final draft = (await t.runAsync(() => db.createMatchDraft(now)))!;
    await check('02-draft', 'Dată neprogramată');
    expect(find.text('Echipă nealeasă'), findsNWidgets(2));
    expect(
        scope.trainingStore!.savePlan(
            {...acceptancePlan(), 'name': 'Alergare cu intervale'},
            scheduledDay: trainingDay(now), updateMetadata: true),
        isNotNull);
    await check('03-training', 'Alergare cu intervale');
    expect(find.text('30:00'), findsOneWidget);
    final kickoff = now.add(const Duration(hours: 2));
    final fixture = draft.copyWith(
        date: trainingDay(kickoff),
        teams: Teams(
            home: draft.teams.home.copyWith(name: 'Nord'),
            away: draft.teams.away.copyWith(name: 'Sud')));
    await t.runAsync(() async {
      await db.savePreparation(
          fixture,
          MatchPreparation(
              confirmed: true,
              kickoffMinutes: kickoff.hour * 60 + kickoff.minute,
              role: RefereeRole.referee,
              homeKit: (
                abbreviation: 'NRD',
                primary: 'E7CC28',
                secondary: '222222'
              ),
              awayKit: (
                abbreviation: 'SUD',
                primary: 'FFFFFF',
                secondary: '7888B9'
              )),
          const core.CompetitionRulesContext(
              rulesetId: 'ifab',
              additionalPlayingPhase: core.AdditionalPlayingPhaseDisposition
                  .additionalPlayingPhaseRequired,
              penaltyShootOutAfterMatchEnd: true),
          expected: (await db.readPreparationSnapshot(draft.matchId))!);
    });
    await check('04-fixture', 'Pregătește meciul');
    expect(find.text('NRD'), findsOneWidget);
    expect(find.text('SUD'), findsOneWidget);
    sync.noteLink('offline');
    await check('05-disconnected', 'Ceas deconectat · Date locale disponibile');
    expect(find.text('NRD'), findsOneWidget);
    expect((await t.runAsync(db.listNewestFirst))!.single.events, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
