part of 'training_pages.dart';

class TrainingEditorPage extends StatefulWidget {
  const TrainingEditorPage({super.key, required this.request});
  final TrainingEditRequest request;

  @override
  State<TrainingEditorPage> createState() => _TrainingEditorPageState();
}

class _TrainingEditorPageState extends State<TrainingEditorPage> {
  bool _saving = false;
  bool _missing = false;
  final _name = TextEditingController();
  final _blocks = <TrainingJson>[];
  late String _id;
  late TrainingStore _storage;
  TrainingCategory? _category;
  DateTime? _day;
  bool _loaded = false;
  bool _unavailable = false;
  String? _editVersion;
  bool _unboundLegacyDraft = false;
  bool _ownsDraft = false;
  String? _draftVersion;
  bool _dirty = false;
  bool _exit = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final req = widget.request;
    _id = req.planId ?? const Uuid().v4();
    try {
      _storage = _store(context);
      final retainedDraft = _storage
          .readDrafts()
          .where((item) => item['draftKey'] == _id)
          .firstOrNull;
      final saved = req.planId == null ? null : _storage.savedPlan(_id);
      final draft = req.fromDraft ||
              retainedDraft != null &&
                  retainedDraft.containsKey('baseVersion') &&
                  retainedDraft['baseVersion'] == saved?.editVersion
          ? retainedDraft
          : null;
      _ownsDraft = draft != null || retainedDraft == null;
      _draftVersion = draft == null ? null : trainingHash(draft);
      _unboundLegacyDraft =
          draft != null && !draft.containsKey('baseVersion') && saved != null;
      _editVersion =
          draft == null ? saved?.editVersion : draft['baseVersion'] as String?;
      if (req.fromDraft && draft == null ||
          req.planId != null && draft == null && saved == null) {
        _unavailable = true;
        return;
      }
      final template = req.template ? _templates(_l(context)).first : null;
      final source = draft ??
          saved?.plan ??
          req.seed ??
          (template == null
              ? null
              : {'name': template.name, 'blocks': template.blocks});
      _name.text = source?['name'] as String? ?? '';
      final categoryCode = draft?['category'];
      _category = draft != null
          ? TrainingCategory.values
              .where((category) => category.name == categoryCode)
              .firstOrNull
          : saved?.category ?? req.category ?? template?.category;
      final day = (draft == null ? saved?.scheduledDay : draft['scheduledDay'])
          as String?;
      _day = day == null ? null : DateTime.parse(day);
      final blocks = (source?['blocks'] as List?)?.cast<TrainingJson>() ?? [];
      _blocks.addAll(req.seed != null || template != null
          ? blocks.map(_copyBlock)
          : blocks);
    } on Exception {
      _unavailable = true;
    } on StateError {
      _unavailable = true;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _change(VoidCallback edit) => setState(() {
        edit();
        _error = null;
        _dirty = true;
      });

  TrainingJson get _plan => {
        'schema': trainingPlanSchema,
        'planId': _id,
        'revision': 1,
        'name': _name.text.trim(),
        'blocks': _blocks,
      };
  String? get _scheduled => _day == null ? null : trainingDay(_day!);

  bool _draft() {
    final l = _l(context);
    if (!_ownsDraft) {
      _notice(context, l.trainDraftRetained);
      return false;
    }
    final body = <String, Object?>{
      'draftKey': _id,
      'name': _name.text,
      'blocks': _blocks,
      'category': _category?.name,
      'scheduledDay': _scheduled,
      if (!_unboundLegacyDraft) 'baseVersion': _editVersion,
    };
    final persisted = _read(() =>
            _storage.saveDraft(body, expected: (version: _draftVersion))) ==
        true;
    if (persisted) {
      _draftVersion = trainingHash(body);
      setState(() => _dirty = false);
    }
    // Leave the fixed save action usable immediately after saving a draft.
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 78),
        content: Text(persisted ? l.trainDraftSaved : l.trainingNotSaved)));
    return persisted;
  }

  void _commitPlan() {
    final l = _l(context);

    if (_blocks.isEmpty || parseTrainingPlan(_plan) == null) {
      setState(() => _error =
          _blocks.isEmpty ? l.trainBlocksRequired : l.trainInvalidPlan);
      return;
    }
    if (_unboundLegacyDraft) {
      setState(() => _error = l.integrityStaleTraining);
      return;
    }
    TrainingJson? saved;
    try {
      saved = _storage.savePlan(_plan,
          category: _category,
          scheduledDay: _scheduled,
          updateMetadata: true,
          expected: (version: _editVersion));
    } on StaleTrainingPlan {
      setState(() => _error = l.integrityStaleTraining);
      return;
    } on Exception {
      saved = null;
    }
    if (saved == null) {
      setState(() => _error = l.trainingNotSaved);
      return;
    }
    if (_ownsDraft &&
        _read(() => _storage
                .discardDraft(_id, expected: (version: _draftVersion))) !=
            true) {
      _notice(context, l.trainDraftRetained);
    }
    setState(() {
      _dirty = false;
      _exit = true;
    });
    if (widget.request.forWarmup) {
      Navigator.pop(context, _id);
    } else if (widget.request.returnToPlan) {
      Navigator.pop(context);
    } else {
      Navigator.of(context).pushReplacement<void, void>(
          MaterialPageRoute<void>(builder: (context) => TrainingPlanPage(_id)));
    }
  }

  Future<void> _back() async {
    final l = _l(context);
    final action = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
              content: Text(l.trainUnsaved),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l.trainContinue)),
                TextButton(
                    onPressed: () => Navigator.pop(context, 'discard'),
                    child: Text(l.trainDiscard)),
                FilledButton(
                    onPressed: () => Navigator.pop(context, 'save'),
                    child: Text(l.trainDraft)),
              ],
            ));
    if (mounted && (action == 'discard' || action == 'save' && _draft())) {
      setState(() => _exit = true);
      Navigator.pop(context);
    }
  }

  Future<void> _editBlock({int? index, bool group = false}) async {
    final original = index == null ? null : _blocks[index];
    final editGroup = original?['role'] == 'repeat' || group;

    final nested = original?['blocks'] as List?;
    final complex = nested != null &&
        (nested.length != 2 ||
            nested.first['role'] != 'work' ||
            nested.last['role'] != 'recovery' ||
            nested.any((child) => child['durationMs'] == null));
    final saved = await _open<TrainingJson>(
        context,
        complex
            ? _GroupEditor(initial: original)
            : original != null && !editGroup && original['durationMs'] == null
                ? _BlockEditor(
                    initial: original, warmup: widget.request.forWarmup)
                : _Stage(
                    initial: original,
                    warmup: widget.request.forWarmup,
                    repeat: editGroup));
    if (saved == null || !mounted) return;
    _change(() {
      if (index == null) {
        _blocks.add(saved);
      } else {
        _blocks[index] = saved;
      }
    });
  }

  Future<void> _categoryDialog() async {
    final l = _l(context);
    final selected = await showModalBottomSheet<TrainingCategory>(
        context: context,
        useSafeArea: true,
        builder: (c) => SafeArea(
                child: ListView(shrinkWrap: true, children: [
              ListTile(title: Text(l.trainCategory)),
              for (final category in TrainingCategory.values)
                ListTile(
                    selected: _category == category,
                    title: Text(trainingCategoryLabel(l, category)),
                    onTap: () => Navigator.pop(c, category))
            ])));
    if (mounted && selected != null) _change(() => _category = selected);
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_name.text.trim().isEmpty) {
      setState(() => _missing = true);
      return;
    }
    if (_blocks.isEmpty) return;
    if (_category == null) await _categoryDialog();
    if (!mounted || _category == null || _saving) return;
    setState(() => _saving = true);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    try {
      _commitPlan();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _optionsFor(int i) {
    final l = _l(context);
    _options(context, [
      (title: l.trainEditBlock, go: () => _editBlock(index: i)),
      if (_blocks.length < 12)
        (
          title: l.trainDuplicateBlock,
          go: () => _change(() => _blocks.insert(i + 1, _copyBlock(_blocks[i])))
        ),
      (title: l.trainingRemove, go: () => _change(() => _blocks.removeAt(i)))
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    if (_unavailable) {
      return v.Screen(
          heading: l.trnBuilder, children: [v.pad(_info(l.trainLocalError))]);
    }
    return PopScope<Object?>(
        canPop: (!_dirty && !_saving) || _exit,
        onPopInvokedWithResult: (popped, result) {
          if (!popped && !_exit && !_saving) _back();
        },
        child: AbsorbPointer(
            absorbing: _saving,
            child: v.builder(context,
                name: _name,
                date: _day == null
                    ? (_blocks.isEmpty
                        ? MaterialLocalizations.of(context).dateHelpText
                        : '—')
                    : MaterialLocalizations.of(context)
                        .formatCompactDate(_day!),
                blocks: _blocks,
                missing: _missing,
                saving: _saving,
                failure: _error,
                pickDate: () async {
                  final day = await _pickDay(context, _day);
                  if (mounted && day != null) _change(() => _day = day);
                },
                add: () => _editBlock(),
                save: _save,
                change: (text) => _change(() => _missing = text.trim().isEmpty),
                edit: (i) => _editBlock(index: i),
                options: _optionsFor,
                move: (i, j) =>
                    _change(() => _blocks.insert(j, _blocks.removeAt(i))),
                more: () => _options(context, [
                      (title: l.trainDraft, go: _draft),
                      (title: l.trainCategory, go: _categoryDialog),
                      if (_day != null)
                        (
                          title: '${l.trainingRemove} · ${l.trainSchedule}',
                          go: () => _change(() => _day = null)
                        ),
                      if (_blocks.length < 12)
                        (
                          title: l.trainAddGroup,
                          go: () => _editBlock(group: true)
                        ),
                      for (final (i, b) in _blocks.indexed)
                        (
                          title: "${i + 1} · ${b['name']}",
                          go: () => _optionsFor(i)
                        )
                    ]))));
  }
}

class _Stage extends StatefulWidget {
  const _Stage({this.initial, required this.warmup, required this.repeat});
  final TrainingJson? initial;
  final bool warmup, repeat;
  @override
  State<_Stage> createState() => _StageState();
}

class _StageState extends State<_Stage> {
  late String _kind;
  final _single = TextEditingController();
  final _times = TextEditingController();
  final _work = TextEditingController();
  final _rest = TextEditingController();
  @override
  void initState() {
    super.initState();
    final b = widget.initial;
    _kind = b?['role'] as String? ??
        (widget.repeat
            ? 'repeat'
            : widget.warmup
                ? 'warmup'
                : 'work');
    final children = b?['blocks'] as List?;
    _single.text = '${((b?['durationMs'] as int?) ?? 60000) ~/ 1000}';
    _times.text = "${b?['repetitions'] ?? 5}";
    _work.text =
        "${children == null ? 240 : (children.first['durationMs'] as int) ~/ 1000}";
    _rest.text =
        "${children == null ? 120 : (children.last['durationMs'] as int) ~/ 1000}";
  }

  @override
  void dispose() {
    for (final f in [_single, _times, _work, _rest]) {
      f.dispose();
    }
    super.dispose();
  }

  TrainingJson _value() {
    final l = _l(context);
    final b = widget.initial;
    TrainingJson timed(
        String role, TextEditingController field, TrainingJson? original) {
      final name = original?['name'] as String?;
      final rename = name == null || name == v.role(l, original?['role']);
      return {
        ...?original,
        'id': original?['id'] ?? const Uuid().v4(),
        'role': role,
        'name': rename ? v.role(l, role) : name,
        'durationMs': int.parse(field.text) * 1000
      };
    }

    if (_kind != 'repeat') return timed(_kind, _single, b);
    final children = (b?['blocks'] as List?)?.cast<TrainingJson>();
    return {
      ...?b,
      'id': b?['id'] ?? const Uuid().v4(),
      'name': b?['name'] ?? l.trainIntervals,
      'role': 'repeat',
      'repetitions': int.parse(_times.text),
      'blocks': [
        timed('work', _work, children?.first),
        timed('recovery', _rest, children?.last)
      ]
    };
  }

  Future<void> _advanced() async {
    final edited = _read(_value) ?? widget.initial;
    final value = await _open<TrainingJson>(
        context,
        _kind == 'repeat'
            ? _GroupEditor(initial: edited)
            : _BlockEditor(initial: edited, warmup: widget.warmup));
    if (mounted && value != null) Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    return v.editor(context,
        kind: _kind,
        editing: widget.initial != null,
        more: _advanced,
        pick: () => _options(context, [
              for (final r in [
                if (widget.initial == null || !widget.repeat) ...[
                  'warmup',
                  'work',
                  'recovery',
                  'cooldown'
                ],
                if (widget.initial == null || widget.repeat) 'repeat'
              ])
                (title: v.role(l, r), go: () => setState(() => _kind = r))
            ]),
        apply: () => Navigator.pop(context, _value()),
        fields: _kind == 'repeat' ? [_times, _work, _rest] : [_single],
        change: (_) => setState(() {}));
  }
}

Future<DateTime?> _pickDay(BuildContext context, DateTime? existing) {
  final now = DateTime.now();
  return showDatePicker(
      context: context,
      initialDate: existing ?? now,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200, 12, 31));
}

TrainingJson _copyBlock(TrainingJson block) => {
      ...block,
      'id': const Uuid().v4(),
      if (block['blocks'] case final List children)
        'blocks': children.cast<TrainingJson>().map(_copyBlock).toList(),
    };

List<Widget> _editRows(
  BuildContext context,
  List<TrainingJson> blocks, {
  required int cap,
  required void Function(int) edit,
  required void Function(VoidCallback) update,
}) {
  final l = _l(context);
  return [
    for (var i = 0; i < blocks.length; i++)
      Card(
          key: ValueKey(blocks[i]['id']),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                title: Text(
                    '${_role(l, blocks[i]['role'])} · ${blocks[i]['name']}'),
                subtitle:
                    Text(_duration(l, knownTrainingDuration([blocks[i]]))),
                onTap: () => edit(i),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) {
                    switch (action) {
                      case 'edit':
                        edit(i);
                      case 'copy':
                        update(
                            () => blocks.insert(i + 1, _copyBlock(blocks[i])));
                      case 'remove':
                        update(() => blocks.removeAt(i));
                      case 'up':
                        update(() => blocks.insert(i - 1, blocks.removeAt(i)));
                      case 'down':
                        update(() => blocks.insert(i + 1, blocks.removeAt(i)));
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                        value: 'edit', child: Text(l.trainSaveChanges)),
                    PopupMenuItem(
                        value: 'copy',
                        enabled: blocks.length < cap,
                        child: Text(l.trainDuplicateBlock)),
                    PopupMenuItem(
                        value: 'up',
                        enabled: i > 0,
                        child: Text(l.trainMoveUp)),
                    PopupMenuItem(
                        value: 'down',
                        enabled: i + 1 < blocks.length,
                        child: Text(l.trainMoveDown)),
                    PopupMenuItem(
                        value: 'remove', child: Text(l.trainingRemove)),
                  ],
                ),
              ),
              if (blocks[i]['blocks'] case final List children)
                Padding(
                    padding: const EdgeInsets.only(left: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _info(
                            '${blocks[i]['repetitions']} × · ${l.trainOneRepetition} ${_duration(l, knownTrainingDuration(children))}'),
                        ..._timeline(context, children.cast<TrainingJson>()),
                      ],
                    )),
            ],
          )),
  ];
}

