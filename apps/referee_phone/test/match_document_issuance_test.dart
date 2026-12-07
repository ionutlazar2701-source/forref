import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/infrastructure/match_memory/match_configuration_boundary.dart';
import 'package:referee_phone/match/new_match.dart';
import 'package:referee_phone/officiate/minimal_watch_association.dart';
import 'package:referee_phone/officiate/verified_assignment_store.dart';
import 'package:referee_phone/officiate/visual_watch_pairing.dart';
import 'package:referee_phone/officiate/watch_match_transfer.dart';
import 'package:referee_phone/officiate/watch_pairing_session.dart';
import 'package:referee_phone/officiate/watch_provision_debug_bridge.dart';
import 'package:sqlite3/sqlite3.dart';

const issuer = '11111111-1111-4111-8111-111111111111';
const watch = '22222222-2222-4222-8222-222222222222';
const otherWatch = '33333333-3333-4333-8333-333333333333';
const association = '44444444-4444-4444-8444-444444444444';
const principal = 'referee-Ș';
const cupRules = CompetitionRulesContext(
  rulesetId: 'cup',
  additionalPlayingPhase: AdditionalPlayingPhaseDisposition.noneRequired,
  penaltyShootOutAfterMatchEnd: true,
);
final now = DateTime.utc(2026, 12, 6);

