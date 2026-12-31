part of 'performance_views.dart';

Widget _note(String message) => Container(
    constraints: const BoxConstraints(minHeight: 56),
    padding: const EdgeInsets.fromLTRB(12, 18, 14, 2),
    decoration: const BoxDecoration(
        color: Color(0xffe4e9e3),
        border: Border(left: BorderSide(color: deep, width: 3))),
    child: Text(message, style: v.type(12, 18)));

Widget _heading(String text) => Text(text,
    style:
        v.type(20, 20.8, weight: 800, family: 'HomeCondensed', tracking: -.7));

class PerformanceSources extends StatelessWidget {
  const PerformanceSources(
      {super.key, required this.facts, required this.open, required this.more});
  final PerformanceReadout facts;
  final OpenPerformance open;
  final VoidCallback more;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final empty = facts.emptyPeriod || facts.noHistory;
    final gps = switch (facts.gps) {
      SignalCoverage.empty => l.pViewGpsEmpty,
      SignalCoverage.missing => l.pViewGpsNone,
      SignalCoverage.partial => l.pViewGpsPartial,
      SignalCoverage.available => l.pViewGpsAvailable,
    };
    final heart = switch (facts.heart) {
      SignalCoverage.empty => l.pViewHeartEmpty,
      SignalCoverage.missing => l.pViewHeartNone,
      SignalCoverage.partial => l.pViewHeartPartial,
      SignalCoverage.available => l.pViewHeartAvailable,
    };
    final events = empty || facts.matches == 0
        ? l.pViewMemoryEmpty
        : facts.missingEvents || facts.incompleteImport
            ? l.pViewMemoryPartial
            : facts.fromWatch
                ? l.pViewMemoryWatch
                : l.pViewMemory;
    return v.Screen(
        heading: l.pViewSourceHeader,
        headline: l.trnSources,
        more: more,
        children: [
          v.pad(v.stack([
            v.gap(16),
            _note(l.pViewCoverageInfo),
            v.gap(12),
            v.label(l.pViewProvenance),
            v.gap(12),
            _divider,
            _link('distance', l.perfDistance, gps,
                () => open(PerformanceAction.distance)),
            _link('pulse', l.perfHeart, heart,
                () => open(PerformanceAction.pulse)),
            _link(
                'time',
                l.pViewClock,
                empty
                    ? l.pViewDurationEmpty
                    : facts.minutes == null
                        ? l.pViewDurationNone
                        : l.pViewDuration,
                () => open(PerformanceAction.duration)),
            _link('document', l.matchEvents, events,
                () => open(PerformanceAction.events),
                last: true),
            v.gap(12),
            _heading(l.pViewLimits),
            v.gap(38),
            v.small(l.pViewLimitDetail)
          ]))
        ]);
  }
}

/// Demonstration only. No account consent, persistence, or network operation.
class PerformanceInsight extends StatefulWidget {
  const PerformanceInsight(
      {super.key, required this.hasEligible, required this.more});
  final bool hasEligible;
  final VoidCallback more;

  @override
  State<PerformanceInsight> createState() => _InsightState();
}

class _InsightState extends State<PerformanceInsight> {
  bool? _demo;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final checked = _demo == true;
    final blurb = !widget.hasEligible
        ? l.pViewInsufficient
        : _demo == false
            ? l.pViewWithdrawn
            : l.pViewSharing;
    return v.Screen(
        heading: l.pViewAiHeader,
        headline: l.pViewInsight,
        kicker: l.pViewAiStatus,
        more: widget.more,
        children: [
          Material(
              color: ink,
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 19, 20, 13),
                  child: v.stack([
                    Row(children: [
                      Expanded(child: v.label(l.pViewAiBrand, pale)),
                      _icon('signal')
                    ]),
                    v.gap(10),
                    v.title(l.pViewAiTitle, onDark: true),
                    v.gap(20),
                    v.small(l.pViewAiHint, pale)
                  ]))),
          v.pad(v.stack([
            v.gap(16),
            _heading(l.pViewControl),
            v.gap(22),
            Text(blurb, style: v.type(14, 20.3)),
            v.gap(20),
            Semantics(
                checked: checked,
                child: v.tap(
                    Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.only(top: 5, right: 3),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                  child: Text(l.pViewDemo,
                                      style: v.type(14, 20.3))),
                              const SizedBox(width: 32),
                              Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                      color: checked ? deep : Colors.white,
                                      border: Border.all(color: muted),
                                      borderRadius: BorderRadius.circular(2)),
                                  child: checked
                                      ? const Icon(Icons.check,
                                          size: 13, color: Colors.white)
                                      : null)
                            ])),
                    widget.hasEligible
                        ? () => setState(() => _demo = _demo != true)
                        : null,
                    key: const ValueKey('insight-check'))),
            _divider,
            v.gap(12),
            Material(
                color: checked ? ink : const Color(0xff949894),
                child: v.tap(
                    Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        child: Row(children: [
                          Expanded(
                              child: Text(l.pViewSimulate,
                                  style: v.type(14, 20.3,
                                      weight: 700, color: Colors.white))),
                          v.icon('arrow')
                        ])),
                    checked
                        ? () => ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l.pViewPrivacy)))
                        : null,
                    key: const ValueKey('insight-simulate'))),
            v.gap(12),
            _note(l.pViewPrivacy)
          ]))
        ]);
  }
}
