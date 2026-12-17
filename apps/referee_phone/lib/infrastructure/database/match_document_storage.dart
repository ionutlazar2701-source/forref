part of 'local_match_database.dart';

/// Phone-issued metadata only. It never contains or authorizes sporting
/// records. The nullable binding is the durable freeze, independent of the
/// payload row so a missing payload cannot reopen configuration.
@DataClassName('StoredDocumentOrigin')
class MatchDocumentOrigins extends Table {
  TextColumn get matchId => text().references(Matches, #matchId)();
  IntColumn get originSequence => integer()();
  IntColumn get sportingRecordCount => integer()();
  TextColumn get rulesetId => text()();
  TextColumn get additionalPlayingPhase => text()();
  BoolColumn get penaltyShootOutAfterMatchEnd => boolean()();
  TextColumn get issuanceBinding => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {matchId};
}

@DataClassName('StoredIssuedDocument')
class IssuedMatchDocuments extends Table {
  TextColumn get matchId => text().references(Matches, #matchId)();
  TextColumn get canonical => text()();

  @override
  Set<Column<Object>> get primaryKey => {matchId};
}

typedef MatchDocumentIssuanceGate = Future<core.MatchDocumentV1> Function({
  required String matchId,
  required String recipientInstallationId,
  required String principalId,
  required String issuerInstallationId,
  required String associationId,
  required Future<core.MatchDocumentV1> Function() seal,
});

// Controlled v1 delivery profile. Check new documents before committing the
// freeze, so an unexportable draft does not become immutable.
const maxMatchDocumentCanonicalBytes = 16384;

// This lowercase UUID subset also satisfies Watch match-scoped file naming:
// ^[A-Za-z0-9-]{8,80}$. Never reinterpret or rename historical match IDs.
final _documentUuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);
bool isMatchDocumentUuid(String id) =>
    id.length == 36 && _documentUuid.hasMatch(id);

extension MatchDocumentStorage on LocalMatchDatabase {
  Future<StoredDocumentOrigin?> readMatchDocumentOrigin(String matchId) =>
      _documentOrigin(matchId);

  Future<bool> hasMatchDocumentScope(String matchId) => transaction(() async {
        return await _documentOrigin(matchId) != null ||
            await _issuedPayload(matchId) != null;
      });

  Future<CompetitionRulesEvidence?> readDocumentRules(String matchId) =>
      transaction(() async {
        final origin = await _documentOrigin(matchId);
        return _rulesEvidence(
            origin, origin == null ? await _issuedPayload(matchId) : null);
      });

  /// Returns false only for legacy scope; the caller must keep legacy
  /// persistence separate. All document rules use the same DB as the seal.
  Future<bool> updateDocumentRules(
    String matchId,
    core.CompetitionRulesContext rules, {
    required bool ensureOnly,
  }) =>
      _runConfiguration(() => transaction(() async {
            final origin = await _documentOrigin(matchId);
            if (origin == null && await _issuedPayload(matchId) == null) {
              return false;
            }
            if (origin == null || _documentRules(origin) == null) {
              throw ConfigurationFrozen('document-rules');
            }
            if (ensureOnly) return true;
            await _requireEditableDocument(matchId, origin);
            if (!_rulesetId.hasMatch(rules.rulesetId)) {
              throw ConfigurationFrozen('document-rules');
            }
            await (update(matchDocumentOrigins)
                  ..where((row) => row.matchId.equals(matchId)))
                .write(
              MatchDocumentOriginsCompanion(
                rulesetId: Value(rules.rulesetId),
                additionalPlayingPhase:
                    Value(rules.additionalPlayingPhase.wireValue),
                penaltyShootOutAfterMatchEnd:
                    Value(rules.penaltyShootOutAfterMatchEnd),
              ),
            );
            return true;
          }));

  void bindMatchDocumentIssuance(MatchDocumentIssuanceGate gate) {
    if (_documentIssuance != null) {
      throw StateError('document issuance boundary already bound');
    }
    _documentIssuance = gate;
  }

