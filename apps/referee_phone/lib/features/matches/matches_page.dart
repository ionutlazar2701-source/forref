import '../../account/mobile_format.dart';
import 'package:flutter/material.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/infrastructure/match_preparation/match_preparation.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/l10n/match_labels.dart';
import 'package:referee_phone/routing/app_router.dart';

import '../../routing/primary_shell.dart';
import '../../routing/screen_refresh.dart';
import 'match_review.dart';
import 'new_match.dart';

enum MatchListFilter { all, upcoming, recorded }

class MatchesPage extends StatefulWidget {
  const MatchesPage({super.key, this.filter = MatchListFilter.all});

  final MatchListFilter filter;

  @override
  State<MatchesPage> createState() => _MatchesPageState();
}

class _MatchesPageState extends State<MatchesPage> {
  List<MatchReview> _matches = const [];
  final _search = TextEditingController();
  late MatchListFilter _filter = widget.filter;
  bool _loading = true;
  bool _failed = false;
  bool _creating = false;
  int _revision = 0;
  bool _active = false;
  bool _reading = false;
  final _reads = ScreenRefresh<List<MatchReview>>();
  Listenable? _matchUpdates;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final updates = AppScope.of(context).sync.matchUpdates;
    if (!identical(_matchUpdates, updates)) {
      _matchUpdates?.removeListener(_changed);
      _matchUpdates = updates..addListener(_changed);
    }
    _active = PrimaryTabActivity.isActive(context);
    if (_active) _reload();
  }

  @override
  void dispose() {
    _matchUpdates?.removeListener(_changed);
    _search.dispose();
    super.dispose();
  }

  void _changed() {
    if (_active) _reload(AppScope.of(context).sync.changedMatch);
  }

  Future<void> _reload([String? changed]) async {
    if (!_active) return;
    final revision = ++_revision;
    final scope = AppScope.of(context);
    // If another ID arrives mid-read, coalesce into one full pass so the
    // earlier change cannot be lost when its result is superseded.
    final index = _reading || _failed || changed == null
        ? -1
        : _matches.indexWhere((item) => item.match.matchId == changed);
    _reading = true;
    try {
      final reviews = await _reads.request(() async {
        if (index >= 0 && changed != null) {
          final entry = await scope.database.readForReview(changed);
          if (entry != null) {
            final replacement =
                await MatchReview.load(scope, entry.match, entry: entry);
            return [..._matches]..[index] = replacement;
          }
        }
        final matches = await scope.database.listForReview();
        return Future.wait(
          matches.map(
              (entry) => MatchReview.load(scope, entry.match, entry: entry)),
        );
      });
      if (!mounted || revision != _revision) return;
      setState(() {
        _matches = reviews;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    } finally {
      if (revision == _revision) _reading = false;
    }
  }

  Future<void> _newMatch() async {
    if (_creating) return;
    setState(() => _creating = true);
    final opened = await openNewMatchSetup(context);
    if (!mounted) return;
    if (opened) {
      _search.clear();
      _filter = MatchListFilter.all;
      await _reload();
    }
    if (mounted) setState(() => _creating = false);
  }

  Future<void> _open(Match match) async {
    await Navigator.of(context)
        .pushNamed(AppRouter.matchSummary, arguments: match.matchId);
    // The matchUpdates listener already handles saves and receipts.
    if (mounted && _failed) await _reload();
  }

  bool _matchesSearch(MatchReview review) {
    final query = _search.text.trim().toLowerCase();
    final match = review.match;
    final prep = review.preparation;
    final matchesText = query.isEmpty ||
        [
          match.teams.home.name,
          match.teams.away.name,
          match.competition,
          match.venue,
          prep?.homeKit.abbreviation,
          prep?.awayKit.abbreviation,
        ].whereType<String>().any(
              (value) => value.toLowerCase().contains(query),
            );
    return matchesText &&
        switch (_filter) {
          MatchListFilter.all => true,
          MatchListFilter.upcoming => !review.isRecorded,
          MatchListFilter.recorded => review.isRecorded,
        };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final visible = _matches.where(_matchesSearch).toList();
    final upcoming = visible.where((review) => !review.isRecorded).toList()
      ..sort((a, b) {
        final date = a.match.date.compareTo(b.match.date);
        if (date != 0) return date;
        return (a.preparation?.kickoffMinutes ?? 1440).compareTo(
          b.preparation?.kickoffMinutes ?? 1440,
        );
      });
    final recorded = visible.where((review) => review.isRecorded).toList();
    final labels = {
      MatchListFilter.all: l10n.allMatches,
      MatchListFilter.upcoming: l10n.upcomingMatches,
      MatchListFilter.recorded: l10n.recordedMatches,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.matchesTitle),
        actions: [
          IconButton(
            tooltip: l10n.accountSync,
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRouter.devicesSyncPath),
            icon: const Icon(Icons.watch_outlined),
          ),
          IconButton(
            tooltip: l10n.accountTitle,
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRouter.accountPath),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (_failed)
                    ListTile(
                      title: Text(l10n.matchLoadError),
                      trailing: TextButton(
                        onPressed: _reload,
                        child: Text(l10n.retryAction),
                      ),
                    ),
                  if (_matches.isEmpty && !_failed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: Text(l10n.emptyMatches)),
                    ),
                  if (_matches.isNotEmpty) ...[
                    TextField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        labelText: l10n.searchMatches,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final entry in labels.entries)
                          ChoiceChip(
                            label: Text(entry.value),
                            selected: entry.key == _filter,
                            onSelected: (_) =>
                                setState(() => _filter = entry.key),
                          ),
                      ],
                    ),
                    if (visible.isEmpty)
                      ListTile(title: Text(l10n.noMatchingFixtures)),
                    if (upcoming.isNotEmpty)
                      ..._section(l10n.upcomingMatches, upcoming),
                    if (recorded.isNotEmpty)
                      ..._section(l10n.recordedMatches, recorded),
                  ],
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _creating ? null : _newMatch,
        icon: const Icon(Icons.add),
        label: Text(l10n.newMatch),
      ),
    );
  }

  List<Widget> _section(String name, List<MatchReview> fixtures) => [
        Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Text(name, style: Theme.of(context).textTheme.titleLarge),
        ),
        for (final review in fixtures)
          _MatchCard(review: review, onOpen: () => _open(review.match)),
      ];
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.review, required this.onOpen});

  final MatchReview review;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final match = review.match;
    final prep = review.preparation;
    final score = review.displayScore;
    final date = DateTime.tryParse(match.date);
    final time = prep?.kickoffMinutes;
    final meta = [
      if (date != null)
        MaterialLocalizations.of(context).formatCompactDate(date),
      if (time != null)
        formatMobileTime(
            context, TimeOfDay(hour: time ~/ 60, minute: time % 60)),
      if (match.competition != null) match.competition!,
      if (prep?.role case final role?) refereeRoleLabel(role, l10n),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _teamLine(
                homeLabel(match, l10n),
                prep?.homeKit,
                score?.$1,
              ),
              _teamLine(
                awayLabel(match, l10n),
                prep?.awayKit,
                score?.$2,
              ),
              if (meta.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(meta.join(' · ')),
                ),
              Text(
                '${reviewStatus(review, l10n)} · ${transferLabel(review.transfer, l10n)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _teamLine(String name, TeamKit? kit, int? goals) => Row(
        children: [
          for (final color
              in [kit?.primary, kit?.secondary].whereType<String>())
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: KitColour(value: color),
            ),
          Expanded(
            child:
                Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          if (goals != null)
            Text('$goals', style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      );
}

class KitColour extends StatelessWidget {
  const KitColour({super.key, required this.value});
  final String value;

  @override
  Widget build(BuildContext context) {
    final rgb = int.tryParse(value, radix: 16);
    if (rgb == null || value.length != 6) return const SizedBox.shrink();
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xff000000 | rgb),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: const SizedBox.square(dimension: 14),
    );
  }
}
