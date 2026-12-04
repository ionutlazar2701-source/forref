import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/infrastructure/match_memory/match_configuration_boundary.dart';
import 'package:referee_phone/match/match_session.dart';
import 'package:referee_phone/match/new_match.dart';
import 'package:referee_phone/officiate/watch_provision_debug_bridge.dart';

const watchInstallation = '22222222-2222-4222-8222-222222222222';

void main() {
  late Directory temp;
  late LocalMatchDatabase database;
  late MatchCompetitionRulesStore rulesStore;
  late MatchApplicationComposition composition;
  late PhoneCaptureIdentity identity;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('config_boundary_');
    database =
        LocalMatchDatabase(NativeDatabase(File('${temp.path}/matches.sqlite')));
    rulesStore = MatchCompetitionRulesStore(temp);
    composition = await MatchApplicationComposition.open(storageRoot: temp);
    identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
    MatchConfigurationBoundary(
      database: database,
      store: composition.boundary.durableStore,
      rulesStore: rulesStore,
    ).bind();
  });

  tearDown(() async {
    await composition.close();
    await database.close();
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test(
      'edits before authority stay open and a verified hash blocks a later edit',
      () async {
    final matchA = _match('North', 'South', 45);
    final matchB = _match('East', 'West', 35);
    final matchC = _match('Red', 'Blue', 30);
    await database.upsertMatch(matchA);
    await database.upsertMatch(matchB);
    await database.upsertMatch(matchC);
    expect(
        (await database.getMatch(matchA.matchId))!.settings.halfDurationSeconds,
        45 * 60);
    expect(
        (await database.getMatch(matchB.matchId))!.settings.halfDurationSeconds,
        35 * 60);
    expect(
        (await database.getMatch(matchC.matchId))!.settings.halfDurationSeconds,
        30 * 60);

    final edited = _withHalf(matchB, 40);
    await database.upsertMatch(edited);
    expect(
        (await database.getMatch(matchB.matchId))!.settings.halfDurationSeconds,
        40 * 60);

    final restored = _withHalf(matchB, 35);
    await database.upsertMatch(restored);
    final document = _document(restored, identity);
    await _prepare(composition, document);
    await _expectFrozen(() => database.upsertMatch(_withHalf(restored, 30)));
    expect(
        (await database.getMatch(matchB.matchId))!.settings.halfDurationSeconds,
        35 * 60);
    final stale =
        await _lock(composition, _document(_withHalf(restored, 30), identity));
    expect(stale, isA<GenerationOneRootCommitFailure>());
    expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(matchB.matchId),
        isNull);

    final locked = await _lock(composition, document);
    expect(locked, isA<GenerationOneRootCommitSuccess>());
    final binding = await composition.boundary.durableStore
        .readWatchConfigurationBinding(matchB.matchId);
    expect(binding?.contentHash, document.contentHash);
    expect(
        binding?.rulesFingerprint,
        rulesStore.fingerprintFor(
          MatchCompetitionRulesStore.unresolvedDefault,
        ));
  });

  test('lock and edit stay consistent in both queue orders', () async {
    final matchB = _match('East', 'West', 35);
    await database.upsertMatch(matchB);
    final document = _document(matchB, identity);
    await _prepare(composition, document);
    final store = composition.boundary.durableStore;

    final editFirst = database.upsertMatch(_withHalf(matchB, 30));
    final lockSecond = _lock(composition, document);
    await expectLater(editFirst, throwsA(isA<ConfigurationFrozen>()));
    expect(await lockSecond, isA<GenerationOneRootCommitSuccess>());
    expect(
        (await database.getMatch(matchB.matchId))!.settings.halfDurationSeconds,
        35 * 60);
    expect(
      (await store.readWatchConfigurationBinding(matchB.matchId))?.contentHash,
      document.contentHash,
    );

    final matchA = _match('North', 'South', 45);
    await database.upsertMatch(matchA);
    final documentA = _document(matchA, identity);
    await _prepare(composition, documentA);
    final lockFirst = _lock(composition, documentA);
    final editSecond = database.upsertMatch(_withHalf(matchA, 40));
    expect(await lockFirst, isA<GenerationOneRootCommitSuccess>());
    await expectLater(editSecond, throwsA(isA<ConfigurationFrozen>()));
    expect(
        (await database.getMatch(matchA.matchId))!.settings.halfDurationSeconds,
        45 * 60);
    expect(
      (await store.readGenerationOneAuthorityRoot(matchA.matchId))?.deviceId,
      watchInstallation,
    );
  });

  test('protected B leaves A and C writable through every configuration writer',
      () async {
    final matchA = _match('North', 'South', 45);
    final matchB = _match('East', 'West', 35);
    final matchC = _match('Red', 'Blue', 30);
    await database.upsertMatch(matchA);
    await database.upsertMatch(matchB);
    await database.upsertMatch(matchC);
    final documentB = _document(matchB, identity);
    await _prepare(composition, documentB);
    expect(await _lock(composition, documentB),
        isA<GenerationOneRootCommitSuccess>());

    await database.upsertMatch(_withHalf(matchA, 40));
    final session = MatchSession(database: database, match: matchC);
    await session.replace(_withHalf(matchC, 25));
    expect(session.match.settings.halfDurationSeconds, 25 * 60);
    await rulesStore.saveForMatch(
      matchA.matchId,
      const CompetitionRulesContext(
        rulesetId: 'ifab',
        penaltyShootOutAfterMatchEnd: true,
      ),
    );
    expect(
        (await database.getMatch(matchA.matchId))!.settings.halfDurationSeconds,
        40 * 60);
    expect(
        (await database.getMatch(matchC.matchId))!.settings.halfDurationSeconds,
        25 * 60);

    final kept = MatchSession(database: database, match: matchB);
    await _expectFrozen(() => kept.replace(_withHalf(matchB, 20)));
    expect(kept.match.settings.halfDurationSeconds, 35 * 60);
    await expectLater(
      database
          .upsertMatch(matchB.copyWith(score: const Score(home: 1, away: 0))),
      throwsA(isA<ConfigurationFrozen>()),
    );
    expect((await database.getMatch(matchB.matchId))!.score.home, 0);
    await _expectFrozen(
      () => rulesStore.saveForMatch(
        matchB.matchId,
        const CompetitionRulesContext(
          rulesetId: 'ifab',
          penaltyShootOutAfterMatchEnd: true,
        ),
      ),
    );
    expect(await rulesStore.readEvidence(matchB.matchId),
        isA<CompetitionRulesMissing>());
    await rulesStore.ensureForMatch(matchB.matchId);
    expect(
      (await rulesStore.readEvidence(matchB.matchId) as CompetitionRulesFound)
          .rules,
      MatchCompetitionRulesStore.unresolvedDefault,
    );
    expect(
      (await composition.boundary.durableStore
              .readWatchConfigurationBinding(matchB.matchId))
          ?.contentHash,
      documentB.contentHash,
    );
    session.dispose();
    kept.dispose();
  });

  test('an interrupted lock and a restarted process keep the same freeze',
      () async {
    final matchB = _match('East', 'West', 35);
    await database.upsertMatch(matchB);
    final document = _document(matchB, identity);
    await _prepare(composition, document);
    final store = composition.boundary.durableStore;
    store.abortWatchAuthorityCommitForTest = () {
      throw StateError('interrupted');
    };
    final interrupted = await _lock(composition, document);
    expect((interrupted as GenerationOneRootCommitFailure).reason,
        contains('interrupted'));
    expect(await store.readGenerationOneAuthorityRoot(matchB.matchId), isNull);
    expect(await store.readWatchConfigurationBinding(matchB.matchId), isNull);
    expect(
        (await database.getMatch(matchB.matchId))!.settings.halfDurationSeconds,
        35 * 60);
    store.abortWatchAuthorityCommitForTest = null;
    expect(await _lock(composition, document),
        isA<GenerationOneRootCommitSuccess>());

    store.abortWatchAuthorityCommitForTest = () {
      throw StateError('ambiguous');
    };
    final ambiguous = await _lock(composition, document);
    expect((ambiguous as GenerationOneRootCommitFailure).reason,
        contains('ambiguous'));
    final fingerprint =
        (await store.readWatchConfigurationBinding(matchB.matchId))
            ?.rulesFingerprint;
    await composition.close();
    await database.close();

    database =
        LocalMatchDatabase(NativeDatabase(File('${temp.path}/matches.sqlite')));
    rulesStore = MatchCompetitionRulesStore(temp);
    composition = await MatchApplicationComposition.open(storageRoot: temp);
    MatchConfigurationBoundary(
      database: database,
      store: composition.boundary.durableStore,
      rulesStore: rulesStore,
    ).bind();
    final reopenedDatabase = database;
    final reopenedComposition = composition;
    await _expectFrozen(
      () => reopenedDatabase.upsertMatch(_withHalf(matchB, 20)),
    );
    expect(
      (await reopenedDatabase.getMatch(matchB.matchId))!
          .settings
          .halfDurationSeconds,
      35 * 60,
    );
    expect(
      (await reopenedComposition.boundary.durableStore
              .readGenerationOneAuthorityRoot(matchB.matchId))
          ?.deviceId,
      watchInstallation,
    );
    expect(
      (await reopenedComposition.boundary.durableStore
              .readWatchConfigurationBinding(matchB.matchId))
          ?.rulesFingerprint,
      fingerprint,
    );
  });
}

