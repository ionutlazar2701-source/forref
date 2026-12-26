import 'watch_snapshot.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/match_application/match_application_boundary.dart';
import 'package:referee_phone/officiate/minimal_watch_association.dart';
import 'package:referee_phone/officiate/rehearsal_return.dart';
import 'watch_match_report.dart' show WatchMatchReport;
import 'package:referee_phone/officiate/selected_match_activation.dart';
import 'package:referee_phone/officiate/watch_enroll_session.dart';
import 'package:referee_phone/officiate/watch_match_document_delivery.dart';
import 'package:referee_phone/officiate/watch_match_transfer.dart';
import 'package:referee_phone/officiate/watch_pairing_session.dart';
import 'package:referee_phone/officiate/watch_provision_debug_bridge.dart';
import 'package:referee_phone/officiate/voice_engine.dart';
import 'package:referee_phone/officiate/voice_transcript.dart';
import 'package:referee_phone/officiate/training_exchange.dart';
import 'package:referee_phone/officiate/watch_transport_gateway.dart';
import 'package:referee_phone/training/training_store.dart';
import 'package:referee_phone/officiate/watch_transfer_registry.dart';

import '../account/watch_activity.dart';

/// Application-owned pairing and match sync.
///
/// The application owns the gateway and its handlers. Leaving Settings or
/// switching operations does not close the socket. Closing the app does.
///
/// Paired is the stored installation. Ready means the gateway is bound.
/// Offline means the last bind failed and the installation was kept.
/// Reconnecting is a bind in progress. This listener is loopback HTTP inside
/// the debug process. It is not a Bluetooth socket, and an active match does
/// not need it. Zepp reaches it only while the Zepp app is running. Android
/// does not keep the listener after this process ends. The next launch binds
/// it again from the stored pairing, without a new UUID.
class WatchSyncCoordinator extends ChangeNotifier {
  WatchProvisionDebugBridge? _pair;
  WatchProvisionDebugBridge? _transfer;
  WatchTransportGateway? _gateway;
  MinimalWatchAssociation? visualPairing;
  WatchMatchDocumentDelivery? _documentDelivery;
  RehearsalReturn? _rehearsalReturn;
  TrainingExchange? _training;
  TrainingStore? trainingStore;
  WatchSnapshotStore? get inventory {
    final peer = visualPairing?.readVerifiedAssociation();
    return _closed || _root == null || peer == null
        ? null
        : WatchSnapshotStore(_root!, peer);
  }

  WatchActivityStore? watchActivities;
  bool watchActivityWriteFailed = false;
  final _voice = VoiceTranscript(transcribe: readClosedCard);
  final rehearsalReceipts = ValueNotifier<int>(0);
  final trainingReceipts = ValueNotifier<int>(0);
  final _matchDocuments = ValueNotifier<int>(0);
  VerifiedWatchAssociation? _documentPeer;

  // Only meaningful during synchronous notification. Unknown scope (including
  // pairing changes or expiry of several offers) requires a full refresh.
  String? _changedMatch;
  String? get changedMatch => _changedMatch;
  void _notifyMatch(String id, {bool rehearsal = false}) {
    if (_closed) return;
    final previous = _changedMatch;
    _changedMatch = id;
    try {
      if (rehearsal) {
        rehearsalReceipts.value++;
      } else {
        _matchDocuments.value++;
      }
    } finally {
      _changedMatch = previous;
    }
  }

  late final matchUpdates =
      Listenable.merge([_matchDocuments, rehearsalReceipts]);
  ({
    TrainingWatchTarget target,
    TrainingSyncReceipt receipt
  })? _lastTrainingReceipt;
  Future<void> _serial = Future<void>.value();
  bool _closed = false;
  String link = 'unpaired';
  Directory? _root;
  MatchApplicationBoundary? _boundary;
  LocalMatchDatabase? _database;
  String _origin = '';
  String _principal = '';
  int provisionPort = forrefWatchProvisionPort;

  WatchProvisionDebugBridge? get pairBridge => _pair;
  WatchProvisionDebugBridge? get transferBridge => _transfer;
  String get endpoint => _gateway?.endpoint ?? '';
  @visibleForTesting
  int get listenerBinds => _gateway?.bindCount ?? 0;
  static const _restoreRetryDelay = Duration(milliseconds: 250);

