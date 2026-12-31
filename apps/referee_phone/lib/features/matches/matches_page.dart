import 'match_views.dart' as m;
import '../match_summary/report_document.dart';
import '../training/training_views.dart' as v;
import '../../account/mobile_format.dart';
import 'package:flutter/material.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/l10n/match_labels.dart';
import 'package:referee_phone/routing/app_router.dart';

import '../../routing/primary_shell.dart';
import '../../routing/screen_refresh.dart';
import 'match_review.dart';
import 'new_match.dart';

enum MatchListFilter { all, upcoming, finished, recorded }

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
  final _approved = <String, bool>{};
  bool _searching = false;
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
      for (final r in reviews) {
        if (index < 0 || changed == r.match.matchId) _readApproval(r);
      }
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
      _searching = false;
      _filter = MatchListFilter.all;
      await _reload();
    }
    if (mounted) setState(() => _creating = false);
  }

  // The list projection includes the returned watch version, but omits
  // detailed official events. Only verify keys with the complete inputs.
  void _readApproval(MatchReview r) {
    final id = r.match.matchId, root = AppScope.of(context).storageRoot;
    _approved.remove(id);
    if (root == null || !r.usesWatch || !canApprove(r)) return;
    try {
      _approved[id] = ReportStore(root, id).read().matches(reportKey(r));
    } on Exception {
      // An unreadable personal review cannot invalidate match evidence.
    }
  }

  Future<void> _open(MatchReview item) async {
    final match = item.match;
    await Navigator.of(context)
        .pushNamed(AppRouter.matchSummary, arguments: match.matchId);
    // The matchUpdates listener already handles saves and receipts.
    if (!mounted) return;
    if (_failed) {
      await _reload();
    } else if (_matches.contains(item) && item.usesWatch) {
      setState(() => _readApproval(item));
    }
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
          MatchListFilter.finished => review.displayScore != null &&
              !review.abandoned &&
              !review.recordConflict &&
              !review.uncertainHistory,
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
    final sync = AppScope.of(context).sync;

    return ListenableBuilder(
        listenable: sync,
        builder: (c, _) {
          final paired = sync.trainingListTarget != null;
          final snapshot = sync.inventory?.snapshot;
          final seen = {
            for (final row in snapshot?['matches'] as List? ?? const [])
              row['id']
          };
          final pending = {
            for (final row in snapshot?['matches'] as List? ?? const [])
              if (row['status']?['phase'] == 'FULL_TIME') row['id']
          };
          return m.register(l10n,
              filter: _filter.index,
              selectTab: (i) =>
                  setState(() => _filter = MatchListFilter.values[i]),
              create: _creating ? null : _newMatch,
              paired: paired,
              offline: paired && sync.endpoint.isEmpty && _matches.isNotEmpty,
              watch: () =>
                  Navigator.pushNamed(context, AppRouter.devicesSyncPath),
              account: () =>
                  Navigator.pushNamed(context, AppRouter.accountPath),
              reload: _reload,
              loading: _loading,
              failed: _failed,
              search: () => setState(() => _searching = true),
              searchBox: !_searching
                  ? null
                  : v.stack([
                      TextField(
                          autofocus: true,
                          controller: _search,
                          style: v.type(14, 20),
                          onChanged: (_) => setState(() {}),
                          decoration: m.decoration(
                              hint: l10n.searchMatches,
                              trailing: IconButton(
                                  tooltip: l10n.matchClear,
                                  icon: const Icon(Icons.close),
                                  onPressed: () => setState(() {
                                        _search.clear();
                                        _searching = false;
                                      })))),
                      v.tap(
                          Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: m.heading(l10n.recordedMatches)),
                          () => setState(
                              () => _filter = MatchListFilter.recorded))
                    ]),
              matches: [
                for (final r in [...upcoming, ...recorded])
                  _row(r, l10n, pending.contains(r.match.matchId),
                      seen.contains(r.match.matchId))
              ]);
        });
  }

  m.RegisterRow _row(
      MatchReview r, AppLocalizations l, bool pending, bool seen) {
    final prep = r.preparation, match = r.match, time = prep?.kickoffMinutes;
    final valid = !r.recordConflict && !r.uncertainHistory && !r.abandoned;
    final status = r.isRecorded
        ? valid && r.displayScore != null
            ? switch (_approved[match.matchId]) {
                true => l.mViewApproved,
                false => l.mViewReviewed,
                _ => l.mViewReport
              }
            : reviewStatus(r, l)
        : pending
            ? l.mViewWaiting
            : r.transfer == MatchTransferStatus.stored
                ? seen
                    ? l.mViewOnWatch
                    : l.fmStored
                : r.transfer != MatchTransferStatus.unconfirmed
                    ? transferLabel(r.transfer, l)
                    : r.prepared
                        ? l.mViewPlanned
                        : l.mViewDraft;
    return (
      day: DateTime.tryParse(match.date),
      teams: (
        m.Side(homeLabel(match, l), prep?.homeKit),
        m.Side(awayLabel(match, l), prep?.awayKit)
      ),
      result: m.score(valid ? r.displayScore : null),
      recorded: r.isRecorded,
      status: status,
      info: m.compose([
        match.competition,
        if (time != null)
          formatMobileTime(
              context, TimeOfDay(hour: time ~/ 60, minute: time % 60))
      ]),
      go: () => _open(r)
    );
  }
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