  /// Local issuance only. The gate checks paired/legacy evidence and holds
  /// the Match Memory writer lock. The Drift transaction alone owns the seal.
  Future<core.MatchDocumentV1> issueMatchDocument({
    required String matchId,
    required String recipientInstallationId,
    required String principalId,
    required String issuerInstallationId,
    required String associationId,
  }) async {
    final gate = _documentIssuance;
    if (gate == null) throw ConfigurationFrozen('document-boundary');
    if (!isMatchDocumentUuid(matchId) ||
        !isMatchDocumentUuid(recipientInstallationId) ||
        !isMatchDocumentUuid(issuerInstallationId) ||
        !isMatchDocumentUuid(associationId) ||
        recipientInstallationId == issuerInstallationId ||
        principalId.isEmpty) {
      throw ConfigurationFrozen('document-identity');
    }
    var open = true;
    try {
      return await gate(
        matchId: matchId,
        recipientInstallationId: recipientInstallationId,
        principalId: principalId,
        issuerInstallationId: issuerInstallationId,
        associationId: associationId,
        seal: () {
          if (!open) throw ConfigurationFrozen('authorization-expired');
          open = false;
          return _sealDocument(
            matchId: matchId,
            recipientInstallationId: recipientInstallationId,
            principalId: principalId,
            issuerInstallationId: issuerInstallationId,
          );
        },
      );
    } finally {
      open = false;
    }
  }

  /// Read-only recovery. Does not manufacture a document from current setup.
  Future<core.MatchDocumentV1?> readIssuedMatchDocument(String matchId) =>
      readIssuedMatchDocumentBinding(matchId).then((seal) => seal?.document);

  /// The original issuer is independently checked against the exact seal.
  Future<({core.MatchDocumentV1 document, String issuerInstallationId})?>
      readIssuedMatchDocumentBinding(String matchId) => transaction(() async {
            return _readSeal(
              matchId,
              await _documentOrigin(matchId),
              await _issuedPayload(matchId),
            );
          });

  Future<core.MatchDocumentV1> _sealDocument({
    required String matchId,
    required String recipientInstallationId,
    required String principalId,
    required String issuerInstallationId,
  }) =>
      _runConfiguration(() => transaction(() async {
            final origin = await _documentOrigin(matchId);
            final payload = await _issuedPayload(matchId);
            final prior = _readSeal(matchId, origin, payload);
            if (prior != null) {
              if (prior.document.genesis.writerInstallationId !=
                      recipientInstallationId ||
                  prior.document.genesis.principalId != principalId ||
                  prior.issuerInstallationId != issuerInstallationId) {
                throw ConfigurationFrozen('document-issuance-conflict');
              }
              return prior.document;
            }
            if (origin == null || !_hasEmptyOrigin(origin)) {
              throw ConfigurationFrozen('document-origin');
            }
            final match = await getMatch(matchId);
            final rules = _documentRules(origin);
            if (match == null ||
                match.matchId != matchId ||
                !LocalMatchDatabase._preparedSportingBaseline(match) ||
                (await readPreparation(matchId))?.confirmed == false ||
                rules == null) {
              throw ConfigurationFrozen('document-configuration');
            }
            final supply = assignmentEnvelopeForMatch(
              match: match,
              principalId: principalId,
              recipientInstallationId: recipientInstallationId,
              rules: CompetitionRulesFound(rules),
            );
            final document = supply is AssignmentSupplied
                ? core.buildMatchDocumentV1(supply.envelope.canonical)
                : null;
            if (document == null) {
              throw ConfigurationFrozen('document-configuration');
            }
            if (utf8.encode(document.canonical).length >
                maxMatchDocumentCanonicalBytes) {
              throw ConfigurationFrozen('document-size');
            }
            final binding = core.configurationReceiptBindingsV1(
              document.headerCanonical,
              issuerInstallationId,
            );
            if (binding == null) {
              throw ConfigurationFrozen('document-identity');
            }
            await (update(matchDocumentOrigins)
                  ..where((row) => row.matchId.equals(matchId)))
                .write(MatchDocumentOriginsCompanion(
              issuanceBinding: Value(binding),
            ));
            await into(issuedMatchDocuments).insert(
              IssuedMatchDocumentsCompanion.insert(
                matchId: matchId,
                canonical: document.canonical,
              ),
            );
            final readBack = _readSeal(
              matchId,
              await _documentOrigin(matchId),
              await _issuedPayload(matchId),
            );
            if (readBack?.document.canonical != document.canonical ||
                readBack?.issuerInstallationId != issuerInstallationId) {
              throw ConfigurationFrozen('document-readback');
            }
            await beforeDocumentSealCommitForTest?.call();
            return readBack!.document;
          }));

