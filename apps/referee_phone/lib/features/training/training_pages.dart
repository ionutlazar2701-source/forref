import '../../physical/pages.dart';
import '../../physical/session.dart';
import '../account/account_page.dart' show TransferMonitor;
import '../../precision.dart';
import '../../account/mobile_format.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/l10n/match_labels.dart';
import 'package:referee_phone/routing/app_router.dart';
import 'package:referee_phone/training/training_review.dart';
import 'package:referee_phone/training/training_session.dart';
import 'package:referee_phone/training/training_store.dart';
import 'package:uuid/uuid.dart';

import '../../routing/primary_shell.dart';
import '../../training/training_library.dart';

part 'training_builder.dart';
part 'training_results.dart';
part 'training_warmup.dart';

class TrainingEditRequest {
  const TrainingEditRequest({
    this.planId,
    this.template = false,
    this.fromDraft = false,
    this.seed,
    this.category,
    this.forWarmup = false,
    this.returnToPlan = false,
  });

  final String? planId;
  final bool template;
  final bool fromDraft;
  final TrainingJson? seed;
  final TrainingCategory? category;
  final bool forWarmup;
  final bool returnToPlan;
}

AppLocalizations _l(BuildContext context) => AppLocalizations.of(context);

Future<T?> _open<T>(BuildContext context, Widget page) => Navigator.of(context)
    .push<T>(MaterialPageRoute<T>(builder: (context) => page));

TrainingStore _store(BuildContext context) =>
    AppScope.of(context).trainingStore ??
    (throw StateError('Training storage is unavailable'));

T? _read<T>(T Function() read) {
  try {
    return read();
  } on Exception {
    return null;
  } on StateError {
    return null;
  }
}

String trainingCategoryLabel(AppLocalizations l, TrainingCategory? value) =>
    switch (value) {
      TrainingCategory.intervals => l.trainIntervals,
      TrainingCategory.speed => l.trainSpeed,
      TrainingCategory.endurance => l.trainEndurance,
      TrainingCategory.agility => l.trainAgility,
      TrainingCategory.recovery => l.trainRecovery,
      TrainingCategory.fitnessTest => l.trainFitnessTest,
      null => l.trainUnknownCategory,
    };

String _role(AppLocalizations l, Object? role) => switch (role) {
      'warmup' => l.trainingWarmup,
      'work' => l.trainingWork,
      'recovery' => l.trainingRecovery,
      'cooldown' => l.trainingCooldown,
      _ => l.trainingRepeat,
    };

String _duration(AppLocalizations l, int? duration) =>
    duration == null ? l.trainUnknownDuration : formatTrainingClock(duration);

int? _planDuration(TrainingJson plan) =>
    knownTrainingDuration(plan['blocks'] as List);
String _date(BuildContext context, DateTime date) =>
    MaterialLocalizations.of(context).formatMediumDate(date);
String _stamp(BuildContext context, DateTime date) =>
    '${_date(context, date)} · ${formatMobileTime(context, TimeOfDay.fromDateTime(date))}';

String _prep(BuildContext context, SavedTraining plan) {
  final l = _l(context);
  final target = AppScope.of(context).sync.trainingListTarget;
  final state =
      target == null ? 'local' : _library(context).stateOf(plan, target);
  return switch (state) {
    'stored' => l.trainingStored,
    'offered' => l.trainReceiptPending,
    'outdated' => l.trainOutdated,
    _ => l.trainingOnPhone,
  };
}

String trainingPlanPreview(TrainingJson plan) =>
    (plan['blocks'] as List).map((raw) {
      final block = raw as Map;
      return block['role'] == 'repeat'
          ? '${block['repetitions']} × ${block['name']}'
          : block['name'] as String;
    }).join(' · ');

void _notice(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

Widget _heading(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    );

Widget _info(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(text),
    );

Widget _value(String label, String? value) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: value == null ? null : Text(value));