  void bind({
    required Directory storageRoot,
    required MatchApplicationBoundary boundary,
    required LocalMatchDatabase database,
    required String phoneOriginDeviceId,
    required String principalId,
  }) {
    _root = storageRoot;
    _listTarget = null;
    if (trainingStore?.root.path == storageRoot.path) {
      trainingStore!.invalidate();
    } else {
      trainingStore = TrainingStore(storageRoot);
    }
    watchActivities = WatchActivityStore(storageRoot);
    _boundary = boundary;
    _database = database;
    _origin = phoneOriginDeviceId;
    _principal = principalId;
    if (kDebugMode && !_closed && visualPairing == null) {
      visualPairing = MinimalWatchAssociation(
        phoneInstallationId: phoneOriginDeviceId,
        store: DeviceAssociationStore(storageRoot),
      )..addListener(_visualChanged);
      _documentDelivery = WatchMatchDocumentDelivery(
        database: database,
        pairing: visualPairing!,
        principalId: principalId,
        onOffersExpired: () {
          if (!_closed) _matchDocuments.value++;
        },
      );
      _rehearsalReturn = RehearsalReturn(
        root: storageRoot,
        database: database,
        pairing: visualPairing!,
      );
      _training =
          TrainingExchange(store: trainingStore!, pairing: visualPairing!);
    }
  }

  bool get trainingExchangeAvailable => !_closed && _training != null;

  TrainingSyncReceipt? get currentTrainingReceipt {
    final last = _lastTrainingReceipt;
    return !_closed && last != null && last.target == trainingWatchTarget
        ? last.receipt
        : null;
  }

  // Only for list labels. Admission and transfers always re-read the peer.
  ({TrainingWatchTarget? target})? _listTarget;
  TrainingWatchTarget? get trainingListTarget =>
      (_listTarget ??= (target: trainingWatchTarget,)).target;

  TrainingWatchTarget? get trainingWatchTarget {
    final pair = visualPairing?.readVerifiedAssociation();
    return pair == null
        ? null
        : (
            association: pair.associationId,
            installation: pair.watchInstallationId
          );
  }

  Future<String> offerTrainingPlan(String planId, {String? expectedHash}) =>
      serializeSession(() async {
        final exchange = _training;
        if (_closed || exchange == null) return 'disabled';
        final target = trainingWatchTarget;
        if (target == null) return 'unpaired';
        if (!await _startVisualListener() || _closed) return 'offline';
        if (trainingWatchTarget != target) return 'unpaired';
        try {
          final result = exchange.store
              .offer(planId, target: target, expectedHash: expectedHash);
          if (result == 'offered') {
            _observe(
                WatchActivityKind.trainingOffer, WatchActivityOutcome.pending,
                target: target, entity: planId, revision: expectedHash);
          }
          if (result == 'offered' || result == 'stored') {
            trainingReceipts.value++;
          }
          return result;
        } on Exception {
          return 'storage';
        }
      });

  void _visualChanged() {
    _listTarget = null;
    if (_closed) return;
    final peer = visualPairing?.readVerifiedAssociation();
    if (peer != _documentPeer) {
      _documentPeer = peer;
      _matchDocuments.value++;
    }
    notifyListeners();
  }

  Future<bool> _startVisualListener({bool retry = false}) async {
    final visual = visualPairing;
    if (_closed || visual == null) return false;
    final gateway = _gateway ??= _createGateway();
    var started = await gateway.start();
    if (!started && !_closed) {
      visual.markUnavailable();
      if (retry) {
        await Future<void>.delayed(_restoreRetryDelay);
        if (_closed) return false;
        // Don't reopen for an association discarded or corrupted meanwhile.
        final state = visual.associationState;
        if (state != 'associated' && state != 'revoked') return false;
        started = await gateway.start();
      }
    }
    if (_closed) return false;
    if (started) visual.markListenerReady();
    return started;
  }

