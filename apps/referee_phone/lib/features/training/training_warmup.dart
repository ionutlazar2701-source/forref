part of 'training_pages.dart';

class MatchTrainingWarmup extends StatefulWidget {
  const MatchTrainingWarmup({
    super.key,
    required this.matchId,
    required this.canAssign,
  });
  final String matchId;
  final bool canAssign;

  @override
  State<MatchTrainingWarmup> createState() => _MatchTrainingWarmupState();
}

class _MatchTrainingWarmupState extends State<MatchTrainingWarmup> {
  Future<void> _assign(List<SavedTraining> plans) async {
    final l = _l(context);
    final selected = await _open<String>(
        context,
        Builder(
            builder: (context) => Scaffold(
                  appBar: AppBar(title: Text(l.trainWarmupAssign)),
                  body: _body([
                    if (plans.isEmpty) _info(l.trainingEmpty),
                    for (final plan in plans)
                      _entry(Icons.fitness_center, plan.name,
                          () => Navigator.pop(context, plan.id),
                          subtitle:
                              '${_duration(l, _planDuration(plan.plan))}\n${trainingPlanPreview(plan.plan)}'),
                  ]),
                )));
    if (mounted && selected != null) _changeAssignment(selected);
  }

  Future<void> _create() async {
    final plan = await _open<String>(
        context,
        const TrainingEditorPage(
          request: TrainingEditRequest(
              forWarmup: true, category: TrainingCategory.recovery),
        ));
    if (mounted && plan != null) _changeAssignment(plan);
  }

  Future<void> _changeAssignment(String planId) async {
    final l = _l(context);
    final plan = _read(() => _store(context).savedPlan(planId));
    if (plan == null) {
      _notice(context, l.trainLocalError);
      return;
    }
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(l.trainWarmupAssign),
              content: Text(plan.name),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                        MaterialLocalizations.of(context).cancelButtonLabel)),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l.trainConfirm)),
              ],
            ));
    if (!mounted || confirmed != true || !widget.canAssign) return;
    if (_read(() => _store(context).assignWarmup(widget.matchId, planId,
            expectedPlanHash: trainingHash(plan.plan))) !=
        true) {
      _notice(context, l.trainingNotSaved);
    }
    setState(() {});
  }

  Future<void> _link(List<TrainingRecording> eligible) async {
    final l = _l(context);
    final recording =
        await _pickRecording(context, eligible, l.trainWarmupLink);
    if (!mounted || recording == null) return;
    final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(l.trainWarmupLink),
              content:
                  Text('${recording.name}\n${_stamp(context, recording.date)}'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                        MaterialLocalizations.of(context).cancelButtonLabel)),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l.trainConfirm)),
              ],
            ));
    if (!mounted || confirm != true) return;
    if (_read(() => _store(context)
            .linkWarmupExecution(widget.matchId, recording.id)) !=
        true) {
      _notice(context, l.trainingNotSaved);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => _refreshing(context, () {
        final l = _l(context);
        final assignments = _read(() => _store(context).readWarmups());
        if (assignments == null) return _info(l.trainLocalError);
        final assignment = assignments
            .where((item) => item.matchId == widget.matchId)
            .firstOrNull;
        final linked = assignments
            .map((item) => item.executionId)
            .whereType<String>()
            .toSet();
        final plans = _read(() => _store(context)
            .readCatalog()
            .where((plan) => !plan.archived)
            .toList());
        final records = _read(() => _recordings(_store(context)));
        final execution = records
            ?.where((r) =>
                r.id == assignment?.executionId &&
                assignment!.matchesPlan(r.execution))
            .firstOrNull;
        final eligible = records
            ?.where((r) =>
                assignment != null &&
                assignment.matchesPlan(r.execution) &&
                !linked.contains(r.id))
            .toList();
        final current =
            plans?.where((p) => p.id == assignment?.planId).firstOrNull;
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (assignment == null)
                _info(l.matchNoWarmup)
              else ...[
                _heading(context, assignment.plan['name'] as String),
                _info(_duration(l, _planDuration(assignment.plan))),
                ..._timeline(context,
                    (assignment.plan['blocks'] as List).cast<TrainingJson>()),
                if (execution != null)
                  _RecordingTile(
                      record: execution,
                      onTap: () => _open<void>(
                          context, TrainingSessionPage(execution.id)))
                else if (records == null || assignment.executionId != null)
                  _info(l.trainingUncertain)
                else ...[
                  _info(l.trainWarmupNoExecution),
                  _info(l.trainWarmupAssociationHelp),
                  if (eligible?.isNotEmpty == true)
                    TextButton(
                        onPressed: () => _link(eligible!),
                        child: Text(l.trainWarmupLink))
                  else
                    _info(l.trainWarmupNoEligible),
                ],
              ],
              if (widget.canAssign && assignment?.executionId == null) ...[
                if (plans == null)
                  _info(l.trainLocalError)
                else
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    OutlinedButton(
                        onPressed: () => _assign(plans),
                        child: Text(assignment == null
                            ? l.trainWarmupAssign
                            : l.trainWarmupChange)),
                    OutlinedButton(
                        onPressed: _create, child: Text(l.trainWarmupCreate)),
                    if (assignment != null)
                      TextButton(
                          onPressed: () {
                            if (_read(() => _store(context)
                                    .removeWarmup(widget.matchId)) !=
                                true) {
                              _notice(context, l.trainingNotSaved);
                            }
                            setState(() {});
                          },
                          child: Text(l.trainWarmupRemove)),
                  ]),
                if (assignment != null && current != null) ...[
                  if (trainingHash(current.plan) == assignment.planHash)
                    FilledButton.tonal(
                        onPressed: () => _open<void>(
                            context,
                            TrainingPreparationPage(assignment.planId,
                                expectedHash: assignment.planHash)),
                        child: Text(l.trainWarmupPrepare))
                  else
                    _info(l.trainWarmupRevision),
                ],
              ],
            ]);
      });
}
