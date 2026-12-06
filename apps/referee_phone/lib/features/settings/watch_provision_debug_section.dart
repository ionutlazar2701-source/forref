import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/officiate/selected_match_activation.dart';
import 'package:referee_phone/officiate/watch_enroll_session.dart';
import 'package:referee_phone/officiate/watch_match_transfer.dart';
import 'package:referee_phone/officiate/watch_provision_debug_bridge.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';

/// Debug-only control for the local watch provision bridge.
class WatchProvisionDebugSection extends StatefulWidget {
  const WatchProvisionDebugSection({super.key});

  @override
  State<WatchProvisionDebugSection> createState() =>
      _WatchProvisionDebugSectionState();
}

class _WatchProvisionDebugSectionState
    extends State<WatchProvisionDebugSection> {
  final TextEditingController _installation = TextEditingController();
  WatchProvisionDebugBridge? _bridge;
  WatchProvisionDebugBridge? _observedTransfer;
  WatchSyncCoordinator? _sync;
  String _transferStatus = '';
  ({String matchId, String status})? _documentOffer;
  List<Match> _matches = const [];
  String? _matchId;
  String _status = '';

  @override
  void dispose() {
    _installation.dispose();
    _observedTransfer?.removeListener(_onTransfer);
    _sync?.removeListener(_onSync);
    _sync?.detachUi();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sync = AppScope.of(context).sync;
    if (!identical(sync, _sync)) {
      _sync?.removeListener(_onSync);
      _sync = sync;
      _sync!.addListener(_onSync);
    }
    final scope = AppScope.of(context);
    final boundary = scope.matchApplication;
    final identity = scope.captureIdentity;
    final root = scope.storageRoot;
    if (boundary != null && identity != null && root != null) {
      sync.bind(
        storageRoot: root,
        boundary: boundary,
        database: scope.database,
        phoneOriginDeviceId: identity.originDeviceId,
        principalId: identity.authorityPrincipalId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final scope = AppScope.of(context);
    final boundary = scope.matchApplication;
    final identity = scope.captureIdentity;
    final storage = scope.storageRoot;
    final visual = _sync?.visualPairing;
    final session = visual?.sessionId;
    final association = visual?.associationState;
    final attempt = switch (visual?.status) {
      'waiting' => l10n.watchVisualOpen,
      'compare' => l10n.watchVisualQuestion,
      'approved' => l10n.watchVisualSaving,
      'expired' => l10n.watchVisualExpired,
      'cancelled' => l10n.watchVisualCancelled,
      'storage' => l10n.watchVisualStorage,
      'offline' => l10n.watchLinkOffline,
      'checking' => l10n.watchVisualVerifyOnWatch,
      'verified' => l10n.watchVisualConnectionChecked,
      'unpaired' => l10n.watchVisualRevoked,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(title: Text(l10n.watchProvisionTitle)),
        if (boundary == null || identity == null || storage == null)
          ListTile(title: Text(l10n.watchProvisionUnavailable))
        else ...[
          ListTile(
            title: Text(switch (association) {
              'associated' => l10n.watchVisualPaired,
              'uncertain' => l10n.watchVisualEvidenceUncertain,
              'revoked' => l10n.watchVisualNotAssociated,
              'legacy' => l10n.watchVisualLegacy,
              _ => l10n.watchVisualNotAssociated,
            }),
            subtitle: attempt == null ? null : Text(attempt),
          ),
          if (association == 'associated' || association == 'revoked')
            ListTile(
              title: Text(l10n.watchVisualVerifyConnection),
              onTap: session == null
                  ? () => _sync?.verifyVisualConnection()
                  : null,
            ),
          if (association == 'associated')
            ListTile(
              title: Text(l10n.watchVisualUnpair),
              onTap: () => _confirmVisualAction(recover: false),
            ),
          if (association == 'uncertain')
            ListTile(
              title: Text(l10n.watchVisualRecover),
              onTap: session == null
                  ? () => _confirmVisualAction(recover: true)
                  : null,
            )
          else
            ListTile(
              title: Text(l10n.watchPairConnect),
              onTap: session == null ? () => _startVisual() : null,
            ),
          if (visual?.code case final String code)
            ListTile(
              title: SelectableText(code,
                  style: Theme.of(context).textTheme.headlineMedium),
              subtitle:
                  visual!.replacing ? Text(l10n.watchVisualReplace) : null,
            ),
          if (session != null && visual!.canConfirm)
            ListTile(
              title: Text(l10n.watchVisualYes),
              onTap: () => visual.confirm(session),
            ),
          if (session != null && visual!.canCancel)
            ListTile(
              title: Text(l10n.watchVisualNo),
              onTap: () => visual.cancel(session),
            ),
          ListTile(
            title: Text(l10n.watchTransferSend),
            subtitle: Text(_transferSubtitle(l10n)),
            onTap: _sendToWatch,
          ),
          ListTile(
            title: Text(l10n.watchDocumentOffer),
            subtitle: Text(
                _documentOffer == null || _documentOffer?.matchId != _matchId
                    ? l10n.watchDocumentChoose
                    : switch (_documentOffer?.status) {
                        'offered' => l10n.watchDocumentOffered,
                        'association' => l10n.watchDocumentAssociation,
                        'capacity' => l10n.watchDocumentCapacity,
                        'offline' => l10n.watchLinkOffline,
                        'recipient' => l10n.watchDocumentRecipient,
                        _ => l10n.watchDocumentUnavailable,
                      }),
            onTap: _matchId == null ? null : _offerDocument,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _installation,
              decoration: InputDecoration(
                labelText: l10n.watchProvisionInstallation,
              ),
            ),
          ),
          ListTile(
            title: Text(_matchId ?? l10n.watchProvisionNoMatch),
            onTap: () => _chooseMatch(),
          ),
          ListTile(
            title: Text(l10n.watchProvisionPrepare),
            onTap: _prepare,
          ),
          ListTile(
            title: Text(l10n.watchProvisionListen),
            onTap: _listen,
          ),
          ListTile(
            title: Text(l10n.watchProvisionInspect),
            onTap: _inspect,
          ),
          ListTile(
            title: Text(l10n.watchProvisionCancel),
            onTap: _cancelPrepared,
          ),
          ListTile(
            title: Text(l10n.watchActivationGate),
            subtitle: Text(_activationGateSubtitle(l10n, storage)),
            onTap: _openActivationGate,
          ),
          ListTile(
            title: Text(l10n.watchProvisionEnroll),
            onTap: _enroll,
          ),
          ListTile(
            title: Text(l10n.watchProvisionReadEnroll),
            onTap: _readEnroll,
          ),
          if (_status.isNotEmpty) ListTile(title: Text(_status)),
          if (_bridge?.lastActivation != null)
            ListTile(
              title: Text(
                '${_bridge!.lastActivation!['matchId']} ${_bridge!.lastActivation!['installationId']}',
              ),
            ),
        ],
      ],
    );
  }

  String _activationGateSubtitle(AppLocalizations l10n, Directory storage) {
    final path = '${storage.path}/$controlledActivationGateName';
    if (controlledActivationGate(storage)) {
      return '${l10n.watchActivationGateOpen}\n$path';
    }
    final file = File(path);
    if (file.existsSync()) {
      return '${l10n.watchActivationGateUnverified}\n$path';
    }
    return '${l10n.watchActivationGateClosed}\n$path';
  }

  Future<void> _openActivationGate() async {
    await _sync?.openControlledActivation();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _chooseMatch() async {
    final host = context;
    final matches = await AppScope.of(host).database.listNewestFirst();
    if (!mounted || !host.mounted) return;
    setState(() => _matches = matches);
    if (matches.isEmpty) {
      setState(() => _matchId = null);
      return;
    }
    final selected = await showModalBottomSheet<String>(
      context: host,
      builder: (context) {
        return ListView(
          children: [
            for (final match in matches)
              ListTile(
                title: Text(match.matchId),
                subtitle: Text(
                  '${match.teams.home.name ?? ''} — ${match.teams.away.name ?? ''}',
                ),
                onTap: () => Navigator.of(context).pop(match.matchId),
              ),
          ],
        );
      },
    );
    if (!mounted || selected == null) return;
    setState(() => _matchId = selected);
  }

  String _transferSubtitle(AppLocalizations l10n) {
    final result = _sync?.transferBridge?.transferResult;
    final stored = _sync?.entryFor(_matchId);
    final live = result != null && result.matchId == _matchId;
    final code =
        live ? result.code : (stored != null ? stored.phase : _transferStatus);
    if (_matchId == null) return l10n.watchTransferHint;
    if (code.isEmpty) return l10n.watchSyncNotSynced;
    final minutes =
        ((live ? result.halfDurationMs : stored?.halfDurationMs) ?? 0) ~/ 60000;
    final home = live ? result.homeName : (stored?.homeName ?? '');
    final away = live ? result.awayName : (stored?.awayName ?? '');
    return switch (code) {
      'waiting' => l10n.watchSyncWaiting,
      'syncing' => l10n.watchSyncSyncing,
      'verified' => l10n.watchSyncVerified(home, away, minutes),
      'replay' => l10n.watchTransferReplay(home, away, minutes),
      'retry' => l10n.watchSyncRetry,
      'writer-kept' => l10n.watchTransferKept(result?.reason ?? ''),
      'unpaired' => l10n.watchTransferUnpaired,
      'fixture' => l10n.watchTransferFixture,
      'started' => l10n.watchTransferStarted,
      'conflict' => l10n.watchTransferConflict,
      _ => l10n.watchTransferFailed(
          result != null && result.reason.isNotEmpty ? result.reason : code),
    };
  }

  Future<void> _sendToWatch() async {
    final scope = AppScope.of(context);
    final boundary = scope.matchApplication;
    final identity = scope.captureIdentity;
    final root = scope.storageRoot;
    final database = scope.database;
    final match = _selectedMatch();
    final sync = _sync;
    if (boundary == null ||
        identity == null ||
        root == null ||
        match == null ||
        sync == null) {
      setState(() => _status = 'missing');
      return;
    }
    sync.bind(
      storageRoot: root,
      boundary: boundary,
      database: database,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
    );
    sync.noteLink('reconnecting');
    final bridge = sync.requireTransferBridge();
    _observedTransfer?.removeListener(_onTransfer);
    _observedTransfer = bridge;
    bridge.addListener(_onTransfer);
    final opened = await sync.serializeSession(() => sendMatchToWatch(
          storageRoot: root,
          database: database,
          boundary: boundary,
          phoneOriginDeviceId: identity.originDeviceId,
          principalId: identity.authorityPrincipalId,
          match: match,
          transferBridge: bridge,
        ));
    final channel = sync.endpoint.isNotEmpty;
    if (opened.status == 'unpaired') {
      sync.noteLink('unpaired');
    } else if (channel) {
      sync.noteLink('ready');
    } else {
      sync.noteLink('paired');
    }
    if (!mounted) return;
    setState(() => _transferStatus = opened.status);
  }

  void _onSync() {
    if (!mounted) return;
    setState(() {});
  }

  void _onTransfer() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _startVisual({bool recover = false}) async {
    await _sync?.startVisualPairing(recover: recover);
  }

  Future<void> _offerDocument() async {
    final sync = _sync;
    final matchId = _matchId;
    if (sync == null || matchId == null) return;
    final status = await sync.offerMatchDocument(matchId);
    if (mounted) {
      setState(() => _documentOffer = (matchId: matchId, status: status));
    }
  }

  Future<void> _confirmVisualAction({required bool recover}) async {
    final sync = _sync;
    final associationId = sync?.visualPairing?.activeSessionId;
    if (sync == null || (!recover && associationId == null)) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return AlertDialog(
          title:
              Text(recover ? l10n.watchVisualRecover : l10n.watchVisualUnpair),
          content: Text(recover
              ? l10n.watchVisualRecoverExplanation
              : l10n.watchVisualUnpairExplanation),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.back),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                  recover ? l10n.watchVisualRecover : l10n.watchVisualUnpair),
            ),
          ],
        );
      },
    );
    if (!mounted || approved != true) return;
    if (recover) {
      await _startVisual(recover: true);
    } else {
      await sync.unpairVisualWatch(associationId!);
    }
  }

  Future<void> _prepare() async {
    final scope = AppScope.of(context);
    final boundary = scope.matchApplication;
    final identity = scope.captureIdentity;
    if (boundary == null || identity == null) return;
    Match? match;
    for (final item in _matches) {
      if (item.matchId == _matchId) match = item;
    }
    final root = scope.storageRoot;
    final sync = _sync;
    if (root == null || sync == null || !mounted) return;
    final bridge = sync.diagnosticBridge;
    _bridge = bridge;
    if (match == null) {
      setState(() => _status = 'missing');
      return;
    }
    final prepared = await bridge.prepareSavedMatch(
      match: match,
      installationId: _installation.text.trim(),
      principalId: identity.authorityPrincipalId,
    );
    if (!mounted) return;
    if (prepared.state != WatchProvisionState.configPrepared &&
        prepared.state != WatchProvisionState.phoneAuthorityLocked) {
      final report =
          await _loadInspection(match, identity.authorityPrincipalId);
      if (!mounted) return;
      final line = report == null ? '' : report.line;
      setState(() => _status =
          line.isEmpty ? prepared.reason : '${prepared.reason} $line');
      return;
    }
    final listening = await bridge.start(match.matchId);
    if (!mounted) return;
    setState(() => _status = '${listening.name} ${prepared.contentHash}');
  }

  Future<void> _listen() async {
    final scope = AppScope.of(context);
    final boundary = scope.matchApplication;
    final identity = scope.captureIdentity;
    final root = scope.storageRoot;
    final match = _selectedMatch();
    final sync = _sync;
    if (boundary == null ||
        identity == null ||
        root == null ||
        match == null ||
        sync == null) {
      setState(() => _status = 'missing');
      return;
    }
    final bridge = sync.diagnosticBridge;
    _bridge = bridge;
    final listening = await bridge.start(match.matchId);
    if (!mounted) return;
    setState(() => _status = listening.name);
  }

  Future<void> _inspect() async {
    final scope = AppScope.of(context);
    final identity = scope.captureIdentity;
    final match = _selectedMatch();
    if (identity == null || match == null) {
      setState(() => _status = 'missing');
      return;
    }
    final report = await _loadInspection(match, identity.authorityPrincipalId);
    if (!mounted) return;
    final correlation = describeDebugCorrelation(_correlationText());
    setState(() => _status =
        report == null ? 'match $correlation' : '${report.line} $correlation');
  }

  Future<void> _cancelPrepared() async {
    final scope = AppScope.of(context);
    final boundary = scope.matchApplication;
    final identity = scope.captureIdentity;
    final match = _selectedMatch();
    if (boundary == null || identity == null || match == null) {
      setState(() => _status = 'missing');
      return;
    }
    final report = await _loadInspection(match, identity.authorityPrincipalId);
    if (!mounted) return;
    if (report == null || !report.present) {
      setState(() => _status = 'not-prepared');
      return;
    }
    final outcome = await boundary.cancelPreparedWatchMatch(
      matchId: report.matchId,
      contentHash: report.contentHash,
    );
    if (!mounted) return;
    setState(() => _status = outcome.reason);
  }

  Future<void> _enroll() async {
    final scope = AppScope.of(context);
    final boundary = scope.matchApplication;
    final identity = scope.captureIdentity;
    final root = scope.storageRoot;
    final database = scope.database;
    final sync = _sync;
    if (boundary == null || identity == null || root == null || sync == null) {
      setState(() => _status = 'missing');
      return;
    }
    final enroll = sync.enrollmentBridge;
    final opened = await openWatchEnrollment(
      storageRoot: root,
      database: database,
      boundary: boundary,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
      installationId: _installation.text.trim(),
      enrollBridge: enroll,
    );
    if (!mounted) return;
    setState(() => _status = opened.line);
  }

  Future<void> _readEnroll() async {
    final scope = AppScope.of(context);
    final boundary = scope.matchApplication;
    final root = scope.storageRoot;
    if (boundary == null || root == null) {
      setState(() => _status = 'missing');
      return;
    }
    final line = await describeWatchEnrollment(
      storageRoot: root,
      store: boundary.durableStore,
      database: scope.database,
      installationId: _installation.text.trim(),
    );
    if (!mounted) return;
    setState(() => _status = line);
  }

  String? _correlationText() {
    final root = AppScope.of(context).storageRoot;
    if (root == null) return null;
    final file =
        File('${root.path}/forref_watch_provision_correlation_v1.json');
    if (!file.existsSync()) return null;
    return file.readAsStringSync();
  }

  Match? _selectedMatch() {
    for (final item in _matches) {
      if (item.matchId == _matchId) return item;
    }
    return null;
  }

  Future<WatchProvisionInspection?> _loadInspection(
    Match match,
    String principalId,
  ) async {
    final boundary = AppScope.of(context).matchApplication;
    if (boundary == null) return null;
    final document = documentForSavedMatch(
      match: match,
      principalId: principalId,
      installationId: _installation.text.trim(),
    );
    if (document == null) return null;
    return boundary.inspectWatchProvision(
      matchId: match.matchId,
      requestedContentHash: document.contentHash,
      requestedWriterDeviceId: document.writerDeviceId,
      requestedPrincipalId: document.principalId,
    );
  }
}
