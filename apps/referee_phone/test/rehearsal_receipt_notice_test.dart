import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/officiate/rehearsal_receipt_notice.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';

class _Sync extends WatchSyncCoordinator {
  final received = <String>{};

  @override
  Future<bool> hasReceivedRehearsal(String matchId) async =>
      received.contains(matchId);
}

void main() {
  testWidgets('Only the exact match shows the localized rehearsal receipt',
      (tester) async {
    final sync = _Sync();
    final db = LocalMatchDatabase(NativeDatabase.memory());
    final locale = ValueNotifier<Locale?>(null);
    addTearDown(() async {
      locale.dispose();
      await sync.close();
      await db.close();
    });

    Future<void> open(String matchId, String language) async {
      await tester.pumpWidget(
        AppScope(
          database: db,
          locale: locale,
          sync: sync,
          child: MaterialApp(
            locale: Locale(language),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: RehearsalReceiptNotice(matchId: matchId)),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    const english = 'Rehearsal received from Watch';
    const romanian = 'Simulare primită de pe ceas';
    await open('A45', 'en');
    expect(find.text(english), findsNothing);
    sync.received.add('A45');
    sync.rehearsalReceipts.value++;
    await tester.pumpAndSettle();
    expect(find.text(english), findsOneWidget);
    await open('B35', 'en');
    expect(find.text(english), findsNothing);
    await open('A45', 'ro');
    expect(find.text(romanian), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
