import 'transfer_evidence.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'account_views.dart' as hub;
import '../training/training_views.dart' as v;
import '../../precision.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:forref_match_core/forref_match_core.dart' as core;
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:intl/intl.dart';

import '../../account/account_platform.dart';
import '../../account/account_store.dart';
import '../../account/mobile_format.dart';
import '../../account/watch_activity.dart';
import '../../app_scope.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/match_labels.dart';
import 'watch_status_ui.dart';
import '../../routing/app_router.dart';
import '../../training/training_session.dart';
import '../../training/training_library.dart';
import '../../training/training_store.dart';
import '../matches/match_review.dart';
import '../training/training_pages.dart';

part 'account_personal.dart';
part 'account_sheets.dart';
part 'account_devices.dart';
part 'account_reliability.dart';
part 'account_support.dart';

class MyAccountPage extends StatefulWidget {
  const MyAccountPage({super.key});

  @override
  State<MyAccountPage> createState() => _MyAccountPageState();
}

class _MyAccountPageState extends State<MyAccountPage> {
  Future<_AccountHealth>? _health;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    _health = _runAvailableChecks(AppScope.of(context));
  }

  Future<void> _open(Widget page) async {
    await _push<void>(context, page);
    if (mounted) {
      final scope = AppScope.of(context);
      if (page is DevicesSyncPage ||
          page is DiagnosticsPage ||
          page is RefereeProfilePage ||
          page is _AppearancePage) {
        _health = _runAvailableChecks(scope);
      }
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final scope = AppScope.of(context);
    final store = _store(context);
    final year = DateTime.now().year;
    RefereeProfile? profile;
    String? name;
    var unavailable = store == null;
    try {
      profile = store?.readProfile(year: year);
      name = profile?.fullName ?? store?.readLegacyName();
    } on Exception {
      unavailable = true;
    }
    final prefs = scope.presentation;
    final settings = scope.account?.preferencesUnreadable == true
        ? l.dataUnavailable
        : '${_appearance(l, prefs.appearance)} · ${_language(l, prefs.language)}';
    void edit() => _open(const RefereeProfilePage());
    return hub.account(context,
        name: unavailable ? l.hubUnknown : name ?? l.accountNoProfile,
        description: unavailable
            ? l.hubCannotRead
            : profile == null && name != null
                ? l.accountLegacy
                : l.hubSpace,
        version: l.hubProduct,
        needsName: !unavailable && name == null,
        unpaired: mobileWatchStatus(scope) == MobileWatchStatus.unconfigured,
        settings: settings,
        edit: edit,
        profile: () async {
          if (unavailable || profile == null && name != null) {
            edit();
            return;
          }
          final saved = await _sheet<bool>(
              context, (_) => _QuickProfile(initial: profile),
              guarded: true);
          if (mounted && saved == true) {
            setState(() {
              _health = _runAvailableChecks(scope);
            });
          }
        },
        more: () => _sheet<void>(context,
            (_) => hub.Panel(title: l.accountTitle, child: _options(scope, l))),
        devices: () => _open(const DevicesSyncPage()),
        appearance: () => _sheet<void>(
            context,
            (c) => hub.information(
                c,
                l.hubAppearance,
                scope.account?.preferencesUnreadable == true
                    ? l.hubUnreadable
                    : [settings, _timeAndUnits(c)].join('\n'))),
        privacy: () => _sheet<void>(
            context,
            (c) => hub.information(c, l.accountPrivacy,
                scope.storageRoot == null ? l.hubPrivacyUnknown : l.hubPrivacy,
                min: 76)),
        about: () => _sheet<void>(context, (c) => _AboutSummary()));
  }

  String _timeAndUnits(BuildContext c) {
    final l = _l(c);
    final prefs = AppScope.of(c).presentation;
    return '${prefs.use24Hour ? l.account24 : l.account12} · ${prefs.units == MeasurementUnits.metric ? l.accountMetric : l.accountImperial}';
  }

  Widget _options(AppScope scope, AppLocalizations l) => ListenableBuilder(
      listenable: scope.sync,
      builder: (context, _) => v.stack([
            FutureBuilder(
                future: _health,
                builder: (context, snapshot) {
                  final sync = scope.sync;
                  final state = sync.visualPairing;
                  final health = snapshot.data;
                  final linkIssue = state?.associationState == 'uncertain' ||
                      state?.status == 'offline';
                  final attention = linkIssue ||
                      sync.watchActivityWriteFailed ||
                      health?.conflicts.isNotEmpty == true ||
                      health?.unreadable == true ||
                      health?.pending == true;
                  if (!attention) return const SizedBox.shrink();
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _heading(context, l.accountAttention),
                        if (linkIssue)
                          _entry(
                              Icons.watch_outlined,
                              state?.associationState == 'uncertain'
                                  ? l.watchVisualEvidenceUncertain
                                  : l.watchLinkOffline,
                              () => _open(const DevicesSyncPage())),
                        if (health?.pending == true)
                          _entry(Icons.sync, l.accountPending,
                              () => _open(const DevicesSyncPage())),
                        if (health?.conflicts.isNotEmpty == true ||
                            health?.unreadable == true ||
                            sync.watchActivityWriteFailed)
                          _entry(
                              Icons.warning_amber_outlined,
                              l.accountDiagnostics,
                              () => _open(const DiagnosticsPage())),
                      ]);
                }),
            _heading(context, l.accountPersonal),
            _entry(Icons.badge_outlined, l.accountProfile,
                () => _open(const RefereeProfilePage())),
            _entry(Icons.palette_outlined, l.accountAppearance,
                () => _open(const _AppearancePage())),
            _heading(context, l.accountDevices),
            _entry(Icons.watch_outlined, l.accountSync,
                () => _open(const DevicesSyncPage())),
            _entry(Icons.tune, l.accountWatchPrefs,
                () => _open(const _WatchPreferencePage())),
            _heading(context, l.accountDataSecurity),
            _entry(Icons.privacy_tip_outlined, l.accountPrivacy,
                () => _open(const _PrivacyPage())),
            _entry(Icons.backup_outlined, l.accountBackup,
                () => _open(const _BackupPage())),
            _entry(Icons.health_and_safety_outlined, l.accountDiagnostics,
                () => _open(const DiagnosticsPage())),
            _heading(context, l.accountSupport),
            _entry(Icons.menu_book_outlined, l.accountGuide,
                () => _open(const FieldGuidePage())),
            _entry(Icons.help_outline, l.accountSupport,
                () => _open(const _SupportPage())),
            _entry(Icons.info_outline, l.accountAbout,
                () => _open(const _AboutPage())),
          ]));
}