Widget _entry(IconData icon, String title, VoidCallback action,
        {String? subtitle}) =>
    ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: action);

Widget _body(List<Widget> children) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: children);

TrainingLibrary _library(BuildContext context) =>
    TrainingLibrary.forStore(_store(context));

Widget _refreshing(BuildContext context, Widget Function() build,
    {bool history = true}) {
  final sync = AppScope.of(context).sync;
  return ListenableBuilder(
    listenable: Listenable.merge([sync, sync.trainingReceipts]),
    builder: (context, child) {
      if (!PrimaryTabActivity.isActive(context)) return const SizedBox.shrink();
      final pending =
          history ? _read(() => _library(context).prepareHistory()) : null;
      // Keep the same widget ancestry on the first keystroke after a
      // background read. Replacing FutureBuilder would reset focus and scroll.
      return FutureBuilder<void>(
        future: pending,
        builder: (_, snapshot) =>
            pending == null || snapshot.connectionState == ConnectionState.done
                ? build()
                : const Center(child: CircularProgressIndicator()),
      );
    },
  );
}

class TrainingPage extends StatefulWidget {
  const TrainingPage({super.key});

  @override
  State<TrainingPage> createState() => _TrainingPageState();
}

class _TrainingPageState extends State<TrainingPage> {
  Future<void> _navigate(Widget page) async {
    await _open<void>(context, page);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    PrimaryTabActivity.isActive(context);
    final l = _l(context);
    return Scaffold(
      appBar: brandBar(context),
      body: _refreshing(context, () {
        final plans = _read(() =>
            _library(context).catalog.where((plan) => !plan.archived).toList());
        final records = _read(() => _library(context).recordings);
        final drafts = _read(() => _library(context).drafts);
        final now = DateTime.now();
        final today = trainingDay(now);
        final scheduled = plans
            ?.where((plan) => (plan.scheduledDay?.compareTo(today) ?? -1) >= 0)
            .toList()
          ?..sort((a, b) => a.scheduledDay!.compareTo(b.scheduledDay!));
        final next = scheduled?.firstOrNull;
        final week = DateTime(now.year, now.month, now.day - (now.weekday - 1));
        final end = DateTime(week.year, week.month, week.day + 7);
        final thisWeek = records
            ?.where((r) => !r.date.isBefore(week) && r.date.isBefore(end))
            .toList();
        final links =
            records == null ? null : _read(() => _library(context).links);
        final linked = links?.values.toSet();
        final independent = linked == null
            ? null
            : thisWeek?.where((r) => !linked.contains(r.id)).toList();
        final warmups = linked == null
            ? null
            : thisWeek?.where((r) => linked.contains(r.id)).length;
        final latest = records?.firstOrNull;
        return _body([
          Text(l.trainingTitle.toUpperCase(), style: display),
          const SizedBox(height: 16),
          if (next != null)
            PrecisionPanel(label: l.trainNext, children: [
              Text(_date(context, DateTime.parse(next.scheduledDay!)),
                  style: const TextStyle(color: pale)),
              const SizedBox(height: 12),
              Text(next.name, style: display.copyWith(fontSize: 27)),
              Text(_duration(l, _planDuration(next.plan)), style: metric),
              DurationStrip(next.plan['blocks'] as List),
              Text(_prep(context, next)),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: () => _navigate(TrainingPlanPage(next.id)),
                  child: Text(l.trainPlanDetails))
            ])
          else
            _info(plans == null ? l.trainLocalError : l.trainNoNext),
          const SizedBox(height: 12),
          FilledButton.icon(
              onPressed: () => _navigate(
                  const TrainingEditorPage(request: TrainingEditRequest())),
              icon: const Icon(Icons.add),
              label: Text(l.trainingNew)),
          if (drafts == null)
            _info(l.trainLocalError)
          else
            for (final draft in drafts.reversed)
              _entry(
                  Icons.edit_note,
                  l.trainResume,
                  () => _navigate(TrainingEditorPage(
                      request: TrainingEditRequest(
                          planId: draft['draftKey'] as String,
                          fromDraft: true))),
                  subtitle: (draft['name'] as String?)?.trim()),
          _entry(Icons.folder_copy_outlined, l.trainPlans,
              () => _navigate(const TrainingPlansPage())),
          _entry(Icons.library_books_outlined, l.trainTemplates,
              () => _navigate(const TrainingTemplatesPage())),
          _entry(Icons.history, l.trainingHistory,
              () => _navigate(const TrainingHistoryPage())),
          _heading(context, l.trainWeek),
          if (independent == null)
            _info(l.trainLocalError)
          else ...[
            _info(l.integrityIndependentTraining),
            _info(l.trainWeekSummary(
                independent.length,
                formatTrainingClock(independent.fold<int>(
                    0, (total, r) => total + r.recorded)))),
            if (warmups != null && warmups > 0)
              _value(l.perfWarmCount, '$warmups'),
          ],
          for (var i = 0; i < 7; i++)
            _weekDay(context, DateTime(week.year, week.month, week.day + i),
                plans, independent, thisWeek, linked),
          _heading(context, l.trainLatest),
          if (latest != null)
            _RecordingTile(
                record: latest,
                onTap: () => _navigate(TrainingSessionPage(latest.id)))
          else
            _info(records == null ? l.trainLocalError : l.trainNoRecord),
        ]);
      }),
    );
  }
}

