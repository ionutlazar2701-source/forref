import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/routing/app_router.dart';
import 'package:referee_phone/training/training_session.dart';
import 'package:referee_phone/training/training_store.dart';
import 'package:uuid/uuid.dart';

class TrainingEditRequest {
  const TrainingEditRequest({this.planId, this.template = false});

  final String? planId;
  final bool template;
}

class TrainingPage extends StatefulWidget {
  const TrainingPage({super.key});

  @override
  State<TrainingPage> createState() => _TrainingPageState();
}

class _TrainingPageState extends State<TrainingPage> {
  ValueNotifier<int>? _receipts;

  Future<void> _open(TrainingEditRequest request) async {
    await Navigator.of(context).pushNamed(AppRouter.trainingEditPath, arguments: request);
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final receipts = AppScope.of(context).sync.trainingReceipts;
    if (!identical(_receipts, receipts)) {
      _receipts?.removeListener(_refresh);
      _receipts = receipts..addListener(_refresh);
    }
  }

  @override
  void dispose() {
    _receipts?.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final store = AppScope.of(context).sync.trainingStore;
    final plans = store?.readPlans() ?? const <Map<String, Object?>>[];
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.trainingTitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pushNamed(AppRouter.trainingHistoryPath),
            child: Text(l10n.trainingHistory),
          ),
        ],
      ),
      body: ListView(
        children: [
          if (AppScope.of(context).sync.trainingSyncReceipt.value case final receipt?)
            ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: Text(
                receipt.reason == 'completed'
                    ? l10n.trainingSyncedCompleted(receipt.planName, formatTrainingClock(receipt.activeMs))
                    : l10n.trainingSyncedEarly(receipt.planName, formatTrainingClock(receipt.activeMs)),
              ),
            ),
          ListTile(
            title: Text(l10n.trainingNew),
            onTap: () => _open(const TrainingEditRequest()),
          ),
          ListTile(
            title: Text(l10n.trainingTemplate),
            onTap: () => _open(const TrainingEditRequest(template: true)),
          ),
          if (plans.isEmpty) ListTile(title: Text(l10n.trainingEmpty)),
          for (final plan in plans)
            ListTile(
              title: Text(plan['name'] as String? ?? ''),
              subtitle: Text(
                '${l10n.trainingPlanned(formatTrainingClock(plannedDurationMs(plan)))} · ${_watchLabel(l10n, store, plan['planId'] as String? ?? '')}',
              ),
              onTap: () => _open(TrainingEditRequest(planId: plan['planId'] as String?)),
            ),
        ],
      ),
    );
  }
}

String _watchLabel(AppLocalizations l10n, TrainingStore? store, String planId) {
  return switch (store?.watchState(planId)) {
    'stored' => l10n.trainingStored,
    'offered' => l10n.trainingWaiting,
    _ => l10n.trainingOnPhone,
  };
}

class TrainingHistoryPage extends StatefulWidget {
  const TrainingHistoryPage({super.key});

  @override
  State<TrainingHistoryPage> createState() => _TrainingHistoryPageState();
}

