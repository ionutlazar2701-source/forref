part of 'account_page.dart';

class DevicesSyncPage extends StatefulWidget {
  const DevicesSyncPage({super.key});
  @override
  State<DevicesSyncPage> createState() => _DevicesSyncPageState();
}

class _DevicesSyncPageState extends State<DevicesSyncPage> {
  Future<void> _open(Widget page) async {
    await _push<void>(context, page);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final l = _l(context);
    final sync = scope.sync;
    return ListenableBuilder(
        listenable:
            Listenable.merge([sync, sync.trainingReceipts, sync.matchUpdates]),
        builder: (c, _) {
          final target = sync.trainingWatchTarget;
          final visual = sync.visualPairing;
          final unknown = target == null &&
              mobileWatchStatus(scope) != MobileWatchStatus.unconfigured;
          final pairing = visual?.sessionId != null;
          final checking = visual?.status == 'checking';
          final disconnected = visual?.status == 'offline';
          final store = sync.inventory;
          final snapshot = store?.snapshot;
          final name = target == null
              ? null
              : _read(() => _store(c)?.nickname(target.installation));
          final latest = target == null
              ? null
              : _read(() => sync.watchActivities
                  ?.read()
                  .where((e) =>
                      e.association == target.association &&
                      e.installation == target.installation &&
                      e.kind != WatchActivityKind.associationVerified)
                  .firstOrNull);
          final pending = latest != null &&
              (latest.outcome == WatchActivityOutcome.pending ||
                  latest.outcome == WatchActivityOutcome.prepared ||
                  latest.outcome == WatchActivityOutcome.unavailable) &&
              (snapshot == null ||
                  latest.at.millisecondsSinceEpoch >= snapshot['received']);
          final complete = snapshot?['complete'] == true;
          final partial = snapshot != null && !complete;
          final summary = snapshot?['summary'] as Map?;
          final hasTransfer = complete &&
              summary != null &&
              (summary['matchesStored'] > 0 ||
                  summary['plansStored'] > 0 ||
                  summary['sessionsReceived'] > 0 ||
                  (summary['transfers'] as List).isNotEmpty);
          final empty = complete &&
              (snapshot!['plans'] as List).isEmpty &&
              (snapshot['matches'] as List).isEmpty;
          final title = target == null
              ? (unknown ? l.accountNotEstablished : l.hubNone)
              : name ?? l.hubPaired;
          final subtitle = target == null
              ? (unknown ? l.accountConnectionUnknown : l.hubSetup)
              : pending
                  ? l.hubPending
                  : partial
                      ? l.hubPartial
                      : hasTransfer
                          ? l.hubConfirmed
                          : name == null
                              ? l.hubNoModel
                              : l.hubLastDevice;
          final status = pairing || checking
              ? l.hubPairing
              : disconnected
                  ? l.hubDisconnected
                  : target == null && !unknown
                      ? l.hubUnpaired
                      : l.hubUnconfirmed;
          final action = checking || pairing
              ? l.hubVerifyPair
              : target == null
                  ? (unknown ? l.hubCheck : l.hubPair)
                  : disconnected
                      ? l.hubReconnect
                      : pending || partial
                          ? l.trnSync
                          : !complete && visual?.status != 'verified'
                              ? l.hubCheck
                              : l.hubSync;
          final contents = target == null && !unknown
              ? l.hubNoDevice
              : empty
                  ? l.hubEmpty
                  : snapshot == null
                      ? l.hubNoInfo
                      : l.hubLastStored;
          void more() => _open(const _DeviceDetails());
          Future<void> start() async {
            if (target == null) {
              if (visual == null || unknown) {
                more();
                return;
              }
              await _open(const _AssociationPage());
              return;
            }
            if (disconnected ||
                (!complete &&
                    !pending &&
                    !partial &&
                    visual?.status != 'verified' &&
                    !checking)) {
              await sync.verifyVisualConnection();
              if (!context.mounted || sync.trainingWatchTarget != target) {
                return;
              }
            }
            if (visual?.status == 'offline') {
              _notice(context, l.watchLinkOffline);
              return;
            }
            await _open(const TransferMonitor());
          }

          return hub.devices(c,
              name: title,
              detail: subtitle,
              status: status,
              action: action,
              contents: contents,
              more: more,
              sync: start,
              stored: () => _sheet<void>(context,
                  (_) => _ContentsSheet(target: target, pending: pending)),
              prefs: () {
                if (target != null && snapshot?['preferences'] != null) {
                  _open(const _WatchPreferencePage());
                  return;
                }
                _sheet<void>(
                    context,
                    (ctx) => hub.information(
                        ctx,
                        l.hubWatchPrefs,
                        target == null
                            ? l.hubUnavailablePrefs
                            : l.hubNotChecked));
              });
        });
  }
}

