import 'package:forref_match_core/forref_match_core.dart';

/// Controlled component only: no route, default trust, or sporting API.
final class ConfigurationReceiptRequest {
  const ConfigurationReceiptRequest({
    required this.requestId,
    required this.matchId,
    required this.bindings,
  });

  final String requestId;
  final String matchId;
  final String bindings;
}

sealed class ConfigurationReceiptResult {
  const ConfigurationReceiptResult();
}

final class ConfigurationReceiptConfirmed extends ConfigurationReceiptResult {
  const ConfigurationReceiptConfirmed(this.request);
  final ConfigurationReceiptRequest request;
}

final class ConfigurationReceiptRefused extends ConfigurationReceiptResult {
  const ConfigurationReceiptRefused(this.reason);
  final String reason;
}

typedef IssuedConfiguration = ({
  MatchDocumentV1 document,
  String issuerInstallationId,
});

enum ReceiptEvidenceState { absent, committed, uncertain }

typedef ConfigurationReceiptEvidence = ({
  ReceiptEvidenceState state,
  String? bindings,
});

abstract interface class ConfigurationReceiptTransaction {
  /// Read verified, immutable issuance at the transaction's match scope.
  IssuedConfiguration? readIssued();
  ConfigurationReceiptEvidence readReceipt();

  /// Insert evidence for this match only. Must not overwrite a prior commit.
  void insertReceipt(String bindings);
}

abstract interface class ConfigurationReceiptStore {
  /// Read issuance, classify existing evidence, insert and read back under
  /// one transaction. Return only after commit; throw on any commit failure.
  /// `absent` is reserved for positively uncommitted scope. Missing, torn or
  /// ambiguous evidence must be `uncertain`, never treated as first receipt.
  Future<ConfigurationReceiptResult> transact(
    String matchId,
    ConfigurationReceiptResult Function(ConfigurationReceiptTransaction) work,
  );
}

/// An adapter must verify independent peer/freshness proof for this exact
/// receipt submission (direction, IDs, correlation and canonical bytes).
typedef VerifyWatchReceipt = Future<bool> Function(
  ConfigurationReceiptRequest request,
  Object evidence,
);

final _requestId = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

final class _OutstandingReceipt {
  _OutstandingReceipt(this.request);

  final ConfigurationReceiptRequest request;
  int submissions = 0;
  Future<ConfigurationReceiptResult>? result;
}

final class ControlledConfigurationReceiptReceiver {
  ControlledConfigurationReceiptReceiver({
    required ConfigurationReceiptStore store,
    required VerifyWatchReceipt verify,
  })  : _store = store,
        _verify = verify;

  final ConfigurationReceiptStore _store;
  final VerifyWatchReceipt _verify;
  final _inFlight = <String, _OutstandingReceipt>{};

  Future<ConfigurationReceiptResult> receive(
    ConfigurationReceiptRequest request,
    Object evidence,
  ) async {
    if (request.requestId.length != 36 ||
        !_requestId.hasMatch(request.requestId) ||
        request.matchId.isEmpty ||
        request.bindings.isEmpty) {
      return const ConfigurationReceiptRefused('message');
    }
    // Reserve correlation through both asynchronous verification and commit.
    // The reservation itself grants no trust and cannot touch durable state.
    final running = _inFlight.putIfAbsent(
      request.requestId,
      () => _OutstandingReceipt(request),
    );
    if (running.request.matchId != request.matchId ||
        running.request.bindings != request.bindings) {
      return const ConfigurationReceiptRefused('request-conflict');
    }
    running.submissions++;
    try {
      try {
        if (!await _verify(request, evidence)) {
          return const ConfigurationReceiptRefused('trust');
        }
      } on Object {
        return const ConfigurationReceiptRefused('trust');
      }
      return await (running.result ??= _persist(request));
    } finally {
      if (--running.submissions == 0) _inFlight.remove(request.requestId);
    }
  }

  Future<ConfigurationReceiptResult> _persist(
    ConfigurationReceiptRequest request,
  ) async {
    try {
      return await _store.transact(request.matchId, (transaction) {
        final issued = transaction.readIssued();
        if (issued == null ||
            issued.document.genesis.matchId != request.matchId) {
          return const ConfigurationReceiptRefused('issuance');
        }
        final expected = configurationReceiptBindingsV1(
          issued.document.headerCanonical,
          issued.issuerInstallationId,
        );
        if (expected == null || expected != request.bindings) {
          return const ConfigurationReceiptRefused('binding');
        }
        final prior = transaction.readReceipt();
        if (prior.state == ReceiptEvidenceState.committed &&
            prior.bindings == expected) {
          return ConfigurationReceiptConfirmed(request);
        }
        if (prior.state == ReceiptEvidenceState.absent &&
            prior.bindings == null) {
          transaction.insertReceipt(expected);
        } else {
          return const ConfigurationReceiptRefused('receipt-evidence');
        }
        final confirmed = transaction.readReceipt();
        if (confirmed.state != ReceiptEvidenceState.committed ||
            confirmed.bindings != expected) {
          // Throw so a write followed by failed read-back cannot commit.
          throw const _ReceiptUnproven();
        }
        return ConfigurationReceiptConfirmed(request);
      });
    } on _ReceiptUnproven {
      return const ConfigurationReceiptRefused('receipt-evidence');
    } on Object {
      return const ConfigurationReceiptRefused('storage');
    }
  }
}

final class _ReceiptUnproven implements Exception {
  const _ReceiptUnproven();
}
