import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Locale, SizedBox, ValueNotifier;
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/features/matches/match_review.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/infrastructure/match_memory/match_configuration_boundary.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';
import 'package:referee_phone/routing/screen_refresh.dart';

class _Reads extends QueryInterceptor {
  int count = 0;
  @override
  Future<List<Map<String, Object?>>> runSelect(
      QueryExecutor executor, String statement, List<Object?> args) {
    count++;
    return super.runSelect(executor, statement, args);
  }
}

void main() {
  test('requests during a pending screen read collapse into one fresh read',
      () async {
    final refresh = ScreenRefresh<int>();
    final first = Completer<int>();
    var calls = 0;
    final result = refresh.request(() {
      calls++;
      return first.future;
    });
    await Future<void>.delayed(Duration.zero);
    for (var i = 1; i <= 5; i++) {
      final revision = i;
      expect(refresh.request(() async {
        calls++;
        return revision;
      }), same(result));
    }
    expect(calls, 1);
    first.complete(0);
    expect(await result, 5);
    expect(calls, 2);
    await expectLater(refresh.request(() async => throw StateError('failed')),
        throwsStateError);
    expect(await refresh.request(() async => 6), 6);
  });

  test(
      'list reads stay bounded and a single detail reads only its own evidence',
      () async {
    final root = Directory.systemTemp.createTempSync('forref-read-count-');
    final reads = _Reads();
    final db = LocalMatchDatabase(NativeDatabase.memory().interceptWith(reads));
    final app = await MatchApplicationComposition.open(storageRoot: root);
    final locale = ValueNotifier<Locale?>(null);
    final sync = WatchSyncCoordinator();
    addTearDown(() async {
      locale.dispose();
      await sync.close();
      await db.close();
      await app.close();
      root.deleteSync(recursive: true);
    });
    MatchConfigurationBoundary(
      database: db,
      store: app.boundary.durableStore,
      rulesStore: MatchCompetitionRulesStore(root),
      storageRoot: root,
    ).bind();
    final scope = AppScope(
      database: db,
      matchApplication: app.boundary,
      locale: locale,
      sync: sync,
      storageRoot: root,
      child: const SizedBox(),
    );
    for (var n = 0; n < 12; n++) {
      await db.createMatchDraft(DateTime.utc(2026, 1, n + 1));
    }
    reads.count = 0;
    final base = await db.listNewestFirst();
    expect(base, hasLength(12));
    expect(reads.count, 3);
    reads.count = 0;
    final entries = await db.listForReview();
    final reviews = await Future.wait(entries
        .map((entry) => MatchReview.load(scope, entry.match, entry: entry)));
    expect(reviews.map((review) => review.match.matchId),
        base.map((match) => match.matchId));
    expect(reads.count, 5);
    for (final review in [reviews.first, reviews.last]) {
      final id = review.match.matchId;
      reads.count = 0;
      final detail = (await MatchReview.detail(scope, id))!;
      expect(reads.count, 5);
      final direct = await MatchReview.load(scope, (await db.getMatch(id))!,
          details: true);
      expect(detail.match.matchId, id);
      expect(detail.canEdit, direct.canEdit);
      expect(detail.transfer, direct.transfer);
      expect(detail.hasDocumentScope, direct.hasDocumentScope);
      expect(detail.rules.runtimeType, direct.rules.runtimeType);
      expect(review.canEdit, detail.canEdit);
      expect(review.officialHistory, isFalse);
    }
    expect(await MatchReview.detail(scope, 'missing'), isNull);
  });
}