class _TrainingHistoryPageState extends State<TrainingHistoryPage> {
  ValueNotifier<int>? _receipts;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final receipts = AppScope.of(context).sync.trainingReceipts;
    if (!identical(_receipts, receipts)) {
      _receipts?.removeListener(_refresh);
      _receipts = receipts..addListener(_refresh);
    }
  }

  @override
  void dispose() {
    _receipts?.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final executions = AppScope.of(context).sync.trainingStore?.readExecutions() ?? const <Map<String, Object?>>[];
    final ordered = [...executions]..sort((left, right) => (right['startedAtUtc'] as int? ?? 0).compareTo(left['startedAtUtc'] as int? ?? 0));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.trainingHistory)),
      body: ordered.isEmpty
          ? Center(child: Text(l10n.trainingHistoryEmpty))
          : ListView(
              children: [for (final execution in ordered) _HistoryTile(execution: execution)],
            ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.execution});

  final Map<String, Object?> execution;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final end = execution['end'];
    final at = end is Map ? end['atUtc'] : null;
    final view = at is int ? projectTraining(execution, at) : const <String, Object?>{'ok': false, 'uncertain': true};
    final reliable = view['ok'] == true && view['uncertain'] != true;
    final measure = readTrainingMeasure(execution);
    final reason = end is Map ? end['reason'] : null;
    final status = !reliable
        ? l10n.trainingUncertain
        : reason == 'completed'
            ? l10n.trainingCompleted
            : l10n.trainingEndedEarly;
    final started = execution['startedAtUtc'];
    final stamp = started is int ? _stamp(started) : '';
    return ExpansionTile(
      title: Text(execution['planName'] as String? ?? ''),
      subtitle: Text('$status · $stamp'),
      children: [
        if (!reliable)
          ListTile(title: Text(l10n.trainingUncertain))
        else ...[
          ListTile(title: Text(l10n.trainingSyncedFromWatch)),
          ListTile(title: Text(l10n.trainingRecorded(formatTrainingClock(view['activeMs'] as int? ?? 0)))),
          ListTile(title: Text(l10n.trainingBlocks(view['completedSteps'] as int? ?? 0, view['totalSteps'] as int? ?? 0))),
          ListTile(title: Text(l10n.trainingRepetitionsDone(view['repeatDone'] as int? ?? 0, view['repeatSeen'] as int? ?? 0))),
          ListTile(title: Text(l10n.trainingSnapshot)),
          if (measure.hrMax != null)
            ListTile(title: Text(l10n.trainingHeartSummary(measure.hrMax!, measure.hrAvg!)))
          else
            ListTile(title: Text(l10n.trainingHeartUnavailable)),
          if (measure.hasTrack)
            ListTile(title: Text(measure.trackPartial ? l10n.trainingTrackPartial(measure.trackPoints) : l10n.trainingTrackStored(measure.trackPoints)))
          else
            ListTile(title: Text(l10n.trainingRouteUnavailable)),
          if (measure.distanceKm != null)
            ListTile(title: Text(l10n.trainingDistanceSummary(measure.distanceKm!)))
          else
            ListTile(title: Text(l10n.trainingDistanceUnavailable)),
          if (measure.speedKmh != null)
            ListTile(title: Text(l10n.trainingSpeedSummary(measure.speedKmh!)))
          else
            ListTile(title: Text(l10n.trainingSpeedUnavailable)),
        ],
      ],
    );
  }
}

String _stamp(int utcMs) {
  final time = DateTime.fromMillisecondsSinceEpoch(utcMs, isUtc: true).toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${time.year}-${two(time.month)}-${two(time.day)} ${two(time.hour)}:${two(time.minute)}';
}

class TrainingEditorPage extends StatefulWidget {
  const TrainingEditorPage({super.key, required this.request});

  final TrainingEditRequest request;

  @override
  State<TrainingEditorPage> createState() => _TrainingEditorPageState();
}

class _TrainingEditorPageState extends State<TrainingEditorPage> {
  final _name = TextEditingController();
  final _blocks = <_Draft>[];
  late String _planId;
  String _notice = '';
  var _loaded = false;
  ValueNotifier<int>? _receipts;

  @override
  void initState() {
    super.initState();
    _planId = widget.request.planId ?? const Uuid().v4();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final receipts = AppScope.of(context).sync.trainingReceipts;
    if (!identical(_receipts, receipts)) {
      _receipts?.removeListener(_refresh);
      _receipts = receipts..addListener(_refresh);
    }
    if (_loaded) return;
    _loaded = true;
    final l10n = AppLocalizations.of(context);
    if (widget.request.template) {
      _applyTemplate(l10n);
    } else if (widget.request.planId != null) {
      final plan = AppScope.of(context).sync.trainingStore?.plan(widget.request.planId!);
      if (plan != null) _load(plan);
    }
    if (_blocks.isEmpty) {
      _blocks.add(_Draft(role: 'warmup')..name.text = l10n.trainingWarmup);
    }
  }

