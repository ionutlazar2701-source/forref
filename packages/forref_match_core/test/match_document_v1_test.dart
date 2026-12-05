import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:test/test.dart';

Future<void> main() async {
  final package = (await Isolate.resolvePackageUri(
    Uri.parse('package:forref_match_core/forref_match_core.dart'),
  ))!;
  Map<String, dynamic> fixture(String name) => jsonDecode(
        File.fromUri(
          package.resolve(
            '../../../apps/forref_watch_zepp/test/fixtures/$name.json',
          ),
        ).readAsStringSync(),
      ) as Map<String, dynamic>;

  final contract = fixture('mdl_02_match_document');
  final mm02 = fixture('mm_02_verified_empty_score');
  final recipient = contract['recipientInstallationId'] as String;
  final issuer = contract['issuerInstallationId'] as String;
  final header = mm02['assignmentCanonical'] as String;
  final vectors = (contract['vectors'] as List).cast<Map<String, dynamic>>();
  final genesis = vectors.first['genesisCanonical'] as String;

  String documentBytes(String header, String genesis) => jsonEncode({
        'schema': 'forref.match-document.v1',
        'header': header,
        'genesis': genesis,
        'records': <Object?>[],
      });
  final canonical = documentBytes(header, genesis);
  MatchDocumentV1? parse(String raw) =>
      parseMatchDocumentV1(raw, expectedRecipientInstallationId: recipient);

  for (final vector in vectors) {
    test('shared bytes and hashes: ${vector['name']}', () {
      final assignment = (vector['headerCanonical'] ?? header) as String;
      final expectedGenesis = vector['genesisCanonical'] as String;
      final expectedDocument = documentBytes(assignment, expectedGenesis);
      final built = buildMatchDocumentV1(assignment)!;
      expect(built.headerCanonical, assignment);
      expect(built.genesis.canonical, expectedGenesis);
      expect(built.canonical, expectedDocument);
      expect(built.genesis.assignmentHash, vector['assignmentHash']);
      expect(built.genesis.genesisHash, vector['genesisHash']);
      expect(built.documentHash, vector['documentHash']);
      final read = parse(expectedDocument)!;
      expect(read.canonical, expectedDocument);
      expect(read.documentHash, vector['documentHash']);
      expect(
          parseMatchGenesisV1(expectedGenesis, assignment)?.originSequence, 0);
      expect(read.genesis.recordCount, 0);
      if (vector['receiptBindings'] != null) {
        expect(
          configurationReceiptBindingsV1(assignment, issuer),
          vector['receiptBindings'],
        );
      }
    });
  }

  for (final entry in contract['reject'] as List) {
    final [String target, String label, String from, String to] = entry as List;
    test('shared rejection: $target $label', () {
      final original = switch (target) {
        'header' => header,
        'genesis' => genesis,
        'document' => canonical,
        _ => throw StateError(target),
      };
      final changed = original.replaceFirst(from, to);
      expect(changed, isNot(original));
      switch (target) {
        case 'header':
          expect(buildMatchDocumentV1(changed), isNull);
          expect(parse(documentBytes(changed, genesis)), isNull);
        case 'genesis':
          expect(parseMatchGenesisV1(changed, header), isNull);
          expect(parse(documentBytes(header, changed)), isNull);
        case 'document':
          expect(parse(changed), isNull);
      }
    });
  }

  test('a valid document must still match independent caller bindings', () {
    final expected = parse(canonical)!.genesis;
    MatchDocumentV1? withBindings({
      String? match,
      String? writer,
      String? principal,
      String? hash,
    }) =>
        parseMatchDocumentV1(
          canonical,
          expectedMatchId: match ?? expected.matchId,
          expectedRecipientInstallationId: writer ?? recipient,
          expectedPrincipalId: principal ?? expected.principalId,
          expectedAssignmentHash: hash ?? expected.assignmentHash,
        );

    expect(withBindings(), isNotNull);
    expect(withBindings(writer: issuer), isNull);
    expect(withBindings(match: 'different-match'), isNull);
    expect(withBindings(principal: 'different-principal'), isNull);
    expect(withBindings(hash: 'different-hash'), isNull);
    for (final invalid in ['', '[]', '{}', 'null', '{"header":4}']) {
      expect(parse(invalid), isNull);
    }
  });

  test('configuration receipt bindings are stable and endpoint-specific', () {
    final bindings = configurationReceiptBindingsV1(header, issuer);
    expect(bindings, vectors.first['receiptBindings']);
    expect(bindings, isNot(contains('requestId')));
    const anotherIssuer = '33333333-3333-4333-8333-333333333333';
    expect(
      configurationReceiptBindingsV1(header, anotherIssuer),
      bindings!.replaceFirst(issuer, anotherIssuer),
    );
    expect(configurationReceiptBindingsV1(header, recipient), isNull);
    expect(configurationReceiptBindingsV1(header, '$issuer\n'), isNull);
    expect(
        configurationReceiptBindingsV1(header, 'not-an-installation'), isNull);
    expect(configurationReceiptBindingsV1(' $header', issuer), isNull);
    expect(parseAssignmentEnvelopeV2(' $header\n').document, isNotNull);
  });

  test('valid Genesis cannot substitute for independent current-history proof',
      () {
    expect(parseMatchGenesisV1(genesis, header), isNotNull);
    VerifiedEmptyScoreEvidence? readEvidence(String frontier) =>
        VerifiedEmptyScoreEvidence.verify(
          assignmentCanonical: header,
          verifiedAssignmentHash: mm02['assignmentHash'] as String,
          memoryWitness: mm02['memoryWitness'] as String,
          emptyFrontier: frontier,
        );
    expect(readEvidence(mm02['emptyFrontier'] as String), isNotNull);
    expect(readEvidence(genesis), isNull);
  });
}
