part of 'account_page.dart';

class _LocalSizes {
  const _LocalSizes({this.matches, this.training, this.profile});
  final int? matches, training, profile;

  factory _LocalSizes.read(Directory? root) {
    if (root == null) return const _LocalSizes();
    const matches = [
      'ref_app_matches.sqlite',
      'ref_app_matches.sqlite-wal',
      'ref_app_matches.sqlite-shm',
      'forref_match_memory/match_memory.sqlite',
      'forref_match_memory/match_memory.sqlite-wal',
      'forref_match_memory/match_memory.sqlite-shm',
      'forref_rehearsal_replica_v1.sqlite',
    ];
    int fileSize(String path) {
      final full = '${root.path}/$path';
      final type = FileSystemEntity.typeSync(full, followLinks: false);
      return type == FileSystemEntityType.file ? File(full).lengthSync() : 0;
    }

    int sum(List<String> known) =>
        known.fold(0, (total, path) => total + fileSize(path));

    return _LocalSizes(
      matches: _read(() {
        final directory = Directory('${root.path}/match-preparation-v1');
        final library = directory.existsSync()
            ? directory
                .listSync(followLinks: false)
                .whereType<File>()
                .where((entry) => entry.path.endsWith('.team.json'))
            : <File>[];
        return sum(matches) +
            library.fold(0, (total, file) => total + file.lengthSync());
      }),
      training: _read(() => sum([
            for (final name in ['plans', 'drafts', 'executions', 'warmups'])
              'forref_training_${name}_v1.json'
          ])),
      profile: _read(() => sum([
            AccountStore.profileName,
            AccountStore.preferencesName,
            AccountStore.watchDraftName,
            AccountStore.aliasesName,
            AccountStore.legacyProfilePath,
            'forref_performance_settings_v1.json',
          ])),
    );
  }
}

String _size(BuildContext context, int? bytes) {
  if (bytes == null) return _l(context).dataUnavailable;
  final number = NumberFormat.decimalPatternDigits(
      locale: _l(context).localeName, decimalDigits: bytes < 1024 ? 0 : 1);
  return bytes < 1024
      ? '${number.format(bytes)} B'
      : '${number.format(bytes / 1024)} KiB';
}

class _PrivacyPage extends StatefulWidget {
  const _PrivacyPage();

  @override
  State<_PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<_PrivacyPage>
    with WidgetsBindingObserver {
  late Future<Map<String, Object?>?> _native;
  static const _platform = AccountPlatform();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _native = _platform.inspect();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() => _native = _platform.inspect());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final sizes = _LocalSizes.read(AppScope.of(context).storageRoot);
    return _page(context, l.accountPrivacy, [
      _info(l.accountOfflinePrivacy),
      _info(l.accountProtection),
      _heading(context, l.accountLocalData),
      _value(l.matchesTitle, _size(context, sizes.matches)),
      _value(l.trainingTitle, _size(context, sizes.training)),
      _value(l.accountStorageMetrics, l.accountEmbedded),
      _value(l.accountStorageProfile, _size(context, sizes.profile)),
      _value(l.accountStorageTemporary, l.dataUnavailable),
      _info(l.accountStorageScope),
      _heading(context, l.accountPermissions),
      FutureBuilder(
          future: _native,
          builder: (context, snapshot) {
            final status = snapshot.data;
            return Column(children: [
              _value(l.accountNearby, _permission(l, status?['nearby'])),
              _value(l.accountLocation, _permission(l, status?['location'])),
              _value(l.accountFileAccess, l.accountUnavailable),
              if (status != null)
                OutlinedButton(
                    onPressed: () async {
                      final opened = await _platform.openSettings();
                      if (context.mounted && !opened) {
                        _notice(context, l.accountUnavailable);
                      }
                    },
                    child: Text(l.accountSystemSettings)),
            ]);
          }),
      _heading(context, l.accountExport),
      _info(l.accountExportGate),
      _entry(Icons.sports_soccer, l.matchesTitle,
          () => Navigator.of(context).pushNamed(AppRouter.matches)),
      _entry(Icons.history, l.trainingHistory,
          () => Navigator.of(context).pushNamed(AppRouter.trainingHistoryPath)),
      _value(l.accountClearTemp, l.accountClearGate),
      _entry(Icons.backup_outlined, l.accountBackup,
          () => _push<void>(context, const _BackupPage())),
      _value(l.accountLeave, l.accountRemovalPolicy),
    ]);
  }
}

String _permission(AppLocalizations l, Object? status) {
  if (status is! List || status.isEmpty) return l.accountNotEstablished;
  return status
      .map((value) => switch (value) {
            'granted' => l.accountPermissionGranted,
            'denied' => l.accountPermissionDenied,
            'not-requested' => l.accountPermissionUnused,
            _ => l.accountNotEstablished,
          })
      .toSet()
      .join(' · ');
}