  @override
  void dispose() {
    _receipts?.removeListener(_refresh);
    _name.dispose();
    for (final block in _blocks) {
      block.dispose();
    }
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _applyTemplate(AppLocalizations l10n) {
    for (final block in _blocks) {
      block.dispose();
    }
    _blocks
      ..clear()
      ..add(_timed('warmup', l10n.trainingWarmup, 10, 0))
      ..add(
        _Draft(role: 'repeat')
          ..name.text = l10n.trainingRepeat
          ..repetitions.text = '6'
          ..children.add(_timed('work', l10n.trainingWork, 1, 0))
          ..children.add(_timed('recovery', l10n.trainingRecovery, 1, 30)),
      )
      ..add(_timed('cooldown', l10n.trainingCooldown, 5, 0));
    _name.text = l10n.trainingTemplate;
  }

  void _load(Map<String, Object?> plan) {
    _name.text = plan['name'] as String? ?? '';
    _planId = plan['planId'] as String? ?? _planId;
    for (final block in _blocks) {
      block.dispose();
    }
    _blocks
      ..clear()
      ..addAll([
        for (final block in (plan['blocks'] as List? ?? const []))
          if (block is Map) _fromBlock(block.cast<String, Object?>()),
      ]);
  }

  Map<String, Object?>? _planMap() {
    final blocks = [for (final block in _blocks) block.toJson(child: false)];
    if (blocks.any((block) => block == null)) return null;
    return {
      'schema': trainingPlanSchema,
      'planId': _planId,
      'revision': 1,
      'name': _name.text.trim(),
      'blocks': [for (final block in blocks) block!],
    };
  }

  Future<bool> _save() async {
    final store = AppScope.of(context).sync.trainingStore;
    final plan = _planMap();
    final saved = store == null || plan == null ? null : store.savePlan(plan);
    setState(() => _notice = saved == null ? AppLocalizations.of(context).trainingNotSaved : '');
    if (saved != null) _planId = saved['planId'] as String? ?? _planId;
    return saved != null;
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final sync = AppScope.of(context).sync;
    if (!await _save()) return;
    if (!mounted) return;
    final status = await sync.offerTrainingPlan(_planId);
    if (!mounted) return;
    setState(() {
      _notice = switch (status) {
        'offered' => l10n.trainingWaiting,
        'disabled' || 'offline' => l10n.trainingNotPaired,
        _ => l10n.trainingNotSaved,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final plan = _planMap();
    final parsed = plan == null ? null : parseTrainingPlan(plan);
    final clock = parsed == null ? '--:--' : formatTrainingClock(plannedDurationMs(parsed));
    final store = AppScope.of(context).sync.trainingStore;
    final state = _watchLabel(l10n, store, _planId);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.trainingTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: InputDecoration(labelText: l10n.trainingPlanName),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          Text(l10n.trainingPlanned(clock)),
          Text(state),
          if (_notice.isNotEmpty) Text(_notice),
          for (var i = 0; i < _blocks.length; i++) _editor(l10n, _blocks[i], () {
            setState(() => _blocks.removeAt(i).dispose());
          }),
          TextButton(
            onPressed: () => setState(() => _blocks.add(_Draft(role: 'work')..name.text = l10n.trainingWork)),
            child: Text(l10n.trainingAddBlock),
          ),
          FilledButton(onPressed: _save, child: Text(l10n.trainingSave)),
          const SizedBox(height: 8),
          FilledButton(onPressed: _send, child: Text(l10n.trainingSend)),
        ],
      ),
    );
  }

  Widget _editor(AppLocalizations l10n, _Draft draft, VoidCallback remove) {
    final roles = draft.child
        ? const ['warmup', 'work', 'recovery', 'cooldown']
        : const ['warmup', 'work', 'recovery', 'cooldown', 'repeat'];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            DropdownButton<String>(
              value: roles.contains(draft.role) ? draft.role : roles.first,
              items: [for (final role in roles) DropdownMenuItem(value: role, child: Text(_roleLabel(l10n, role)))],
              onChanged: (role) => setState(() => draft.role = role ?? draft.role),
            ),
            TextField(controller: draft.name, decoration: InputDecoration(labelText: l10n.trainingActivityName)),
            if (draft.role == 'repeat') ...[
              TextField(
                controller: draft.repetitions,
                decoration: InputDecoration(labelText: l10n.trainingRepetitions),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
              for (var i = 0; i < draft.children.length; i++)
                _editor(l10n, draft.children[i], () => setState(() => draft.children.removeAt(i).dispose())),
              TextButton(
                onPressed: () => setState(() => draft.children.add(_timed('work', l10n.trainingWork, 1, 0)..child = true)),
                child: Text(l10n.trainingAddActivity),
              ),
            ] else ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.trainingManual),
                value: draft.manual,
                onChanged: (value) => setState(() => draft.manual = value),
              ),
              if (!draft.manual) ...[
                TextField(
                  controller: draft.minutes,
                  decoration: InputDecoration(labelText: l10n.trainingMinutes),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                ),
                TextField(
                  controller: draft.seconds,
                  decoration: InputDecoration(labelText: l10n.trainingSeconds),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ],
            TextField(controller: draft.instruction, decoration: InputDecoration(labelText: l10n.trainingInstruction)),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: remove, child: Text(l10n.trainingRemove))),
          ],
        ),
      ),
    );
  }
}