Widget _weekDay(
    BuildContext context,
    DateTime date,
    List<SavedTraining>? plans,
    List<TrainingRecording>? independent,
    List<TrainingRecording>? all,
    Set<String>? linked) {
  final day = trainingDay(date);
  final planned = plans?.where((item) => item.scheduledDay == day).length;
  final recorded = independent?.where((r) => trainingDay(r.date) == day).length;
  final warmups = linked == null
      ? null
      : all
          ?.where((r) => trainingDay(r.date) == day && linked.contains(r.id))
          .length;
  final l = _l(context);
  return ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    title: Text(_date(context, date)),
    subtitle: Wrap(spacing: 12, runSpacing: 4, children: [
      Text('${l.trainPlanned} ${planned ?? '—'}'),
      Text('${l.trainRecorded} ${recorded ?? '—'}'),
      if (warmups != null && warmups > 0) Text('${l.perfWarmCount} $warmups'),
    ]),
  );
}

class TrainingPlansPage extends StatefulWidget {
  const TrainingPlansPage({super.key});

  @override
  State<TrainingPlansPage> createState() => _TrainingPlansPageState();
}

class _TrainingPlansPageState extends State<TrainingPlansPage> {
  String _query = '';
  TrainingCategory? _categoryFilter;
  int _sort = 0;
  bool _archived = false;