List<String> _activities(AppLocalizations l) => [
      l.trainEasyRun,
      l.trainRun,
      l.trainSprint,
      l.trainWalk,
      l.trainMobility,
      l.trainLateral,
      l.trainBackward,
      l.trainChangeDirection,
      l.trainStanding,
      l.trainStretch,
    ];

class _BlockEditor extends StatefulWidget {
  const _BlockEditor({this.initial, this.warmup = false});
  final TrainingJson? initial;
  final bool warmup;

  @override
  State<_BlockEditor> createState() => _BlockEditorState();
}

class _BlockEditorState extends State<_BlockEditor> {
  final _form = GlobalKey<FormState>();
  final _custom = TextEditingController();
  final _minutes = TextEditingController();
  final _seconds = TextEditingController();
  final _notes = TextEditingController();
  late String _roleValue;
  late bool _manual;
  String? _activity;

  @override
  void initState() {
    super.initState();
    final block = widget.initial;
    _roleValue =
        block?['role'] as String? ?? (widget.warmup ? 'warmup' : 'work');
    _activity = block?['name'] as String?;
    final duration = block?['durationMs'] as int?;
    _manual = block != null && duration == null;
    _setSeconds(duration == null ? 60 : duration ~/ 1000);
    _notes.text = block?['instruction'] as String? ?? '';
  }

