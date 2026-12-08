import 'package:flutter/material.dart';

import '../features/match_setup/match_setup_page.dart';
import '../features/match_summary/match_summary_page.dart';
import '../features/matches/matches_page.dart';
import '../features/performance/performance_page.dart';
import '../features/account/account_page.dart';
import '../features/training/training_pages.dart';

abstract final class AppRouter {
  static const matches = '/';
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
      matches => const MatchesPage(),
      matchSetup when matchId != null => MatchSetupPage(matchId: matchId),
      liveMatch when matchId != null => MatchSummaryPage(matchId: matchId),
      matchSummary when matchId != null => MatchSummaryPage(matchId: matchId),
      accountPath || settingsPath => const MyAccountPage(),
      devicesSyncPath => const DevicesSyncPage(),
      trainingPath => const TrainingPage(),
      performancePath => const PerformancePage(),
      trainingEditPath => TrainingEditorPage(
          request: routeSettings.arguments is TrainingEditRequest
              ? routeSettings.arguments! as TrainingEditRequest
              : const TrainingEditRequest(),
        ),
      trainingHistoryPath => const TrainingHistoryPage(),
      _ => const MatchesPage(),
    };
    return MaterialPageRoute<void>(
      settings: routeSettings,
      builder: (context) => page,
    );
  }
}
