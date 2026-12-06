import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/officiate/visual_watch_pairing.dart';
import 'package:referee_phone/officiate/watch_transport_gateway.dart';

const phone = '12345678-2222-4222-8222-123456789abc';
const watch = '12345678-3333-4333-8333-123456789abc';
const other = '12345678-4444-4444-8444-123456789abc';

void main() {
  late Directory root;
  late VisualPairStore store;
  late VisualWatchPairing pair;
  late Duration clock;

  VisualWatchPairing reopen({String? legacy, bool uncertain = false}) {
    final controller = VisualWatchPairing(
      phoneInstallationId: phone,
      store: store,
      elapsed: () => clock,
    )..restore(legacyWatch: legacy, legacyUncertain: uncertain);
    addTearDown(controller.dispose);
    return controller;
  }

  Map<String, Object?> packet(String operation, Map<String, Object?> fields) =>
      {'protocolVersion': 1, 'operation': operation, ...fields};
  Map<String, Object?> poll([String candidate = watch]) => pair
      .handle(packet('pair.visual.poll', {'watchInstallationId': candidate}));
  Map<String, Object?> offer(Map<String, Object?> reply) =>
      Map<String, Object?>.of(reply['visual']! as Map<String, Object?>);
  Map<String, Object?> tuple(Map<String, Object?> offer) => offer
    ..remove('mode')
    ..remove('phase')
    ..remove('remainingMs');
  Map<String, Object?> ack(Map<String, Object?> fields) =>
      pair.handle(packet('pair.visual.ack', fields));
  Map<String, Object?> stagedPoll(Map<String, Object?> fields) =>
      pair.handle(packet('pair.visual.poll', fields));

  List<String> captureDiagnostics() {
    final lines = <String>[];
    final previous = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null && message.startsWith('FORREF_VPC_DIAG ')) {
        lines.add(message);
      }
    };
    addTearDown(() => debugPrint = previous);
    return lines;
  }

  Map<String, Object?> approval([String candidate = watch]) {
    final preview = offer(poll(candidate));
    expect(preview['phase'], 'compare');
    expect(pair.confirm(pair.sessionId!), isTrue);
    expect(pair.confirm(pair.sessionId!), isTrue);
    expect(pair.verified, isFalse);
    return tuple(offer(poll(candidate)));
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('forref-vpc-');
    addTearDown(() => root.deleteSync(recursive: true));
    store = VisualPairStore(root);
    clock = Duration.zero;
    pair = reopen();
  });

  test('code, one pending session, exact confirm and persisted ACK replay', () {
    expect(pair.start(), isTrue);
    expect(pair.start(), isFalse);
    expect(pair.start(replace: true), isFalse);
    expect(pair.code, matches('^[$visualPairAlphabet]{5}\$'));
    expect(pair.confirm(pair.sessionId!), isFalse);
    final preview = offer(poll());
    expect(preview, containsPair('code', pair.code));
    expect(preview, containsPair('remainingMs', 60000));
    expect(ack(tuple(Map.of(preview)))['ok'], isFalse);
    expect(store.read(), isNull);
    expect(poll(other)['reason'], 'candidate');
    final bound = approval();
    expect(bound['phoneInstallationId'], phone);
    expect(ack({...bound, 'watchInstallationId': other})['ok'], isFalse);
    expect(ack({...bound, 'code': 'ZZZZZ', 'extra': true})['ok'], isFalse);
    final exact = ack(bound);
    expect(exact, {'ok': true, 'disposition': 'verified', ...bound});
    expect(pair.associatedWatch, watch);
    final original = store.file.readAsStringSync();

    clock = const Duration(minutes: 5);
    pair = reopen();
    expect(pair.verified, isTrue);
    expect(ack(bound), exact);
    final recovery = offer(pair.handle(packet('pair.visual.poll', bound)));
    expect(recovery['remainingMs'], 0);
    expect(recovery['phase'], 'approved');
    expect(store.file.readAsStringSync(), original);
    expect(root.listSync(),
        [isA<File>().having((f) => f.path, 'path', store.file.path)]);
  });

  test('rejection, expiration, and a fresh session refuse stale approval', () {
    expect(pair.start(), isTrue);
    final cancelled = tuple(offer(poll()));
    final oldId = pair.sessionId!;
    final oldCode = pair.code;
    expect(pair.cancel(oldId), isTrue);
    expect(pair.confirm(oldId), isFalse);
    expect(ack(cancelled)['ok'], isFalse);
    expect(pair.start(), isTrue);
    expect(pair.code, isNot(oldCode));
    expect(pair.sessionId, isNot(oldId));
    expect(ack(cancelled)['ok'], isFalse);
    final newTuple = approval();
    clock = visualPairLifetime;
    expect(ack(newTuple)['reason'], 'session-expired');
    expect(pair.status, 'expired');
    expect(store.read(), isNull);
  });

  test('phone restart abandons uncommitted approval and preserves prior pair',
      () {
    pair = reopen(legacy: watch);
    expect(pair.start(), isTrue);
    expect(poll(other)['reason'], 'candidate');
    expect(offer(poll())['mode'], 'upgrade');
    final bound = approval();
    pair = reopen(legacy: watch);
    expect(pair.associatedWatch, watch);
    expect(pair.verified, isFalse);
    expect(ack(bound)['ok'], isFalse);
    expect(pair.handle(packet('pair.visual.poll', bound))['reason'],
        'session-expired');
    expect(store.read(), isNull);
  });

  test('interrupted replacement keeps the old verified association', () {
    expect(pair.start(), isTrue);
    final prior = approval();
    final priorAck = ack(prior);
    expect(pair.start(), isTrue);
    expect(poll(other)['reason'], 'candidate');
    expect(pair.cancel(pair.sessionId!), isTrue);
    expect(pair.start(replace: true), isTrue);
    expect(poll(watch)['reason'], 'candidate');
    expect(offer(poll(other))['mode'], 'replace');
    final next = tuple(offer(poll(other)));
    expect(pair.confirm(pair.sessionId!), isTrue);
    final interrupted = Directory('${store.file.path}.pending')..createSync();
    expect(ack(next)['reason'], 'storage');
    expect(ack(prior), priorAck);
    expect(pair.associatedWatch, watch);
    expect(store.read()?.tuple.watchInstallationId, watch);
    interrupted.deleteSync();
    expect(ack(next)['ok'], isTrue);
    expect(pair.associatedWatch, other);
    expect(ack(prior)['ok'], isFalse);
  });

  test('corrupt persisted evidence and ambiguous legacy fail closed', () {
    pair = reopen(uncertain: true);
    expect(pair.start(), isFalse);
    expect(pair.status, 'storage');
    store.file.writeAsStringSync('{"sessionId":"partial"}', flush: true);
    pair = reopen(legacy: watch);
    expect(pair.verified, isFalse);
    expect(pair.start(replace: true), isFalse);
    expect(poll()['reason'], 'storage');
  });

  test('an in-memory success cannot replay after committed evidence is lost',
      () {
    expect(pair.start(), isTrue);
    final bound = approval();
    expect(ack(bound)['ok'], isTrue);
    store.file.deleteSync();
    expect(ack(bound)['reason'], 'storage');
    expect(pair.verified, isFalse);
    pair.restore();
    expect(pair.start(), isFalse);
  });

  test('cancelling while already paired does not revoke or rewrite evidence',
      () {
    expect(pair.start(), isTrue);
    final bound = approval();
    expect(ack(bound)['ok'], isTrue);
    final original = store.file.readAsStringSync();
    expect(pair.start(), isTrue);
    final pending = tuple(offer(poll()));
    expect(pair.cancel(pair.sessionId!), isTrue);
    expect(pair.status, 'cancelled');
    expect(pair.associationState, 'associated');
    expect(pair.readVerifiedAssociation()?.sessionId, bound['sessionId']);
    expect(ack(pending)['ok'], isFalse);
    expect(store.file.readAsStringSync(), original);
  });

  test('explicit visual recovery preserves unreadable bytes through restart',
      () {
    const raw = [0xff, 0x7b, 0x00, 0x61];
    store.file.writeAsBytesSync(raw, flush: true);
    pair = reopen(legacy: other);
    expect(pair.associationState, 'uncertain');
    expect(pair.start(), isFalse);
    expect(poll()['reason'], 'storage');
    expect(pair.start(recover: true), isTrue);
    expect(pair.cancel(pair.sessionId!), isTrue);
    expect(pair.associationState, 'uncertain');
    expect(store.file.readAsBytesSync(), raw);
    expect(pair.start(recover: true), isTrue);
    final bound = approval();
    final blocking = Directory('${store.file.path}.pending')..createSync();
    expect(ack(bound)['reason'], 'storage');
    expect(pair.readVerifiedAssociation(), isNull);
    expect(store.file.readAsBytesSync(), raw);
    blocking.deleteSync();
    expect(ack(bound)['ok'], isTrue);
    final archive =
        File('${store.file.path}.history/recovery-${bound['sessionId']}.bin');
    expect(archive.readAsBytesSync(), raw);
    pair = reopen(legacy: other);
    expect(pair.associationState, 'associated');
    expect(pair.associatedWatch, watch);
    expect(archive.readAsBytesSync(), raw);
  });

  test('a lone interrupted staging file is not first use', () {
    final abandoned = File('${store.file.path}.pending')
      ..writeAsStringSync('{"truncated":', flush: true);
    pair = reopen(legacy: other);
    expect(pair.associationState, 'uncertain');
    expect(pair.start(), isFalse);
    expect(pair.start(recover: true), isTrue);
    final fresh = approval();
    expect(ack(fresh)['ok'], isTrue);
    final archive = File(
        '${store.file.path}.history/recovery-${fresh['sessionId']}.pending.bin');
    expect(archive.readAsStringSync(), abandoned.readAsStringSync());
    pair = reopen();
    expect(pair.verified, isTrue);
  });

  test('D04 traces only staged polls and keeps the existing disk checks', () {
    expect(pair.start(), isTrue);
    final bound = approval();
    expect(ack(bound)['ok'], isTrue);
    final original = store.file.readAsBytesSync();
    final probe = _PairFileProbe(store.file.path);
    final lines = captureDiagnostics();
    const storageRefusal = {
      'disposition': 'refused',
      'ok': false,
      'reason': 'storage',
    };

    IOOverrides.runWithIOOverrides(() {
      store = VisualPairStore(root);
      pair = reopen();
      probe.reads = 0;
      expect(poll()['reason'], 'session-expired');
      expect(probe.reads, 1);
      expect(stagedPoll({...bound, 'watchInstallationId': other})['reason'],
          'session-expired');
      expect(probe.reads, 2);
      expect(stagedPoll(bound), {
        'disposition': 'prepared',
        'ok': true,
        'visual': {
          ...bound,
          'remainingMs': 0,
          'phase': 'approved',
          'mode': 'pair'
        },
      });
      expect(probe.reads, 4);

      // The exact same packet can fail at the initial gate or at replay's
      // second read. Neither failure may approve or write anything.
      probe.failOnRead = 5;
      expect(stagedPoll(bound), storageRefusal);
      expect(probe.reads, 5);
      probe.failOnRead = 7;
      expect(stagedPoll(bound), storageRefusal);
      expect(probe.reads, 7);
      expect(pair.status, 'storage');
      expect(stagedPoll(bound), storageRefusal);
      expect(probe.reads, 7);
      expect(probe.writes, 0);
    }, probe);

    expect(lines, [
      'FORREF_VPC_DIAG hop=phone op=poll stage=refusal reason=session-expired',
      'FORREF_VPC_DIAG D04 hop=phone op=poll stage=stagedPoll committed=mismatch check=replay readback=notRun',
      'FORREF_VPC_DIAG hop=phone op=poll stage=refusal reason=session-expired',
      'FORREF_VPC_DIAG D04 hop=phone op=poll stage=stagedPoll committed=match check=replay readback=matched',
      'FORREF_VPC_DIAG D04 hop=phone op=poll stage=stagedPoll committed=match check=preflight readback=failed',
      'FORREF_VPC_DIAG hop=phone op=poll stage=refusal reason=storage',
      'FORREF_VPC_DIAG D04 hop=phone op=poll stage=stagedPoll committed=match check=replay readback=failed',
      'FORREF_VPC_DIAG hop=phone op=poll stage=refusal reason=storage',
      'FORREF_VPC_DIAG D04 hop=phone op=poll stage=stagedPoll committed=match check=preflight readback=notRun',
      'FORREF_VPC_DIAG hop=phone op=poll stage=refusal reason=storage',
    ]);
    expect(store.file.readAsBytesSync(), original);
    expect(root.listSync().map((entry) => entry.path), [store.file.path]);
  });

  test('ACK and ownership traces reveal no tuple, packet or disk contents', () {
    final lines = captureDiagnostics();
    expect(pair.start(), isTrue);
    final preview = tuple(offer(poll()));
    expect(stagedPoll(preview)['reason'], 'session-expired');
    expect(ack(preview)['reason'], 'session');
    expect(store.file.existsSync(), isFalse);
    expect(poll(other)['reason'], 'candidate');
    expect(pair.confirm(pair.sessionId!), isTrue);
    expect(stagedPoll(preview)['ok'], isTrue);
    expect(store.file.existsSync(), isFalse);
    final badCode = preview['code'] == 'ABCDE' ? 'ZZZZZ' : 'ABCDE';
    expect(ack({...preview, 'code': badCode})['reason'], 'session');
    final exact = ack(preview);
    expect(exact, {'disposition': 'verified', 'ok': true, ...preview});
    final original = store.file.readAsBytesSync();
    expect(ack(preview), exact);
    expect(store.file.readAsBytesSync(), original);

    final identity = Map.of(preview)..remove('code');
    expect(
        pair.handle(packet('pair.visual.reconcile',
            {...identity, 'watchInstallationId': other, 'revoked': true})),
        {
          'disposition': 'refused',
          'ok': false,
          'reason': 'association-mismatch',
        });
    expect(store.file.readAsBytesSync(), original);
    expect(pair.verified, isTrue);
    expect(
        pair.handle(
            packet('pair.visual.reconcile', {...identity, 'revoked': false})),
        {'ok': true, 'disposition': 'verified', ...identity, 'revoked': false});
    expect(pair.handle(packet('injected\nFORREF_VPC_DIAG', {}))['reason'],
        'operation');
    expect(lines, [
      'FORREF_VPC_DIAG D04 hop=phone op=poll stage=stagedPoll committed=absent check=replay readback=notRun',
      'FORREF_VPC_DIAG hop=phone op=poll stage=refusal reason=session-expired',
      'FORREF_VPC_DIAG hop=phone op=ack stage=refusal reason=session',
      'FORREF_VPC_DIAG hop=phone op=poll stage=refusal reason=candidate',
      'FORREF_VPC_DIAG D04 hop=phone op=poll stage=stagedPoll committed=absent check=replay readback=notRun',
      'FORREF_VPC_DIAG hop=phone op=ack stage=refusal reason=session',
      'FORREF_VPC_DIAG hop=phone op=ack stage=ackCommit readback=matched',
      'FORREF_VPC_DIAG hop=phone op=ack stage=ackReplay readback=matched',
      'FORREF_VPC_DIAG hop=phone op=reconcile stage=refusal reason=association-mismatch ownership=unmatched',
      'FORREF_VPC_DIAG hop=phone op=reconcile stage=ownership ownership=current revoked=false',
      'FORREF_VPC_DIAG hop=phone op=unknown stage=refusal reason=operation',
    ]);
  });

  test('a throwing diagnostic sink cannot authorize, block or rewrite', () {
    final previous = debugPrint;
    debugPrint = (_, {int? wrapWidth}) => throw StateError('sink unavailable');
    addTearDown(() => debugPrint = previous);
    expect(pair.start(), isTrue);
    final bound = tuple(offer(poll()));
    expect(ack(bound)['reason'], 'session');
    expect(stagedPoll(bound)['reason'], 'session-expired');
    expect(store.read(), isNull);
    expect(pair.confirm(pair.sessionId!), isTrue);
    expect(ack(bound), {'disposition': 'verified', 'ok': true, ...bound});
    final original = store.file.readAsBytesSync();
    expect(offer(stagedPoll(bound))['remainingMs'], 0);
    expect(ack(bound), {'disposition': 'verified', 'ok': true, ...bound});
    expect(store.file.readAsBytesSync(), original);
  });

  test('real loopback dispatches visual pairing on the same listener',
      () async {
    final gateway = WatchTransportGateway(port: 0);
    final client = HttpClient();
    addTearDown(gateway.close);
    addTearDown(() => client.close(force: true));
    var configCalls = 0;
    var legacyCalls = 0;
    var visualCalls = 0;
    gateway.register(WatchTransportRoute.pairing, (_) async {
      legacyCalls++;
      return {'disposition': 'prepared'};
    });
    gateway.register(WatchTransportRoute.visualPairing, (body) async {
      visualCalls++;
      return pair.handle(body);
    });
    gateway.register(WatchTransportRoute.configuration, (_) async {
      configCalls++;
      return {'disposition': 'prepared'};
    });
    expect(await gateway.start(), isTrue);
    expect(pair.start(), isTrue);
    Future<({int status, List<int> bytes})> postRaw(
        Map<String, Object?> body) async {
      final req = await client.postUrl(
          Uri.parse('http://${gateway.endpoint}$forrefWatchTransportPath'));
      req.write(jsonEncode(body));
      final res = await req.close();
      return (
        status: res.statusCode,
        bytes: await consolidateHttpClientResponseBytes(res)
      );
    }

    Future<Map<String, Object?>> post(Map<String, Object?> body) async =>
        jsonDecode(utf8.decode((await postRaw(body)).bytes))
            as Map<String, Object?>;

    final preview =
        await post(packet('pair.visual.poll', {'watchInstallationId': watch}));
    expect(preview['ok'], isTrue);
    expect(pair.confirm(pair.sessionId!), isTrue);
    final bound = tuple(offer(preview));
    final wireTuple = {
      'sessionId': bound['sessionId'],
      'phoneInstallationId': phone,
      'watchInstallationId': watch,
      'code': bound['code'],
    };
    final ackPacket = packet('pair.visual.ack', bound);
    expect((await post(ackPacket))['ok'], isTrue);
    final original = store.file.readAsBytesSync();
    final replay = await postRaw(packet('pair.visual.poll', bound));
    expect(replay.status, HttpStatus.ok);
    expect(
        replay.bytes,
        utf8.encode(jsonEncode({
          'disposition': 'prepared',
          'ok': true,
          'visual': {
            ...wireTuple,
            'remainingMs': 0,
            'phase': 'approved',
            'mode': 'pair'
          },
        })));
    final replayAck = await postRaw(ackPacket);
    expect(replayAck.status, HttpStatus.ok);
    expect(
        replayAck.bytes,
        utf8.encode(jsonEncode({
          'disposition': 'verified',
          'ok': true,
          ...wireTuple,
        })));
    final refused = await postRaw(
        packet('pair.visual.poll', {...bound, 'watchInstallationId': other}));
    expect(refused.status, HttpStatus.conflict);
    expect(
        refused.bytes,
        utf8.encode(
            '{"disposition":"refused","ok":false,"reason":"session-expired"}'));
    expect(store.file.readAsBytesSync(), original);
    expect(
        (await post(
            packet('pair.pending', {'watchInstallationId': watch})))['reason'],
        'message');
    expect(
        (await post(packet('configuration.pending',
            {'watchInstallationId': watch})))['reason'],
        'message');
    expect(
        (await post({
          ...packet('pair.visual.poll', {'watchInstallationId': watch}),
          'protocolVersion': 2
        }))['reason'],
        'protocol-version');
    expect((await post(packet('memory.return', {})))['reason'], 'disabled');
    expect(configCalls, 0);
    expect(legacyCalls, 0);
    await post(packet('configuration.pending', {'installationId': watch}));
    await post(packet('pair.pending', {'installationId': watch}));
    expect(configCalls, 1);
    expect(legacyCalls, 1);
    expect(visualCalls, 5);
    expect(gateway.bindCount, 1);
  });
}

final class _PairFileProbe extends IOOverrides {
  _PairFileProbe(this.path);

  final String path;
  int reads = 0;
  int writes = 0;
  int? failOnRead;

  @override
  File createFile(String path) {
    final file = super.createFile(path);
    return path == this.path || path == '${this.path}.pending'
        ? _ObservedFile(file, this)
        : file;
  }
}

class _ObservedFile implements File {
  _ObservedFile(this.file, this.probe);

  final File file;
  final _PairFileProbe probe;

  @override
  String get path => file.path;

  @override
  Directory get parent => file.parent;

  @override
  Uint8List readAsBytesSync() {
    if (++probe.reads == probe.failOnRead) {
      throw FileSystemException('private disk contents', path);
    }
    return file.readAsBytesSync();
  }

  @override
  void writeAsBytesSync(List<int> bytes,
      {FileMode mode = FileMode.write, bool flush = false}) {
    probe.writes++;
    file.writeAsBytesSync(bytes, mode: mode, flush: flush);
  }

  @override
  File renameSync(String newPath) {
    probe.writes++;
    return file.renameSync(newPath);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
