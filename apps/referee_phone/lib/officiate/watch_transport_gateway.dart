import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

const int forrefWatchProvisionPort = 47221;
const String forrefWatchProvisionPath = '/watch-provision/v1';
const String forrefWatchTransportPath = '/watch-transport/v1';

enum WatchTransportRoute {
  pairing,
  visualPairing,
  visualAssociation,
  configuration,
  configurationDocument,
  rehearsalReturn,
  inventory,
  training,
  voiceTranscript,
  fixtureMemoryReturn,
  enrollment,
  diagnostic,
  selectedDiagnostic,
}

typedef WatchTransportHandler = Future<Map<String, Object?>> Function(
  Map<String, Object?>? body,
);

/// One application socket. Routing is by version and operation, never by
/// which pairing/transfer exchange opened the socket or last used it.
final class WatchTransportGateway {
  WatchTransportGateway({required int port})
      : _loopback = WatchLoopback(port, path: forrefWatchTransportPath);

  final WatchLoopback _loopback;
  final _handlers = <WatchTransportRoute, WatchTransportHandler>{};

  String get endpoint => _loopback.endpoint;
  int get bindCount => _loopback.bindCount;

  void register(WatchTransportRoute route, WatchTransportHandler handler) {
    if (_handlers.containsKey(route)) throw StateError('duplicate route');
    _handlers[route] = handler;
  }

  Future<bool> start() => _loopback.start(_dispatch);
  Future<void> close() => _loopback.close();

  Future<Map<String, Object?>> _dispatch(Map<String, Object?>? body) async {
    if (body == null) return _refused('message');
    final version = body['protocolVersion'];
    if (version is! int) return _refused('protocol-version');
    if (version == 2) return _dispatchAssociationV2(body);
    if (version != 1) return _refused('protocol-version');
    final operation = body['operation'];
    final (route, legacyOperation) = switch (operation) {
      'pair.pending' => (WatchTransportRoute.pairing, 'pending'),
      'pair.visual.poll' => (
          WatchTransportRoute.visualPairing,
          'pair.visual.poll'
        ),
      'pair.visual.ack' => (
          WatchTransportRoute.visualPairing,
          'pair.visual.ack'
        ),
      'pair.visual.reconcile' => (
          WatchTransportRoute.visualPairing,
          'pair.visual.reconcile'
        ),
      'configuration.pending' => (WatchTransportRoute.configuration, 'pending'),
      'configuration.verified' => (
          WatchTransportRoute.configuration,
          'verified'
        ),
      'configuration.list' => (
          WatchTransportRoute.configurationDocument,
          'configuration.list'
        ),
      'configuration.fetch' => (
          WatchTransportRoute.configurationDocument,
          'configuration.fetch'
        ),
      'configuration.stored' => (
          WatchTransportRoute.configurationDocument,
          'configuration.stored'
        ),
      'enrollment.pending' => (WatchTransportRoute.enrollment, 'pending'),
      'diagnostic.pending' => (WatchTransportRoute.diagnostic, 'pending'),
      'diagnostic.lock' => (WatchTransportRoute.diagnostic, 'lock'),
      'diagnostic.activation' => (WatchTransportRoute.diagnostic, 'activation'),
      'diagnostic.selected-lock' => (
          WatchTransportRoute.selectedDiagnostic,
          'selected-lock'
        ),
      'diagnostic.selected-activation' => (
          WatchTransportRoute.selectedDiagnostic,
          'selected-activation'
        ),
      // No app registers the fixture route. It is not the sporting protocol.
      'memory.return.fixture' => (
          WatchTransportRoute.fixtureMemoryReturn,
          'memory.return.fixture'
        ),
      'rehearsal.return' => (
          WatchTransportRoute.rehearsalReturn,
          'rehearsal.return'
        ),
      'watch.snapshot' => (WatchTransportRoute.inventory, 'watch.snapshot'),
      'training.plan.pull' => (
          WatchTransportRoute.training,
          'training.plan.pull'
        ),
      'training.plan.stored' => (
          WatchTransportRoute.training,
          'training.plan.stored'
        ),
      'training.result.push' => (
          WatchTransportRoute.training,
          'training.result.push'
        ),
      'voice.transcribe' => (
          WatchTransportRoute.voiceTranscript,
          'voice.transcribe'
        ),
      'memory.return' => (null, 'disabled'),
      _ => (null, 'operation'),
    };
    if (route == null) return _refused(legacyOperation);
    if (legacyOperation == 'pending' &&
        !body.keys.every(_pendingFields.contains)) {
      return _refused('message');
    }
    final handler = _handlers[route];
    if (handler == null) return _refused('missing');
    return handler({...body, 'operation': legacyOperation});
  }

  /// Version 2 is only the current visual association. Historical fixtures keep
  /// version 1 on [WatchTransportRoute.visualPairing]. With no v2 handler,
  /// version 2 still refuses as a protocol mismatch.
  Future<Map<String, Object?>> _dispatchAssociationV2(
    Map<String, Object?> body,
  ) async {
    final operation = body['operation'];
    if (operation != 'pair.visual.poll' &&
        operation != 'pair.visual.ack' &&
        operation != 'pair.visual.reconcile') {
      return _refused('protocol-version');
    }
    final handler = _handlers[WatchTransportRoute.visualAssociation];
    if (handler == null) return _refused('protocol-version');
    return handler(body);
  }
}

const _pendingFields = {
  'protocolVersion',
  'operation',
  'installationId',
  'requestId',
  'generation',
  'witness',
  'matchId',
};

/// Existing debug HTTP adapter, shared by the gateway and standalone fixtures.
final class WatchLoopback {
  WatchLoopback(this.port, {required this.path});

