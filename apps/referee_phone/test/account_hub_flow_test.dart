import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/account/account_store.dart';
import 'package:referee_phone/account/watch_activity.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/features/account/account_page.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/officiate/minimal_watch_association.dart';
import 'package:referee_phone/officiate/watch_snapshot.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';
import 'package:referee_phone/precision.dart';
import 'package:referee_phone/training/training_store.dart';
import 'home_visual_test.dart' show loadFonts;

class _Sync extends WatchSyncCoordinator {
  @override
  WatchSnapshotStore? inventory;
  @override
  TrainingWatchTarget? get trainingWatchTarget => inventory == null
      ? null
      : (
          association: inventory!.peer.associationId,
          installation: inventory!.peer.watchInstallationId
        );
  void record(WatchActivity event) {
    expect(watchActivities!.observe(event), isTrue);
    notifyListeners();
  }

  void receive(Map<String, dynamic> message) {
    expect(inventory!.accept(message), isTrue);
    notifyListeners();
  }
}

void main() {
  late Directory root;
  late LocalMatchDatabase db;
  late _Sync sync;
  final boundary = GlobalKey();
  const peer = VerifiedWatchAssociation(
      associationId: 'binding',
      phoneInstallationId: 'phone',
      watchInstallationId: 'watch');
  const id = '12345678-0000-0000-0000-000000000001';
  final hash = 'a' * 64;
  Map<String, dynamic> report(int seq,
          {bool complete = true, String? revision}) =>
      {
        'associationId': 'binding',
        'phoneInstallationId': 'phone',
        'watchInstallationId': 'watch',
        'seq': seq,
        'requestId': '12345678-0000-0000-0000-00000000000$seq',
        'complete': complete,
        'matches': [],
        'plans': [
          [id, revision ?? hash]
        ],
        'recordings': [],
        'summary': {
          'matchesStored': 0,
          'plansStored': 1,
          'sessionsPending': 0,
          'sessionsReceived': 0,
          'transfers': []
        }
      };
  setUp(() {
    root = Directory.systemTemp.createTempSync('account-screen-');
    db = LocalMatchDatabase.memory();
    sync = _Sync();
  });
  tearDown(() async {
    sync.dispose();
    await db.close();
    root.deleteSync(recursive: true);
  });

  Future<void> start(WidgetTester t, Widget page) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await loadFonts();
      await db.listNewestFirst();
      await t.pumpWidget(RepaintBoundary(
          key: boundary,
          child: AppScope(
              database: db,
              locale: ValueNotifier(const Locale('ro')),
              sync: sync,
              storageRoot: root,
              child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: precisionTheme(Brightness.light),
                  locale: const Locale('ro'),
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: page))));
      await db.listNewestFirst();
    });
    await t.pumpAndSettle();
  }

  Future<void> capture(WidgetTester t, String name) async {
    final output = Platform.environment['ACCOUNT_SCREENSHOTS'];
    if (output == null) return;
    final ctx = t.element(find.byType(Scaffold).first);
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
    await t.runAsync(() async {
      final rb =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await rb.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$output/live-$name.png')
          .writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets(
      'Account quick edit keeps both compound names and the professional profile',
      (t) async {
    final store = AccountStore(root);
    final year = DateTime.now().year;
    const profile = RefereeProfile(
        firstName: 'Alex',
        lastName: 'Popescu',
        country: 'RO',
        role: ProfileRole.assistant,
        association: 'AJF',
        level: ProfileLevel.regional,
        since: 2021);
    expect(store.saveProfile(profile, year: year), isTrue);
    await start(t, const MyAccountPage());
    await capture(t, 'A02');
    await t.tap(find.text('Profil'));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    await capture(t, 'A17');
    await t.enterText(find.byType(TextField).first, 'Ana Maria');
    await t.enterText(find.byType(TextField).last, 'Pop Ionescu');
    await t.pumpAndSettle();
    await t.tap(find.text('Salvează'));
    await t.pumpAndSettle();
    expect(store.readProfile(year: year)!.toJson(),
        {...profile.toJson(), 'first': 'Ana Maria', 'last': 'Pop Ionescu'});
    expect(find.text('Ana Maria Pop Ionescu'), findsOneWidget);
    await t.tap(find.text('Dispozitive și Sync'));
    await t.pumpAndSettle();
    expect(find.text('Niciun ceas asociat'), findsOneWidget);
    await capture(t, 'A06');
    await t.tap(find.text('Transferuri pe ceas'));
    await t.pumpAndSettle();
    expect(find.text('Conținut indisponibil'), findsOneWidget);
    await capture(t, 'A23');
  });
  testWidgets('Monitor requires new exact acknowledgement even on retry',
      (t) async {
    sync.inventory = WatchSnapshotStore(root, peer);
    sync.receive(report(1));
    await start(t, TransferMonitor(planId: id, planHash: hash));
    expect(find.text('În așteptarea ceasului'), findsOneWidget);
    expect(find.text('Transfer reușit'), findsNothing);
    sync.receive(report(2, complete: false));
    await t.pumpAndSettle();
    expect(find.text('Sincronizare incompletă'), findsOneWidget);
    sync.receive(report(3, revision: 'b' * 64));
    await t.pumpAndSettle();
    expect(find.text('Transfer neconfirmat'), findsOneWidget);
    await capture(t, 'S30');
    await t.tap(find.text('Verifică din nou'));
    await t.pumpAndSettle();
    expect(find.text('În așteptarea ceasului'), findsOneWidget);
    sync.receive(report(4));
    await t.pumpAndSettle();
    expect(find.text('Transfer reușit'), findsOneWidget);
    await capture(t, 'S17');
    await t.tap(find.byTooltip(
        MaterialLocalizations.of(t.element(find.byType(TransferMonitor)))
            .moreButtonTooltip));
    await t.pumpAndSettle();
    expect(find.text('Istoricul transferurilor'), findsWidgets);
  });

  testWidgets('Only a fresh inventory can confirm a two-way exchange',
      (t) async {
    sync.inventory = WatchSnapshotStore(root, peer);
    sync.watchActivities = WatchActivityStore(root);
    await start(t, const TransferMonitor());
    WatchActivity event({String device = 'watch', bool sending = false}) =>
        WatchActivity(
            kind: sending
                ? WatchActivityKind.trainingStored
                : WatchActivityKind.trainingReceived,
            outcome: sending
                ? WatchActivityOutcome.stored
                : WatchActivityOutcome.received,
            at: DateTime.now().add(const Duration(milliseconds: 1)),
            association: peer.associationId,
            installation: device,
            entity: id);
    sync.record(event(device: 'previous'));
    await t.pumpAndSettle();
    expect(find.text('În așteptarea ceasului'), findsOneWidget);
    await capture(t, 'S04');
    sync.record(event());
    await t.pumpAndSettle();
    expect(find.text('Se confirmă recepția…'), findsOneWidget);
    await capture(t, 'S14');
    sync.record(event(sending: true));
    await t.pumpAndSettle();
    expect(find.text('Sincronizare în curs…'), findsOneWidget);
    expect(find.text('Sincronizare reușită'), findsNothing);
    await capture(t, 'S15');
    Map<String, dynamic> message(int seq,
            {int pending = 0, int received = 0, int sent = 1}) =>
        {
          ...report(seq, complete: pending == 0),
          'summary': {
            ...report(seq)['summary'] as Map,
            'sessionsPending': pending,
            'sessionsReceived': received,
            'plansStored': sent
          }
        };
    sync.receive(message(1, pending: 1));
    await t.pumpAndSettle();
    expect(find.text('Sincronizare incompletă'), findsOneWidget);
    expect(find.textContaining('Primire: neconfirmată'), findsOneWidget);
    await capture(t, 'S34');
    sync.receive(message(2, received: 2));
    await t.pumpAndSettle();
    expect(find.text('Sincronizare reușită'), findsOneWidget);
    expect(
        find.text('Trimise: 1 plan\nPrimite: 2 antrenamente'), findsOneWidget);
    await capture(t, 'S22');
    sync.receive(message(3, sent: 0));
    await t.pumpAndSettle();
    expect(find.text('0 trimise · 0 primite'), findsOneWidget);
    await capture(t, 'S23');
  });
}