  Future<bool> startVisualPairing({
    bool replace = false,
    bool recover = false,
    bool requireUnassociated = false,
  }) =>
      serializeSession(() async {
        final visual = visualPairing;
        if (_closed || visual == null) return false;
        visual.restore();
        if (_closed) return false;
        if (requireUnassociated &&
            visual.associationState != 'unpaired' &&
            visual.associationState != 'revoked') {
          return false;
        }
        if (!await _startVisualListener() || _closed) return false;
        return visual.start(replace: replace, recover: recover);
      });

  Future<void> verifyVisualConnection() => serializeSession(() async {
        final visual = visualPairing;
        if (_closed || visual == null) return;
        if (await _startVisualListener() && !_closed) {
          visual.verify();
        }
      });

  Future<bool> unpairVisualWatch(String sessionId) =>
      serializeSession(() async =>
          !_closed && (visualPairing?.unpair(sessionId: sessionId) ?? false));

  Future<String> offerMatchDocument(String matchId) =>
      serializeSession(() async {
        final delivery = _documentDelivery;
        if (_closed || delivery == null) return 'disabled';
        final target = trainingWatchTarget;
        final status = await delivery.offer(matchId);
        if (status != 'offered' || _closed) return status;
        final ready = await _startVisualListener();
        if (target != null) {
          _observe(
              WatchActivityKind.matchOffer,
              ready
                  ? WatchActivityOutcome.pending
                  : WatchActivityOutcome.unavailable,
              target: target,
              entity: matchId);
        }
        if (ready) _notifyMatch(matchId);
        return ready ? 'offered' : 'offline';
      });

  Future<bool> hasReceivedRehearsal(String matchId) =>
      _rehearsalReturn?.hasReceived(matchId) ?? Future.value(false);

  WatchMatchReport? watchReport(MatchListEntry entry, {bool physical = true}) =>
      _rehearsalReturn?.report(entry, physical: physical);

  bool hasActiveDocumentOffer(String matchId) =>
      (_gateway?.endpoint.isNotEmpty ?? false) &&
      (_documentDelivery?.hasActiveOffer(matchId) ?? false);

  /// Historical read-back reported by this pairing. Never used for admission,
  /// cleanup, or a claim that the Watch still has the document.
  bool hasDocumentStorageReport(String matchId, String hash, String writer) {
    final peer = visualPairing?.readVerifiedAssociation();
    if (_closed || peer == null || peer.watchInstallationId != writer) {
      return false;
    }
    try {
      return watchActivities?.read().any((event) =>
              event.kind == WatchActivityKind.matchStored &&
              event.outcome == WatchActivityOutcome.stored &&
              event.association == peer.associationId &&
              event.installation == writer &&
              event.entity == matchId &&
              event.revision == hash) ??
          false;
    } on Exception {
      return false;
    }
  }

  Future<void> saveMatchPreparation(
    Future<void> Function() save,
    String matchId,
  ) =>
      serializeSession(() async {
        await save();
        _documentDelivery?.withdrawOffer(matchId);
        _notifyMatch(matchId);
      });

  WatchProvisionDebugBridge requireTransferBridge() => _transfer ??= _register(
      WatchTransportRoute.configuration, transferWatchCorrelationName);
  WatchProvisionDebugBridge requirePairBridge() => _pair ??=
      _register(WatchTransportRoute.pairing, pairWatchCorrelationName);
  late final WatchProvisionDebugBridge diagnosticBridge =
      _register(WatchTransportRoute.diagnostic, historicalWatchCorrelationName);
  late final WatchProvisionDebugBridge enrollmentBridge =
      _register(WatchTransportRoute.enrollment, enrollWatchCorrelationName);

  void _observe(
    WatchActivityKind kind,
    WatchActivityOutcome outcome, {
    required TrainingWatchTarget target,
    String? entity,
    String? revision,
  }) {
    if (_closed) return;
    final store = watchActivities;
    if (store == null) return;
    final event = WatchActivity(
      kind: kind,
      outcome: outcome,
      at: DateTime.now(),
      association: target.association,
      installation: target.installation,
      entity: entity,
      revision: revision,
    );
    // A convenience journal must never sit on the acknowledgement path.
    Timer.run(() {
      if (_closed) return;
      if (!store.observe(event)) watchActivityWriteFailed = true;
      if (kind == WatchActivityKind.matchStored && entity != null) {
        _notifyMatch(entity);
      }
      notifyListeners();
    });
  }

