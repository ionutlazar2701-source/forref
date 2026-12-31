import 'precision.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/competition_rules/phone_match_capture_context.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/temporal/phone_temporal_evidence_store.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/match_application/match_application_boundary.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';
import 'package:referee_phone/routing/app_router.dart';

import 'account/account_store.dart';
import 'account/mobile_account.dart';

class RefereeApp extends StatefulWidget {
  const RefereeApp({
    super.key,
    required this.database,
    this.matchApplication,
    this.captureIdentity,
    this.matchCaptureContext,
    this.temporalEvidence,
    this.storageRoot,
  });

  final LocalMatchDatabase database;

  /// New-core boundary. Kick-off uses this. Other flows stay on [database].
  final MatchApplicationBoundary? matchApplication;

  final PhoneCaptureIdentity? captureIdentity;

  final PhoneMatchCaptureContext? matchCaptureContext;

  final PhoneTemporalEvidenceStore? temporalEvidence;

  final Directory? storageRoot;

  @override
  State<RefereeApp> createState() => _RefereeAppState();
}

class _RefereeAppState extends State<RefereeApp> with WidgetsBindingObserver {
  final ValueNotifier<Locale?> locale = ValueNotifier<Locale?>(null);
  final WatchSyncCoordinator sync = WatchSyncCoordinator();
  late final MobileAccount account;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    account = MobileAccount(widget.storageRoot);
    _restoreSync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _restoreSync();
    }
  }

  void _restoreSync() {
    final boundary = widget.matchApplication;
    final identity = widget.captureIdentity;
    final root = widget.storageRoot;
    if (boundary == null || identity == null || root == null) return;
    sync.bind(
      storageRoot: root,
      boundary: boundary,
      database: widget.database,
      phoneOriginDeviceId: identity.originDeviceId,
      principalId: identity.authorityPrincipalId,
    );
    sync.restore();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    sync.close();
    locale.dispose();
    account.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([account, locale]),
      builder: (context, _) {
        final preferences = account.presentation;
        final resolved = locale.value ??
            switch (preferences.language) {
              AccountLanguage.system => null,
              AccountLanguage.english => const Locale('en'),
              AccountLanguage.romanian => const Locale('ro'),
            };
        return AppScope(
          database: widget.database,
          locale: locale,
          matchApplication: widget.matchApplication,
          captureIdentity: widget.captureIdentity,
          matchCaptureContext: widget.matchCaptureContext,
          temporalEvidence: widget.temporalEvidence,
          storageRoot: widget.storageRoot,
          sync: sync,
          account: account,
          presentation: preferences,
          child: MaterialApp(
            onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: resolved,
            localeResolutionCallback: (device, supported) {
              if (resolved != null) return resolved;
              if (device != null) {
                for (final language in supported) {
                  if (language.languageCode == device.languageCode) {
                    return language;
                  }
                }
              }
              return const Locale('en');
            },
            theme: precisionTheme(Brightness.light),
            darkTheme: precisionTheme(Brightness.dark),
            themeMode: switch (preferences.appearance) {
              MobileAppearance.light => ThemeMode.light,
              MobileAppearance.dark => ThemeMode.dark,
              MobileAppearance.system => ThemeMode.system,
            },
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(alwaysUse24HourFormat: preferences.use24Hour),
              child: child!,
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            onGenerateRoute: AppRouter.onGenerateRoute,
            initialRoute: AppRouter.home,
          ),
        );
      },
    );
  }
}