class _ContentsSheet extends StatelessWidget {
  const _ContentsSheet({required this.target, required this.pending});
  final TrainingWatchTarget? target;
  final bool pending;
  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final l = _l(context);
    return ListenableBuilder(
        listenable: scope.sync,
        builder: (c, _) {
          final snapshot = target == scope.sync.trainingWatchTarget
              ? scope.sync.inventory?.snapshot
              : null;
          if (snapshot == null) {
            return pending && target == scope.sync.trainingWatchTarget
                ? hub.storageNotice(c, l.hubMissing, l.hubMissingHint)
                : hub.storageNotice(c, l.hubUnavailable, l.hubUnavailableHint);
          }
          final matches = snapshot['matches'] as List;
          final plans = snapshot['plans'] as List;
          final incomplete = pending || snapshot['complete'] != true;
          if (matches.isEmpty && plans.isEmpty) {
            return incomplete
                ? hub.storageNotice(c, l.hubMissing, l.hubMissingHint)
                : hub.storageNotice(c, l.hubNoContent, l.hubNoContentHint);
          }
          final library = _read(() => scope.trainingStore?.readCatalog());
          final catalog = {
            for (final p in library ?? <SavedTraining>[]) p.id: p
          };
          return hub.Panel(
              title: l.hubStored,
              child: v.stack([
                if (incomplete) v.small(l.hubMissingHint),
                for (final item in matches)
                  FutureBuilder(
                      future: scope.database.getMatch(item['id']),
                      builder: (ctx, s) {
                        final m = s.data;
                        return hub.entry(
                            v.icon('matches'),
                            m == null
                                ? l.matchDetails
                                : '${homeLabel(m, l)} – ${awayLabel(m, l)}',
                            l.hubPrevious,
                            m == null
                                ? null
                                : () => Navigator.pushNamed(
                                    context, AppRouter.matchSummary,
                                    arguments: m.matchId));
                      }),
                for (final item in plans)
                  if (catalog[item[0]] case final plan?)
                    hub.entry(
                        v.icon('cone'),
                        plan.name,
                        trainingHash(plan.plan) == item[1]
                            ? l.hubPrevious
                            : l.trainOutdated,
                        () => _push<void>(context, TrainingPlanPage(plan.id)))
                  else
                    hub.entry(v.icon('cone'), l.trnPlan, l.hubPrevious, null)
              ]));
        });
  }
}