  WatchTransportGateway _createGateway() {
    final gateway = WatchTransportGateway(port: provisionPort);
    // Version 1 still reaches the handler so a mixed request is refused.
    // Historical tests register their own version-1 fixture on a separate gateway.
    gateway.register(WatchTransportRoute.visualAssociation, _handleVisual);
    gateway.register(WatchTransportRoute.visualPairing, _handleVisual);
    gateway.register(WatchTransportRoute.configurationDocument, (body) async {
      final delivery = _documentDelivery;
      if (_closed || !kDebugMode || delivery == null) {
        return Future.value(_deliveryDisabled);
      }
      return delivery.handle(
        body,
        (apply) => serializeSession(() async {
          if (_closed) return _deliveryDisabled;
          final result = await apply();
          final id = result['matchId'];
          if (result['ok'] == true &&
              id is String &&
              result['associationId'] is String &&
              result['watchInstallationId'] is String) {
            final stored = result['disposition'] == 'stored';
            if (!stored) _notifyMatch(id);
            _observe(
                stored
                    ? WatchActivityKind.matchStored
                    : WatchActivityKind.matchPrepared,
                stored
                    ? WatchActivityOutcome.stored
                    : WatchActivityOutcome.prepared,
                target: (
                  association: result['associationId'] as String,
                  installation: result['watchInstallationId'] as String
                ),
                entity: id,
                revision: result['documentHash'] as String?);
          }
          return result;
        }),
      );
    });
    gateway.register(WatchTransportRoute.voiceTranscript, (body) {
      if (_closed || !kDebugMode) return Future.value(_deliveryDisabled);
      return _voice.handle(body);
    });
    gateway.register(WatchTransportRoute.inventory, (body) async {
      final store = inventory;
      if (store == null ||
          body == null ||
          !store.owns(body) ||
          !WatchSnapshotStore.valid(body)) {
        return _deliveryDisabled;
      }
      try {
        for (final row in body['matches'] as List) {
          final issued =
              await _database!.readIssuedMatchDocument(row['id'] as String);
          if (issued == null ||
              issued.documentHash != row['hash'] ||
              issued.genesis.writerInstallationId !=
                  store.peer.watchInstallationId) {
            return _deliveryDisabled;
          }
        }
        if (inventory?.peer != store.peer || !store.accept(body)) {
          return _deliveryDisabled;
        }
        _matchDocuments.value++;
        notifyListeners();
        return {
          'ok': true,
          'disposition': 'received',
          'requestId': body['requestId'],
          'seq': body['seq']
        };
      } catch (_) {
        return _deliveryDisabled;
      }
    });
    gateway.register(WatchTransportRoute.training, (body) {
      final exchange = _training;
      if (_closed || exchange == null) return Future.value(_deliveryDisabled);
      final result = exchange.handle(body);
      if (body?['operation'] == 'training.plan.pull' &&
          result['ok'] == true &&
          body?['warmupMatchId'] == null) {
        return Future.value(
            {...result, 'inventory': 1, 'preferences': inventory?.offer});
      }
      if (!_closed &&
          result['ok'] == true &&
          body?['operation'] != 'training.plan.pull') {
        final receipt = TrainingSyncReceipt.fromReply(result);
        final target = trainingWatchTarget;
        if (target != null && receipt != null) {
          _lastTrainingReceipt = (target: target, receipt: receipt);
        }
        if (target != null && result['stored'] == true) {
          _observe(
              WatchActivityKind.trainingStored, WatchActivityOutcome.stored,
              target: target,
              entity: result['planId'] as String?,
              revision: result['revision']?.toString());
        } else if (target != null && receipt != null) {
          _observe(
              WatchActivityKind.trainingReceived, WatchActivityOutcome.received,
              target: target,
              entity: receipt.executionId,
              revision: result['planHash'] as String?);
        }
        trainingReceipts.value++;
      }
      return Future.value(result);
    });
    gateway.register(WatchTransportRoute.rehearsalReturn, (body) {
      final receiver = _rehearsalReturn;
      if (_closed || receiver == null) return Future.value(_deliveryDisabled);
      return receiver.handle(
        body,
        (apply) =>
            serializeSession(() async => _closed ? _deliveryDisabled : apply()),
        () {
          if (_closed) return;
          _notifyMatch(body!['matchId'] as String, rehearsal: true);
          if (body.containsKey('activity')) return;
          _observe(WatchActivityKind.rehearsalReceived,
              WatchActivityOutcome.received,
              target: (
                association: body['associationId'] as String,
                installation: body['watchInstallationId'] as String
              ),
              entity: body['matchId'] as String,
              revision: body['head'] as String);
        },
      );
    });
    // Preserve the existing controlled debug admission path. It is not a
    // configuration operation and cannot arm any handler or open its gate.
    gateway.register(WatchTransportRoute.selectedDiagnostic, (body) async {
      if (!controlledActivationGate(_root!)) {
        return const {
          'disposition': 'refused',
          'reason': 'prepare-only',
          'saved': false,
          'd1Certified': false,
        };
      }
      return _transfer?.handleRouted(body) ??
          const {'disposition': 'refused', 'reason': 'missing'};
    });
    return gateway;
  }

