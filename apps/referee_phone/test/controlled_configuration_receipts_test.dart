import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forref_match_core/forref_match_core.dart';
import 'package:referee_phone/officiate/controlled_configuration_receipts.dart';
import 'package:sqlite3/sqlite3.dart';

const requestA = '00000000-0000-4000-8000-000000000001';
const requestB = '00000000-0000-4000-8000-000000000002';
const fresh = '00000000-0000-4000-8000-000000000003';
const otherMatch = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';

void main() {
  late Directory root;
  late _ReceiptStore store;
  late _TestTrust trust;
  late ControlledConfigurationReceiptReceiver phone;
  late MatchDocumentV1 a45;
  late MatchDocumentV1 b35;
  late String issuer;

  String bindings(MatchDocumentV1 document) =>
      configurationReceiptBindingsV1(document.headerCanonical, issuer)!;
  ConfigurationReceiptRequest request(String id, MatchDocumentV1 document) =>
      ConfigurationReceiptRequest(
        requestId: id,
        matchId: document.genesis.matchId,
        bindings: bindings(document),
      );
  Future<ConfigurationReceiptResult> deliver(ConfigurationReceiptRequest r) =>
      phone.receive(r, trust.proofFor(r));

  void open() {
    store = _ReceiptStore('${root.path}/controlled.sqlite');
    trust = _TestTrust();
    phone = ControlledConfigurationReceiptReceiver(
      store: store,
      verify: trust.verify,
    );
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('forref-receipts-');
    final fixture = jsonDecode(File(
      '../forref_watch_zepp/test/fixtures/mdl_02_match_document.json',
    ).readAsStringSync()) as Map;
    issuer = fixture['issuerInstallationId'] as String;
    final header = fixture['vectors'][2]['headerCanonical'] as String;
    a45 = buildMatchDocumentV1(header)!;
    b35 = buildMatchDocumentV1(header
        .replaceFirst(a45.genesis.matchId, otherMatch)
        .replaceFirst('2700000', '2100000'))!;
    open();
    store.seed(a45, issuer);
    store.seed(b35, issuer);
  });

  tearDown(() {
    store.db.close();
    root.deleteSync(recursive: true);
  });

  test('lost ACK and phone restart recover the same durable receipt', () async {
    final first = request(requestA, a45);
    final oldContextProof = trust.proofFor(first);
    expect(store.count, 0); // Drop before delivery.
    final accepted = await phone.receive(first, oldContextProof);
    expect(accepted, isA<ConfigurationReceiptConfirmed>());
    expect(store.count, 1); // Drop the reply after commit.
    expect(
        (await deliver(first) as ConfigurationReceiptConfirmed)
            .request
            .bindings,
        first.bindings);
    expect(store.count, 1);
    store.db.close();
    open();
    expect(await phone.receive(first, oldContextProof), _reason('trust'));
    final retry = request(fresh, a45);
    final replay = await deliver(retry) as ConfigurationReceiptConfirmed;
    expect(replay.request.requestId, fresh);
    expect(replay.request.bindings, first.bindings);
    expect(replay.request.bindings, isNot(contains(fresh)));
    expect(store.count, 1);
    expect(store.issuedBytes(a45.genesis.matchId), a45.canonical);
    expect(store.issuedBytes(b35.genesis.matchId), b35.canonical);
  });

  test('separately verified peers cannot reuse an outstanding ID for B35',
      () async {
    final entered = Completer<void>();
    final resume = Completer<void>();
    store.beforeTransaction = (scope) async {
      if (scope != a45.genesis.matchId) return;
      if (!entered.isCompleted) entered.complete();
      await resume.future;
    };
    final a = request(requestA, a45);
    final running = deliver(a);
    await entered.future;
    final duplicate = deliver(a);
    try {
      expect(
          await deliver(request(requestA, b35)), _reason('request-conflict'));
      expect(await deliver(request(requestB, b35)),
          isA<ConfigurationReceiptConfirmed>());
      expect(store.count, 1);
    } finally {
      resume.complete();
    }
    expect(await running, isA<ConfigurationReceiptConfirmed>());
    expect(await duplicate, isA<ConfigurationReceiptConfirmed>());
    expect(store.count, 2);
    expect(store.row(a.matchId), bindings(a45));
    expect(store.row(b35.genesis.matchId), bindings(b35));
  });

  test('request ID stays reserved while independent proof is pending',
      () async {
    final entered = Completer<void>();
    final resume = Completer<void>();
    final a = request(requestA, a45);
    final proof = trust.proofFor(a);
    phone = ControlledConfigurationReceiptReceiver(
      store: store,
      verify: (r, evidence) async {
        if (identical(evidence, proof)) {
          entered.complete();
          await resume.future;
        }
        return trust.verify(r, evidence);
      },
    );
    final running = phone.receive(a, proof);
    await entered.future;
    try {
      expect(
          await deliver(request(requestA, b35)), _reason('request-conflict'));
      expect(
        await deliver(ConfigurationReceiptRequest(
          requestId: requestA,
          matchId: a.matchId,
          bindings: a.bindings.replaceFirst(a45.documentHash, b35.documentHash),
        )),
        _reason('request-conflict'),
      );
      expect(await phone.receive(a, Object()), _reason('trust'));
      expect(store.count, 0);
    } finally {
      resume.complete();
    }
    expect(await running, isA<ConfigurationReceiptConfirmed>());
    expect(store.count, 1);
    expect(store.row(b35.genesis.matchId), isNull);
  });

  test('independent trust, match, exact document hash and writer are checked',
      () async {
    final a = request(requestA, a45);
    expect(await phone.receive(a, a.bindings), _reason('trust'));
    expect(await phone.receive(a, trust.proofFor(a, fromWatch: false)),
        _reason('trust'));
    ConfigurationReceiptRequest modified(String scope, String raw) =>
        ConfigurationReceiptRequest(
            requestId: requestA, matchId: scope, bindings: raw);
    expect(
        await deliver(modified('unissued', a.bindings)), _reason('issuance'));
    expect(await deliver(modified(otherMatch, a.bindings)), _reason('binding'));
    final wrongHash = modified(
        a.matchId, a.bindings.replaceFirst(a45.documentHash, b35.documentHash));
    expect(await phone.receive(wrongHash, trust.proofFor(a)), _reason('trust'));
    expect(await deliver(wrongHash), _reason('binding'));
    expect(
        await deliver(modified(
            a.matchId,
            a.bindings
                .replaceFirst(a45.genesis.writerInstallationId, requestB))),
        _reason('binding'));
    expect(store.count, 0);
  });

  test(
      'partial, missing and corrupt evidence stay isolated; no repair on replay',
      () async {
    final a = request(requestA, a45);
    final b = request(requestB, b35);
    expect(await deliver(a), isA<ConfigurationReceiptConfirmed>());
    store.db.execute('DELETE FROM receipts WHERE match_id = ?', [a.matchId]);
    expect(await deliver(a), _reason('receipt-evidence'));
    expect(store.count, 0);
    expect(await deliver(b), isA<ConfigurationReceiptConfirmed>());
    store.db.execute('UPDATE receipts SET bindings = ? WHERE match_id = ?',
        ['partial', b.matchId]);
    expect(await deliver(b), _reason('receipt-evidence'));
    expect(store.row(b.matchId), 'partial');
    store.db
        .execute('DELETE FROM receipt_marks WHERE match_id = ?', [a.matchId]);
    expect(await deliver(a), _reason('receipt-evidence'));
    expect(store.row(a.matchId), isNull);
  });

  test('failed read-back or interrupted commit never confirms; safe retry',
      () async {
    final a = request(requestA, a45);
    store.db.execute('''
      CREATE TRIGGER torn AFTER INSERT ON receipts
      BEGIN UPDATE receipts SET bindings = 'torn' WHERE match_id = NEW.match_id; END
    ''');
    expect(await deliver(a), _reason('receipt-evidence'));
    expect(store.count, 0);
    store.db.execute('DROP TRIGGER torn');
    store.abortBeforeCommit = true;
    expect(await deliver(a), _reason('storage'));
    expect(store.count, 0);
    store.db.close();
    open();
    expect(await deliver(request(fresh, a45)),
        isA<ConfigurationReceiptConfirmed>());
    expect(store.count, 1);
  });
}

