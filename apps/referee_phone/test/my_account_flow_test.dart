import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/account/account_store.dart';
import 'package:referee_phone/app.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';

void main() {
  testWidgets('main header opens My Account and saves a local profile offline',
      (tester) async {
    final root = Directory.systemTemp.createTempSync('forref-account-widget-');
    final db = LocalMatchDatabase.memory();
    addTearDown(() async {
      await db.close();
      root.deleteSync(recursive: true);
    });
    await tester.runAsync(() async {
      await db.listNewestFirst();
      await tester.pumpWidget(RefereeApp(database: db, storageRoot: root));
      await db.listNewestFirst();
    });
    await tester.pumpAndSettle();
    expect(find.byTooltip('Devices & Sync'), findsOneWidget);
    await tester.tap(find.byTooltip('My Account'));
    await tester.pump();
    await tester.runAsync(() => db.listNewestFirst());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile not set up'));
    await tester.pumpAndSettle();
    final first = find.widgetWithText(TextFormField, 'First name');
    final last = find.widgetWithText(TextFormField, 'Last name');
    await tester.enterText(first, 'Ana');
    await tester.enterText(last, 'Pop');
    final save = find.widgetWithText(FilledButton, 'Save Profile');
    final list = find
        .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down)
        .first;
    await tester.scrollUntilVisible(save, 160, scrollable: list);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(AccountStore(root).readDisplayName(year: DateTime.now().year),
        'Ana Pop');
    await tester.scrollUntilVisible(find.text('Ana Pop'), -160,
        scrollable: list);
    expect(find.text('Ana Pop'), findsOneWidget);
  });
}
