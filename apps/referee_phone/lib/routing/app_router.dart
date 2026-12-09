import 'package:flutter/material.dart';

import '../features/match_setup/match_setup_page.dart';
import '../features/match_summary/match_summary_page.dart';
import '../features/matches/matches_page.dart';
import '../features/performance/performance_page.dart';
import '../features/performance/performance_projection.dart';
import '../features/account/account_page.dart';
import '../features/training/training_pages.dart';
import 'primary_shell.dart';

abstract final class AppRouter {
  static const home = '/';
  static const matches = '/matches';
  static const matchSetup = '/setup';
  static const liveMatch = '/live';
  static const matchSummary = '/summary';
  static const settingsPath = '/settings';
  static const accountPath = '/account';
  static const devicesSyncPath = '/account/devices';
  static const trainingPath = '/training';
  static const trainingEditPath = '/training/edit';
  static const trainingHistoryPath = '/training/history';
  static const performancePath = '/performance';

  static Route<void>? onGenerateRoute(RouteSettings routeSettings) {
    final arguments = routeSettings.arguments;
    final matchId = arguments is String ? arguments : null;
    final Widget page = switch (routeSettings.name) {
      home => const PrimaryShell(),
      matches when arguments is MatchListFilter =>
        MatchesPage(filter: arguments),
      matches => const PrimaryShell(initial: PrimaryDestination.matches),
      matchSetup when matchId != null => MatchSetupPage(matchId: matchId),
      liveMatch when matchId != null => MatchSummaryPage(matchId: matchId),
      matchSummary when matchId != null => MatchSummaryPage(matchId: matchId),
      accountPath || settingsPath => const MyAccountPage(),
      devicesSyncPath => const DevicesSyncPage(),
      trainingPath => const PrimaryShell(initial: PrimaryDestination.train),
      performancePath when arguments is PerformancePeriod =>
        PerformancePage(initialPeriod: arguments),
      performancePath =>
        const PrimaryShell(initial: PrimaryDestination.performance),
      trainingEditPath => TrainingEditorPage(
          request: routeSettings.arguments is TrainingEditRequest
              ? routeSettings.arguments! as TrainingEditRequest
              : const TrainingEditRequest(),
        ),
      trainingHistoryPath => const TrainingHistoryPage(),
      _ => const PrimaryShell(),
    };
    return MaterialPageRoute<void>(
      settings: routeSettings,
      builder: (context) => page,
    );
  }
}