class _DeviceDetails extends StatelessWidget {
  const _DeviceDetails();

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.accountSync)),
      body: ListenableBuilder(
        listenable: scope.sync,
        builder: (context, _) {
          final sync = scope.sync;
          final visual = sync.visualPairing;
          final target = sync.trainingWatchTarget;
          final journal = _read(() => sync.watchActivities?.read());
          final current = journal
              ?.where((entry) =>
                  entry.association == target?.association &&
                  entry.installation == target?.installation)
              .toList();
          final verified = current
              ?.where((entry) => entry.confirmsCommunication)
              .firstOrNull;
          final transfer = current
              ?.where((entry) =>
                  entry.confirmsCommunication &&
                  entry.kind != WatchActivityKind.associationVerified)
              .firstOrNull;
          final name = target == null
              ? null
              : _read(() => _store(context)?.nickname(target.installation));
          final latest = sync.inventory?.snapshot;
          return _list([
            _entry(Icons.tune, l.accountWatchPrefs,
                () => _push<void>(context, const _WatchPreferencePage())),
            const SizedBox(height: 16),
            PrecisionPanel(label: l.accountYourWatch, children: [
              Text(name ?? _association(l, visual?.associationState),
                  style: display.copyWith(fontSize: 26)),
              Text(mobileWatchLabel(l, mobileWatchStatus(scope)))
            ]),
            if (target != null) ...[
              FilledButton.icon(
                  onPressed: () =>
                      _push<void>(context, const TransferMonitor()),
                  icon: const Icon(Icons.sync),
                  label: Text(l.accountReceive)),
              if (latest != null)
                ExpansionTile(
                    title: Text(l.fmInventory),
                    subtitle: Text(_stamp(
                        context,
                        DateTime.fromMillisecondsSinceEpoch(
                            latest['received']))),
                    children: [
                      _value(l.matchesTitle,
                          '${(latest['matches'] as List).length}'),
                      for (final row in latest['matches'] as List)
                        FutureBuilder(
                            future: scope.database.getMatch(row['id']),
                            builder: (context, snap) {
                              final m = snap.data;
                              return m == null
                                  ? const SizedBox.shrink()
                                  : ListTile(
                                      title: Text(
                                          '${homeLabel(m, l)} – ${awayLabel(m, l)}'),
                                      onTap: () => Navigator.pushNamed(
                                          context, AppRouter.matchSummary,
                                          arguments: m.matchId));
                            }),
                      _value(
                          l.trainPlans, '${(latest['plans'] as List).length}'),
                      for (final row in latest['plans'] as List)
                        if (_read(() => scope.trainingStore
                                ?.readCatalog()
                                .where((p) => p.id == row[0])
                                .firstOrNull)
                            case final plan?)
                          _value(
                              plan.name,
                              trainingHash(plan.plan) == row[1]
                                  ? l.trainingStored
                                  : l.trainOutdated),
                      _value(l.trainingHistory,
                          '${(latest['recordings'] as List).length}'),
                      if (latest['summary'] case final Map summary)
                        _syncSummary(context, summary),
                      if (latest['complete'] != true) _info(l.fmIncomplete)
                    ])
            ],
            _heading(context, l.accountYourWatch),
            if (visual == null) _info(l.accountSyncGate),
            if (name != null) _value(l.accountNickname, name),
            _value(l.accountAssociationState,
                _association(l, visual?.associationState)),
            if (target != null) _value(l.accountTarget, target.installation),
            _value(l.accountConnectionState,
                mobileWatchLabel(l, mobileWatchStatus(scope))),
            if (visual?.status == 'verified')
              _info(l.watchVisualConnectionChecked),
            _value(
                l.accountLastContact,
                verified == null
                    ? l.dataUnavailable
                    : _stamp(context, verified.at)),
            _value(
                l.accountLastTransfer,
                transfer == null
                    ? l.dataUnavailable
                    : _stamp(context, transfer.at)),
            _entry(
                Icons.add_link,
                l.accountAddDevice,
                visual == null ||
                        target != null ||
                        visual.associationState == 'uncertain'
                    ? null
                    : () => _push<void>(context, const _AssociationPage())),
            if (target == null && visual?.associationState == 'uncertain')
              _entry(Icons.info_outline, l.accountLost,
                  () => _push<void>(context, const _LostWatchPage())),
            if (target != null)
              _entry(Icons.watch_outlined, l.accountManageDevice,
                  () => _push<void>(context, const _ManageWatchPage())),
            _entry(Icons.list_alt, l.accountCapabilities,
                () => _push<void>(context, const _CapabilitiesPage())),
            _heading(context, l.accountSend),
            _entry(Icons.upload_outlined, l.accountSend,
                () => _push<void>(context, const _SendToWatchPage())),
            _heading(context, l.accountReceive),
            if (sync.trainingExchangeAvailable) ...[
              _info(l.accountRecordSource),
              _info(l.accountTrainingRetention),
            ],
            _entry(Icons.sports_soccer, l.matchesTitle,
                () => Navigator.of(context).pushNamed(AppRouter.matches)),
            _entry(
                Icons.history,
                l.trainingHistory,
                () => Navigator.of(context)
                    .pushNamed(AppRouter.trainingHistoryPath)),
            _entry(
                Icons.monitor_heart_outlined,
                l.perfTitle,
                () =>
                    Navigator.of(context).pushNamed(AppRouter.performancePath)),
            if (sync.currentTrainingReceipt case final receipt?)
              _entry(
                  Icons.check_circle_outline,
                  receipt.planName,
                  () => _push<void>(
                      context, TrainingSessionPage(receipt.executionId)),
                  subtitle:
                      '${l.trainSource} · ${l.trainingRecorded(formatTrainingClock(receipt.activeMs))}'),
            _entry(Icons.warning_amber_outlined, l.accountDiagnostics,
                () => _push<void>(context, const DiagnosticsPage())),
            _entry(Icons.history, l.accountTransferHistory,
                () => _push<void>(context, const _TransferHistoryPage())),
          ]);
        },
      ),
    );
  }
}

String _association(AppLocalizations l, String? status) => switch (status) {
      'associated' => l.watchVisualPaired,
      'uncertain' => l.watchVisualEvidenceUncertain,
      'revoked' || 'unpaired' => l.watchVisualNotAssociated,
      _ => l.accountNotEstablished,
    };

String? _visualStatus(AppLocalizations l, String? status) => switch (status) {
      'waiting' => l.watchVisualOpen,
      'compare' => l.watchVisualQuestion,
      'approved' => l.watchVisualSaving,
      'expired' => l.watchVisualExpired,
      'cancelled' => l.watchVisualCancelled,
      'storage' => l.watchVisualStorage,
      'offline' => l.watchLinkOffline,
      'checking' => l.watchVisualVerifyOnWatch,
      'verified' => l.watchVisualConnectionChecked,
      'unpaired' => l.watchVisualRevoked,
      _ => null,
    };

class _AssociationPage extends StatelessWidget {
  const _AssociationPage();

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final sync = AppScope.of(context).sync;
    return Scaffold(
        appBar: AppBar(title: Text(l.accountAddDevice)),
        body: ListenableBuilder(
          listenable: sync,
          builder: (context, _) {
            final visual = sync.visualPairing;
            final paired = sync.trainingWatchTarget != null;
            final status = _visualStatus(l, visual?.status);
            final id = visual?.sessionId;
            if (visual == null) return _list([_info(l.accountSyncGate)]);
            return _list([
              _value(l.accountAssociationState,
                  _association(l, visual.associationState)),
              if (status != null) _info(status),
              _info(l.accountDeviceWarning),
              if (!paired &&
                  visual.associationState != 'uncertain' &&
                  id == null)
                FilledButton(
                    onPressed: () async {
                      final started = await sync.startVisualPairing(
                          requireUnassociated: true);
                      if (context.mounted && !started) {
                        _notice(context, l.accountUnavailable);
                      }
                    },
                    child: Text(l.watchPairConnect)),
              if (visual.code case final code?) ...[
                _info(l.accountFreshSetup),
                SelectableText(code,
                    style: Theme.of(context).textTheme.headlineLarge),
              ],
              if (id != null && visual.canConfirm)
                FilledButton(
                    onPressed: () => visual.confirm(id),
                    child: Text(l.watchVisualYes)),
              if (id != null && visual.canCancel)
                TextButton(
                    onPressed: () => visual.cancel(id),
                    child: Text(l.watchVisualNo)),
            ]);
          },
        ));
  }
}

