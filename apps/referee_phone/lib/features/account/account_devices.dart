part of 'account_page.dart';

class DevicesSyncPage extends StatelessWidget {
  const DevicesSyncPage({super.key});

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
          return _list([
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
