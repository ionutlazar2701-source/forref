import 'package:forref_match_persistence/fixture_match_memory_replica.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';

import 'minimal_watch_association.dart';

/// Used by an explicitly registered software fixture gateway only. Never
/// register this in the application or pass it the sporting database.
final class FixtureMatchMemoryReceiver {
  const FixtureMatchMemoryReceiver({
    required this.database,
    required this.pairing,
    required this.replica,
  });

  final LocalMatchDatabase database;
  final ActiveWatchAssociation pairing;
  final FixtureMatchMemoryReplica replica;

  Future<Map<String, Object?>> handle(Map<String, Object?>? body) async {
    const ids = {
      'requestId',
      'matchId',
      'phoneInstallationId',
      'watchInstallationId',
      'associationId',
    };
    if (body == null ||
        body.length != ids.length + 3 ||
        body['protocolVersion'] != 1 ||
        body['operation'] != 'memory.return.fixture' ||
        !ids.every((key) {
          final value = body[key];
          return value is String && isMatchDocumentUuid(value);
        }) ||
        body['export'] is! String) {
      return _refused('memory-message');
    }

    final matchId = body['matchId'] as String;
    final supplied = VerifiedWatchAssociation(
      associationId: body['associationId'] as String,
      phoneInstallationId: body['phoneInstallationId'] as String,
      watchInstallationId: body['watchInstallationId'] as String,
    );
    try {
      if (pairing.readVerifiedAssociation() != supplied) {
        return _refused('association');
      }
      final seal = await database.readIssuedMatchDocumentBinding(matchId);
      if (seal == null ||
          seal.issuerInstallationId != supplied.phoneInstallationId ||
          seal.document.genesis.writerInstallationId !=
              supplied.watchInstallationId) {
        return _refused('memory-issuance');
      }
      if (pairing.readVerifiedAssociation() != supplied) {
        return _refused('association');
      }
      final receipt = replica.receive(body['export'] as String, (
        document: seal.document,
        receiverInstallationId: seal.issuerInstallationId,
      ));
      return {
        'ok': true,
        'disposition': 'verified',
        for (final key in ids) key: body[key],
        'receipt': receipt,
      };
    } on FixtureMemoryRefused catch (error) {
      return _refused(error.reason);
    } on Object {
      return _refused('memory-storage');
    }
  }
}

Map<String, Object?> _refused(String reason) =>
    {'ok': false, 'disposition': 'refused', 'reason': reason};