class _ManageWatchPage extends StatefulWidget {
  const _ManageWatchPage();

  @override
  State<_ManageWatchPage> createState() => _ManageWatchPageState();
}

class _ManageWatchPageState extends State<_ManageWatchPage> {
  Future<void> _rename(TrainingWatchTarget target) async {
    final l = _l(context);
    final store = _store(context);
    final sync = AppScope.of(context).sync;
    var name = _read(() => store?.nickname(target.installation)) ?? '';
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.accountRename),
        content: TextFormField(
            initialValue: name,
            maxLength: 40,
            decoration: InputDecoration(labelText: l.accountNickname),
            onChanged: (value) => name = value),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, name),
              child: Text(MaterialLocalizations.of(context).okButtonLabel)),
        ],
      ),
    );
    if (!mounted || result == null) return;
    if (sync.trainingWatchTarget != target ||
        _read(() => store?.renameWatch(target.installation, result)) != true) {
      _notice(context, l.accountSaveFailed);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final sync = AppScope.of(context).sync;
    return Scaffold(
        appBar: AppBar(title: Text(l.accountManageDevice)),
        body: ListenableBuilder(
          listenable: sync,
          builder: (context, _) {
            final target = sync.trainingWatchTarget;
            final visual = sync.visualPairing;
            final check = _visualStatus(l, visual?.status);
            return _list([
              _heading(context, l.accountDeviceInfo),
              _value(l.accountTarget,
                  target?.installation ?? l.watchVisualNotAssociated),
              if (target != null)
                _value(
                    l.accountNickname,
                    _read(() =>
                            _store(context)?.nickname(target.installation)) ??
                        l.accountEmptyOption),
              _value(l.accountModel, l.accountNotEstablished),
              _value(l.accountWatchVersion, l.accountNotEstablished),
              _value(l.accountWatchStorage, l.accountNotEstablished),
              if (check != null) _info(check),
              _entry(Icons.edit_outlined, l.accountRename,
                  target == null ? null : () => _rename(target)),
              _entry(
                  Icons.link_outlined,
                  l.watchVisualVerifyConnection,
                  target == null || visual?.status == 'checking'
                      ? null
                      : () => sync.verifyVisualConnection()),
              _entry(Icons.list_alt, l.accountCapabilities,
                  () => _push<void>(context, const _CapabilitiesPage())),
              _value(l.accountWatchPending, l.accountNotEstablished),
              _value(l.accountRemove, l.accountRemoveGate),
              _entry(Icons.portable_wifi_off, l.accountLost,
                  () => _push<void>(context, const _LostWatchPage())),
            ]);
          },
        ));
  }
}

class _CapabilitiesPage extends StatelessWidget {
  const _CapabilitiesPage();

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final sync = AppScope.of(context).sync;
    final target = sync.trainingWatchTarget;
    final history = _read(() => sync.watchActivities?.read())?.where((entry) =>
        entry.association == target?.association &&
        entry.installation == target?.installation);
    final received = history?.any(
            (entry) => entry.kind == WatchActivityKind.trainingReceived) ==
        true;
    final stored = [
      if (history?.any(
              (entry) => entry.kind == WatchActivityKind.trainingStored) ==
          true)
        l.trainingTitle,
      if (history
              ?.any((entry) => entry.kind == WatchActivityKind.matchStored) ==
          true)
        l.matchesTitle,
    ];
    return _page(context, l.accountCapabilities, [
      _info(l.accountDeviceWarning),
      _value(
          l.accountTarget, target?.installation ?? l.watchVisualNotAssociated),
      for (final name in [
        l.accountIndependentTime,
        l.accountSportingCapture,
        l.accountDurability
      ])
        _value(name, l.accountNotEstablished),
      _value(l.accountTrainExecution,
          received ? l.accountSupported : l.accountNotEstablished),
      _value(
          l.accountConfigTransfer,
          stored.isNotEmpty
              ? '${l.accountSupported} · ${stored.join(' · ')}'
              : l.accountNotEstablished),
      _value(
          l.accountResultTransfer,
          received
              ? '${l.accountSupported} · ${l.trainingTitle}'
              : l.accountNotEstablished),
      for (final name in [
        l.trainRoute,
        l.perfHeart,
        l.accountHaptics,
        l.accountGesture,
        l.accountVoice
      ])
        _value(name, l.accountNotEstablished),
    ]);
  }
}

