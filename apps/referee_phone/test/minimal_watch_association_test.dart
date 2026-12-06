import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:match_core/match_core.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/infrastructure/match_memory/match_configuration_boundary.dart';
import 'package:referee_phone/officiate/minimal_watch_association.dart';
import 'package:referee_phone/officiate/visual_watch_pairing.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';
import 'package:referee_phone/officiate/watch_transport_gateway.dart';

const phone = '11111111-1111-4111-8111-111111111111';
const watch = '22222222-2222-4222-8222-222222222222';
const other = '33333333-3333-4333-8333-333333333333';
const staleId = '44444444-4444-4444-8444-444444444444';

void main() {
  group('minimal association on one gateway', () {
    late Directory root;
    late File historical;
    late List<int> historicalBytes;
    late DeviceAssociationStore store;
    late MinimalWatchAssociation pair;
    late WatchTransportGateway gateway;
    late HttpClient client;
    late Duration clock;

    setUp(() async {
      root = Directory.systemTemp.createTempSync('forref-association-');
      historical = File('${root.path}/forref_watch_visual_pair_v1.json');
      historical.writeAsStringSync('historical-vpc', flush: true);
      historicalBytes = historical.readAsBytesSync();
      clock = Duration.zero;
      store = DeviceAssociationStore(root);
      pair = MinimalWatchAssociation(
        phoneInstallationId: phone,
        store: store,
        elapsed: () => clock,
      );
      addTearDown(() => pair.dispose());
      gateway = WatchTransportGateway(port: 0);
      addTearDown(gateway.close);
      gateway.register(
        WatchTransportRoute.visualAssociation,
        (body) async => pair.handle(body),
      );
      gateway.register(
        WatchTransportRoute.visualPairing,
        (body) async => pair.handle(body),
      );
      expect(await gateway.start(), isTrue);
      client = HttpClient();
      addTearDown(() => client.close(force: true));
      addTearDown(() => root.deleteSync(recursive: true));
    });

    Map<String, Object?> packet(
      String operation,
      Map<String, Object?> fields, {
      int version = 2,
    }) =>
        {'protocolVersion': version, 'operation': operation, ...fields};

    Future<Map<String, Object?>> post(Map<String, Object?> body) async {
      final request = await client.postUrl(
        Uri.parse('http://${gateway.endpoint}$forrefWatchTransportPath'),
      );
      request.write(jsonEncode(body));
      final response = await request.close();
      final reply = jsonDecode(await response.transform(utf8.decoder).join())
          as Map<String, Object?>;
      expect(
        response.statusCode,
        ['prepared', 'verified'].contains(reply['disposition']) ? 200 : 409,
      );
      return reply;
    }

    Future<Map<String, Object?>> preview([String candidate = watch]) async {
      expect(pair.start(), isTrue);
      final reply = await post(packet(
        'pair.visual.poll',
        {'watchInstallationId': candidate},
      ));
      final visual = (reply['visual']! as Map).cast<String, Object?>();
      expect(visual.containsKey('mode'), isFalse);
      expect(visual['phase'], 'compare');
      expect(visual['code'], hasLength(5));
      expect(visual['remainingMs'], inInclusiveRange(1, 60000));
      expect(pair.confirm(visual['sessionId']! as String), isTrue);
      final approved = await post(packet('pair.visual.poll', {
        'sessionId': visual['sessionId'],
        'phoneInstallationId': phone,
        'watchInstallationId': candidate,
        'code': visual['code'],
      }));
      expect((approved['visual']! as Map)['phase'], 'approved');
      expect((approved['visual']! as Map).containsKey('mode'), isFalse);
      return visual;
    }

    Map<String, Object?> ack(Map<String, Object?> visual) => packet(
          'pair.visual.ack',
          {
            'sessionId': visual['sessionId'],
            'phoneInstallationId': phone,
            'watchInstallationId': visual['watchInstallationId'],
          },
        );

    void expectHistoricalUntouched() {
      expect(historical.readAsBytesSync(), historicalBytes);
      expect(
        Directory('${historical.path}.history').existsSync(),
        isFalse,
      );
      expect(File('${historical.path}.pending').existsSync(), isFalse);
      expect(File('${store.file.path}.tmp').existsSync(), isFalse);
    }

    test('version 2 is refused until the live route is registered', () async {
      final historicalGateway = WatchTransportGateway(port: 0);
      addTearDown(historicalGateway.close);
      var seen = 0;
      historicalGateway.register(WatchTransportRoute.visualPairing, (_) async {
        seen++;
        return {'ok': true, 'disposition': 'prepared'};
      });
      expect(await historicalGateway.start(), isTrue);
      final request = await client.postUrl(Uri.parse(
        'http://${historicalGateway.endpoint}$forrefWatchTransportPath',
      ));
      request.write(jsonEncode(packet(
        'pair.visual.poll',
        {'watchInstallationId': watch},
      )));
      final response = await request.close();
      final reply = jsonDecode(await response.transform(utf8.decoder).join())
          as Map<String, Object?>;
      expect(reply['reason'], 'protocol-version');
      expect(seen, 0);
      expect(historicalGateway.bindCount, 1);
    });

    test('approval, idempotent ACK, restart, cancel, and no historical write',
        () async {
      expect(gateway.bindCount, 1);
      final visual = await preview();
      expect(store.file.existsSync(), isFalse);
      final saved = await post(ack(visual));
      expect(saved, {
        'ok': true,
        'disposition': 'verified',
        'sessionId': visual['sessionId'],
        'phoneInstallationId': phone,
        'watchInstallationId': watch,
      });
      expect(saved.containsKey('code'), isFalse);
      final bytes = store.file.readAsBytesSync();
      expect(
        (jsonDecode(utf8.decode(bytes)) as Map).containsKey('code'),
        isFalse,
      );
      expect(
          utf8.decode(bytes),
          store
              .read(
                phoneInstallationId: phone,
              )
              .record!
              .canonical);
      expect((await post(ack(visual)))['disposition'], 'verified');
      expect(store.file.readAsBytesSync(), bytes);
      expect(gateway.bindCount, 1);

      final previous = pair;
      pair = MinimalWatchAssociation(
        phoneInstallationId: phone,
        store: store,
        elapsed: () => clock,
      );
      previous.dispose();
      expect(pair.sessionId, isNull);
      expect((await post(ack(visual)))['disposition'], 'verified');
      expect(store.file.readAsBytesSync(), bytes);
      expect(pair.associatedWatch, watch);

      expect(pair.start(), isTrue);
      final replacement = pair.sessionId!;
      expect(pair.cancel(replacement), isTrue);
      expect(pair.status, 'cancelled');
      expect(
          (await post(packet(
            'pair.visual.poll',
            {'watchInstallationId': watch},
          )))['reason'],
          'session-expired');
      expect(store.file.readAsBytesSync(), bytes);
      expect(
          pair.readVerifiedAssociation()?.associationId, visual['sessionId']);
      expectHistoricalUntouched();
    });

    test('expiry, wrong peer, revoked, stale, and version 1 do not authorize',
        () async {
      final visual = await preview();
      expect(
          (await post(packet(
            'pair.visual.poll',
            {'watchInstallationId': other},
          )))['reason'],
          'candidate');
      expect(
          (await post(packet('pair.visual.ack', {
            'sessionId': visual['sessionId'],
            'phoneInstallationId': phone,
            'watchInstallationId': watch,
            'code': visual['code'],
          })))['reason'],
          'message');
      expect(
          (await post(packet(
            'pair.visual.poll',
            {'watchInstallationId': watch},
            version: 1,
          )))['reason'],
          'protocol-version');
      expect(pair.sessionId, visual['sessionId']);
      expect(store.file.existsSync(), isFalse);

      clock = visualPairLifetime;
      expect(
          (await post(packet(
            'pair.visual.poll',
            {'watchInstallationId': watch},
          )))['reason'],
          'session-expired');
      expect(pair.status, 'expired');
      expect(pair.confirm(visual['sessionId']! as String), isFalse);
      expect(store.file.existsSync(), isFalse);

      clock = Duration.zero;
      final again = await preview();
      expect((await post(ack(again)))['disposition'], 'verified');
      final pairedBytes = store.file.readAsBytesSync();
      expect(
          (await post(packet('pair.visual.reconcile', {
            'sessionId': staleId,
            'phoneInstallationId': phone,
            'watchInstallationId': watch,
            'revoked': true,
          })))['reason'],
          'association-mismatch');
      expect(
          (await post(packet('pair.visual.reconcile', {
            'sessionId': again['sessionId'],
            'phoneInstallationId': phone,
            'watchInstallationId': other,
            'revoked': true,
          })))['reason'],
          'association-mismatch');
      expect(store.file.readAsBytesSync(), pairedBytes);

      expect(pair.unpair(sessionId: again['sessionId']! as String), isTrue);
      expect(pair.associationState, 'revoked');
      expect(pair.readVerifiedAssociation(), isNull);
      final revokedBytes = store.file.readAsBytesSync();
      final learned = await post(packet('pair.visual.reconcile', {
        'sessionId': again['sessionId'],
        'phoneInstallationId': phone,
        'watchInstallationId': watch,
        'revoked': false,
      }));
      expect(learned['revoked'], isTrue);
      expect(learned['disposition'], 'verified');
      expect(store.file.readAsBytesSync(), revokedBytes);
      expect((await post(ack(again)))['reason'], 'association-revoked');
      expect(
          (await post(packet('pair.visual.reconcile', {
            'sessionId': again['sessionId'],
            'phoneInstallationId': phone,
            'watchInstallationId': watch,
            'revoked': true,
          })))['revoked'],
          isTrue);
      expect(store.file.readAsBytesSync(), revokedBytes);
      expectHistoricalUntouched();
    });

    test('uncertain evidence is replaced only by a new confirmed session',
        () async {
      store.file.parent.createSync(recursive: true);
      File('${store.file.path}.tmp').writeAsStringSync(
        '{"schema":"forref.device-association.v2"}',
        flush: true,
      );
      expect(store.read(phoneInstallationId: phone).absent, isTrue);
      store.file.writeAsStringSync('{', flush: true);
      expect(pair.associationState, 'uncertain');
      expect(pair.start(), isFalse);
      expect(pair.start(recover: true), isTrue);
      final visual = await post(packet(
        'pair.visual.poll',
        {'watchInstallationId': watch},
      ));
      final shown = (visual['visual']! as Map).cast<String, Object?>();
      expect(pair.confirm(shown['sessionId']! as String), isTrue);
      expect((await post(ack(shown)))['disposition'], 'verified');
      expect(pair.associationState, 'associated');
      expect(store.file.readAsStringSync(), isNot('{'));
      expect(File('${store.file.path}.tmp').existsSync(), isFalse);
      expectHistoricalUntouched();
    });
  });

  test(
      'live coordinator restarts on the same association and ignores VPC files',
      () async {
    final root =
        Directory.systemTemp.createTempSync('forref-association-live-');
    final historical = File('${root.path}/forref_watch_visual_pair_v1.json');
    historical.writeAsStringSync('historical-vpc', flush: true);
    final historicalBytes = historical.readAsBytesSync();
    final db =
        LocalMatchDatabase(NativeDatabase(File('${root.path}/setup.sqlite')));
    final composition =
        await MatchApplicationComposition.open(storageRoot: root);
    MatchConfigurationBoundary(
      database: db,
      store: composition.boundary.durableStore,
      rulesStore: MatchCompetitionRulesStore(root),
      storageRoot: root,
      localIssuerInstallationId: phone,
      localPrincipalId: 'referee',
    ).bind();
    final http = HttpClient();
    var sync = WatchSyncCoordinator()..provisionPort = 0;
    addTearDown(() async {
      http.close(force: true);
      await sync.close();
      await db.close();
      await composition.close();
      root.deleteSync(recursive: true);
    });

    void bind(WatchSyncCoordinator coordinator) {
      coordinator.bind(
        storageRoot: root,
        database: db,
        boundary: composition.boundary,
        phoneOriginDeviceId: phone,
        principalId: 'referee',
      );
    }

    Future<Map<String, Object?>> post(Map<String, Object?> body) async {
      final request = await http.postUrl(Uri.parse(
        'http://${sync.endpoint}$forrefWatchTransportPath',
      ));
      request.write(jsonEncode(body));
      final response = await request.close();
      return jsonDecode(await response.transform(utf8.decoder).join())
          as Map<String, Object?>;
    }

    bind(sync);
    await sync.restore();
    final draft = await db.createMatchDraft(DateTime.utc(2026, 12, 6));
    await db.upsertMatch(draft.copyWith(
      teams: Teams(
        home: draft.teams.home.copyWith(name: 'Știința'),
        away: draft.teams.away.copyWith(name: 'Oaspeți'),
      ),
    ));
    await expectLater(
      db.issueMatchDocument(
        matchId: draft.matchId,
        issuerInstallationId: phone,
        recipientInstallationId: watch,
        principalId: 'referee',
        associationId: staleId,
      ),
      throwsA(
        isA<ConfigurationFrozen>().having(
          (error) => error.reason,
          'reason',
          'document-pairing',
        ),
      ),
    );
    expect(await sync.startVisualPairing(), isTrue);
    expect(sync.listenerBinds, 1);
    expect(
        (await post({
          'protocolVersion': 1,
          'operation': 'pair.visual.poll',
          'watchInstallationId': watch,
        }))['reason'],
        'protocol-version');
    expect(
        File('${root.path}/$deviceAssociationFileName').existsSync(), isFalse);
    final preview = await post({
      'protocolVersion': 2,
      'operation': 'pair.visual.poll',
      'watchInstallationId': watch,
    });
    final visual = (preview['visual']! as Map).cast<String, Object?>();
    expect(sync.visualPairing!.confirm(visual['sessionId']! as String), isTrue);
    final verified = await post({
      'protocolVersion': 2,
      'operation': 'pair.visual.ack',
      'sessionId': visual['sessionId'],
      'phoneInstallationId': phone,
      'watchInstallationId': watch,
    });
    expect(verified['disposition'], 'verified');
    expect(verified.containsKey('code'), isFalse);
    final bytes =
        File('${root.path}/$deviceAssociationFileName').readAsBytesSync();
    expect(
        (jsonDecode(utf8.decode(bytes)) as Map).containsKey('code'), isFalse);
    final issued = await db.issueMatchDocument(
      matchId: draft.matchId,
      issuerInstallationId: phone,
      recipientInstallationId: watch,
      principalId: 'referee',
      associationId: visual['sessionId']! as String,
    );
    expect(issued.canonical, isNotEmpty);

    await sync.close();
    sync = WatchSyncCoordinator()..provisionPort = 0;
    bind(sync);
    await sync.restore();
    expect(sync.listenerBinds, 1);
    expect(
        (await post({
          'protocolVersion': 2,
          'operation': 'pair.visual.ack',
          'sessionId': visual['sessionId'],
          'phoneInstallationId': phone,
          'watchInstallationId': watch,
        }))['disposition'],
        'verified');
    expect(
      File('${root.path}/$deviceAssociationFileName').readAsBytesSync(),
      bytes,
    );
    expect(historical.readAsBytesSync(), historicalBytes);
    expect(sync.visualPairing!.readVerifiedAssociation()?.associationId,
        visual['sessionId']);
  });
}