  Future<StoredDocumentOrigin?> _documentOrigin(String matchId) =>
      (select(matchDocumentOrigins)
            ..where((row) => row.matchId.equals(matchId)))
          .getSingleOrNull();

  Future<StoredIssuedDocument?> _issuedPayload(String matchId) =>
      (select(issuedMatchDocuments)
            ..where((row) => row.matchId.equals(matchId)))
          .getSingleOrNull();

  Future<void> _requireEditableDocument(
    String matchId,
    StoredDocumentOrigin? origin,
  ) async {
    if (origin?.issuanceBinding != null ||
        await _issuedPayload(matchId) != null) {
      throw ConfigurationFrozen('document-frozen');
    }
    if (origin == null || !_hasEmptyOrigin(origin)) {
      throw ConfigurationFrozen('document-origin');
    }
  }
}

final _rulesetId = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]*$');

CompetitionRulesEvidence? _rulesEvidence(
    StoredDocumentOrigin? origin, StoredIssuedDocument? payload) {
  // Never consult the legacy file when surviving evidence owns the ID.
  if (origin == null) {
    return payload == null
        ? null
        : const CompetitionRulesUncertain('document-origin');
  }
  final rules = _documentRules(origin);
  return rules == null
      ? const CompetitionRulesUncertain('document-rules')
      : CompetitionRulesFound(rules);
}

bool _hasEmptyOrigin(StoredDocumentOrigin origin) =>
    isMatchDocumentUuid(origin.matchId) &&
    origin.originSequence == 0 &&
    origin.sportingRecordCount == 0;

core.CompetitionRulesContext? _documentRules(StoredDocumentOrigin origin) {
  final disposition = core.AdditionalPlayingPhaseDispositionWire.parseWire(
    origin.additionalPlayingPhase,
  );
  if (disposition == null || !_rulesetId.hasMatch(origin.rulesetId)) {
    return null;
  }
  return core.CompetitionRulesContext(
    rulesetId: origin.rulesetId,
    additionalPlayingPhase: disposition,
    penaltyShootOutAfterMatchEnd: origin.penaltyShootOutAfterMatchEnd,
  );
}

({core.MatchDocumentV1 document, String issuerInstallationId})? _readSeal(
  String matchId,
  StoredDocumentOrigin? origin,
  StoredIssuedDocument? payload,
) {
  final binding = origin?.issuanceBinding;
  if (binding == null && payload == null) return null;
  if (binding == null ||
      payload == null ||
      origin == null ||
      !_hasEmptyOrigin(origin)) {
    throw ConfigurationFrozen('document-seal-incomplete');
  }
  final Object? parsed;
  try {
    parsed = jsonDecode(binding);
  } on FormatException {
    throw ConfigurationFrozen('document-seal-invalid');
  }
  if (parsed is! Map ||
      parsed['writerInstallationId'] is! String ||
      parsed['issuerInstallationId'] is! String) {
    throw ConfigurationFrozen('document-seal-invalid');
  }
  final issuer = parsed['issuerInstallationId'] as String;
  final document = core.parseMatchDocumentV1(
    payload.canonical,
    expectedRecipientInstallationId: parsed['writerInstallationId'] as String,
    expectedMatchId: matchId,
  );
  if (document == null ||
      core.configurationReceiptBindingsV1(document.headerCanonical, issuer) !=
          binding) {
    throw ConfigurationFrozen('document-seal-invalid');
  }
  return (document: document, issuerInstallationId: issuer);
}