class _SendToWatchPage extends StatefulWidget {
  const _SendToWatchPage();

  @override
  State<_SendToWatchPage> createState() => _SendToWatchPageState();
}

class _SendToWatchPageState extends State<_SendToWatchPage> {
  Future<List<MatchReview>>? _matches;
  Listenable? _matchUpdates;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    final updates = scope.sync.matchUpdates;
    if (!identical(_matchUpdates, updates)) {
      _matchUpdates?.removeListener(_reloadMatches);
      _matchUpdates = updates..addListener(_reloadMatches);
      _matches = _readUpcoming(scope);
    }
  }

  void _reloadMatches() {
    if (!mounted) return;
    final matches = _readUpcoming(AppScope.of(context));
    setState(() {
      _matches = matches;
    });
  }

  @override
  void dispose() {
    _matchUpdates?.removeListener(_reloadMatches);
    super.dispose();
  }

  Future<List<MatchReview>> _readUpcoming(AppScope scope) async {
    final matches = <MatchReview>[];
    for (final entry in await scope.database.listForReview()) {
      final review = await MatchReview.load(scope, entry.match, entry: entry);
      if (!review.isRecorded && review.hasDocumentScope && review.prepared) {
        matches.add(review);
      }
    }
    return matches;
  }

  String _matchName(BuildContext context, MatchReview review) {
    final l = _l(context);
    return '${homeLabel(review.match, l)} – ${awayLabel(review.match, l)}';
  }

  Future<void> _openPlan(String planId, {String? expectedHash}) async {
    await _push<void>(
        context, TrainingPreparationPage(planId, expectedHash: expectedHash));
    if (mounted) setState(() {});
  }

  Future<void> _openMatch(String matchId) async {
    await Navigator.of(context)
        .pushNamed(AppRouter.matchSummary, arguments: matchId);
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final scope = AppScope.of(context);
    final store = scope.trainingStore;
    return Scaffold(
        appBar: AppBar(title: Text(l.accountSend)),
        body: ListenableBuilder(
          listenable: scope.sync,
          builder: (context, _) {
            final library =
                store == null ? null : TrainingLibrary.forStore(store);
            final plans =
                _read(() => library?.catalog)?.where((item) => !item.archived);
            final warmups = _read(() => library?.assignments);
            final target = scope.sync.trainingWatchTarget;
            String status(SavedTraining plan) => switch (target == null
                    ? null
                    : _read(() => plan.preparationState(target))) {
                  'stored' => l.trainingStored,
                  'offered' => l.accountOfferPending,
                  'outdated' => l.trainOutdated,
                  _ => l.trainingOnPhone,
                };
            return _list([
              if (!scope.sync.trainingExchangeAvailable)
                _info(l.accountSyncGate),
              _heading(context, l.matchesTitle),
              FutureBuilder(
                  future: _matches,
                  builder: (context, snapshot) {
                    final reviews = snapshot.data;
                    if (reviews == null) {
                      return _info(snapshot.hasError
                          ? l.accountReadFailed
                          : l.dataUnavailable);
                    }
                    return Column(children: [
                      if (reviews.isEmpty) _info(l.perfNoMatches),
                      for (final review in reviews)
                        _entry(Icons.sports_soccer, _matchName(context, review),
                            () => _openMatch(review.match.matchId),
                            subtitle:
                                '${l.matchPrepared} · ${switch (review.transfer) {
                              MatchTransferStatus.issued =>
                                l.accountPreparedReply,
                              MatchTransferStatus.stored => l.matchWatchStored,
                              MatchTransferStatus.legacyReceipt =>
                                l.matchWatchLegacyReceipt,
                              MatchTransferStatus.offered =>
                                l.accountOfferPending,
                              MatchTransferStatus.uncertain => l.dataUncertain,
                              _ => l.trainingOnPhone,
                            }}'),
                      for (final assignment in warmups ?? <WarmupAssignment>[])
                        if (reviews
                                .where((review) =>
                                    review.match.matchId == assignment.matchId)
                                .firstOrNull
                            case final related?)
                          _entry(
                              Icons.directions_run_outlined,
                              '${l.matchWarmup} · ${_matchName(context, related)}',
                              plans?.any((plan) =>
                                          plan.id == assignment.planId) ==
                                      true
                                  ? () => _openPlan(assignment.planId,
                                      expectedHash: assignment.planHash)
                                  : () => _openMatch(assignment.matchId),
                              subtitle:
                                  '${assignment.plan['name']} · ${l.trainVersion} ${assignment.plan['revision']}'),
                    ]);
                  }),
              _heading(context, l.trainPlans),
              if (plans == null)
                _info(l.accountReadFailed)
              else if (plans.isEmpty)
                _info(l.trainingEmpty)
              else
                for (final plan in plans)
                  _entry(
                      Icons.fitness_center, plan.name, () => _openPlan(plan.id),
                      subtitle:
                          '${status(plan)} · ${l.trainVersion} ${plan.plan['revision']}'
                          '${watchCompatibility(plan.plan) == null ? '' : ' · ${l.trainInvalidPlan}'}'),
            ]);
          },
        ));
  }
}

