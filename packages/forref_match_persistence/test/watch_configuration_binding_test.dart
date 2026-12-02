import 'dart:io';

import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:test/test.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('forref_config_bind_');
  });

  tearDown(() async {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('uncertain rules evidence refuses the lock and writes nothing',
      () async {
    final store =
        SqliteDurableMatchStore.open(File('${temp.path}/rules.sqlite'));
    await store.saveWatchProvisionPrepared(_stage());
    store.observeConfiguration = (matchId, stage) async {
      return const WatchConfigurationObservation(
        contentHash: 'hash-b',
        rulesFingerprint: '',
        rulesEvidenceAvailable: false,
      );
    };
    final locked = await store.lockPreparedWatchAuthority(
      matchId: 'match-b',
      contentHash: 'hash-b',
      writerDeviceId: 'watch-1',
      principalId: 'ref-1',
    );
    expect(
        (locked as GenerationOneRootCommitFailure).reason, 'rules-uncertain');
    expect(await store.readGenerationOneAuthorityRoot('match-b'), isNull);
    expect(await store.readWatchConfigurationBinding('match-b'), isNull);
    final admitted = await store.commitConfigurationChange(
      matchId: 'match-b',
      propose: (stage) async => const WatchConfigurationObservation(
        contentHash: 'hash-b',
        rulesFingerprint: 'rules-b',
        rulesEvidenceAvailable: false,
      ),
      apply: () async {},
    );
    expect((admitted as ConfigurationChangeRefused).reason, 'rules-uncertain');
    await store.close();
  });

  test('a lock without a live configuration observation writes nothing',
      () async {
    final store =
        SqliteDurableMatchStore.open(File('${temp.path}/none.sqlite'));
    await store.saveWatchProvisionPrepared(_stage());
    final locked = await store.lockPreparedWatchAuthority(
      matchId: 'match-b',
      contentHash: 'hash-b',
      writerDeviceId: 'watch-1',
      principalId: 'ref-1',
    );
    expect((locked as GenerationOneRootCommitFailure).reason,
        'configuration-unobserved');
    expect(await store.readGenerationOneAuthorityRoot('match-b'), isNull);
    expect(await store.readWatchConfigurationBinding('match-b'), isNull);
    expect((await store.readWatchProvisionStage('match-b'))?.stage,
        'CONFIG_PREPARED');
    await store.close();
  });

  test('stale, conflicting, and interrupted locks leave one consistent pair',
      () async {
    final file = File('${temp.path}/lock.sqlite');
    final store = SqliteDurableMatchStore.open(file);
    await store.saveWatchProvisionPrepared(_stage());
    await store
        .saveWatchProvisionPrepared(_stage(matchId: 'match-c', hash: 'hash-c'));
    store.observeConfiguration = (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: stage.contentHash,
        rulesFingerprint: 'rules-b',
      );
    };
    final stale = await store.lockPreparedWatchAuthority(
      matchId: 'match-b',
      contentHash: 'hash-stale',
      writerDeviceId: 'watch-1',
      principalId: 'ref-1',
    );
    expect((stale as GenerationOneRootCommitFailure).reason,
        'prepared watch provision does not match the lock');

    store.observeConfiguration = (matchId, stage) async {
      return const WatchConfigurationObservation(
        contentHash: 'hash-other',
        rulesFingerprint: 'rules-b',
      );
    };
    final drifted = await store.lockPreparedWatchAuthority(
      matchId: 'match-b',
      contentHash: 'hash-b',
      writerDeviceId: 'watch-1',
      principalId: 'ref-1',
    );
    expect((drifted as GenerationOneRootCommitFailure).reason,
        'stale-configuration');
    expect(await store.readGenerationOneAuthorityRoot('match-b'), isNull);

    store.observeConfiguration = (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: stage.contentHash,
        rulesFingerprint: 'rules-b',
      );
    };
    store.abortWatchAuthorityCommitForTest = () {
      throw StateError('interrupted');
    };
    final interrupted = await store.lockPreparedWatchAuthority(
      matchId: 'match-b',
      contentHash: 'hash-b',
      writerDeviceId: 'watch-1',
      principalId: 'ref-1',
    );
    expect((interrupted as GenerationOneRootCommitFailure).reason,
        contains('interrupted'));
    expect(await store.readGenerationOneAuthorityRoot('match-b'), isNull);
    expect(await store.readWatchConfigurationBinding('match-b'), isNull);
    store.abortWatchAuthorityCommitForTest = null;

    final first = store.lockPreparedWatchAuthority(
      matchId: 'match-b',
      contentHash: 'hash-b',
      writerDeviceId: 'watch-1',
      principalId: 'ref-1',
    );
    final second = store.lockPreparedWatchAuthority(
      matchId: 'match-b',
      contentHash: 'hash-b',
      writerDeviceId: 'watch-2',
      principalId: 'ref-1',
    );
    final results = await Future.wait([first, second]);
    expect(results[0], isA<GenerationOneRootCommitSuccess>());
    expect(results[1], isA<GenerationOneRootCommitFailure>());
    expect(
      (await store.readGenerationOneAuthorityRoot('match-b'))?.deviceId,
      'watch-1',
    );
    final binding = await store.readWatchConfigurationBinding('match-b');
    expect(binding?.contentHash, 'hash-b');
    expect(binding?.rulesFingerprint, 'rules-b');

    store.abortWatchAuthorityCommitForTest = () {
      throw StateError('ambiguous');
    };
    final retry = await store.lockPreparedWatchAuthority(
      matchId: 'match-b',
      contentHash: 'hash-b',
      writerDeviceId: 'watch-1',
      principalId: 'ref-1',
    );
    expect((retry as GenerationOneRootCommitFailure).reason,
        contains('ambiguous'));
    expect(
      (await store.readGenerationOneAuthorityRoot('match-b'))?.deviceId,
      'watch-1',
    );
    expect(
      (await store.readWatchConfigurationBinding('match-b'))?.rulesFingerprint,
      'rules-b',
    );
    await store.close();

    final reopened = SqliteDurableMatchStore.open(file);
    reopened.observeConfiguration = (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: stage.contentHash,
        rulesFingerprint: 'rules-b',
      );
    };
    final changed = await reopened.commitConfigurationChange(
      matchId: 'match-b',
      propose: (stage) async => const WatchConfigurationObservation(
        contentHash: 'hash-other',
        rulesFingerprint: 'rules-b',
      ),
      apply: () async {},
    );
    expect((changed as ConfigurationChangeRefused).reason, 'authority-frozen');
    final other = await reopened.commitConfigurationChange(
      matchId: 'match-c',
      propose: (stage) async => const WatchConfigurationObservation(
        contentHash: 'hash-c',
        rulesFingerprint: 'rules-c',
      ),
      apply: () async {},
    );
    expect(other, isA<ConfigurationChangeApplied>());
    expect(
      (await reopened.readWatchConfigurationBinding('match-b'))?.contentHash,
      'hash-b',
    );
    await reopened.close();
  });

  test('missing explicit rules evidence keeps the committed root', () async {
    final file = File('${temp.path}/explicit.sqlite');
    final store = SqliteDurableMatchStore.open(file);
    await store.saveWatchProvisionPrepared(_stage());
    store.observeConfiguration = (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: stage.contentHash,
        rulesFingerprint: 'rules-b',
        rulesExplicit: true,
      );
    };
    final locked = await store.lockPreparedWatchAuthority(
      matchId: 'match-b',
      contentHash: 'hash-b',
      writerDeviceId: 'watch-1',
      principalId: 'ref-1',
    );
    expect(locked, isA<GenerationOneRootCommitSuccess>());
    expect(
      (await store.readWatchConfigurationBinding('match-b'))?.rulesExplicit,
      isTrue,
    );
    store.observeConfiguration = (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: stage.contentHash,
        rulesFingerprint: 'rules-b',
      );
    };
    final again = await store.lockPreparedWatchAuthority(
      matchId: 'match-b',
      contentHash: 'hash-b',
      writerDeviceId: 'watch-1',
      principalId: 'ref-1',
    );
    expect((again as GenerationOneRootCommitFailure).reason, 'rules-uncertain');
    final admitted = await store.commitConfigurationChange(
      matchId: 'match-b',
      propose: (stage) async => const WatchConfigurationObservation(
        contentHash: 'hash-b',
        rulesFingerprint: 'rules-b',
      ),
      apply: () async => fail('missing rules evidence must not write'),
    );
    expect((admitted as ConfigurationChangeRefused).reason, 'rules-uncertain');
    expect(
      (await store.readGenerationOneAuthorityRoot('match-b'))?.deviceId,
      'watch-1',
    );
    expect(
      (await store.readWatchConfigurationBinding('match-b'))?.rulesFingerprint,
      'rules-b',
    );
    await store.close();
    final reopened = SqliteDurableMatchStore.open(file);
    expect(
      (await reopened.readWatchConfigurationBinding('match-b'))?.rulesExplicit,
      isTrue,
    );
    await reopened.close();
  });
}

WatchProvisionPhoneStage _stage({
  String matchId = 'match-b',
  String hash = 'hash-b',
}) {
  return WatchProvisionPhoneStage(
    matchId: matchId,
    canonical: '{"match":"$matchId"}',
    contentHash: hash,
    stage: 'CONFIG_PREPARED',
    writerDeviceId: 'watch-1',
    principalId: 'ref-1',
  );
}