void main() {
  late Directory root;
  late File setupFile;
  late MatchApplicationComposition composition;
  late LocalMatchDatabase db;
  late MatchCompetitionRulesStore rules;

  Future<void> open() async {
    composition = await MatchApplicationComposition.open(storageRoot: root);
    db = LocalMatchDatabase(NativeDatabase(setupFile));
    rules = MatchCompetitionRulesStore(root);
    MatchConfigurationBoundary(
      database: db,
      store: composition.boundary.durableStore,
      rulesStore: rules,
      storageRoot: root,
      localIssuerInstallationId: issuer,
      localPrincipalId: principal,
    ).bind();
  }

  Future<void> reopen() async {
    await db.close();
    await composition.close();
    await open();
  }

  setUp(() async {
    root = Directory.systemTemp.createTempSync('forref-mdl03-');
    setupFile = File('${root.path}/setup.sqlite');
    await open();
  });

  tearDown(() async {
    await db.close();
    await composition.close();
    root.deleteSync(recursive: true);
  });

  void sql(void Function(Database raw) body) {
    final raw = sqlite3.open(setupFile.path);
    try {
      body(raw);
    } finally {
      raw.close();
    }
  }

  Future<void> pair({String recipient = watch, String id = association}) async {
    expect(
        DeviceAssociationStore(root).commit(DeviceAssociationRecord(
          associationId: id,
          phoneInstallationId: issuer,
          watchInstallationId: recipient,
          paired: true,
        )),
        isTrue);
  }

  Future<void> pairLegacy() async {
    final fixture = newLocalMatch(now).copyWith(
      teams: const Teams(
        home: Team(teamId: pairHomeTeamId, name: 'Pair Home'),
        away: Team(teamId: pairAwayTeamId, name: 'Pair Away'),
      ),
    );
    await db.upsertMatch(fixture);
    final document = documentForSavedMatch(
      match: fixture,
      principalId: principal,
      installationId: watch,
    )!;
    final prepared = await composition.boundary.prepareWatchOperatedMatch(
      canonicalMessage: document.canonical,
      phoneOriginDeviceId: issuer,
    );
    expect(prepared.state, WatchProvisionState.configPrepared);
    final digest = candidateDigestV2Bytes(
      platformBytesV2('00112233445566778899aabbccddeeff')!,
    );
    await composition.boundary.durableStore.observeWatchWitness(
      matchId: fixture.matchId,
      principalId: principal,
      installationId: watch,
      requestId: '55555555-5555-4555-8555-555555555555',
      digest: digest,
      digestVersion: watchCandidateDigestVersionV2,
      sourceBuilds: 'mdl03-test',
    );
    expect(
      (await composition.boundary.durableStore
              .readWatchIdentityProjection(fixture.matchId))
          .eligibleDigest,
      isNotNull,
    );
  }

  Future<Match> draft(String label, int minutes) async {
    final initial = await db.createMatchDraft(now);
    final configured = initial.copyWith(
      teams: Teams(
        home: initial.teams.home.copyWith(name: '$label Home'),
        away: initial.teams.away.copyWith(name: '$label Away'),
      ),
      settings: MatchSettings(halfDurationSeconds: minutes * 60),
    );
    await db.upsertMatch(configured);
    return configured;
  }

  Future<MatchDocumentV1> issue(
    String id, {
    String recipient = watch,
    String authority = principal,
    String from = issuer,
    String pairing = association,
  }) =>
      db.issueMatchDocument(
        matchId: id,
        recipientInstallationId: recipient,
        principalId: authority,
        issuerInstallationId: from,
        associationId: pairing,
      );

  test('creation commits UUID, editable configuration and empty origin',
      () async {
    final initial = await db.createMatchDraft(now);
    final id = initial.matchId;
    expect(
        id,
        matches(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'));
    // Both Watch registry and assignment paths use this constraint.
    expect(id, matches(r'^[A-Za-z0-9-]{8,80}$'));
    await reopen();
    final origin = (await db.readMatchDocumentOrigin(id))!;
    expect(origin.originSequence, 0);
    expect(origin.sportingRecordCount, 0);
    expect(origin.issuanceBinding, isNull);
    expect(await db.readIssuedMatchDocument(id), isNull);
    expect(await rules.loadForMatch(id),
        MatchCompetitionRulesStore.unresolvedDefault);
    final stored = (await db.getMatch(id))!;
    await db.upsertMatch(stored.copyWith(
      settings: const MatchSettings(halfDurationSeconds: 30 * 60),
    ));
    await rules.saveForMatch(id, cupRules);
    expect(await rules.loadForMatch(id), cupRules);
    expect(
        File('${root.path}/${MatchCompetitionRulesStore.fileName}')
            .existsSync(),
        isFalse);
    expect((await db.getMatch(id))!.settings.halfDurationSeconds, 1800);
    expect(await composition.boundary.durableStore.readCommittedForMatch(id),
        isEmpty);
    expect((await db.getMatch(id))!.events, isEmpty);
  });

  test(
      'issuance validates pairing and freezes all v2 fields; exact replay after reopen',
      () async {
    final initial = await draft('North', 45);
    final configured = initial.copyWith(
        squads: const Squads(
      home: TeamSquad(players: [
        Player(
            playerId: 'starter',
            name: 'Șerban',
            shirtNumber: 7,
            role: PlayerRole.starter),
      ]),
    ));
    await db.upsertMatch(configured);
    await rules.saveForMatch(initial.matchId, cupRules);
    await pairLegacy(); // Eligible legacy witness is not a device association.
    await expectLater(
        issue(initial.matchId), throwsA(_frozen('document-pairing')));
    final historical = VisualPairStore(root);
    expect(
        historical.commit((
          tuple: (
            sessionId: association,
            phoneInstallationId: issuer,
            watchInstallationId: watch,
            code: 'F7K2Z',
          ),
          mode: VisualPairMode.pair,
        )),
        isTrue);
    final historicalBytes = historical.file.readAsBytesSync();
    await expectLater(
        issue(initial.matchId), throwsA(_frozen('document-pairing')));
    await pair();
    expect(historical.file.readAsBytesSync(), historicalBytes);
    await expectLater(issue(initial.matchId, recipient: otherWatch),
        throwsA(_frozen('document-pairing')));
    await expectLater(issue(initial.matchId, authority: 'other'),
        throwsA(_frozen('document-pairing')));
    await expectLater(issue(initial.matchId, from: otherWatch),
        throwsA(_frozen('document-issuer')));
    final document = await issue(initial.matchId);
    final header =
        parseAssignmentEnvelopeV2(document.headerCanonical).document!;
    expect(header.homeName, 'North Home');
    expect(header.recipientInstallationId, watch);
    expect(header.halfDurationMs, 2700000);
    expect(header.competitionRules, cupRules);
    expect(header.participants!.single.name, 'Șerban');
    expect(header.participants!.single.role, 'starter');
    expect((await db.readMatchDocumentOrigin(initial.matchId))!.issuanceBinding,
        configurationReceiptBindingsV1(document.headerCanonical, issuer));
    await expectLater(
      db.upsertMatch(configured.copyWith(squads: const Squads())),
      throwsA(_frozen('document-frozen')),
    );
    await expectLater(
      rules.saveForMatch(
          initial.matchId, MatchCompetitionRulesStore.unresolvedDefault),
      throwsA(_frozen('document-frozen')),
    );
    await rules.ensureForMatch(initial.matchId);
    await reopen();
    final replay = await issue(initial.matchId);
    expect(replay.canonical, document.canonical);
    expect(replay.genesis.assignmentHash, document.genesis.assignmentHash);
    expect(replay.genesis.genesisHash, document.genesis.genesisHash);
    expect(replay.documentHash, document.documentHash);
    const newPair = '66666666-6666-4666-8666-666666666666';
    await pair(recipient: otherWatch, id: newPair);
    await expectLater(
      issue(initial.matchId, recipient: otherWatch, pairing: newPair),
      throwsA(_frozen('document-issuance-conflict')),
    );
    expect((await db.readIssuedMatchDocument(initial.matchId))!.canonical,
        document.canonical);
    expect(
        await composition.boundary.durableStore
            .readCommittedForMatch(initial.matchId),
        isEmpty);
    expect(
        await composition.boundary.durableStore
            .readGenerationOneAuthorityRoot(initial.matchId),
        isNull);
  });

  test('an earlier configuration edit completes before the seal', () async {
    await pair();
    final match = await draft('A', 45);
    final entered = Completer<void>();
    final release = Completer<void>();
    db.beforeMatchWriteForTest = (_) async {
      entered.complete();
      await release.future;
    };
    final edit = db.upsertMatch(match.copyWith(
      settings: const MatchSettings(halfDurationSeconds: 35 * 60),
    ));
    await entered.future;
    final issuing = issue(match.matchId);
    release.complete();
    await edit;
    final issued = await issuing;
    expect(
        parseAssignmentEnvelopeV2(issued.headerCanonical)
            .document!
            .halfDurationMs,
        2100000);
  });

  test(
      'seal beats competing edits, is invisible until commit and isolates A45/B35/C30',
      () async {
    await pair();
    final a = await draft('A', 45);
    final b = await draft('B', 35);
    final c = await draft('C', 30);
    final entered = Completer<void>();
    final release = Completer<void>();
    db.beforeDocumentSealCommitForTest = () async {
      entered.complete();
      await release.future;
    };
    final sealing = issue(a.matchId);
    await entered.future;
    final edit = expectLater(
      db.upsertMatch(
          a.copyWith(settings: const MatchSettings(halfDurationSeconds: 60))),
      throwsA(_frozen('document-frozen')),
    );
    final ruleEdit = expectLater(rules.saveForMatch(a.matchId, cupRules),
        throwsA(_frozen('document-frozen')));
    try {
      sql((raw) {
        expect(raw.select('SELECT * FROM issued_match_documents'), isEmpty);
        final origin = raw.select(
          'SELECT issuance_binding FROM match_document_origins WHERE match_id = ?',
          [a.matchId],
        ).single;
        expect(origin['issuance_binding'], isNull);
      });
    } finally {
      release.complete();
    }
    final issuedA = await sealing;
    await Future.wait([edit, ruleEdit]);
    db.beforeDocumentSealCommitForTest = null;
    await rules.saveForMatch(b.matchId, cupRules);
    final issued = [
      issuedA,
      ...await Future.wait([issue(b.matchId), issue(c.matchId)])
    ];
    expect(issued.map((doc) => doc.genesis.matchId),
        [a.matchId, b.matchId, c.matchId]);
    expect(
      issued.map((doc) => parseAssignmentEnvelopeV2(doc.headerCanonical)
          .document!
          .halfDurationMs),
      [2700000, 2100000, 1800000],
    );
    expect(issued.map((doc) => doc.documentHash).toSet(), hasLength(3));
    expect(await rules.loadForMatch(b.matchId), cupRules);
    expect(await rules.loadForMatch(a.matchId),
        MatchCompetitionRulesStore.unresolvedDefault);
  });

  test('interrupted origin insert rolls back setup, with no orphan on restart',
      () async {
    await db.listNewestFirst(); // Open and migrate before installing a fault.
    sql((raw) => raw.execute('''
      CREATE TRIGGER stop_origin BEFORE INSERT ON match_document_origins
      BEGIN SELECT RAISE(ABORT, 'origin write interrupted'); END
    '''));
    await expectLater(
        db.createMatchDraft(now), throwsA(isA<SqliteException>()));
    await reopen();
    expect(await db.listNewestFirst(), isEmpty);
    sql((raw) {
      expect(raw.select('SELECT * FROM match_document_origins'), isEmpty);
      raw.execute('DROP TRIGGER stop_origin');
    });
    final retry = await db.createMatchDraft(now);
    expect(
        (await db.readMatchDocumentOrigin(retry.matchId))?.sportingRecordCount,
        0);
  });

  test('failed payload insert and precommit cut both roll back the freeze',
      () async {
    await pair();
    final a = await draft('A', 45);
    sql((raw) => raw.execute('''
      CREATE TRIGGER stop_payload BEFORE INSERT ON issued_match_documents
      BEGIN SELECT RAISE(ABORT, 'payload write interrupted'); END
    '''));
    await expectLater(issue(a.matchId), throwsA(isA<SqliteException>()));
    sql((raw) => raw.execute('DROP TRIGGER stop_payload'));
    db.beforeDocumentSealCommitForTest =
        () async => throw StateError('cut before commit');
    await expectLater(issue(a.matchId), throwsStateError);
    await reopen();
    expect(await db.readIssuedMatchDocument(a.matchId), isNull);
    expect(
        (await db.readMatchDocumentOrigin(a.matchId))!.issuanceBinding, isNull);
    await rules.saveForMatch(a.matchId, cupRules);
    final retry = await issue(a.matchId);
    expect(
        parseAssignmentEnvelopeV2(retry.headerCanonical)
            .document!
            .competitionRules,
        cupRules);
  });

  test(
      'missing or altered issued bytes with surviving evidence cannot regenerate the seal',
      () async {
    await pair();
    final a = await draft('A', 45);
    final b = await draft('B', 35);
    final c = await draft('C', 30);
    final sealed = await issue(a.matchId);
    final sealedB = await issue(b.matchId);
    final sealedC = await issue(c.matchId);
    sql((raw) {
      raw.execute(
          'DELETE FROM issued_match_documents WHERE match_id = ?', [a.matchId]);
      raw.execute(
          'UPDATE issued_match_documents SET canonical = ? WHERE match_id = ?',
          [sealed.canonical, b.matchId]);
      raw.execute(
          'DELETE FROM match_document_origins WHERE match_id = ?', [c.matchId]);
    });
    await reopen();
    await expectLater(
        issue(a.matchId), throwsA(_frozen('document-seal-incomplete')));
    await expectLater(db.readIssuedMatchDocument(a.matchId),
        throwsA(_frozen('document-seal-incomplete')));
    await expectLater(
        issue(b.matchId), throwsA(_frozen('document-seal-invalid')));
    await expectLater(
        issue(c.matchId), throwsA(_frozen('document-seal-incomplete')));
    await expectLater(db.upsertMatch(a), throwsA(_frozen('document-frozen')));
    await expectLater(db.upsertMatch(c), throwsA(_frozen('rules-uncertain')));
    await expectLater(rules.saveForMatch(b.matchId, cupRules),
        throwsA(_frozen('document-frozen')));
    expect((await db.readMatchDocumentOrigin(a.matchId))!.issuanceBinding,
        contains(sealed.documentHash));
    expect((await db.readMatchDocumentOrigin(b.matchId))!.issuanceBinding,
        contains(sealedB.documentHash));
    sql((raw) {
      expect(
        raw.select(
            'SELECT canonical FROM issued_match_documents WHERE match_id = ?',
            [c.matchId]).single['canonical'],
        sealedC.canonical,
      );
    });
  });

  test(
      'schema upgrade leaves historical identifiers and records on the legacy route',
      () async {
    final seed = newLocalMatch(now);
    final historical = Match(
      matchId: 'legacy-match-001',
      status: seed.status,
      createdAt: seed.createdAt,
      updatedAt: seed.updatedAt,
      date: seed.date,
      teams: seed.teams,
      settings: seed.settings,
      periods: seed.periods,
      currentState: seed.currentState,
      score: seed.score,
    );
    await db.upsertMatch(historical);
    await db.close();
    sql((raw) {
      raw.execute('DROP TABLE issued_match_documents');
      raw.execute('DROP TABLE match_document_origins');
      raw.execute('PRAGMA user_version = 1');
    });
    await composition.close();
    await open();
    expect(await db.getMatch(historical.matchId), isNotNull);
    expect(await db.hasMatchDocumentScope(historical.matchId), isFalse);
    expect(await db.readMatchDocumentOrigin(historical.matchId), isNull);
    final draft = await db.createMatchDraft(now);
    expect(await db.hasMatchDocumentScope(draft.matchId), isTrue);
  });

  test(
      'retained legacy evidence is not retrofitted and new scope cannot export through legacy',
      () async {
    await pair();
    final historical = newLocalMatch(now).copyWith(
      teams: const Teams(
        home: Team(teamId: 'legacy-home', name: 'Legacy Home'),
        away: Team(teamId: 'legacy-away', name: 'Legacy Away'),
      ),
    );
    await db.upsertMatch(historical);
    final legacySupply = assignmentEnvelopeForMatch(
      match: historical,
      principalId: principal,
      recipientInstallationId: watch,
      rules: const CompetitionRulesMissing(),
    ) as AssignmentSupplied;
    expect(VerifiedAssignmentStore(root).commit(legacySupply.envelope),
        isA<AssignmentCommitted>());
    await expectLater(
        issue(historical.matchId), throwsA(_frozen('document-origin')));
    expect(await db.readMatchDocumentOrigin(historical.matchId), isNull);
    expect(VerifiedAssignmentStore(root).find(historical.matchId)?.canonical,
        legacySupply.envelope.canonical);

    final a = await draft('A', 45);
    final path =
        '${root.path}/${VerifiedAssignmentStore.fileNameFor(a.matchId)}';
    File('$path.tmp').writeAsStringSync('interrupted legacy offer');
    await expectLater(
        issue(a.matchId), throwsA(_frozen('document-legacy-evidence')));
    expect(await db.readIssuedMatchDocument(a.matchId), isNull);
    expect(File('$path.tmp').readAsStringSync(), 'interrupted legacy offer');
    final bridge = WatchProvisionDebugBridge(
      boundary: composition.boundary,
      phoneOriginDeviceId: issuer,
      port: 0,
      correlationFile: File('${root.path}/$transferWatchCorrelationName'),
    );
    addTearDown(bridge.stop);
    final result = await sendMatchToWatch(
      storageRoot: root,
      database: db,
      boundary: composition.boundary,
      phoneOriginDeviceId: issuer,
      principalId: principal,
      match: a,
      transferBridge: bridge,
    );
    expect(result.status, 'match-document-local');
    expect(bridge.isListening, isFalse);
    final legacy = documentForSavedMatch(
        match: a, principalId: principal, installationId: watch)!;
    final refused = await composition.boundary.prepareWatchOperatedMatch(
      canonicalMessage: legacy.canonical,
      phoneOriginDeviceId: issuer,
    );
    expect(refused.reason, 'match-document-local');
    expect(
        await bridge.start(a.matchId), WatchProvisionBridgeDisposition.refused);
    expect(File(path).existsSync(), isFalse);
  });
}

Matcher _frozen(String reason) => isA<ConfigurationFrozen>()
    .having((error) => error.reason, 'reason', contains(reason));