class _TransferHistoryPage extends StatelessWidget {
  const _TransferHistoryPage();

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final sync = AppScope.of(context).sync;
    return Scaffold(
        appBar: AppBar(title: Text(l.accountTransferHistory)),
        body: ListenableBuilder(
          listenable: sync,
          builder: (context, _) {
            final entries = _read(() => sync.watchActivities?.read());
            return _list([
              if (sync.watchActivityWriteFailed ||
                  entries == null && sync.watchActivities != null)
                _info(l.accountReadFailed),
              if (entries?.isEmpty == true || sync.watchActivities == null)
                _info(l.accountNoTransfers),
              for (final entry in entries ?? <WatchActivity>[])
                ListTile(
                  title: Text(switch (entry.kind) {
                    WatchActivityKind.matchOffer ||
                    WatchActivityKind.matchStored ||
                    WatchActivityKind.matchPrepared =>
                      '${l.accountSend} · ${l.matchDetails}',
                    WatchActivityKind.rehearsalReceived =>
                      '${l.accountReceive} · ${l.matchDetails}',
                    WatchActivityKind.trainingOffer ||
                    WatchActivityKind.trainingStored =>
                      '${l.accountSend} · ${l.trainingTitle}',
                    WatchActivityKind.trainingReceived =>
                      '${l.accountReceive} · ${l.trainingTitle}',
                    WatchActivityKind.associationVerified =>
                      l.accountLastContact,
                  }),
                  subtitle: Text([
                    switch (entry.kind) {
                      WatchActivityKind.rehearsalReceived =>
                        l.matchRehearsalOnly,
                      WatchActivityKind.matchStored => l.matchWatchStored,
                      _ => _activityOutcome(l, entry.outcome),
                    },
                    _stamp(context, entry.at),
                    _read(() =>
                            _store(context)?.nickname(entry.installation)) ??
                        entry.installation,
                    if (entry.entity != null) entry.entity!,
                    if (entry.revision != null)
                      '${l.trainVersion} ${entry.revision!.length > 12 ? entry.revision!.substring(0, 12) : entry.revision}',
                  ].join(' · ')),
                  onTap: entry.entity == null
                      ? null
                      : switch (entry.kind) {
                          WatchActivityKind.matchOffer ||
                          WatchActivityKind.matchStored ||
                          WatchActivityKind.rehearsalReceived ||
                          WatchActivityKind.matchPrepared =>
                            () => Navigator.of(context).pushNamed(
                                AppRouter.matchSummary,
                                arguments: entry.entity),
                          WatchActivityKind.trainingReceived => () =>
                              _push<void>(
                                  context, TrainingSessionPage(entry.entity!)),
                          _ => () => _push<void>(
                              context, TrainingPlanPage(entry.entity!)),
                        },
                ),
            ]);
          },
        ));
  }
}

String _activityOutcome(AppLocalizations l, WatchActivityOutcome outcome) =>
    switch (outcome) {
      WatchActivityOutcome.pending => l.accountOfferPending,
      WatchActivityOutcome.prepared => l.accountPreparedReply,
      WatchActivityOutcome.stored => l.trainingStored,
      WatchActivityOutcome.received => l.trainingSyncedFromWatch,
      WatchActivityOutcome.confirmed => l.watchVisualConnectionChecked,
      WatchActivityOutcome.unavailable => l.watchLinkOffline,
    };

Widget _syncSummary(BuildContext context, Map summary) {
  final l = _l(context);
  final scope = AppScope.of(context);
  String status(Object? value) => switch (value) {
        'received' => l.fmReceived,
        'absent' => l.fmAbsent,
        _ => l.fmPending,
      };
  return ExpansionTile(
      initiallyExpanded: true,
      title: Text(l.fmThisSync),
      children: [
        _value(l.fmMatchSent, summary['matchesStored'].toString()),
        _value(l.fmPlanSent, summary['plansStored'].toString()),
        _value(l.fmSessionReceived, summary['sessionsReceived'].toString()),
        if (summary['sessionsPending'] != 0)
          _value(l.fmSessionPending, summary['sessionsPending'].toString()),
        for (final row in summary['transfers'] as List)
          FutureBuilder(
              future: scope.database.getMatch(row['id']),
              builder: (context, snap) {
                final m = snap.data;
                return ListTile(
                    title: Text(m == null
                        ? row['id']
                        : '${homeLabel(m, l)} – ${awayLabel(m, l)}'),
                    subtitle: Text([
                      '${l.matchEvents} · ${status(row["journal"])}',
                      '${l.matchPhysical} · ${status(row["activity"])}',
                      '${l.matchWarmup} · ${status(row["warmup"])}'
                    ].join('\n')),
                    onTap: m == null
                        ? null
                        : () => Navigator.pushNamed(
                            context, AppRouter.matchSummary,
                            arguments: m.matchId));
              })
      ]);
}

