import 'dart:async';
import 'dart:convert';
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
import 'package:referee_phone/match/new_match.dart';
import 'package:referee_phone/officiate/watch_provision_debug_bridge.dart';
import 'support/configuration_binding.dart';

const watchInstallation = '22222222-2222-4222-8222-222222222222';

void main() {
  late Directory temp;
  late LocalMatchDatabase database;
  late MatchCompetitionRulesStore rulesStore;
  late MatchApplicationComposition composition;
  late PhoneCaptureIdentity identity;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('config_reliability_');
    database = LocalMatchDatabase(
      NativeDatabase(File('${temp.path}/matches.sqlite')),
    );
    rulesStore = MatchCompetitionRulesStore(temp);
    composition = await MatchApplicationComposition.open(storageRoot: temp);
    identity = await PhoneCaptureIdentityStore(temp).loadOrCreate();
    bindAppConfiguration(
      database: database,
      store: composition.boundary.durableStore,
      rulesStore: rulesStore,
    );
  });

  tearDown(() async {
    await composition.close();
    await database.close();
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('an in-progress match write does not authorize another match', () async {
    final matchA = _match('North', 'South', 45);
    final matchB = _match('East', 'West', 35);
    await database.upsertMatch(matchA);
    await database.upsertMatch(matchB);
    await _lockMatch(composition, identity, matchB);
    final started = Completer<void>();
    final release = Completer<void>();
    database.beforeMatchWriteForTest = (match) async {
      if (match.matchId == matchA.matchId && !started.isCompleted) {
        started.complete();
        await release.future;
      }
    };
    final writeA = database.upsertMatch(_withHalf(matchA, 40));
    await started.future;
    final writeB = database.upsertMatch(_withHalf(matchB, 20));
    expect(
      (await database.getMatch(matchB.matchId))!.settings.halfDurationSeconds,
      35 * 60,
    );
    release.complete();
    await writeA;
    await expectLater(writeB, throwsA(isA<ConfigurationFrozen>()));
    expect(
      (await database.getMatch(matchA.matchId))!.settings.halfDurationSeconds,
      40 * 60,
    );
    expect(
      (await database.getMatch(matchB.matchId))!.settings.halfDurationSeconds,
      35 * 60,
    );
    expect(
      (await composition.boundary.durableStore
              .readGenerationOneAuthorityRoot(matchB.matchId))
          ?.deviceId,
      watchInstallation,
    );
  });

  test('an in-progress rules write does not authorize another match', () async {
    final matchB = _match('East', 'West', 35);
    await database.upsertMatch(matchB);
    const protected = CompetitionRulesContext(
      rulesetId: 'ifab',
      penaltyShootOutAfterMatchEnd: true,
    );
    await rulesStore.saveForMatch(matchB.matchId, protected);
    await _lockMatch(composition, identity, matchB);
    final matchA = _match('North', 'South', 45);
    await database.upsertMatch(matchA);
    final started = Completer<void>();
    final release = Completer<void>();
    rulesStore.beforeRulesWriteForTest = (matchId) async {
      if (matchId == matchA.matchId && !started.isCompleted) {
        started.complete();
        await release.future;
      }
    };
    final writeA = rulesStore.saveForMatch(
      matchA.matchId,
      const CompetitionRulesContext(rulesetId: 'ifab'),
    );
    await started.future;
    final writeB = rulesStore.saveForMatch(
      matchB.matchId,
      const CompetitionRulesContext(rulesetId: 'other'),
    );
    expect(
      (await rulesStore.readEvidence(matchB.matchId) as CompetitionRulesFound)
          .rules,
      protected,
    );
    release.complete();
    await writeA;
    await expectLater(writeB, throwsA(isA<ConfigurationFrozen>()));
    expect(
      (await rulesStore.readEvidence(matchB.matchId) as CompetitionRulesFound)
          .rules,
      protected,
    );
  });

  test('a second proposal for the same match waits for its own authorization',
      () async {
    final matchA = _match('North', 'South', 45);
    await database.upsertMatch(matchA);
    final started = Completer<void>();
    final release = Completer<void>();
    var writes = 0;
    database.beforeMatchWriteForTest = (match) async {
      writes += 1;
      if (writes == 1) {
        started.complete();
        await release.future;
      }
    };
    final first = database.upsertMatch(_withHalf(matchA, 40));
    await started.future;
    final second = database.upsertMatch(_withHalf(matchA, 30));
    expect(writes, 1);
    expect(
      (await database.getMatch(matchA.matchId))!.settings.halfDurationSeconds,
      45 * 60,
    );
    release.complete();
    await first;
    await second;
    expect(writes, 2);
    expect(
      (await database.getMatch(matchA.matchId))!.settings.halfDurationSeconds,
      30 * 60,
    );
  });

  test('a failed write expires its authorization', () async {
    final matchA = _match('North', 'South', 45);
    final matchB = _match('East', 'West', 35);
    await database.upsertMatch(matchA);
    await database.upsertMatch(matchB);
    await _lockMatch(composition, identity, matchB);
    database.beforeMatchWriteForTest = (match) async {
      throw StateError('boom');
    };
    await expectLater(
      database.upsertMatch(_withHalf(matchA, 40)),
      throwsA(isA<ConfigurationFrozen>()),
    );
    expect(
      (await database.getMatch(matchA.matchId))!.settings.halfDurationSeconds,
      45 * 60,
    );
    await expectLater(
      database.upsertMatch(_withHalf(matchB, 20)),
      throwsA(isA<ConfigurationFrozen>()),
    );
    database.beforeMatchWriteForTest = null;
    await database.upsertMatch(_withHalf(matchA, 40));
    expect(
      (await database.getMatch(matchA.matchId))!.settings.halfDurationSeconds,
      40 * 60,
    );
    expect(
      (await database.getMatch(matchB.matchId))!.settings.halfDurationSeconds,
      35 * 60,
    );
  });

  test('a completed authorization cannot be reused later', () async {
    final isolated = LocalMatchDatabase.memory();
    Future<void> Function()? leaked;
    isolated.bindConfigurationCommit((match, persist) async {
      leaked = persist;
      await persist();
    });
    final match = _match('North', 'South', 45);
    await isolated.upsertMatch(match);
    await expectLater(
      leaked!(),
      throwsA(
        isA<ConfigurationFrozen>().having(
          (error) => error.reason,
          'reason',
          'authorization-expired',
        ),
      ),
    );
    final rules = MatchCompetitionRulesStore(temp);
    Future<void> Function()? leakedRules;
    rules.bindConfigurationCommit((matchId, value, ensureOnly, persist) async {
      leakedRules = persist;
      await persist();
    });
    await rules.ensureForMatch('match-rules');
    await expectLater(
      leakedRules!(),
      throwsA(
        isA<ConfigurationFrozen>().having(
          (error) => error.reason,
          'reason',
          'authorization-expired',
        ),
      ),
    );
    await isolated.close();
  });

  test('an unbound database writes nothing', () async {
    final bare = LocalMatchDatabase.memory();
    final match = _match('North', 'South', 45);
    await expectLater(
      bare.upsertMatch(match),
      throwsA(
        isA<ConfigurationFrozen>().having(
          (error) => error.reason,
          'reason',
          'boundary-unavailable',
        ),
      ),
    );
    expect(await bare.getMatch(match.matchId), isNull);
    final bareRules = MatchCompetitionRulesStore(temp);
    await expectLater(
      bareRules.ensureForMatch(match.matchId),
      throwsA(isA<ConfigurationFrozen>()),
    );
    await bare.close();
  });

  test('an interrupted rules replacement keeps the other match', () async {
    final matchB = _match('East', 'West', 35);
    const protected = CompetitionRulesContext(
      rulesetId: 'ifab',
      penaltyShootOutAfterMatchEnd: true,
    );
    await rulesStore.saveForMatch(matchB.matchId, protected);
    final fingerprint = rulesStore.fingerprintFor(protected);
    final primary = File('${temp.path}/${MatchCompetitionRulesStore.fileName}');
    final before = await primary.readAsBytes();
    rulesStore.failBeforeRulesReplaceForTest = () {
      throw StateError('interrupted');
    };
    await expectLater(
      rulesStore.saveForMatch(
        'match-a-rules',
        const CompetitionRulesContext(rulesetId: 'other'),
      ),
      throwsA(isA<ConfigurationFrozen>()),
    );
    expect(await primary.readAsBytes(), before);
    expect(
      File('${primary.path}.tmp').existsSync(),
      isTrue,
    );
    final reopened = MatchCompetitionRulesStore(temp);
    expect(
      (await reopened.readEvidence(matchB.matchId) as CompetitionRulesFound)
          .rules,
      protected,
    );
    expect(reopened.fingerprintFor(protected), fingerprint);
    expect(await reopened.readEvidence('match-a-rules'),
        isA<CompetitionRulesMissing>());
  });

  test('a failed read-back and a corrupt file do not replace protected rules',
      () async {
    final matchB = _match('East', 'West', 35);
    const protected = CompetitionRulesContext(
      rulesetId: 'ifab',
      penaltyShootOutAfterMatchEnd: true,
    );
    await rulesStore.saveForMatch(matchB.matchId, protected);
    final primary = File('${temp.path}/${MatchCompetitionRulesStore.fileName}');
    final before = await primary.readAsBytes();
    rulesStore.corruptRulesReadBackForTest = true;
    await expectLater(
      rulesStore.saveForMatch(
        'match-a-rules',
        const CompetitionRulesContext(rulesetId: 'other'),
      ),
      throwsA(isA<ConfigurationFrozen>()),
    );
    expect(await primary.readAsBytes(), before);
    await primary.writeAsString('{"match":', flush: true);
    expect(await rulesStore.readEvidence(matchB.matchId),
        isA<CompetitionRulesUncertain>());
    await expectLater(
      rulesStore.loadForMatch(matchB.matchId),
      throwsA(isA<CompetitionRulesUnreadable>()),
    );
    await expectLater(
      rulesStore.saveForMatch(matchB.matchId, protected),
      throwsA(isA<Exception>()),
    );
    expect(await primary.readAsString(), '{"match":');
  });

  test('uncertain rules refuse authority and leave the file untouched',
      () async {
    final matchB = _match('East', 'West', 35);
    await database.upsertMatch(matchB);
    await rulesStore.saveForMatch(
      matchB.matchId,
      const CompetitionRulesContext(rulesetId: 'ifab'),
    );
    final document = _document(matchB, identity);
    await composition.boundary.durableStore.saveWatchProvisionPrepared(
      WatchProvisionPhoneStage(
        matchId: document.matchId,
        canonical: document.canonical,
        contentHash: document.contentHash,
        stage: 'CONFIG_PREPARED',
        writerDeviceId: document.writerDeviceId,
        principalId: document.principalId,
      ),
    );
    rulesStore.readRulesTextForTest = () {
      throw const FileSystemException('unreadable');
    };
    final locked =
        await composition.boundary.durableStore.lockPreparedWatchAuthority(
      matchId: document.matchId,
      contentHash: document.contentHash,
      writerDeviceId: document.writerDeviceId,
      principalId: document.principalId,
    );
    expect(
        (locked as GenerationOneRootCommitFailure).reason, 'rules-uncertain');
    expect(
      await composition.boundary.durableStore
          .readGenerationOneAuthorityRoot(matchB.matchId),
      isNull,
    );
    expect(
      await composition.boundary.durableStore
          .readWatchConfigurationBinding(matchB.matchId),
      isNull,
    );
    final primary = File('${temp.path}/${MatchCompetitionRulesStore.fileName}');
    final bytes = await primary.readAsBytes();
    rulesStore.readRulesTextForTest = null;
    final reopened = MatchCompetitionRulesStore(temp);
    expect(
      (await reopened.readEvidence(matchB.matchId) as CompetitionRulesFound)
          .rules
          .rulesetId,
      'ifab',
    );
    expect(await primary.readAsBytes(), bytes);
  });

  test('rollback keeps a committed root and refuses a direct writer', () async {
    final matchB = _match('East', 'West', 35);
    await database.upsertMatch(matchB);
    expect(
      await composition.boundary.durableStore
          .readWatchConfigurationBinding(matchB.matchId),
      isNull,
    );
    await _lockMatch(composition, identity, matchB);
    final binding = await composition.boundary.durableStore
        .readWatchConfigurationBinding(matchB.matchId);
    composition.boundary.durableStore.abortWatchAuthorityCommitForTest = () {
      throw StateError('ambiguous');
    };
    final ambiguous = await _lockExisting(composition, identity, matchB);
    expect((ambiguous as GenerationOneRootCommitFailure).reason,
        contains('ambiguous'));
    await expectLater(
      database.upsertMatch(_withHalf(matchB, 20)),
      throwsA(isA<ConfigurationFrozen>()),
    );
    expect(
      (await database.getMatch(matchB.matchId))!.settings.halfDurationSeconds,
      35 * 60,
    );
    expect(
      (await composition.boundary.durableStore
              .readGenerationOneAuthorityRoot(matchB.matchId))
          ?.deviceId,
      watchInstallation,
    );
    expect(
      (await composition.boundary.durableStore
              .readWatchConfigurationBinding(matchB.matchId))
          ?.rulesFingerprint,
      binding?.rulesFingerprint,
    );
    final bare = LocalMatchDatabase(
      NativeDatabase(File('${temp.path}/matches.sqlite')),
    );
    await expectLater(
      bare.upsertMatch(_withHalf(matchB, 20)),
      throwsA(
        isA<ConfigurationFrozen>().having(
          (error) => error.reason,
          'reason',
          'boundary-unavailable',
        ),
      ),
    );
    expect(
      (await database.getMatch(matchB.matchId))!.settings.halfDurationSeconds,
      35 * 60,
    );
    await bare.close();
  });

  test('a rules file that disappears after authority stays uncertain',
      () async {
    final matchB = _match('East', 'West', 35);
    await database.upsertMatch(matchB);
    await rulesStore.ensureForMatch(matchB.matchId);
    await _lockMatch(composition, identity, matchB);
    final binding = await composition.boundary.durableStore
        .readWatchConfigurationBinding(matchB.matchId);
    expect(binding?.rulesExplicit, isTrue);
    final file = _rulesFile(temp);
    file.deleteSync();
    final again = await _lockExisting(composition, identity, matchB);
    expect((again as GenerationOneRootCommitFailure).reason, 'rules-uncertain');
    await expectLater(
      database.upsertMatch(matchB),
      throwsA(
        isA<ConfigurationFrozen>().having(
          (error) => error.reason,
          'reason',
          'rules-uncertain',
        ),
      ),
    );
    expect(file.existsSync(), isFalse);
    expect(
      (await composition.boundary.durableStore
              .readGenerationOneAuthorityRoot(matchB.matchId))
          ?.deviceId,
      watchInstallation,
    );
    expect(
      (await composition.boundary.durableStore
              .readWatchConfigurationBinding(matchB.matchId))
          ?.rulesFingerprint,
      binding?.rulesFingerprint,
    );
  });

  test('another match cannot recreate a missing protected rules entry',
      () async {
    final matchA = _match('North', 'South', 45);
    final matchB = _match('East', 'West', 35);
    await database.upsertMatch(matchA);
    await database.upsertMatch(matchB);
    await rulesStore.saveForMatch(
      matchA.matchId,
      const CompetitionRulesContext(rulesetId: 'ifab'),
    );
    await rulesStore.saveForMatch(
      matchB.matchId,
      const CompetitionRulesContext(
        rulesetId: 'cup',
        penaltyShootOutAfterMatchEnd: true,
      ),
    );
    await _lockMatch(composition, identity, matchB);
    final file = _rulesFile(temp);
    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    decoded.remove(matchB.matchId);
    final remaining = jsonEncode(decoded);
    file.writeAsStringSync(remaining);
    await expectLater(
      rulesStore.saveForMatch(
        matchA.matchId,
        const CompetitionRulesContext(rulesetId: 'other'),
      ),
      throwsA(
        isA<ConfigurationFrozen>().having(
          (error) => error.reason,
          'reason',
          'rules-uncertain',
        ),
      ),
    );
    expect(file.readAsStringSync(), remaining);
    expect(file.readAsStringSync(), isNot(contains(matchB.matchId)));
    expect(
      (await composition.boundary.durableStore
              .readGenerationOneAuthorityRoot(matchB.matchId))
          ?.deviceId,
      watchInstallation,
    );
  });

  test('a missing explicit default is not inferred as the unresolved default',
      () async {
    final matchB = _match('East', 'West', 35);
    final matchC = _match('City', 'Town', 30);
    await database.upsertMatch(matchB);
    await database.upsertMatch(matchC);
    await rulesStore.ensureForMatch(matchB.matchId);
    await _lockMatch(composition, identity, matchB);
    final binding = await composition.boundary.durableStore
        .readWatchConfigurationBinding(matchB.matchId);
    expect(
      binding?.rulesFingerprint,
      rulesStore.fingerprintFor(MatchCompetitionRulesStore.unresolvedDefault),
    );
    final file = _rulesFile(temp);
    file.writeAsStringSync('{}');
    final again = await _lockExisting(composition, identity, matchB);
    expect((again as GenerationOneRootCommitFailure).reason, 'rules-uncertain');
    await expectLater(
      rulesStore.saveForMatch(
        matchC.matchId,
        const CompetitionRulesContext(rulesetId: 'cup'),
      ),
      throwsA(isA<ConfigurationFrozen>()),
    );
    expect(file.readAsStringSync(), '{}');
    expect(await rulesStore.loadForMatch(matchB.matchId),
        MatchCompetitionRulesStore.unresolvedDefault);
    expect(
      (await composition.boundary.durableStore
              .readWatchConfigurationBinding(matchB.matchId))
          ?.rulesFingerprint,
      binding?.rulesFingerprint,
    );
  });

  test('a failed primary read-back is not a successful rules write', () async {
    final matchA = _match('North', 'South', 45);
    await database.upsertMatch(matchA);
    rulesStore.failPrimaryReadBackForTest = true;
    await expectLater(
      rulesStore.saveForMatch(
        matchA.matchId,
        const CompetitionRulesContext(rulesetId: 'other'),
      ),
      throwsA(
        isA<ConfigurationFrozen>().having(
          (error) => error.reason,
          'reason',
          contains('primary-read-back'),
        ),
      ),
    );
    expect(
      await composition.boundary.durableStore
          .readGenerationOneAuthorityRoot(matchA.matchId),
      isNull,
    );
    File('${_rulesFile(temp).path}.tmp').writeAsStringSync('{"planted":1}');
    final reopened = MatchCompetitionRulesStore(temp);
    expect(
      (await reopened.readEvidence(matchA.matchId) as CompetitionRulesFound)
          .rules
          .rulesetId,
      'other',
    );
    expect(
      File('${_rulesFile(temp).path}.tmp').readAsStringSync(),
      '{"planted":1}',
    );
  });

  test('a repeated authority request stays uncertain without rules evidence',
      () async {
    final matchB = _match('East', 'West', 35);
    await database.upsertMatch(matchB);
    await rulesStore.saveForMatch(
      matchB.matchId,
      const CompetitionRulesContext(rulesetId: 'cup'),
    );
    await _lockMatch(composition, identity, matchB);
    _rulesFile(temp).deleteSync();
    final first = await _lockExisting(composition, identity, matchB);
    final second = await _lockExisting(composition, identity, matchB);
    expect((first as GenerationOneRootCommitFailure).reason, 'rules-uncertain');
    expect(
        (second as GenerationOneRootCommitFailure).reason, 'rules-uncertain');
    expect(
      (await composition.boundary.durableStore
              .readGenerationOneAuthorityRoot(matchB.matchId))
          ?.deviceId,
      watchInstallation,
    );
  });
}

File _rulesFile(Directory temp) {
  return File('${temp.path}/${MatchCompetitionRulesStore.fileName}');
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

Future<void> _lockMatch(
  MatchApplicationComposition composition,
  PhoneCaptureIdentity identity,
  Match match,
) async {
  final document = _document(match, identity);
  await composition.boundary.durableStore.saveWatchProvisionPrepared(
    WatchProvisionPhoneStage(
      matchId: document.matchId,
      canonical: document.canonical,
      contentHash: document.contentHash,
      stage: 'CONFIG_PREPARED',
      writerDeviceId: document.writerDeviceId,
      principalId: document.principalId,
    ),
  );
  final locked = await _lockExisting(composition, identity, match);
  expect(locked, isA<GenerationOneRootCommitSuccess>());
}

Future<GenerationOneRootCommitResult> _lockExisting(
  MatchApplicationComposition composition,
  PhoneCaptureIdentity identity,
  Match match,
) {
  final document = _document(match, identity);
  return composition.boundary.durableStore.lockPreparedWatchAuthority(
    matchId: document.matchId,
    contentHash: document.contentHash,
    writerDeviceId: document.writerDeviceId,
    principalId: document.principalId,
  );
}
