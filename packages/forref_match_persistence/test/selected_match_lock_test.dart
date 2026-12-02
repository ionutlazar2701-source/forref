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
    final snapshot =
        await store.readSelectedAuthoritySnapshot(document.matchId);
    expect(snapshot.stage?.stage, 'PHONE_AUTHORITY_LOCKED');
    expect(snapshot.stage?.contentHash, document.contentHash);
    expect(snapshot.root?.deviceId, document.writerDeviceId);
    expect(snapshot.root?.principalId, document.principalId);
    expect(snapshot.binding?.contentHash, document.contentHash);
    expect(snapshot.binding?.rulesExplicit, isTrue);
    expect(snapshot.sportingRecords, isFalse);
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

  test('an unconfirmed commit is not an abort and replays one root', () async {
    final file = File('${temp.path}/unconfirmed.sqlite');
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
    store.failAfterWatchAuthorityCommitForTest = () {
      throw StateError('response-lost');
    };
    final lost = await store.lockSelectedMatchAuthority(
      matchId: document.matchId,
      contentHash: document.contentHash,
      writerDeviceId: document.writerDeviceId,
      principalId: document.principalId,
    );
    expect(
      (lost as GenerationOneRootCommitFailure).reason,
      contains('unconfirmed'),
    );
    expect(lost.reason, isNot(contains('aborted')));
    expect(
      (await store.readWatchProvisionStage(document.matchId))?.stage,
      'PHONE_AUTHORITY_LOCKED',
    );
    expect(
      (await store.readGenerationOneAuthorityRoot(document.matchId))?.deviceId,
      document.writerDeviceId,
    );
    store.failAfterWatchAuthorityCommitForTest = null;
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
    store.abortWatchAuthorityCommitForTest = () {
      throw StateError('before-commit');
    };
    final aborted = await store.lockSelectedMatchAuthority(
      matchId: document.matchId,
      contentHash: document.contentHash,
      writerDeviceId: document.writerDeviceId,
      principalId: document.principalId,
    );
    expect(
      (aborted as GenerationOneRootCommitFailure).reason,
      contains('aborted'),
    );
    expect(aborted.reason, isNot(contains('unconfirmed')));
    expect(
      (await store.readGenerationOneAuthorityRoot(document.matchId))?.deviceId,
      document.writerDeviceId,
    );
    expect(
      (await store.readWatchProvisionStage(document.matchId))?.stage,
      'PHONE_AUTHORITY_LOCKED',
    );
    await store.close();
    final sql = sqlite3.open(file.path);
    final count = sql.select(
      'SELECT COUNT(*) FROM generation_one_authority_roots WHERE match_id = ?',
      [document.matchId],
    );
    expect(count.first.columnAt(0), 1);
    sql.close();
  });

  test('every incompatible authority shape stays unchanged', () async {
    const cases = <({String stage, bool root, bool binding, String reason})>[
      (
        stage: 'CONFIG_PREPARED',
        root: true,
        binding: true,
        reason: 'authority-inconsistent',
      ),
      (
        stage: 'CONFIG_PREPARED',
        root: true,
        binding: false,
        reason: 'authority-inconsistent',
      ),
      (
        stage: 'CONFIG_PREPARED',
        root: false,
        binding: true,
        reason: 'authority-inconsistent',
      ),
      (
        stage: 'PHONE_AUTHORITY_LOCKED',
        root: false,
        binding: false,
        reason: 'authority-inconsistent',
      ),
      (
        stage: 'PHONE_AUTHORITY_LOCKED',
        root: true,
        binding: false,
        reason: 'authority-inconsistent',
      ),
      (
        stage: 'PHONE_AUTHORITY_LOCKED',
        root: false,
        binding: true,
        reason: 'authority-inconsistent',
      ),
      (
        stage: 'WATCH_ACTIVATED',
        root: false,
        binding: false,
        reason: 'stage',
      ),
      (
        stage: 'WATCH_ACTIVATED',
        root: true,
        binding: false,
        reason: 'stage',
      ),
      (
        stage: 'WATCH_ACTIVATED',
        root: false,
        binding: true,
        reason: 'stage',
      ),
      (
        stage: 'WATCH_ACTIVATED',
        root: true,
        binding: true,
        reason: 'stage',
      ),
    ];
    final document = _document();
    for (final item in cases) {
      final label = '${item.stage}-root-${item.root}-binding-${item.binding}';
      final file = File('${temp.path}/$label.sqlite');
      final prepared = SqliteDurableMatchStore.open(file);
      await prepared.saveWatchProvisionPrepared(_stage(document));
      await prepared.close();
      final sql = sqlite3.open(file.path);
      sql.execute(
        'UPDATE watch_provision_stages SET stage = ? WHERE match_id = ?',
        [item.stage, document.matchId],
      );
      if (item.root) {
        sql.execute(
          '''
          INSERT INTO generation_one_authority_roots (
            match_id, principal_id, device_id, generation
          ) VALUES (?, ?, ?, 1)
          ''',
          [document.matchId, document.principalId, document.writerDeviceId],
        );
      }
      if (item.binding) {
        sql.execute(
          '''
          INSERT INTO watch_configuration_bindings (
            match_id, content_hash, rules_fingerprint, rules_explicit
          ) VALUES (?, ?, 'rules-b', 1)
          ''',
          [document.matchId, document.contentHash],
        );
      }
      sql.close();
      final store = SqliteDurableMatchStore.open(file);
      store.observeConfiguration = (matchId, stage) async {
        return WatchConfigurationObservation(
          contentHash: document.contentHash,
          rulesFingerprint: 'rules-b',
          rulesExplicit: true,
        );
      };
      final beforeStage =
          (await store.readWatchProvisionStage(document.matchId))!;
      final beforeRoot =
          await store.readGenerationOneAuthorityRoot(document.matchId);
      final beforeBinding =
          await store.readWatchConfigurationBinding(document.matchId);
      final outcome = await store.lockSelectedMatchAuthority(
        matchId: document.matchId,
        contentHash: document.contentHash,
        writerDeviceId: document.writerDeviceId,
        principalId: document.principalId,
      );
      expect(
        (outcome as GenerationOneRootCommitFailure).reason,
        item.reason,
        reason: label,
      );
      final afterStage = await store.readWatchProvisionStage(document.matchId);
      final afterRoot =
          await store.readGenerationOneAuthorityRoot(document.matchId);
      final afterBinding =
          await store.readWatchConfigurationBinding(document.matchId);
      expect(afterStage?.stage, beforeStage.stage, reason: label);
      expect(afterStage?.canonical, beforeStage.canonical, reason: label);
      expect(afterRoot?.deviceId, beforeRoot?.deviceId, reason: label);
      expect(afterRoot?.principalId, beforeRoot?.principalId, reason: label);
      expect(afterBinding?.contentHash, beforeBinding?.contentHash,
          reason: label);
      expect(afterBinding?.rulesFingerprint, beforeBinding?.rulesFingerprint,
          reason: label);
      expect(afterBinding?.rulesExplicit, beforeBinding?.rulesExplicit,
          reason: label);
      await store.close();
    }
  });

  test('a valid locked shape replays without inserting another root', () async {
    final file = File('${temp.path}/replay-shape.sqlite');
    final prepared = SqliteDurableMatchStore.open(file);
    final document = _document();
    await prepared.saveWatchProvisionPrepared(_stage(document));
    await prepared.close();
    final sql = sqlite3.open(file.path);
    sql.execute(
      "UPDATE watch_provision_stages SET stage = 'PHONE_AUTHORITY_LOCKED' WHERE match_id = ?",
      [document.matchId],
    );
    sql.execute(
      '''
      INSERT INTO generation_one_authority_roots (
        match_id, principal_id, device_id, generation
      ) VALUES (?, ?, ?, 1)
      ''',
      [document.matchId, document.principalId, document.writerDeviceId],
    );
    sql.execute(
      '''
      INSERT INTO watch_configuration_bindings (
        match_id, content_hash, rules_fingerprint, rules_explicit
      ) VALUES (?, ?, 'rules-b', 1)
      ''',
      [document.matchId, document.contentHash],
    );
    sql.close();
    final store = SqliteDurableMatchStore.open(file);
    store.observeConfiguration = (matchId, stage) async {
      return WatchConfigurationObservation(
        contentHash: document.contentHash,
        rulesFingerprint: 'rules-b',
        rulesExplicit: true,
      );
    };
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
    await store.close();
    final checked = sqlite3.open(file.path);
    final roots = checked.select(
      'SELECT COUNT(*) FROM generation_one_authority_roots',
    );
    final bindings = checked.select(
      'SELECT COUNT(*) FROM watch_configuration_bindings',
    );
    expect(roots.first.columnAt(0), 1);
    expect(bindings.first.columnAt(0), 1);
    checked.close();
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
