import 'package:flutter/material.dart';

import '../features/home/home_page.dart';
import '../features/matches/matches_page.dart';
import '../features/performance/performance_page.dart';
import '../features/training/training_pages.dart';
import '../l10n/app_localizations.dart';

enum PrimaryDestination { home, matches, train, performance }

class PrimaryShell extends StatefulWidget {
  const PrimaryShell({super.key, this.initial = PrimaryDestination.home});
  final PrimaryDestination initial;

  @override
  State<PrimaryShell> createState() => _PrimaryShellState();
}

class _PrimaryShellState extends State<PrimaryShell> {
  late PrimaryDestination _selected = widget.initial;
  final _storage = PageStorageBucket();

  void _select(PrimaryDestination value) => setState(() => _selected = value);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: PageStorage(
          bucket: _storage,
          child: KeyedSubtree(
            key: PageStorageKey(_selected),
            child: switch (_selected) {
              PrimaryDestination.home => HomePage(onSelect: _select),
              PrimaryDestination.matches => const MatchesPage(),
              PrimaryDestination.train => const TrainingPage(),
              PrimaryDestination.performance => const PerformancePage(),
            },
          )),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selected.index,
        onDestinationSelected: (index) =>
            _select(PrimaryDestination.values[index]),
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: l.homeTitle),
          NavigationDestination(
              icon: const Icon(Icons.sports_soccer), label: l.matchesTitle),
          NavigationDestination(
              icon: const Icon(Icons.fitness_center_outlined),
              selectedIcon: const Icon(Icons.fitness_center),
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