  int? get _durationMs {
    final minutes = int.tryParse(_minutes.text);
    final seconds = int.tryParse(_seconds.text);
    if (minutes == null ||
        seconds == null ||
        seconds < 0 ||
        seconds > 59 ||
        minutes < 0 ||
        minutes > 180) {
      return null;
    }
    final duration = minutes * 60 + seconds;
    return duration >= 1 && duration <= 10800 ? duration * 1000 : null;
  }

  void _setSeconds(int total) {
    _minutes.text = '${total ~/ 60}';
    _seconds.text = '${total % 60}';
  }

  @override
  void dispose() {
    for (final controller in [_custom, _minutes, _seconds, _notes]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final activities = _activities(l);
    final current = _activity ?? activities.first;
    final known = activities.contains(current);
    return Scaffold(
      appBar: AppBar(
          title: Text(
              widget.initial == null ? l.trainingAddBlock : l.trainEditBlock)),
      body: Form(
          key: _form,
          child: _body([
            DropdownButtonFormField<String>(
              initialValue: _roleValue,
              decoration: InputDecoration(labelText: l.trainBlockRole),
              items: [
                for (final role in ['warmup', 'work', 'recovery', 'cooldown'])
                  DropdownMenuItem(value: role, child: Text(_role(l, role)))
              ],
              onChanged: (role) => setState(() => _roleValue = role!),
            ),
            DropdownButtonFormField<String>(
              initialValue: known ? current : '',
              decoration: InputDecoration(labelText: l.trainingActivityName),
              items: [
                for (final activity in activities)
                  DropdownMenuItem(value: activity, child: Text(activity)),
                DropdownMenuItem(value: '', child: Text(l.trainCustom)),
              ],
              onChanged: (value) => setState(() {
                if (value == '') _custom.text = known ? '' : current;
                _activity = value;
              }),
            ),
            if (!known)
              TextFormField(
                controller: _custom
                  ..text = current.isEmpty ? _custom.text : current,
                onChanged: (_) => _activity = '',
                decoration: InputDecoration(labelText: l.trainCustom),
                maxLength: 40,
                validator: (value) => value?.trim().isNotEmpty == true
                    ? null
                    : l.trainNameRequired,
              ),
            DropdownButtonFormField<bool>(
              initialValue: _manual,
              decoration: InputDecoration(labelText: l.trainCompletion),
              items: [
                DropdownMenuItem(value: false, child: Text(l.trainTimed)),
                DropdownMenuItem(value: true, child: Text(l.trainingManual)),
              ],
              onChanged: (value) => setState(() => _manual = value!),
            ),
            if (!_manual) ...[
              Row(children: [
                Expanded(child: _number(_minutes, l.trainingMinutes)),
                const SizedBox(width: 12),
                Expanded(child: _number(_seconds, l.trainingSeconds)),
              ]),
              Wrap(spacing: 8, children: [
                for (final seconds in [30, 60, 120, 300])
                  ActionChip(
                      label: Text(formatTrainingClock(seconds * 1000)),
                      onPressed: () => _setSeconds(seconds)),
              ]),
            ] else
              _info(l.trainUnknownDuration),
            TextFormField(
                maxLength: 80,
                controller: _notes,
                decoration: InputDecoration(labelText: l.trainingInstruction)),
            Wrap(spacing: 8, children: [
              FilledButton(
                  onPressed: () {
                    if (_form.currentState?.validate() != true) return;
                    Navigator.pop(context, <String, Object?>{
                      'id': widget.initial?['id'] ?? const Uuid().v4(),
                      'role': _roleValue,
                      'name': known ? current : _custom.text.trim(),
                      if (!_manual) 'durationMs': _durationMs,
                      if (_notes.text.trim().isNotEmpty)
                        'instruction': _notes.text.trim(),
                    });
                  },
                  child: Text(widget.initial == null
                      ? l.trainingAddBlock
                      : l.trainSaveChanges)),
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l.trainDiscard)),
            ]),
          ])),
    );
  }

  Widget _number(TextEditingController controller, String label) =>
      TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: label),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        validator: (_) =>
            _durationMs == null ? _l(context).trainDurationInvalid : null,
      );
}