  Future<void> _navigate(Widget page) async {
    await _open<void>(context, page);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    return Scaffold(
        appBar: AppBar(title: Text(l.trainPlans)),
        body: _refreshing(context, () {
          final catalog = _read(() => _library(context).catalog);
          final byPlan = _read(() => _library(context).byPlan);
          final durations = _read(() => _library(context).durations);
          final plans = catalog
              ?.where((plan) =>
                  (_archived || !plan.archived) &&
                  (_categoryFilter == null ||
                      plan.category == _categoryFilter) &&
                  plan.name.toLowerCase().contains(_query))
              .toList();
          plans?.sort((a, b) {
            final name = a.name.toLowerCase().compareTo(b.name.toLowerCase());
            return switch (_sort) {
              1 => name,
              2 => (durations?[a.id] ?? double.infinity)
                  .compareTo(durations?[b.id] ?? double.infinity),
              _ => (byPlan?[b.id]?.first.start ?? -1)
                  .compareTo(byPlan?[a.id]?.first.start ?? -1),
            };
          });
          return _body([
            FilledButton.icon(
                onPressed: () => _navigate(
                    const TrainingEditorPage(request: TrainingEditRequest())),
                icon: const Icon(Icons.add),
                label: Text(l.trainingNew)),
            _search(l,
                (text) => setState(() => _query = text.trim().toLowerCase())),
            _categoryPicker(l, _categoryFilter,
                (category) => setState(() => _categoryFilter = category),
                filter: true),
            DropdownButtonFormField<int>(
              initialValue: _sort,
              decoration: InputDecoration(labelText: l.trainSort),
              items: [
                DropdownMenuItem(value: 0, child: Text(l.trainRecent)),
                DropdownMenuItem(value: 1, child: Text(l.trainAZ)),
                DropdownMenuItem(value: 2, child: Text(l.trainDuration)),
              ],
              onChanged: (sort) => setState(() => _sort = sort ?? 0),
            ),
            SwitchListTile(
                title: Text(l.trainShowArchived),
                value: _archived,
                onChanged: (v) => setState(() => _archived = v)),
            if (plans == null)
              _info(l.trainLocalError)
            else if (plans.isEmpty)
              _info(catalog!.any((p) => _archived || !p.archived)
                  ? l.trainNoResults
                  : l.trainingEmpty)
            else
              for (final plan in plans)
                Card(
                    child: _entry(Icons.fitness_center, plan.name,
                        () => _navigate(TrainingPlanPage(plan.id)),
                        subtitle:
                            '${trainingCategoryLabel(l, plan.category)} · ${_duration(l, durations?[plan.id])}\n'
                            '${trainingPlanPreview(plan.plan)}\n'
                            '${l.trainExecutions} ${byPlan == null ? l.dataUnavailable : byPlan[plan.id]?.length ?? 0}'
                            '${byPlan?[plan.id]?.firstOrNull != null ? ' · ${_date(context, byPlan![plan.id]!.first.date)}' : ''}\n'
                            '${plan.archived ? l.trainArchived : _prep(context, plan)}')),
          ]);
        }));
  }
}

Widget _search(AppLocalizations l, ValueChanged<String> changed) => TextField(
      decoration: InputDecoration(
          labelText: l.trainSearch, prefixIcon: const Icon(Icons.search)),
      onChanged: changed,
    );

Widget _categoryPicker(AppLocalizations l, TrainingCategory? value,
        ValueChanged<TrainingCategory?> changed,
        {bool filter = false,
        FormFieldValidator<TrainingCategory>? validator}) =>
    DropdownButtonFormField<TrainingCategory>(
      initialValue: value,
      decoration: InputDecoration(labelText: l.trainCategory),
      items: [
        if (filter) DropdownMenuItem(child: Text(l.trainAllCategories)),
        for (final category in TrainingCategory.values)
          DropdownMenuItem(
              value: category, child: Text(trainingCategoryLabel(l, category))),
      ],
      validator: validator,
      onChanged: changed,
    );

class TrainingPlanPage extends StatefulWidget {
  const TrainingPlanPage(this.id, {super.key});
  final String id;

  @override
  State<TrainingPlanPage> createState() => _TrainingPlanPageState();
}

class _TrainingPlanPageState extends State<TrainingPlanPage> {
  Future<void> _navigate(Widget page) async {
    await _open<void>(context, page);
    if (mounted) setState(() {});
  }