Matcher _reason(String reason) => isA<ConfigurationReceiptRefused>()
    .having((r) => r.reason, 'reason', reason);

/// Test trust comes from an out-of-band fixture, not from any packet field.
/// A reopened endpoint has a different trust context.
final class _TestTrust {
  final _approved = <Object, (String, String, String, bool)>{};

  Object proofFor(ConfigurationReceiptRequest request,
      {bool fromWatch = true}) {
    final token = Object();
    _approved[token] =
        (request.requestId, request.matchId, request.bindings, fromWatch);
    return token;
  }

  Future<bool> verify(
          ConfigurationReceiptRequest request, Object token) async =>
      _approved[token] ==
      (request.requestId, request.matchId, request.bindings, true);
}

/// Fault-injectable storage for the controlled suite. Not an FMobile migration
/// or real receipt adapter. The commit marker is not a Watch continuity design.
final class _ReceiptStore implements ConfigurationReceiptStore {
  _ReceiptStore(String path) : db = sqlite3.open(path) {
    db.execute('''
      CREATE TABLE IF NOT EXISTS issued (
        match_id TEXT PRIMARY KEY, document TEXT NOT NULL, issuer TEXT NOT NULL, writer TEXT NOT NULL
      );
      CREATE TABLE IF NOT EXISTS receipt_marks (match_id TEXT PRIMARY KEY, digest TEXT);
      CREATE TABLE IF NOT EXISTS receipts (match_id TEXT PRIMARY KEY, bindings TEXT NOT NULL);
    ''');
  }