class _GroupEditor extends StatefulWidget {
  const _GroupEditor({this.initial});
  final TrainingJson? initial;

  @override
  State<_GroupEditor> createState() => _GroupEditorState();
}

class _GroupEditorState extends State<_GroupEditor> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _reps = TextEditingController(text: '2');
  final _children = <TrainingJson>[];
  bool _missing = false;

  @override
  void initState() {
    super.initState();
    if (widget.initial case final group?) {
      _name.text = group['name'] as String;
      _reps.text = '${group['repetitions']}';
      _children.addAll((group['blocks'] as List).cast<TrainingJson>());
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _reps.dispose();
    super.dispose();
  }

  Future<void> _edit([int? index]) async {
    final child = await _open<TrainingJson>(context,
        _BlockEditor(initial: index == null ? null : _children[index]));
    if (!mounted || child == null) return;
    setState(() {
      _missing = false;
      if (index == null) {
        _children.add(child);
      } else {
        _children[index] = child;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final one = _children.isEmpty ? null : knownTrainingDuration(_children);
    final reps = int.tryParse(_reps.text);
    return Scaffold(
        appBar: AppBar(title: Text(l.trainingRepeat)),
        body: Form(
            key: _form,
            child: _body([
              TextFormField(
                  controller: _name,
                  maxLength: 40,
                  decoration: InputDecoration(labelText: l.trainGroupName),
                  validator: (value) => value?.trim().isNotEmpty == true
                      ? null
                      : l.trainNameRequired),
              TextFormField(
                  controller: _reps,
                  decoration: InputDecoration(labelText: l.trainingRepetitions),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  validator: (_) => reps == null || reps < 2 || reps > 30
                      ? l.trainRepeatInvalid
                      : null),
              if (_children.isNotEmpty) ...[
                _value(l.trainOneRepetition, _duration(l, one)),
                if (reps != null && reps >= 2 && reps <= 30)
                  _value(l.trainGroupTotal,
                      _duration(l, one == null ? null : one * reps)),
              ],
              ..._editRows(context, _children,
                  cap: 6, edit: _edit, update: (edit) => setState(edit)),
              OutlinedButton.icon(
                  onPressed: _children.length >= 6 ? null : () => _edit(),
                  icon: const Icon(Icons.add),
                  label: Text(l.trainingAddActivity)),
              if (_missing) _info(l.trainBlocksRequired),
              Wrap(spacing: 8, children: [
                FilledButton(
                    onPressed: () {
                      if (_form.currentState?.validate() != true) return;
                      if (_children.isEmpty) {
                        setState(() => _missing = true);
                        return;
                      }
                      Navigator.pop(context, <String, Object?>{
                        'id': widget.initial?['id'] ?? const Uuid().v4(),
                        'role': 'repeat',
                        'name': _name.text.trim(),
                        'repetitions': reps,
                        'blocks': _children,
                        if (widget.initial?['instruction']
                            case final String instruction
                            when instruction.isNotEmpty)
                          'instruction': instruction,
                      });
                    },
                    child: Text(l.trainSaveChanges)),
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l.trainDiscard)),
              ]),
            ])));
  }
}