class TransferMonitor extends StatefulWidget {
  const TransferMonitor(
      {super.key, this.matchId, this.planId, this.planHash, this.preferences});
  final String? matchId, planId, planHash;
  final WatchPreferenceDraft? preferences;
  @override
  State<TransferMonitor> createState() => _TransferMonitorState();
}

class _TransferMonitorState extends State<TransferMonitor> {
  TransferEvidence? _attempt;
  Future<String?>? _title;
  int _started = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_attempt == null) _begin();
  }

  void _begin() {
    final scope = AppScope.of(context);
    final inventory = scope.sync.inventory;
    _started = DateTime.now().millisecondsSinceEpoch;
    _attempt = TransferEvidence(
        inventory?.peer, inventory?.snapshot?['seq'] as int? ?? 0,
        matchId: widget.matchId,
        planId: widget.planId,
        planHash: widget.planHash,
        preferences: widget.preferences);
    _title = _content(scope, _l(context));
  }

  Future<String?> _content(AppScope scope, AppLocalizations l) async {
    if (widget.matchId case final id?) {
      final match = await scope.database.getMatch(id);
      if (match != null) {
        return '${homeLabel(match, l)} — ${awayLabel(match, l)}';
      }
    }
    if (widget.planId case final id?) {
      final plan = scope.trainingStore?.savedPlan(id);
      if (plan != null && trainingHash(plan.plan) == widget.planHash) {
        return plan.name;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final sync = scope.sync;
    final l = _l(context);
    return ListenableBuilder(
        listenable: sync,
        builder: (c, _) {
          final inventory = sync.inventory;
          final snapshot = inventory?.snapshot;
          final attempt = _attempt!;
          final state = attempt.read(inventory?.peer, snapshot);
          final fresh = state != TransferState.waiting &&
              state != TransferState.disconnected;
          void close() => Navigator.maybePop(context);
          void more() => _sheet<void>(
              context,
              (ctx) => hub.Panel(
                  title: l.accountSync,
                  child: v.stack([
                    if (fresh && snapshot != null) ...[
                      _info(_stamp(
                          ctx,
                          DateTime.fromMillisecondsSinceEpoch(
                              snapshot['received']))),
                      _value(l.matchesTitle,
                          '${(snapshot['matches'] as List).length}'),
                      _value(l.trainPlans,
                          '${(snapshot['plans'] as List).length}'),
                      if (snapshot['summary'] case final Map summary)
                        _syncSummary(ctx, summary)
                    ],
                    _entry(Icons.history, l.accountTransferHistory,
                        () => _push<void>(ctx, const _TransferHistoryPage())),
                    _entry(Icons.watch_outlined, l.accountYourWatch,
                        () => _push<void>(ctx, const _DeviceDetails()))
                  ])));
          final outbound = widget.matchId != null ||
              widget.planId != null ||
              widget.preferences != null;
          if (state == TransferState.waiting) {
            // Activity entries can describe progress. They never complete a transfer.
            final recent = _read(() => sync.watchActivities
                    ?.read()
                    .where((e) =>
                        e.association == inventory?.peer.associationId &&
                        e.installation == inventory?.peer.watchInstallationId &&
                        e.at.millisecondsSinceEpoch > _started)
                    .toList()) ??
                const <WatchActivity>[];
            final received = !outbound &&
                recent.any((e) => e.outcome == WatchActivityOutcome.received);
            final prepared = recent.any((e) =>
                (!outbound ||
                    (widget.matchId != null &&
                        e.entity == widget.matchId &&
                        (e.kind == WatchActivityKind.matchPrepared ||
                            e.kind == WatchActivityKind.matchStored))) &&
                (e.outcome == WatchActivityOutcome.prepared ||
                    e.outcome == WatchActivityOutcome.stored));
            if (received) {
              return hub.transfer(c,
                  heading: prepared ? l.hubSyncTitle : l.hubFrom,
                  headline: prepared ? l.hubSyncTitle : l.hubReceiving,
                  label: l.hubContent,
                  title: prepared ? l.hubBoth : l.hubResults,
                  description: prepared ? l.hubDirections : l.hubReceivedLocal,
                  instruction: prepared ? l.hubInProgress : l.hubReturning,
                  hint: prepared ? l.hubIndependent : l.hubNotFinal,
                  working: true,
                  more: more);
            }
            final sending = outbound || prepared;
            final name = widget.preferences != null
                ? l.hubWatchPrefs
                : widget.matchId != null
                    ? l.matchDetails
                    : widget.planId != null
                        ? l.trnPlan
                        : prepared
                            ? l.hubBoth
                            : l.hubResults;
            return FutureBuilder(
                future: _title,
                builder: (ctx, s) => hub.transfer(ctx,
                    heading: sending ? l.hubTo : l.hubFrom,
                    headline: sending ? l.hubSending : l.hubReceiving,
                    label: sending ? l.hubContent : l.hubSyncTitle,
                    title: s.data ?? name,
                    description: prepared
                        ? l.hubSent
                        : widget.matchId != null
                            ? l.hubLocalMatch
                            : widget.planId != null
                                ? l.hubLocalPlan
                                : widget.preferences != null
                                    ? l.hubPrefsHint
                                    : l.hubBoth,
                    instruction: prepared ? l.hubAcknowledging : l.hubOpen,
                    working: prepared,
                    hint: prepared
                        ? l.hubStoreHint
                        : outbound
                            ? l.hubWhen
                            : l.hubVerify,
                    waiting: prepared ? null : l.hubWaiting,
                    more: more,
                    cancel: close,
                    cancelLabel: l.hubClose));
          }
          final confirmed = state == TransferState.confirmed;
          final (title, details, hint) = switch (state) {
            TransferState.confirmed => _confirmed(l, snapshot!),
            TransferState.disconnected => (
                l.hubMissing,
                l.hubDisconnectedHint,
                l.hubNoConclusion
              ),
            TransferState.partial => _partial(l, snapshot!),
            _ => outbound
                ? (l.hubMissing, l.hubNoStorage, l.hubNoStorageHint)
                : (l.hubNoReceipt, l.hubNoReceiptHint, l.hubKeep)
          };
          return hub.result(c,
              icon: confirmed
                  ? hub.ResultIcon.done
                  : state == TransferState.partial && !_pendingReturn(snapshot!)
                      ? hub.ResultIcon.warning
                      : hub.ResultIcon.info,
              title: title,
              description: details,
              hint: hint,
              action: confirmed ? l.hubDone : l.hubAgain,
              proceed: confirmed
                  ? close
                  : () {
                      // A retry never follows an offer onto a different installation.
                      if (sync.inventory?.peer != attempt.peer ||
                          attempt.peer == null) {
                        close();
                        return;
                      }
                      setState(_begin);
                    },
              more: more);
        });
  }

  bool _pendingReturn(Map snapshot) {
    final summary = snapshot['summary'] as Map?;
    return summary != null &&
        (summary['sessionsPending'] > 0 ||
            (summary['transfers'] as List)
                .any((row) => (row as Map).values.contains('pending')));
  }

  String _items(AppLocalizations l, int matches, int other,
          {bool received = false}) =>
      [
        if (matches > 0) l.hubMatches(matches),
        if (other > 0) received ? l.hubSessions(other) : l.hubPlans(other),
      ].join(' · ');

  (String, String, String) _partial(AppLocalizations l, Map snapshot) {
    final summary = snapshot['summary'] as Map?;
    if (summary == null) {
      return (l.hubIncomplete, l.fmIncomplete, l.hubConfirmedOnly);
    }
    final sent = _items(l, summary['matchesStored'], summary['plansStored']);
    final incoming = _pendingReturn(snapshot);
    final details = [
      if (sent.isNotEmpty)
        incoming ? l.hubOutgoingAck(sent) : l.hubStoredSummary(sent),
      if (incoming) l.hubIncomingPending
    ];
    return (
      l.hubIncomplete,
      details.isEmpty ? l.fmIncomplete : details.join('\n'),
      incoming && sent.isNotEmpty ? l.hubIncompleteHint : l.hubConfirmedOnly
    );
  }

  (String, String, String) _confirmed(AppLocalizations l, Map snapshot) {
    if (widget.matchId != null) {
      return (l.hubSuccess, l.hubSingleMatch, l.hubAck);
    }
    if (widget.planId != null) return (l.hubSuccess, l.hubSinglePlan, l.hubAck);
    if (widget.preferences != null) {
      return (l.hubSuccess, l.hubWatchPrefs, l.hubAck);
    }
    final summary = snapshot['summary'] as Map;
    final matches = summary['matchesStored'] as int;
    final plans = summary['plansStored'] as int;
    final returned = (summary['transfers'] as List)
        .where((row) => row['journal'] == 'received')
        .length;
    final sessions = summary['sessionsReceived'] as int;
    final sent = matches + plans, received = returned + sessions;
    final sentLabel = _items(l, matches, plans);
    final receivedLabel = _items(l, returned, sessions, received: true);
    if (sent > 0 && received > 0) {
      return (
        l.hubSynced,
        [l.hubSentSummary(sentLabel), l.hubReceivedSummary(receivedLabel)]
            .join('\n'),
        l.hubBothAck
      );
    }
    if (sent > 0) {
      return (
        l.hubSuccess,
        sent == 1
            ? (matches == 1 ? l.hubSingleMatch : l.hubSinglePlan)
            : l.hubSentBatch(sentLabel),
        sent == 1 ? l.hubAck : l.hubBatchAck
      );
    }
    if (received > 0) {
      return (
        l.hubReceived,
        received == 1
            ? (returned == 1 ? l.hubReceivedMatch : l.hubReceivedPlan)
            : l.hubSavedBatch(receivedLabel),
        received == 1 ? l.hubReceiveAck : l.hubBatchReceipt
      );
    }
    return (l.hubFinished, l.hubZero, l.hubNothing);
  }
}