  Future<Map<String, Object?>> _handleVisual(Map<String, Object?>? body) {
    final pairing = visualPairing;
    if (_closed || !kDebugMode || pairing == null) {
      return Future.value(_deliveryDisabled);
    }
    // ACK and reconciliation can change the stored association. Serialize
    // them with issuance, without queueing the read-only poll.
    return body?['operation'] == 'pair.visual.poll'
        ? Future.value(pairing.handle(body))
        : serializeSession(() async {
            if (_closed) return _deliveryDisabled;
            final result = pairing.handle(body);
            final target = trainingWatchTarget;
            final operation = body?['operation'];
            if (result['ok'] == true &&
                target != null &&
                (operation == 'pair.visual.ack' ||
                    operation == 'pair.visual.reconcile')) {
              _observe(WatchActivityKind.associationVerified,
                  WatchActivityOutcome.confirmed,
                  target: target);
            }
            return result;
          });
  }

  WatchProvisionDebugBridge _register(
    WatchTransportRoute route,
    String filename,
  ) {
    final root = _root;
    final boundary = _boundary;
    if (_closed || root == null || boundary == null) {
      throw StateError('sync context');
    }
    final gateway = _gateway ??= _createGateway();
    final bridge = WatchProvisionDebugBridge(
      boundary: boundary,
      phoneOriginDeviceId: _origin,
      storageRoot: root,
      database: route == WatchTransportRoute.configuration ? _database : null,
      correlationFile: File('${root.path}/$filename'),
      gateway: gateway,
    );
    gateway.register(route, (body) async {
      if (route == WatchTransportRoute.configuration) {
        final hintedMatch = body?['matchId'];
        if (hintedMatch is String && hintedMatch.isNotEmpty) {
          final match = await _database?.getMatch(hintedMatch);
          if (match != null &&
              (match.teams.home.teamId == pairHomeTeamId ||
                  match.teams.home.teamId == enrollHomeTeamId)) {
            return const {
              'disposition': 'refused',
              'reason': 'match',
              'saved': false,
              'd1Certified': false,
            };
          }
        }
      }
      return bridge.handleRouted(
        body,
        diagnostic: route == WatchTransportRoute.diagnostic,
      );
    });
    return bridge;
  }

  Future<T> serializeSession<T>(Future<T> Function() action) {
    final run = _serial.then((_) => action());
    _serial = run.then((_) {}, onError: (Object _, StackTrace __) {});
    return run;
  }

  WatchTransferEntry? entryFor(String? matchId) {
    final root = _root;
    if (root == null || matchId == null || matchId.isEmpty) return null;
    return WatchTransferRegistry(
      File('${root.path}/${WatchTransferRegistry.fileName}'),
    ).find(matchId);
  }

  String phaseFor(String? matchId) => entryFor(matchId)?.phase ?? '';

  void noteLink(String value) {
    if (link == value) return;
    link = value;
    notifyListeners();
  }

  /// Widget disposal. The bridges stay up.
  void detachUi() {}

