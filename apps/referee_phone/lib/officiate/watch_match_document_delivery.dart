import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/match_memory/configuration_frozen.dart';
import 'package:referee_phone/officiate/minimal_watch_association.dart';
import 'package:referee_phone/officiate/watch_match_presentation.dart';

typedef _Reply = Map<String, Object?>;
typedef _Exchange = ({
  String requestId,
  String phoneInstallationId,
  String watchInstallationId,
  String associationId,
  String? matchId,
  String? storedHash,
});

final class _Offer {
  _Offer(this.label, this.peer, this.until);

  final String label;
  final VerifiedWatchAssociation peer;
  final Duration until;
  ({String requestId, String hash})? fetched;
  bool reported = false;
}

/// Controlled transport only. Offers and correlation are volatile; the
/// existing issuance boundary owns all durable match effects.
final class WatchMatchDocumentDelivery {
  WatchMatchDocumentDelivery({
    required this.database,
    required this.pairing,
    required this.principalId,
    required this.onOffersExpired,
  });

  final LocalMatchDatabase database;
  final ActiveWatchAssociation pairing;
  final String principalId;
  final VoidCallback onOffersExpired;
  final _clock = Stopwatch()..start();
  final _offers = <String, _Offer>{};
  Timer? _expiry;
  final _pending = <String, ({_Exchange scope, Future<_Reply> reply})>{};
  int _admitted = 0;
  static const _offerLifetime = Duration(minutes: 5);
  static const _exchangeLifetime = Duration(seconds: 4);
  static const _maxOffers = 3;
  static const _maxExchanges = 8;

  bool _matches(_Exchange scope, VerifiedWatchAssociation? pair) =>
      pair != null &&
      pair.associationId == scope.associationId &&
      pair.phoneInstallationId == scope.phoneInstallationId &&
      pair.watchInstallationId == scope.watchInstallationId;

  void _prune(VerifiedWatchAssociation pair) => _offers.removeWhere(
      (_, offer) => offer.peer != pair || _clock.elapsed >= offer.until);

  void _scheduleExpiry() {
    _expiry?.cancel();
    if (_offers.isEmpty) return;
    final next = _offers.values
        .map((offer) => offer.until)
        .reduce((a, b) => a < b ? a : b);
    _expiry = Timer(next - _clock.elapsed, () {
      _offers.removeWhere((_, offer) => _clock.elapsed >= offer.until);
      _scheduleExpiry();
      onOffersExpired();
    });
  }

  void dispose() => _expiry?.cancel();

  bool _atCapacity(String id) =>
      _offers[id]?.reported != false &&
      _offers.values.where((offer) => !offer.reported).length >= _maxOffers;

  bool hasActiveOffer(String matchId) {
    final offer = _offers[matchId];
    if (offer == null || offer.reported || _clock.elapsed >= offer.until) {
      return false;
    }
    return pairing.readVerifiedAssociation() == offer.peer;
  }

  void withdrawOffer(String matchId) => _offers.remove(matchId);

  /// Called only by the explicit phone selection action.
  Future<String> offer(String matchId) async {
    final pair = pairing.readVerifiedAssociation();
    if (pair == null) return 'association';
    if (!isMatchDocumentUuid(matchId)) return 'match';
    _prune(pair);
    if (_atCapacity(matchId)) {
      return 'capacity';
    }
    try {
      final origin = await database.readMatchDocumentOrigin(matchId);
      final match = await database.getMatch(matchId);
      if (origin == null ||
          match == null ||
          origin.originSequence != 0 ||
          origin.sportingRecordCount != 0) {
        return 'match';
      }
      final issued = await database.readIssuedMatchDocument(matchId);
      final preparation = await database.readPreparation(matchId);
      if (issued == null && preparation?.confirmed == false) return 'match';
      if (issued != null &&
          (issued.genesis.writerInstallationId != pair.watchInstallationId ||
              issued.genesis.principalId != principalId)) {
        return 'recipient';
      }
      if (pairing.readVerifiedAssociation() != pair) return 'association';
      _prune(pair);
      if (_atCapacity(matchId)) {
        return 'capacity';
      }
      String team(String? name) => String.fromCharCodes((name ?? '')
          .replaceAll(RegExp(r'[\x00-\x1f\x7f-\x9f\u2028\u2029]'), ' ')
          .trim()
          .runes
          .take(16));
      final home = team(match.teams.home.name);
      final away = team(match.teams.away.name);
      final minutes = match.settings.halfDurationSeconds ~/ 60;
      _offers[matchId] = _Offer(
        '$home – $away · $minutes′ · ${matchId.substring(30)}',
        pair,
        _clock.elapsed + _offerLifetime,
      );
      _scheduleExpiry();
      return 'offered';
    } on Object {
      return 'storage';
    }
  }

  Future<Map<String, Object?>> handle(
    Map<String, Object?>? body,
    Future<Map<String, Object?>> Function(
      Future<Map<String, Object?>> Function(),
    ) serialize,
  ) async {
    final scope = _parse(body);
    if (scope == null) return _refuse('message');
    final pair = pairing.readVerifiedAssociation();
    if (!_matches(scope, pair)) return _refuse(pairing.associationFailure);
    final previous = _pending[scope.requestId];
    if (previous != null && previous.scope != scope) {
      return _refuse('request-conflict');
    }
    if (_admitted >= _maxExchanges) return _refuse('busy');
    _admitted++;
    try {
      if (previous != null) return await previous.reply;
      final deadline = _clock.elapsed + _exchangeLifetime;
      final reply = serialize(() => _deliver(scope, deadline));
      _pending[scope.requestId] = (scope: scope, reply: reply);
      try {
        return await reply;
      } finally {
        _pending.remove(scope.requestId);
      }
    } finally {
      _admitted--;
    }
  }