  void _archive() async {
    final l = _l(context);
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(l.trainArchive),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(l.trainContinue)),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l.trainArchive)),
              ],
            ));
    if (!mounted || confirmed != true) return;
    if (_read(() => _store(context).archive(widget.id)) != true) {
      _notice(context, l.trainingNotSaved);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    return Scaffold(
        appBar: AppBar(title: Text(l.trainPlanDetails)),
        body: _refreshing(context, () {
          final plan = _read(() => _library(context).plans[widget.id]);
          final executions = _read(() =>
              _library(context).byPlan[widget.id] ??
              const <TrainingRecording>[]);
          if (plan == null) return _body([_info(l.trainLocalError)]);
          final state = _prep(context, plan);
          return _body([
            PrecisionPanel(label: l.trainPlanDetails, children: [
              Text(plan.name, style: display.copyWith(fontSize: 26)),
              Text(_duration(l, _planDuration(plan.plan)), style: metric),
              DurationStrip(plan.plan['blocks'] as List)
            ]),
            _info(
                '${trainingCategoryLabel(l, plan.category)} · ${_duration(l, _planDuration(plan.plan))}'),
            _value(
                l.trainSchedule,
                plan.scheduledDay == null
                    ? l.trainUnscheduled
                    : _date(context, DateTime.parse(plan.scheduledDay!))),
            _value(l.trainVersion, '${plan.plan['revision']}'),
            _value(l.trainTarget, plan.archived ? l.trainArchived : state),
            _value(
                l.trainExecutions,
                executions == null
                    ? l.dataUnavailable
                    : '${executions.length}'),
            if (executions?.firstOrNull case final last?)
              _value(l.trainLastExecution, _stamp(context, last.date)),
            Wrap(spacing: 8, runSpacing: 4, children: [
              if (!plan.archived) ...[
                FilledButton(
                    onPressed: () =>
                        _navigate(TrainingPreparationPage(plan.id)),
                    child: Text(state == l.trainOutdated
                        ? l.trainPrepareUpdated
                        : l.trainPrepare)),
                OutlinedButton(
                    onPressed: () => _navigate(TrainingEditorPage(
                        request: TrainingEditRequest(
                            planId: plan.id, returnToPlan: true))),
                    child: Text(l.trainEdit)),
              ],
              OutlinedButton(
                  onPressed: () => _navigate(TrainingEditorPage(
                      request: TrainingEditRequest(
                          seed: plan.plan, category: plan.category))),
                  child: Text(l.trainDuplicate)),
              OutlinedButton(
                  onPressed: () =>
                      _navigate(TrainingHistoryPage(planId: plan.id)),
                  child: Text(l.trainViewExecutions)),
              if (!plan.archived)
                TextButton(onPressed: _archive, child: Text(l.trainArchive)),
            ]),
            _heading(context, l.trainPreview),
            ..._timeline(
                context, (plan.plan['blocks'] as List).cast<TrainingJson>()),
          ]);
        }));
  }
}

List<Widget> _timeline(BuildContext context, List<TrainingJson> blocks) {
  final l = _l(context);
  return [
    DurationStrip(blocks),
    for (final block in blocks)
      if (block['role'] == 'repeat')
        ExpansionTile(
          title: Text('${block['repetitions']} × ${block['name']}'),
          subtitle: Text(
              '${l.trainOneRepetition} ${_duration(l, knownTrainingDuration(block['blocks'] as List))}\n'
              '${l.trainGroupTotal} ${_duration(l, knownTrainingDuration([
                        block
                      ]))}'),
          childrenPadding: const EdgeInsets.only(left: 14),
          children: _timeline(
              context, (block['blocks'] as List).cast<TrainingJson>()),
        )
      else
        ListTile(
          leading: const Icon(Icons.circle_outlined, size: 16),
          title: Text('${_role(l, block['role'])} · ${block['name']}'),
          subtitle: Text(
              '${block['durationMs'] == null ? l.trainingManual : formatTrainingClock(block['durationMs'] as int)}'
              '${(block['instruction'] as String?)?.isNotEmpty == true ? '\n${block['instruction']}' : ''}'),
        ),
  ];
}

class TrainingPreparationPage extends StatefulWidget {
  const TrainingPreparationPage(this.planId, {super.key, this.expectedHash});
  final String planId;
  final String? expectedHash;

  @override
  State<TrainingPreparationPage> createState() =>
      _TrainingPreparationPageState();
}

