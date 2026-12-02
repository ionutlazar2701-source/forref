import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('forref_selected_lock_');
  });

  tearDown(() async {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('an explicit selected match locks once and replays the same root',
      () async {
    final file = File('${temp.path}/lock.sqlite');
    final store = SqliteDurableMatchStore.open(file);
    final document = _document();
    await store.saveWatchProvisionPrepared(_stage(document));
    store.observeConfiguration = (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: document.contentHash,
        rulesFingerprint: 'rules-b',
        rulesExplicit: true,
      );
    };
    final locked = await store.lockSelectedMatchAuthority(
      matchId: document.matchId,
      contentHash: document.contentHash,
      writerDeviceId: document.writerDeviceId,
      principalId: document.principalId,
    );
    expect(locked, isA<GenerationOneRootCommitSuccess>());
    expect(
      (await store.readWatchConfigurationBinding(document.matchId))
          ?.rulesExplicit,
      isTrue,
    );
    final replay = await store.lockSelectedMatchAuthority(
      matchId: document.matchId,
      contentHash: document.contentHash,
      writerDeviceId: document.writerDeviceId,
      principalId: document.principalId,
    );
    expect(
      (replay as GenerationOneRootCommitSuccess).diagnostics,
      'selected-lock-replay',
    );
    expect(
      (await store.readWatchProvisionStage(document.matchId))?.stage,
      'PHONE_AUTHORITY_LOCKED',
    );
    expect(
      (await store.readGenerationOneAuthorityRoot(document.matchId))?.deviceId,
      document.writerDeviceId,
    );
    await store.close();
  });

  test('inferred rules and a historical binding do not acquire admission',
      () async {
    final file = File('${temp.path}/rules.sqlite');
    final store = SqliteDurableMatchStore.open(file);
    final document = _document();
    await store.saveWatchProvisionPrepared(_stage(document));
    store.observeConfiguration = (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: document.contentHash,
        rulesFingerprint: 'rules-default',
      );
    };
    final inferred = await store.lockSelectedMatchAuthority(
      matchId: document.matchId,
      contentHash: document.contentHash,
      writerDeviceId: document.writerDeviceId,
      principalId: document.principalId,
    );
    expect(
      (inferred as GenerationOneRootCommitFailure).reason,
      'rules-not-explicit',
    );
    expect(
      await store.readGenerationOneAuthorityRoot(document.matchId),
      isNull,
    );
    expect(
      await store.lockPreparedWatchAuthority(
        matchId: document.matchId,
        contentHash: document.contentHash,
        writerDeviceId: document.writerDeviceId,
        principalId: document.principalId,
      ),
      isA<GenerationOneRootCommitSuccess>(),
    );
    expect(
      (await store.readWatchConfigurationBinding(document.matchId))
          ?.rulesExplicit,
      isFalse,
    );
    store.observeConfiguration = (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: document.contentHash,
        rulesFingerprint: 'rules-b',
        rulesExplicit: true,
      );
    };
    final historical = await store.lockSelectedMatchAuthority(
      matchId: document.matchId,
      contentHash: document.contentHash,
      writerDeviceId: document.writerDeviceId,
      principalId: document.principalId,
    );
    expect(
      (historical as GenerationOneRootCommitFailure).reason,
      'rules-not-explicit',
    );
    expect(
      (await store.readWatchConfigurationBinding(document.matchId))
          ?.rulesExplicit,
      isFalse,
    );
    await store.close();
  });

  test('a later stage and sporting history are not rewritten', () async {
    final file = File('${temp.path}/stage.sqlite');
    final store = SqliteDurableMatchStore.open(file);
    final document = _document();
    await store.saveWatchProvisionPrepared(_stage(document));
    store.observeConfiguration = (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: document.contentHash,
        rulesFingerprint: 'rules-b',
        rulesExplicit: true,
      );
    };
    expect(
      await store.lockSelectedMatchAuthority(
        matchId: document.matchId,
        contentHash: document.contentHash,
        writerDeviceId: document.writerDeviceId,
        principalId: document.principalId,
      ),
      isA<GenerationOneRootCommitSuccess>(),
    );
    await store.close();
    final sql = sqlite3.open(file.path);
    sql.execute(
      "UPDATE watch_provision_stages SET stage = 'WATCH_ACTIVATED' WHERE match_id = ?",
      [document.matchId],
    );
    sql.close();
    final reopened = SqliteDurableMatchStore.open(file);
    reopened.observeConfiguration = (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: document.contentHash,
        rulesFingerprint: 'rules-b',
        rulesExplicit: true,
      );
    };
    final later = await reopened.lockSelectedMatchAuthority(
      matchId: document.matchId,
      contentHash: document.contentHash,
      writerDeviceId: document.writerDeviceId,
      principalId: document.principalId,
    );
    expect((later as GenerationOneRootCommitFailure).reason, 'stage');
    expect(
      (await reopened.readWatchProvisionStage(document.matchId))?.stage,
      'WATCH_ACTIVATED',
    );
    await reopened.close();

    final historyFile = File('${temp.path}/history.sqlite');
    final prepared = SqliteDurableMatchStore.open(historyFile);
    await prepared.saveWatchProvisionPrepared(_stage(document));
    await prepared.close();
    final planted = sqlite3.open(historyFile.path);
    planted.execute(
      '''
      INSERT INTO committed_match_records (
        record_id, match_id, origin_device_id, origin_sequence, record_json
      ) VALUES ('record-1', ?, 'phone', 1, '{}')
      ''',
      [document.matchId],
    );
    planted.close();
    final blocked = SqliteDurableMatchStore.open(historyFile);
    blocked.observeConfiguration = (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: document.contentHash,
        rulesFingerprint: 'rules-b',
        rulesExplicit: true,
      );
    };
    final refused = await blocked.lockSelectedMatchAuthority(
      matchId: document.matchId,
      contentHash: document.contentHash,
      writerDeviceId: document.writerDeviceId,
      principalId: document.principalId,
    );
    expect(
      (refused as GenerationOneRootCommitFailure).reason,
      'existing phone-authoritative history',
    );
    expect(
        await blocked.readGenerationOneAuthorityRoot(document.matchId), isNull);
    expect(
      (await blocked.readWatchProvisionStage(document.matchId))?.stage,
      'CONFIG_PREPARED',
    );
    await blocked.close();
  });

  test('an aborted lock is re-read and does not leave a root', () async {
    final file = File('${temp.path}/abort.sqlite');
    final store = SqliteDurableMatchStore.open(file);
    final document = _document();
    await store.saveWatchProvisionPrepared(_stage(document));
    store.observeConfiguration = (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: document.contentHash,
        rulesFingerprint: 'rules-b',
        rulesExplicit: true,
      );
    };
    store.abortWatchAuthorityCommitForTest = () {
      throw StateError('ambiguous');
    };
    final aborted = await store.lockSelectedMatchAuthority(
      matchId: document.matchId,
      contentHash: document.contentHash,
      writerDeviceId: document.writerDeviceId,
      principalId: document.principalId,
    );
    expect((aborted as GenerationOneRootCommitFailure).reason,
        contains('ambiguous'));
    expect(
        await store.readGenerationOneAuthorityRoot(document.matchId), isNull);
    store.abortWatchAuthorityCommitForTest = null;
    expect(
      await store.lockSelectedMatchAuthority(
        matchId: document.matchId,
        contentHash: document.contentHash,
        writerDeviceId: document.writerDeviceId,
        principalId: document.principalId,
      ),
      isA<GenerationOneRootCommitSuccess>(),
    );
    final again = await store.lockSelectedMatchAuthority(
      matchId: document.matchId,
      contentHash: document.contentHash,
      writerDeviceId: document.writerDeviceId,
      principalId: document.principalId,
    );
    expect(again, isA<GenerationOneRootCommitSuccess>());
    expect(
      (await store.readGenerationOneAuthorityRoot(document.matchId))?.deviceId,
      document.writerDeviceId,
    );
    await store.close();
  });
}

WatchProvisionDocument _document() {
  return WatchProvisionDocument(
    matchId: 'match-b',
    principalId: 'ref-1',
    writerDeviceId: '22222222-2222-4222-8222-222222222222',
    homeTeamId: 'team-east',
    homeName: 'East',
    awayTeamId: 'team-west',
    awayName: 'West',
    halfDurationMs: 35 * 60 * 1000,
    provisionVersion: 1,
  );
}

WatchProvisionPhoneStage _stage(WatchProvisionDocument document) {
  return WatchProvisionPhoneStage(
    matchId: document.matchId,
    canonical: document.canonical,
    contentHash: document.contentHash,
    stage: 'CONFIG_PREPARED',
    writerDeviceId: document.writerDeviceId,
    principalId: document.principalId,
  );
}