AppLocalizations _l(BuildContext context) => AppLocalizations.of(context);

AccountStore? _store(BuildContext context) {
  final scope = AppScope.of(context);
  final root = scope.storageRoot;
  return scope.account?.store ?? (root == null ? null : AccountStore(root));
}

T? _read<T>(T? Function() fn) {
  try {
    return fn();
  } on Exception {
    return null;
  } on StateError {
    return null;
  }
}

Future<T?> _push<T>(BuildContext context, Widget page) => Navigator.of(context)
    .push<T>(MaterialPageRoute<T>(builder: (context) => page));

Widget _list(List<Widget> children) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: children);

Widget _page(BuildContext context, String title, List<Widget> children) =>
    Scaffold(appBar: AppBar(title: Text(title)), body: _list(children));

Widget _heading(BuildContext context, String label) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(label, style: Theme.of(context).textTheme.titleLarge),
    );

Widget _info(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8), child: Text(text));

Widget _entry(IconData icon, String title, VoidCallback? action,
        {String? subtitle}) =>
    ListTile(
        leading: Icon(icon),
        title: Text(title),
        onTap: action,
        trailing: action == null ? null : const Icon(Icons.chevron_right),
        subtitle: subtitle == null ? null : Text(subtitle));

Widget _value(String title, String subtitle) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: Text(subtitle));

void _notice(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

String _stamp(BuildContext context, DateTime date) {
  final local = date.toLocal();
  final day = MaterialLocalizations.of(context).formatMediumDate(local);
  return '$day · ${formatMobileTime(context, TimeOfDay.fromDateTime(local))}';
}

Future<bool> _confirmDiscard(BuildContext context) async {
  final l = _l(context);
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(l.accountUnsaved),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l.trainContinue)),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l.trainDiscard)),
          ],
        ),
      ) ==
      true;
}
