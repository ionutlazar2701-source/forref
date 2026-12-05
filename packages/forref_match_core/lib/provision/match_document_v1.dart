import 'dart:convert';

import 'assignment_envelope_v2.dart';
import 'sha256_hex.dart';

const matchGenesisSchemaV1 = 'forref.match-genesis.v1';
const matchDocumentSchemaV1 = 'forref.match-document.v1';
const configurationReceiptSchemaV1 = 'forref.configuration-receipt.v1';

/// The issued origin only. This is not current history, an authority root,
/// or evidence of any local persistence.
final class MatchGenesisV1 {
  MatchGenesisV1._(AssignmentEnvelopeV2 header)
      : matchId = header.matchId,
        assignmentHash = header.contentHash,
        principalId = header.principalId,
        writerInstallationId = header.recipientInstallationId;

  final String matchId;
  final String assignmentHash;
  final String principalId;
  final String writerInstallationId;
  int get generation => 1;
  int get originSequence => 0;
  int get recordCount => 0;

  late final String canonical = jsonEncode({
    'schema': matchGenesisSchemaV1,
    'matchId': matchId,
    'assignmentHash': assignmentHash,
    'principalId': principalId,
    'writerInstallationId': writerInstallationId,
    'generation': generation,
    'originSequence': originSequence,
    'recordCount': recordCount,
  });
  late final String genesisHash = sha256Hex(canonical);
}

/// The initial wire document, not a mutable match or a sporting write token.
final class MatchDocumentV1 {
  MatchDocumentV1._(this.headerCanonical, this.genesis);

  final String headerCanonical;
  final MatchGenesisV1 genesis;

  late final String canonical = jsonEncode({
    'schema': matchDocumentSchemaV1,
    'header': headerCanonical,
    'genesis': genesis.canonical,
    'records': const <Object?>[],
  });
  late final String documentHash = sha256Hex(canonical);
}

/// Builds canonical bytes from a strict v2 Header. The caller must separately
/// prove original emptiness, the issuance freeze, and the authorized issuer.
MatchDocumentV1? buildMatchDocumentV1(String headerCanonical) {
  final header = parseAssignmentEnvelopeV2(
    headerCanonical,
    requirePortableCanonical: true,
  ).document;
  return header == null
      ? null
      : MatchDocumentV1._(headerCanonical, MatchGenesisV1._(header));
}

/// Only one Genesis is valid for a Header. Exact equality checks both the
/// binding and the encoding (including duplicate keys and alternate spelling).
MatchGenesisV1? parseMatchGenesisV1(String raw, String headerCanonical) {
  final genesis = buildMatchDocumentV1(headerCanonical)?.genesis;
  return genesis?.canonical == raw ? genesis : null;
}

/// Performs byte-level and scope checks only. The expected recipient comes
/// from the caller, never from untrusted wire bytes. Supply other independently
/// known selection or issuance bindings when available.
MatchDocumentV1? parseMatchDocumentV1(
  String raw, {
  required String expectedRecipientInstallationId,
  String? expectedMatchId,
  String? expectedPrincipalId,
  String? expectedAssignmentHash,
}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    return null;
  }
  if (decoded is! Map || decoded['header'] is! String) return null;
  final document = buildMatchDocumentV1(decoded['header'] as String);
  // Reconstruct from the validated Header only. Equality rejects any
  // nonempty records, unknown fields, or data differing from its only Genesis.
  if (document == null ||
      document.genesis.writerInstallationId !=
          expectedRecipientInstallationId ||
      (expectedMatchId != null &&
          document.genesis.matchId != expectedMatchId) ||
      (expectedPrincipalId != null &&
          document.genesis.principalId != expectedPrincipalId) ||
      (expectedAssignmentHash != null &&
          document.genesis.assignmentHash != expectedAssignmentHash) ||
      document.canonical != raw) {
    return null;
  }
  return document;
}

final _installationId = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// Stable bytes to bind into a future configuration receipt, not a receipt
/// or proof of authentication/import by themselves. The document issuer
/// (FMobile) is the ACK recipient; the assigned writer (FWatch) is its sender.
String? configurationReceiptBindingsV1(
  String headerCanonical,
  String issuerInstallationId,
) {
  final document = buildMatchDocumentV1(headerCanonical);
  if (document == null ||
      issuerInstallationId.length != 36 ||
      !_installationId.hasMatch(issuerInstallationId) ||
      issuerInstallationId == document.genesis.writerInstallationId) {
    return null;
  }
  final genesis = document.genesis;
  return jsonEncode({
    'schema': configurationReceiptSchemaV1,
    'matchId': genesis.matchId,
    'assignmentHash': genesis.assignmentHash,
    'genesisHash': genesis.genesisHash,
    'documentHash': document.documentHash,
    'principalId': genesis.principalId,
    'writerInstallationId': genesis.writerInstallationId,
    'generation': genesis.generation,
    'issuerInstallationId': issuerInstallationId,
  });
}