class _BackupPage extends StatelessWidget {
  const _BackupPage();

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    return _page(context, l.accountBackup, [
      _value(l.accountLastBackup, l.accountNotEstablished),
      _value(l.accountFullBackup, l.accountFullScope),
      _value(l.accountEssentialBackup, l.accountEssentialScope),
      _info(l.accountBackupGate),
      _info(l.accountRestoreGate),
      Align(
          alignment: AlignmentDirectional.centerStart,
          child: Wrap(spacing: 8, children: [
            FilledButton(onPressed: null, child: Text(l.accountCreateBackup)),
            OutlinedButton(
                onPressed: null, child: Text(l.accountRestoreBackup)),
          ])),
    ]);
  }
}

class _AccountHealth {
  const _AccountHealth({
    required this.pending,
    required this.conflicts,
    required this.unreadable,
    required this.matches,
    required this.trainings,
  });

  final bool pending, unreadable;
  final List<String> conflicts;
  final int? matches, trainings;
}

Future<_AccountHealth> _runAvailableChecks(AppScope scope) async {
  final store = scope.trainingStore;
  var unreadable = false;
  var pending = false;
  int? trainingCount;
  int? matchCount;
  final conflicts = <String>[];
  try {
    // The manual diagnostics action invalidates this index before running.
    final library = store == null ? null : TrainingLibrary.forStore(store);
    await library?.prepareHistory();
    final executions = library?.recordings;
    final plans = library?.catalog;
    library?.links;
    final account = scope.account?.store;
    account?.readPresentation();
    account?.readProfile(year: DateTime.now().year);
    scope.sync.watchActivities?.read();
    final target = scope.sync.trainingWatchTarget;
    if (target != null) {
      pending =
          plans?.any((plan) => plan.preparationState(target) == 'offered') ==
              true;
    }
    trainingCount = executions?.length;
  } on Exception {
    unreadable = true;
  }
  try {
    final list = await scope.database.listNewestFirst();
    matchCount = list.length;
    for (final match in list) {
      if (scope.sync.hasActiveDocumentOffer(match.matchId)) pending = true;
      try {
        final history = await MatchReview.readHistory(scope, match);
        final state = history?.projection;
        if (state != null &&
            (state.scoreProjection is core.ScoreConflicted ||
                state.facetTrust.values.any((facet) =>
                    facet.trust == core.ProjectionTrust.conflicted))) {
          conflicts.add(match.matchId);
        }
      } on CommittedRecordQuarantineException {
        conflicts.add(match.matchId);
      } on Exception {
        unreadable = true;
      } on StateError {
        unreadable = true;
      }
    }
  } on Exception {
    unreadable = true;
  } on StateError {
    unreadable = true;
  }
  return _AccountHealth(
      pending: pending,
      conflicts: conflicts,
      unreadable: unreadable,
      matches: matchCount,
      trainings: trainingCount);
}

class DiagnosticsPage extends StatefulWidget {
  const DiagnosticsPage({super.key});

  @override
  State<DiagnosticsPage> createState() => DiagnosticsPageState();
}

class DiagnosticsPageState extends State<DiagnosticsPage> {
  Future<_AccountHealth>? _health;
  bool _checking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_health == null) {
      final scope = AppScope.of(context);
      scope.trainingStore?.invalidate();
      _health = _runAvailableChecks(scope);
    }
  }

  Future<void> _run() async {
    final store = _store(context);
    final l = _l(context);
    final scope = AppScope.of(context);
    scope.trainingStore?.invalidate();
    final next = _runAvailableChecks(scope);
    setState(() {
      _checking = true;
      _health = next;
    });
    await next;
    if (!mounted) return;
    if (_read(() => store?.recordCheck(DateTime.now())) != true) {
      _notice(context, l.accountSaveFailed);
    }
    setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final scope = AppScope.of(context);
    final date = _read(() => _store(context)?.lastCheck());
    return Scaffold(
        appBar: AppBar(title: Text(l.accountDiagnostics)),
        body: FutureBuilder(
          future: _health,
          builder: (context, snapshot) {
            final health = snapshot.data;
            final sync = scope.sync;
            final association = sync.visualPairing?.associationState;
            final offline = sync.visualPairing?.status == 'offline';
            final label = health?.conflicts.isNotEmpty == true ||
                    association == 'uncertain'
                ? l.accountRecoveryRequired
                : health?.unreadable == true ||
                        health?.pending == true ||
                        sync.watchActivityWriteFailed ||
                        offline
                    ? l.accountAttention
                    : l.accountLimited;
            String count(int? n) => n?.toString() ?? l.dataUnavailable;
            return _list([
              _heading(context, label),
              _info(l.accountCheckLimit),
              _value(l.accountLastCheck,
                  date == null ? l.dataUnavailable : _stamp(context, date)),
              FilledButton(
                  onPressed: _checking ? null : _run,
                  child: Text(l.accountRunChecks)),
              if (health == null)
                _info(
                    snapshot.hasError ? l.accountReadFailed : l.dataUnavailable)
              else ...[
                _value(l.accountCheckRecords,
                    '${l.matchesTitle} ${count(health.matches)} · ${l.trainingTitle} ${count(health.trainings)}'),
                if (health.unreadable || sync.watchActivityWriteFailed)
                  _info(l.accountReadFailed),
                if (health.pending)
                  _entry(Icons.sync, l.accountPending,
                      () => _push<void>(context, const DevicesSyncPage()),
                      subtitle: l.accountOfferPending),
                for (final matchId in health.conflicts)
                  _entry(
                      Icons.warning_amber_outlined,
                      l.perfConflict,
                      () => Navigator.of(context).pushNamed(
                          AppRouter.matchSummary,
                          arguments: matchId),
                      subtitle: l.matchDetails),
              ],
              _value(l.accountAssociationState, _association(l, association)),
              _value(l.accountConnectionState,
                  offline ? l.watchLinkOffline : l.accountConnectionUnknown),
              _value(l.accountWatchPending, l.accountNotEstablished),
              _value(l.accountReconciliation, l.accountNotEstablished),
              _value(l.accountWatchStorage, l.accountNotEstablished),
              _entry(Icons.watch_outlined, l.accountLost,
                  () => _push<void>(context, const _LostWatchPage())),
              _entry(
                  Icons.monitor_heart_outlined,
                  l.perfTitle,
                  () => Navigator.of(context)
                      .pushNamed(AppRouter.performancePath)),
              _value(l.accountRecoveryHistory, l.accountNoRecovery),
              _entry(
                  Icons.description_outlined,
                  l.accountDiagnosticReport,
                  () => _push<void>(
                      context,
                      _DiagnosticReportPage(
                        issueCount: health?.conflicts.length,
                        unreadable: health?.unreadable ?? false,
                        pending: health?.pending ?? false,
                        status: label,
                      ))),
              _entry(Icons.menu_book_outlined, l.accountGuide,
                  () => _push<void>(context, const FieldGuidePage())),
            ]);
          },
        ));
  }
}