  Future<void> restore() => serializeSession(_restore);

  Future<PairedWatch?> _readLegacyPairing() async {
    try {
      return await readPairedWatch(
        storageRoot: _root!,
        database: _database!,
        boundary: _boundary!,
      );
    } on Object {
      return null;
    }
  }

  Future<void> _restore() async {
    final root = _root;
    final boundary = _boundary;
    final database = _database;
    if (_closed || root == null || boundary == null || database == null) return;
    visualPairing?.restore();
    if (!kDebugMode || _origin.isEmpty || _principal.isEmpty) return;
    final visualState = visualPairing?.associationState;
    if (visualState == 'associated' || visualState == 'revoked') {
      // Start the current association's listener before unrelated legacy I/O.
      // Brief port contention on startup must not require opening Settings.
      await _startVisualListener(retry: true);
      if (_closed) return;
    }
    final paired = await _readLegacyPairing();
    if (_closed) return;
    if (paired == null) {
      if (!(_pair?.isListening ?? false)) noteLink('unpaired');
      return;
    }
    final stored = WatchTransferRegistry(
      File('${root.path}/${WatchTransferRegistry.fileName}'),
    ).read();
    WatchTransferEntry? inflight;
    WatchTransferEntry? verified;
    if (stored != null) {
      for (final entry in stored) {
        if (entry.phase == 'waiting' || entry.phase == 'syncing') {
          inflight = entry;
        } else if (entry.phase == 'verified') {
          verified = entry;
        }
      }
    }
    final holdActivation =
        controlledActivationGate(root) && inflight == null && verified != null;
    if (endpoint.isEmpty) noteLink('reconnecting');
    if (!(_pair?.isListening ?? false)) {
      final match = await database.getMatch(paired.matchId);
      if (_closed) return;
      if (match != null) {
        await requirePairBridge().listenForPairing(
          match: match,
          principalId: _principal,
        );
      }
    }
    if (_closed) return;
    if ((inflight != null || holdActivation) &&
        !(_transfer?.isListening ?? false)) {
      await requireTransferBridge().listenForTransfer(
        (inflight ?? verified)!.matchId,
      );
    }
    if (!_closed) noteLink(endpoint.isEmpty ? 'offline' : 'ready');
  }

  /// Debug-only. Writes the controlled-activation file, reads it back, and
  /// restores eligible handlers. Pairing files and transfer records are kept.
  /// A release build returns `closed` and writes nothing.
  Future<String> openControlledActivation() async {
    if (!kDebugMode) return 'closed';
    final root = _root;
    if (root == null) return 'unverified';
    final file = File('${root.path}/$controlledActivationGateName');
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync('controlled', flush: true);
      if (file.readAsStringSync().trim() != 'controlled') return 'unverified';
    } on Object {
      return 'unverified';
    }
    await restore();
    return controlledActivationGate(root) ? 'controlled' : 'unverified';
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _documentDelivery?.dispose();
    visualPairing?.dispose();
    await _gateway?.close();
    rehearsalReceipts.dispose();
    trainingReceipts.dispose();
    _matchDocuments.dispose();
  }
}

const _deliveryDisabled = <String, Object?>{
  'ok': false,
  'disposition': 'refused',
  'reason': 'disabled',
};

/// The phone's confirmation for one finished training session.
class TrainingSyncReceipt {
  const TrainingSyncReceipt({
    required this.executionId,
    required this.planName,
    required this.reason,
    required this.activeMs,
  });

  final String executionId;
  final String planName;
  final String reason;
  final int activeMs;

  static TrainingSyncReceipt? fromReply(Map<String, Object?> result) {
    if (result['synced'] != true) return null;
    final id = result['executionId'];
    final name = result['planName'];
    final reason = result['reason'];
    final active = result['activeMs'];
    if (id is! String || name is! String || name.trim().isEmpty) return null;
    if (reason is! String ||
        (reason != 'completed' && reason != 'ended-early')) {
      return null;
    }
    if (active is! int || active < 0) return null;
    return TrainingSyncReceipt(
      executionId: id,
      planName: name,
      reason: reason,
      activeMs: active,
    );
  }
}