  final int port;
  final String path;
  HttpServer? _server;
  Future<bool>? _starting;
  bool _closed = false;
  int bindCount = 0;

  String get endpoint => _server == null ? '' : '127.0.0.1:${_server!.port}';

  Future<bool> start(
    WatchTransportHandler handle, {
    String Function()? diagnosticMatchId,
  }) {
    if (_closed || !kDebugMode) return Future.value(false);
    if (_server != null) return Future.value(true);
    return _starting ??= _bind(handle, diagnosticMatchId).whenComplete(() {
      _starting = null;
    });
  }

  Future<bool> _bind(
    WatchTransportHandler handle,
    String Function()? diagnosticMatchId,
  ) async {
    try {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
      if (_closed || server.address.address != '127.0.0.1') {
        await server.close(force: true);
        return false;
      }
      _server = server;
      bindCount++;
      server.listen(
        (request) => _answer(request, path, handle, diagnosticMatchId),
        onError: (Object _) {},
      );
      debugPrint('FORREF_PROVISION listening=$endpoint');
      return true;
    } on Object {
      return false;
    }
  }

  Future<void> close() async {
    _closed = true;
    await _starting;
    final server = _server;
    _server = null;
    await server?.close(force: true);
  }
}

Future<void> _answer(
  HttpRequest request,
  String path,
  WatchTransportHandler handle,
  String Function()? diagnosticMatchId,
) async {
  final response = request.response;
  final started = DateTime.now();
  try {
    response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
    response.headers.contentType = ContentType.json;
    if (request.method == 'GET' &&
        (request.uri.path == '/' || request.uri.path == path)) {
      response.statusCode = HttpStatus.ok;
      _write(response, {
        'disposition': 'listening',
        'reason': 'listening',
        'writes': 0,
        'matchId': diagnosticMatchId?.call() ?? '',
        'saved': false,
        'd1Certified': false,
      });
      return;
    }
    if (request.method != 'POST' || request.uri.path != path) {
      response.statusCode = HttpStatus.notFound;
      _write(response, _refused('path'));
      return;
    }
    var answer = await handle(await _readBody(request));
    // Older Watch builds validate the exact v1 response key set.
    if (answer.containsKey('matchPresentation') &&
        request.headers['x-forref-match-presentation']?.first != '1') {
      answer = {...answer}..remove('matchPresentation');
    }
    final disposition = answer['disposition'];
    response.statusCode = switch (disposition) {
      'prepared' ||
      'verified' ||
      'locked' ||
      'recorded' ||
      'staged' ||
      'received' ||
      'stored' ||
      'duplicate' ||
      'transcript' =>
        HttpStatus.ok,
      'unavailable' => HttpStatus.serviceUnavailable,
      _ => HttpStatus.conflict,
    };
    _write(response, answer,
        escapeReplacementCharacter: answer.containsKey('plans') ||
            answer.containsKey('planName') ||
            answer.containsKey('associationId') &&
                (answer.containsKey('canonical') ||
                    answer.containsKey('matches') ||
                    answer['receipt'] is String));
    debugPrint(
      'FORREF_PROVISION tx=response disposition=$disposition reason=${answer['reason'] ?? ''} http=${response.statusCode} elapsed=${DateTime.now().difference(started).inMilliseconds}',
    );
  } on Object {
    response.statusCode = HttpStatus.internalServerError;
    _write(response, const {
      'disposition': 'unavailable',
      'reason': 'bridge',
      'durable': false,
      'saved': false,
      'd1Certified': false,
    });
    debugPrint('FORREF_PROVISION tx=recover reason=bridge http=500');
  } finally {
    await response.close();
  }
}

Map<String, Object?> _refused(String reason) => {
      'disposition': 'refused',
      'reason': reason,
      'durable': false,
      'saved': false,
      'd1Certified': false,
    };

const maxSportingBody = 16384;
// Watch training_store.js bounds the UTF-8 execution and GPS file separately.
// Optional pulseV1 adds up to 46,000 ASCII bytes and motionV1 adds up to 132,000. Only training may use both.
const maxTrainingResultBody = 64000 + 48000 + 1024;
const maxVoiceBody = 160000;

Future<Map<String, Object?>?> _readBody(HttpRequest request) async {
  final chunks = <int>[];
  await for (final chunk in request) {
    if (chunk.length > maxVoiceBody + 132000 - chunks.length) return null;
    chunks.addAll(chunk);
  }
  if (chunks.isEmpty) return null;
  try {
    final decoded = jsonDecode(utf8.decode(chunks));
    if (decoded is! Map) return null;
    final execution = decoded['execution'];
    final pulse = execution is Map ? execution['pulseV1'] : null;
    final motion = execution is Map ? execution['motionV1'] : null;
    final motionBytes =
        motion is String && motion.length <= 132000 ? motion.length : 0;
    final pulseBytes =
        pulse is String && pulse.length <= 46000 ? pulse.length : 0;
    final limit = switch (decoded['operation']) {
      'voice.transcribe' => maxVoiceBody,
      'training.result.push' =>
        maxTrainingResultBody + pulseBytes + motionBytes,
      _ => maxSportingBody,
    };
    if (chunks.length > limit) return null;
    return decoded.cast<String, Object?>();
  } on FormatException {
    return null;
  }
}

void _write(HttpResponse response, Map<String, Object?> body,
    {bool escapeReplacementCharacter = false}) {
  final json = jsonEncode(body);
  // Zepp can return decoded text only. Escape literal U+FFFD in the outer
  // JSON so the Side Service can detect decoder-inserted replacements.
  final bytes = utf8.encode(
      escapeReplacementCharacter ? json.replaceAll('\uFFFD', r'\ufffd') : json);
  response.contentLength = bytes.length;
  response.add(bytes);
}