String _roleLabel(AppLocalizations l10n, String role) {
  return switch (role) {
    'warmup' => l10n.trainingWarmup,
    'work' => l10n.trainingWork,
    'recovery' => l10n.trainingRecovery,
    'cooldown' => l10n.trainingCooldown,
    'repeat' => l10n.trainingRepeat,
    _ => role,
  };
}

class _Draft {
  _Draft({required this.role, String? id}) : id = id ?? const Uuid().v4();

  final String id;
  String role;
  bool child = false;
  bool manual = false;
  final name = TextEditingController();
  final minutes = TextEditingController(text: '1');
  final seconds = TextEditingController(text: '0');
  final repetitions = TextEditingController(text: '6');
  final instruction = TextEditingController();
  final children = <_Draft>[];

  Map<String, Object?>? toJson({required bool child}) {
    final label = name.text.trim();
    if (label.isEmpty) return null;
    final json = <String, Object?>{'id': id, 'role': role, 'name': label};
    final note = instruction.text.trim();
    if (note.isNotEmpty) json['instruction'] = note;
    if (role == 'repeat') {
      if (child) return null;
      final reps = int.tryParse(repetitions.text.trim()) ?? 0;
      final nested = [for (final item in children) item.toJson(child: true)];
      if (reps < 2 || reps > 30 || nested.isEmpty || nested.any((item) => item == null)) return null;
      json['repetitions'] = reps;
      json['blocks'] = [for (final item in nested) item!];
      return json;
    }
    if (!manual) {
      final duration = (int.tryParse(minutes.text.trim()) ?? 0) * 60000 + (int.tryParse(seconds.text.trim()) ?? 0) * 1000;
      if (duration < 1000 || duration > 3 * 60 * 60 * 1000) return null;
      json['durationMs'] = duration;
    }
    return json;
  }

  void dispose() {
    name.dispose();
    minutes.dispose();
    seconds.dispose();
    repetitions.dispose();
    instruction.dispose();
    for (final item in children) {
      item.dispose();
    }
  }
}

_Draft _timed(String role, String name, int minutes, int seconds) {
  return _Draft(role: role)
    ..name.text = name
    ..minutes.text = '$minutes'
    ..seconds.text = '$seconds';
}

_Draft _fromBlock(Map<String, Object?> block) {
  final draft = _Draft(role: block['role'] as String? ?? 'work', id: block['id'] as String?);
  draft.name.text = block['name'] as String? ?? '';
  draft.instruction.text = block['instruction'] as String? ?? '';
  final duration = block['durationMs'];
  if (block['role'] != 'repeat' && duration is! int) draft.manual = true;
  if (duration is int) {
    draft.minutes.text = '${duration ~/ 60000}';
    draft.seconds.text = '${(duration % 60000) ~/ 1000}';
  }
  if (block['repetitions'] is int) draft.repetitions.text = '${block['repetitions']}';
  final children = block['blocks'];
  if (children is List) {
    for (final child in children) {
      if (child is Map) draft.children.add(_fromBlock(child.cast<String, Object?>())..child = true);
    }
  }
  return draft;
}