  final Database db;
  Future<void> Function(String)? beforeTransaction;
  bool abortBeforeCommit = false;

  int get count =>
      db.select('SELECT count(*) AS count FROM receipts').single['count']
          as int;
  String? row(String id) => _Transaction(db, id).lookup(
          'SELECT bindings FROM receipts WHERE match_id = ?')?['bindings']
      as String?;
  String? issuedBytes(String id) => _Transaction(db, id)
          .lookup('SELECT document FROM issued WHERE match_id = ?')?['document']
      as String?;

  void seed(MatchDocumentV1 document, String issuer) {
    final g = document.genesis;
    db.execute('INSERT INTO issued VALUES (?, ?, ?, ?)',
        [g.matchId, document.canonical, issuer, g.writerInstallationId]);
    db.execute('INSERT INTO receipt_marks VALUES (?, NULL)', [g.matchId]);
  }

  @override
  Future<ConfigurationReceiptResult> transact(
    String matchId,
    ConfigurationReceiptResult Function(ConfigurationReceiptTransaction) work,
  ) async {
    await beforeTransaction?.call(matchId);
    db.execute('BEGIN IMMEDIATE');
    try {
      final result = work(_Transaction(db, matchId));
      if (abortBeforeCommit) throw StateError('cut before commit');
      db.execute('COMMIT');
      return result;
    } on Object {
      db.execute('ROLLBACK');
      rethrow;
    }
  }
}

final class _Transaction implements ConfigurationReceiptTransaction {
  _Transaction(this.db, this.matchId);
  final Database db;
  final String matchId;

  Row? lookup(String sql) => db.select(sql, [matchId]).singleOrNull;

  @override
  IssuedConfiguration? readIssued() {
    final row = lookup('SELECT * FROM issued WHERE match_id = ?');
    if (row == null) return null;
    final document = parseMatchDocumentV1(
      row['document'] as String,
      expectedMatchId: matchId,
      expectedRecipientInstallationId: row['writer'] as String,
    );
    if (document == null) return null;
    return (document: document, issuerInstallationId: row['issuer'] as String);
  }

  @override
  ConfigurationReceiptEvidence readReceipt() {
    final mark = lookup('SELECT digest FROM receipt_marks WHERE match_id = ?');
    final payload = lookup('SELECT bindings FROM receipts WHERE match_id = ?');
    final digest = mark?['digest'] as String?;
    final raw = payload?['bindings'] as String?;
    final state = mark == null
        ? ReceiptEvidenceState.uncertain
        : digest == null && raw == null
            ? ReceiptEvidenceState.absent
            : raw != null && digest == sha256Hex(raw)
                ? ReceiptEvidenceState.committed
                : ReceiptEvidenceState.uncertain;
    return (state: state, bindings: raw);
  }

  @override
  void insertReceipt(String bindings) {
    db.execute('INSERT INTO receipts VALUES (?, ?)', [matchId, bindings]);
    db.execute('UPDATE receipt_marks SET digest = ? WHERE match_id = ?',
        [sha256Hex(bindings), matchId]);
  }
}