class _TrainingPreparationPageState extends State<TrainingPreparationPage> {
  bool _reviewed = false;
  bool _sending = false;
  String? _result;

  Future<void> _send(String hash) async {
    setState(() {
      _sending = true;
      _result = null;
    });
    final result = await AppScope.of(context)
        .sync
        .offerTrainingPlan(widget.planId, expectedHash: hash);
    if (mounted) {
      setState(() {
        _sending = false;
        _result = result;
      });
      if (result == 'offered') {
        await _open<void>(
            context, TransferMonitor(planId: widget.planId, planHash: hash));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    return Scaffold(
        appBar: AppBar(title: Text(l.trainPrepare), actions: [
          IconButton(
              tooltip: l.accountSync,
              icon: const Icon(Icons.watch_outlined),
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRouter.devicesSyncPath)),
        ]),
        body: _refreshing(context, () {
          final saved = _read(() => _library(context).plans[widget.planId]);
          if (saved == null) return _body([_info(l.trainLocalError)]);
          final sync = AppScope.of(context).sync;
          final target = sync.trainingWatchTarget;
          final hash = trainingHash(saved.plan);
          final issue = watchCompatibility(saved.plan);
          final changed =
              widget.expectedHash != null && widget.expectedHash != hash;
          return _body([
            PrecisionPanel(label: l.fmTransfer, children: [
              Text(saved.name, style: display.copyWith(fontSize: 26)),
              DurationStrip(saved.plan['blocks'] as List)
            ]),
            _info(_duration(l, _planDuration(saved.plan))),
            _value(l.trainVersion, '${saved.plan['revision']}'),
            _value(l.trainTarget, target?.installation ?? l.trainPairMissing),
            _info(!sync.trainingExchangeAvailable
                ? l.trainExchangeDisabled
                : sync.endpoint.isEmpty
                    ? l.trainListenerOffline
                    : l.trainListenerReady),
            _info(_prep(context, saved)),
            if (saved.archived) _info(l.trainArchived),
            if (changed) _info(l.trainWarmupRevision),
            OutlinedButton(
                onPressed: () => setState(() => _reviewed = true),
                child: Text(l.trainReviewCompatibility)),
            if (_reviewed)
              _info(switch (issue) {
                'steps' => l.trainTooManySteps,
                'storage' => l.trainWatchCapacity,
                null => l.trainCompatible,
                _ => l.trainInvalidPlan
              }),
            FilledButton(
                onPressed: !_reviewed ||
                        _sending ||
                        issue != null ||
                        changed ||
                        saved.archived ||
                        !sync.trainingExchangeAvailable ||
                        target == null
                    ? null
                    : () => _send(hash),
                child: Text(_result == 'offline' || _result == 'storage'
                    ? l.retryAction
                    : l.trainingSend)),
            if (_result case final result?
                when result != 'offered' && result != 'stored')
              _info(switch (result) {
                'offline' => l.trainListenerOffline,
                'disabled' => l.trainExchangeDisabled,
                'unpaired' => l.trainPairMissing,
                'changed' => l.trainOfferChanged,
                'incompatible' => l.trainInvalidPlan,
                _ => l.trainingNotSaved,
              }),
          ]);
        }, history: false));
  }
}

typedef _Template = ({
  String name,
  String description,
  TrainingCategory category,
  List<TrainingJson> blocks
});

TrainingJson _timed(String role, String name, int seconds) => {
      'id': const Uuid().v4(),
      'role': role,
      'name': name,
      'durationMs': seconds * 1000
    };

TrainingJson _group(String name, int repeats, List<TrainingJson> blocks) => {
      'id': const Uuid().v4(),
      'role': 'repeat',
      'name': name,
      'repetitions': repeats,
      'blocks': blocks
    };

List<_Template> _templates(AppLocalizations l) => [
      (
        name: l.trainTemplateIntervals,
        description: l.trainTemplateIntervalsDesc,
        category: TrainingCategory.intervals,
        blocks: [
          _timed('warmup', l.trainEasyRun, 360),
          _group(l.trainIntervals, 6, [
            _timed('work', l.trainRun, 180),
            _timed('recovery', l.trainWalk, 60)
          ]),
          _timed('cooldown', l.trainWalk, 360)
        ]
      ),
      (
        name: l.trainTemplateSprints,
        description: l.trainTemplateSprintsDesc,
        category: TrainingCategory.speed,
        blocks: [
          _timed('warmup', l.trainMobility, 360),
          _group(l.trainTemplateSprints, 6, [
            _timed('work', l.trainSprint, 20),
            _timed('recovery', l.trainWalk, 90)
          ])
        ]
      ),
      (
        name: l.trainTemplateEndurance,
        description: l.trainTemplateEnduranceDesc,
        category: TrainingCategory.endurance,
        blocks: [
          _timed('warmup', l.trainEasyRun, 300),
          _timed('work', l.trainRun, 1200),
          _timed('cooldown', l.trainWalk, 300)
        ]
      ),
      (
        name: l.trainTemplateAgility,
        description: l.trainTemplateAgilityDesc,
        category: TrainingCategory.agility,
        blocks: [
          _timed('warmup', l.trainLateral, 300),
          _group(l.trainTemplateAgility, 5, [
            _timed('work', l.trainChangeDirection, 30),
            _timed('recovery', l.trainStanding, 60)
          ])
        ]
      ),
      (
        name: l.trainTemplateRecovery,
        description: l.trainTemplateRecoveryDesc,
        category: TrainingCategory.recovery,
        blocks: [
          _timed('warmup', l.trainWalk, 300),
          _timed('work', l.trainMobility, 360),
          _timed('cooldown', l.trainStretch, 300)
        ]
      ),
      (
        name: l.trainTemplateFitness,
        description: l.trainTemplateFitnessDesc,
        category: TrainingCategory.fitnessTest,
        blocks: [
          _timed('warmup', l.trainEasyRun, 480),
          _group(l.trainIntervals, 8, [
            _timed('work', l.trainRun, 60),
            _timed('recovery', l.trainWalk, 45)
          ]),
          _timed('cooldown', l.trainWalk, 300)
        ]
      ),
    ];

class TrainingTemplatesPage extends StatefulWidget {
  const TrainingTemplatesPage({super.key});