Match _match(String home, String away, int minutes) {
  return newLocalMatch(DateTime.utc(2026, 12, 2)).copyWith(
    teams: Teams(
      home: Team(teamId: 'team-$home', name: home),
      away: Team(teamId: 'team-$away', name: away),
    ),
    settings: MatchSettings(halfDurationSeconds: minutes * 60),
  );
}

Match _withHalf(Match match, int minutes) {
  return match.copyWith(
    settings: MatchSettings(halfDurationSeconds: minutes * 60),
    updatedAt: DateTime.utc(2026, 12, 2, 1),
  );
}

WatchProvisionDocument _document(Match match, PhoneCaptureIdentity identity) {
  return documentForSavedMatch(
    match: match,
    principalId: identity.authorityPrincipalId,
    installationId: watchInstallation,
  )!;
}

Future<void> _prepare(
  MatchApplicationComposition composition,
  WatchProvisionDocument document,
) {
  return composition.boundary.durableStore.saveWatchProvisionPrepared(
    WatchProvisionPhoneStage(
      matchId: document.matchId,
      canonical: document.canonical,
      contentHash: document.contentHash,
      stage: 'CONFIG_PREPARED',
      writerDeviceId: document.writerDeviceId,
      principalId: document.principalId,
    ),
  );
}

Future<GenerationOneRootCommitResult> _lock(
  MatchApplicationComposition composition,
  WatchProvisionDocument document,
) {
  return composition.boundary.durableStore.lockPreparedWatchAuthority(
    matchId: document.matchId,
    contentHash: document.contentHash,
    writerDeviceId: document.writerDeviceId,
    principalId: document.principalId,
  );
}

Future<void> _expectFrozen(Future<void> Function() body) async {
  await expectLater(body, throwsA(isA<ConfigurationFrozen>()));
}
