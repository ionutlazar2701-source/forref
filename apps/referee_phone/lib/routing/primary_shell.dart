import '../features/home/home_dashboard.dart';
import 'package:flutter/material.dart';

import '../features/home/home_page.dart';
import '../features/matches/matches_page.dart';
import '../features/performance/performance_page.dart';
import '../features/training/training_pages.dart';
import '../l10n/app_localizations.dart';

enum PrimaryDestination { home, matches, train, performance }

/// A visited primary page can refresh on return without losing its UI state.
class PrimaryTabActivity extends InheritedWidget {
  const PrimaryTabActivity(
      {super.key, required this.active, required super.child});
  final bool active;

  static bool isActive(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<PrimaryTabActivity>()
          ?.active ??
      true;

  @override
  bool updateShouldNotify(PrimaryTabActivity oldWidget) =>
      active != oldWidget.active;
}

class PrimaryShell extends StatefulWidget {
  const PrimaryShell({super.key});

  @override
  State<PrimaryShell> createState() => _PrimaryShellState();
}

class _PrimaryShellState extends State<PrimaryShell> {
  PrimaryDestination _selected = PrimaryDestination.home;
  final _visited = {PrimaryDestination.home};

  void _select(PrimaryDestination value) {
    if (_selected == value) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _visited.add(value);
      _selected = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: IndexedStack(
        index: _selected.index,
        children: [
          for (final tab in PrimaryDestination.values)
            if (_visited.contains(tab))
              PrimaryTabActivity(
                active: tab == _selected,
                child: TickerMode(
                  enabled: tab == _selected,
                  child: HeroMode(
                    enabled: tab == _selected,
                    child: switch (tab) {
                      PrimaryDestination.home => HomePage(onSelect: _select),
                      PrimaryDestination.matches => const MatchesPage(),
                      PrimaryDestination.train => const TrainingPage(),
                      PrimaryDestination.performance => const PerformancePage(),
                    },
                  ),
                ),
              )
            else
              const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: _selected == PrimaryDestination.home ||
              _selected == PrimaryDestination.matches ||
              _selected == PrimaryDestination.train
          ? HomeNavigation(
              selected: _selected.index,
              select: (index) => _select(PrimaryDestination.values[index]))
          : _selected == PrimaryDestination.performance &&
                  PerformancePage.refinedOverview
              ? PerformanceOverviewNavigation(
                  select: (index) => _select(PrimaryDestination.values[index]))
              : NavigationBar(
                  selectedIndex: _selected.index,
                  onDestinationSelected: (index) =>
                      _select(PrimaryDestination.values[index]),
                  destinations: [
                    NavigationDestination(
                        icon: const ImageIcon(
                            AssetImage("assets/fmobile/home.png")),
                        selectedIcon: ImageIcon(
                            const AssetImage("assets/fmobile/home.png"),
                            color: Theme.of(context).colorScheme.primary),
                        label: l.homeTitle),
                    NavigationDestination(
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: l.matchesTitle),
                    NavigationDestination(
                        icon: const ImageIcon(
                            AssetImage("assets/fmobile/train.png")),
                        selectedIcon: ImageIcon(
                            const AssetImage("assets/fmobile/train.png"),
                            color: Theme.of(context).colorScheme.primary),
                        label: l.homeTrain),
                    NavigationDestination(
                        icon: const Icon(Icons.insights_outlined),
                        selectedIcon: const Icon(Icons.insights),
                        label: l.perfTitle),
                  ],
                ),
    );
  }
}