class _LostWatchPage extends StatelessWidget {
  const _LostWatchPage();

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final sync = AppScope.of(context).sync;
    final target = sync.trainingWatchTarget;
    final relevant = _read(() => sync.watchActivities?.read())?.where((entry) =>
        entry.association == target?.association &&
        entry.installation == target?.installation);
    final last =
        relevant?.where((entry) => entry.confirmsCommunication).firstOrNull;
    final transfer = relevant
        ?.where((entry) =>
            entry.outcome == WatchActivityOutcome.stored ||
            entry.outcome == WatchActivityOutcome.received)
        .firstOrNull;
    return _page(context, l.accountLost, [
      _value(l.accountAssociationState,
          _association(l, sync.visualPairing?.associationState)),
      _value(l.accountLastContact,
          last == null ? l.dataUnavailable : _stamp(context, last.at)),
      _value(l.accountLastTransfer,
          transfer == null ? l.dataUnavailable : _stamp(context, transfer.at)),
      _value(l.accountWatchPending, l.accountNotEstablished),
      _info(l.accountLostHelp),
      _info(l.accountRemoveGate),
      OutlinedButton(
          onPressed:
              target == null ? null : () => sync.verifyVisualConnection(),
          child: Text(l.watchVisualVerifyConnection)),
    ]);
  }
}

class _DiagnosticReportPage extends StatefulWidget {
  const _DiagnosticReportPage({
    required this.issueCount,
    required this.unreadable,
    required this.pending,
    required this.status,
  });
  final int? issueCount;
  final bool unreadable, pending;
  final String status;

  @override
  State<_DiagnosticReportPage> createState() => _DiagnosticReportPageState();
}

class _DiagnosticReportPageState extends State<_DiagnosticReportPage> {
  static const _platform = AccountPlatform();
  late final _version = _platform.inspect();

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    return Scaffold(
        appBar: AppBar(title: Text(l.accountDiagnosticReport)),
        body: FutureBuilder(
          future: _version,
          builder: (context, snapshot) {
            final info = snapshot.data;
            final report = [
              'FORREF · ${l.accountDiagnosticReport}',
              '${l.accountVersion} · ${_mobileVersion(l, info)}',
              widget.status,
              '${l.perfConflict} · ${widget.issueCount ?? l.accountNotEstablished}',
              '${l.accountPending} · ${widget.pending ? l.accountAttention : l.accountNotEstablished}',
              if (widget.unreadable) l.accountReadFailed,
              '${l.accountCapabilities} · ${l.accountNotEstablished}',
            ].join('\n');
            return _list([
              _info(l.accountSafeReport),
              SelectableText(report),
              FilledButton(
                  onPressed: info == null
                      ? null
                      : () async {
                          final shown =
                              await _platform.shareDiagnostics(report);
                          if (context.mounted && !shown) {
                            _notice(context, l.accountUnavailable);
                          }
                        },
                  child: Text(l.accountShare)),
            ]);
          },
        ));
  }
}