  Future<_Reply> _deliver(_Exchange scope, Duration deadline) async {
    final started = _clock.elapsed;
    void trace(String stage, String reason, {int? bytes, String? hash}) {
      if (!kDebugMode || scope.matchId == null) return;
      try {
        debugPrint(
          'FORREF_HW004 hop=phone op=fetch stage=$stage reason=$reason '
          'match=${scope.matchId} request=${scope.requestId} '
          'elapsed_ms=${(_clock.elapsed - started).inMilliseconds} '
          'bytes=${bytes ?? '-'} hash=${hash ?? '-'}',
        );
      } on Object {
        // Diagnostics are not part of the transfer contract.
      }
    }

    if (_clock.elapsed >= deadline) return _refuse('timeout');
    final pair = pairing.readVerifiedAssociation();
    if (!_matches(scope, pair)) return _refuse(pairing.associationFailure);
    _prune(pair!);
    final matchId = scope.matchId;
    final result = <String, Object?>{
      'ok': true,
      'disposition': 'prepared',
      'requestId': scope.requestId,
      'phoneInstallationId': scope.phoneInstallationId,
      'watchInstallationId': scope.watchInstallationId,
      'associationId': scope.associationId,
    };
    if (matchId == null) {
      return {
        ...result,
        'matches': [
          for (final entry in _offers.entries)
            if (!entry.value.reported)
              {'matchId': entry.key, 'label': entry.value.label},
        ],
      };
    }
    final offer = _offers[matchId];
    if (offer == null) return _refuse('not-offered');
    final hash = scope.storedHash;
    if (hash != null) {
      // Only the current fetch can close this offer. Retain the correlation
      // until expiry so a dropped response can be replayed without reissuing.
      if (offer.fetched != (requestId: scope.requestId, hash: hash)) {
        return _refuse('request-conflict');
      }
      offer.reported = true;
      return {
        ...result,
        'disposition': 'stored',
        'matchId': matchId,
        'documentHash': hash,
      };
    }
    if (offer.reported) return _refuse('not-offered');
    try {
      final document = await database.issueMatchDocument(
        matchId: matchId,
        issuerInstallationId: scope.phoneInstallationId,
        recipientInstallationId: scope.watchInstallationId,
        principalId: principalId,
        associationId: scope.associationId,
      );
      final presentation =
          await watchMatchPresentation(database, document.headerCanonical);
      if (_clock.elapsed >= deadline) return _refuse('timeout');
      if (!_matches(scope, pairing.readVerifiedAssociation())) {
        return _refuse(pairing.associationFailure);
      }
      final bytes = utf8.encode(document.canonical).length;
      if (bytes > maxMatchDocumentCanonicalBytes) {
        trace('payload', 'document-size', bytes: bytes);
        return _refuse('document-size');
      }
      trace('prepared', 'ok', bytes: bytes, hash: document.documentHash);
      offer.fetched = (requestId: scope.requestId, hash: document.documentHash);
      return {
        ...result,
        'matchId': matchId,
        'documentHash': document.documentHash,
        'canonical': document.canonical,
        if (presentation != null) 'matchPresentation': presentation,
      };
    } on ConfigurationFrozen catch (error) {
      trace('issuance', error.reason);
      return _refuse(error.reason);
    } on Object {
      trace('issuance', 'storage');
      return _refuse('storage');
    }
  }
}

_Reply _refuse(String reason) =>
    {'ok': false, 'disposition': 'refused', 'reason': reason};

_Exchange? _parse(Map<String, Object?>? body) {
  if (body == null || body['protocolVersion'] != 1) return null;
  final fetch = body['operation'] == 'configuration.fetch';
  final stored = body['operation'] == 'configuration.stored';
  if (!fetch && !stored && body['operation'] != 'configuration.list') {
    return null;
  }
  final keys = {
    'protocolVersion',
    'operation',
    'requestId',
    'phoneInstallationId',
    'watchInstallationId',
    'associationId',
    if (fetch || stored) 'matchId',
    if (stored) 'documentHash',
  };
  if (body.length != keys.length || !body.keys.every(keys.contains)) {
    return null;
  }
  String? id(String name) {
    final value = body[name];
    return value is String && isMatchDocumentUuid(value) ? value : null;
  }

  final request = id('requestId');
  final phone = id('phoneInstallationId');
  final watch = id('watchInstallationId');
  final association = id('associationId');
  final match = id('matchId');
  final hash = body['documentHash'];
  if (stored &&
      (hash is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash))) {
    return null;
  }
  if (request == null ||
      phone == null ||
      watch == null ||
      phone == watch ||
      association == null ||
      ((fetch || stored) && match == null)) {
    return null;
  }
  return (
    requestId: request,
    phoneInstallationId: phone,
    watchInstallationId: watch,
    associationId: association,
    matchId: match,
    storedHash: hash as String?,
  );
}