  @override
  State<TrainingTemplatesPage> createState() => _TrainingTemplatesPageState();
}

class _TrainingTemplatesPageState extends State<TrainingTemplatesPage> {
  String _query = '';
  TrainingCategory? _filter;

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final templates = _templates(l)
        .where((t) =>
            (_filter == null || t.category == _filter) &&
            '${t.name} ${t.description}'.toLowerCase().contains(_query))
        .toList();
    return Scaffold(
        appBar: AppBar(title: Text(l.trainTemplates)),
        body: _body([
          _search(l,
              (value) => setState(() => _query = value.trim().toLowerCase())),
          _categoryPicker(
              l, _filter, (category) => setState(() => _filter = category),
              filter: true),
          if (templates.isEmpty) _info(l.trainNoResults),
          for (final template in templates)
            Card(
                child: ExpansionTile(
              title: Text(template.name),
              subtitle: Text(
                  '${trainingCategoryLabel(l, template.category)} · ${_duration(l, knownTrainingDuration(template.blocks))}\n${template.description}'),
              children: [
                ..._timeline(context, template.blocks),
                TextButton(
                    onPressed: () => _open<void>(
                        context,
                        TrainingEditorPage(
                            request: TrainingEditRequest(seed: {
                          'name': template.name,
                          'blocks': template.blocks
                        }, category: template.category))),
                    child: Text(l.trainUseTemplate)),
              ],
            )),
        ]));
  }
}
