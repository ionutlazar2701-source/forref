part of 'account_page.dart';

class RefereeProfilePage extends StatefulWidget {
  const RefereeProfilePage({super.key, this.forMatch = false});
  final bool forMatch;

  @override
  State<RefereeProfilePage> createState() => _RefereeProfilePageState();
}

class _RefereeProfilePageState extends State<RefereeProfilePage> {
  final _form = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _country = TextEditingController();
  final _association = TextEditingController();
  final _since = TextEditingController();

  ProfileRole? _role;
  ProfileLevel? _level;
  bool _loaded = false;
  bool _dirty = false;
  bool _allowPop = false;
  bool _unavailable = false;
  String? _error;
  RefereeProfile? _initial;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    try {
      final store = _store(context);
      if (store == null) {
        _unavailable = true;
        return;
      }
      final profile = store.readProfile(year: DateTime.now().year);
      _initial = profile;
      if (profile == null) return;
      _first.text = profile.firstName;
      _last.text = profile.lastName;
      _country.text = profile.country ?? '';
      _association.text = profile.association ?? '';
      _since.text = profile.since?.toString() ?? '';
      _role = profile.role;
      _level = profile.level;
    } on Exception {
      _unavailable = true;
    }
  }

  @override
  void dispose() {
    for (final controller in [_first, _last, _country, _association, _since]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _edit([VoidCallback? update]) => setState(() {
        update?.call();
        _dirty = true;
        _error = null;
      });

  String? _blank(String text) => text.trim().isEmpty ? null : text.trim();

  void _save() {
    final l = _l(context);
    if (_form.currentState?.validate() != true) return;
    final year = DateTime.now().year;
    final profile = RefereeProfile(
        firstName: _first.text,
        lastName: _last.text,
        country: _blank(_country.text),
        association: _blank(_association.text),
        role: _role,
        level: _level,
        since: int.tryParse(_since.text));
    if (!profile.isValid(year: year)) {
      setState(() => _error = profile.fullName.length > 80
          ? l.accountNameLength
          : l.accountSaveFailed);
      return;
    }
    final saved =
        _read(() => _store(context)?.saveProfile(profile, year: year));
    if (saved != true) {
      setState(() => _error = l.accountSaveFailed);
      return;
    }
    setState(() {
      _dirty = false;
      _allowPop = true;
    });
    Navigator.pop(context, widget.forMatch ? profile.fullName : null);
  }

  Future<void> _cancel() async {
    if (_dirty && !await _confirmDiscard(context)) return;
    if (!mounted) return;
    setState(() => _allowPop = true);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final year = DateTime.now().year;
    return PopScope<Object?>(
      canPop: !_dirty || _allowPop,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_allowPop) _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
            title: Text(_initial == null ? l.accountSetUp : l.accountEdit)),
        body: _unavailable
            ? _list([_info(l.accountReadFailed)])
            : Form(
                key: _form,
                child: _list([
                  _info(l.accountSelfDeclared),
                  _field(_first, l.accountFirst, requiredName: true),
                  _field(_last, l.accountLast, requiredName: true),
                  _field(_country, l.accountCountry),
                  _field(_association, l.accountAssociation, max: 120),
                  _picker<ProfileRole>(
                      l.accountRole,
                      _role,
                      ProfileRole.values,
                      (role) => _profileRole(l, role),
                      (role) => _edit(() => _role = role),
                      empty: l.accountEmptyOption),
                  _picker<ProfileLevel>(
                      l.accountLevel,
                      _level,
                      ProfileLevel.values,
                      (level) => _profileLevel(l, level),
                      (level) => _edit(() => _level = level),
                      empty: l.accountEmptyOption),
                  TextFormField(
                    controller: _since,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 4,
                    decoration: InputDecoration(labelText: l.accountSince),
                    onChanged: (_) => _edit(),
                    validator: (value) {
                      if (value == null || value.isEmpty) return null;
                      final parsed = int.tryParse(value);
                      return parsed == null || parsed <= 0 || parsed > year
                          ? l.accountInvalidYear
                          : null;
                    },
                  ),
                  _value(l.accountLicence, l.accountLicenceGate),
                  if (_error case final error?) _info(error),
                  Wrap(spacing: 8, children: [
                    FilledButton(
                        onPressed: _save, child: Text(l.accountSaveProfile)),
                    TextButton(onPressed: _cancel, child: Text(l.trainDiscard)),
                  ]),
                ])),
      ),
    );
  }

  Widget _field(TextEditingController controller, String label,
          {int max = 80, bool requiredName = false}) =>
      TextFormField(
          controller: controller,
          maxLength: max,
          decoration: InputDecoration(labelText: label),
          onChanged: (_) => _edit(),
          validator: (value) =>
              requiredName && (value == null || value.trim().isEmpty)
                  ? _l(context).accountRequiredName
                  : null);
}

Widget _picker<T>(String field, T? current, List<T> values,
        String Function(T) label, ValueChanged<T?>? select,
        {String? empty, Key? key}) =>
    Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: DropdownButtonFormField<T>(
          key: key,
          initialValue: current,
          decoration: InputDecoration(labelText: field),
          hint: empty == null ? null : Text(empty),
          isExpanded: true,
          items: [
            if (empty != null) DropdownMenuItem(child: Text(empty)),
            for (final value in values)
              DropdownMenuItem(value: value, child: Text(label(value))),
          ],
          onChanged: select,
        ));

String _profileRole(AppLocalizations l, ProfileRole role) => switch (role) {
      ProfileRole.referee => l.perfMainRole,
      ProfileRole.assistant => l.perfAssistantRole,
      ProfileRole.fourthOfficial => l.accountFourth,
      ProfileRole.other => l.accountOther,
    };

String _profileLevel(AppLocalizations l, ProfileLevel level) => switch (level) {
      ProfileLevel.grassroots => l.accountGrassroots,
      ProfileLevel.regional => l.accountRegional,
      ProfileLevel.national => l.accountNational,
      ProfileLevel.international => l.accountInternational,
      ProfileLevel.other => l.accountOther,
    };

String _appearance(AppLocalizations l, MobileAppearance value) =>
    switch (value) {
      MobileAppearance.light => l.accountLight,
      MobileAppearance.dark => l.accountDark,
      MobileAppearance.system => l.accountSystem,
    };

String _language(AppLocalizations l, AccountLanguage value) => switch (value) {
      AccountLanguage.system => l.accountSystem,
      AccountLanguage.english => l.english,
      AccountLanguage.romanian => l.romanian,
    };

class _AppearancePage extends StatelessWidget {
  const _AppearancePage();

  void _save(BuildContext context, MobilePresentation selection) {
    final scope = AppScope.of(context);
    final l = _l(context);
    if (_read(() => scope.account?.update(selection)) != true) {
      _notice(context, l.accountSaveFailed);
    } else {
      scope.locale.value = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final scope = AppScope.of(context);
    final prefs = scope.presentation;
    const time = TimeOfDay(hour: 16, minute: 5);
    return _page(context, l.accountAppearance, [
      if (scope.account?.preferencesUnreadable == true)
        _info(l.accountReadFailed),
      _heading(context, l.accountTheme),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final mode in MobileAppearance.values)
          ChoiceChip(
            label: Text(_appearance(l, mode)),
            selected: mode == prefs.appearance,
            avatar: Icon(switch (mode) {
              MobileAppearance.light => Icons.light_mode_outlined,
              MobileAppearance.dark => Icons.dark_mode_outlined,
              MobileAppearance.system => Icons.settings_brightness,
            }),
            onSelected: (_) => _save(context, prefs.change(appearance: mode)),
          ),
      ]),
      Card(
          child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.accountPreview,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                      '${l.accountTimeFormat} · ${formatMobileTime(context, time)}'),
                ],
              ))),
      _picker(l.language, prefs.language, AccountLanguage.values,
          (value) => _language(l, value), (value) {
        if (value != null) _save(context, prefs.change(language: value));
      }),
      _picker(l.accountTimeFormat, prefs.use24Hour, const [true, false],
          (value) => value ? l.account24 : l.account12, (value) {
        if (value != null) _save(context, prefs.change(use24Hour: value));
      }),
      _picker(
          l.accountUnits,
          prefs.units,
          MeasurementUnits.values,
          (value) => value == MeasurementUnits.metric
              ? l.accountMetric
              : l.accountImperial, (value) {
        if (value != null) _save(context, prefs.change(units: value));
      }),
      _heading(context, l.accountPreview),
      _value(l.accountDuration, '30:00'),
      _value(l.perfDistance, formatMobileDistance(context, 5000)),
      _value(l.accountSpeed, formatMobileSpeed(context, 10)),
      _value(l.accountPace, formatMobilePace(context, 5000, 1800000)),
      _value(l.perfHeart, '140 bpm'),
    ]);
  }
}

class _WatchPreferencePage extends StatefulWidget {
  const _WatchPreferencePage();

  @override
  State<_WatchPreferencePage> createState() => _WatchPreferencePageState();
}

class _WatchPreferencePageState extends State<_WatchPreferencePage> {
  WatchPreferenceDraft? _draft;
  String? _device;
  bool _dirty = false;
  bool _readFailed = false;
  bool _exit = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_draft != null) return;
    _device = AppScope.of(context).sync.trainingWatchTarget?.installation;
    try {
      _draft = _store(context)?.readWatchDraft(_device) ??
          const WatchPreferenceDraft();
    } on Exception {
      _readFailed = true;
      _draft = const WatchPreferenceDraft();
    }
  }

  void _edit(WatchPreferenceDraft draft) => setState(() {
        _draft = draft;
        _dirty = true;
      });

  void _save() {
    final l = _l(context);
    final persisted =
        _read(() => _store(context)?.saveWatchDraft(_device, _draft!)) == true;
    if (persisted) setState(() => _dirty = false);
    _notice(context, persisted ? l.accountSaved : l.accountSaveFailed);
  }

  Future<void> _discard() async {
    if (!await _confirmDiscard(context) || !mounted) return;
    setState(() => _exit = true);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final draft = _draft!;
    return PopScope<Object?>(
      canPop: !_dirty || _exit,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_exit) _discard();
      },
      child: _page(context, l.accountWatchPrefs, [
        _value(l.accountTarget, _device ?? l.watchVisualNotAssociated),
        _info(l.accountWatchDraftOnly),
        if (_readFailed)
          _info(l.accountReadFailed)
        else ...[
          _heading(context, l.accountWatchDisplay),
          _picker(
              l.accountTimeFormat,
              draft.time,
              WatchTimeMode.values,
              (value) => value == WatchTimeMode.elapsed
                  ? l.accountWatchElapsed
                  : l.accountWatchRemaining, (value) {
            if (value != null) _edit(draft.change(time: value));
          }),
          _picker<WatchHalfMode>(
              l.accountWatchSecond,
              draft.half,
              WatchHalfMode.values,
              (value) => value == WatchHalfMode.continuous
                  ? l.accountWatchContinuous
                  : l.accountWatchRelative,
              draft.time == WatchTimeMode.remaining
                  ? null
                  : (value) {
                      if (value != null) _edit(draft.change(half: value));
                    }),
          if (draft.time == WatchTimeMode.remaining)
            _info(l.accountWatchSecondary),
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l.accountWatchExample),
                      Text(draft.secondHalfPreview(),
                          style: Theme.of(context).textTheme.headlineLarge),
                      _value(l.accountWatchBeyond,
                          draft.secondHalfPreview(elapsedSeconds: 2760)),
                      _value(l.accountWatchUncertain, '—'),
                    ],
                  ))),
          for (final feature in [
            l.accountWatchTimeout,
            l.accountWatchWrist,
            l.accountWatchOrientation
          ])
            _value(feature, l.accountNotEstablished),
          _heading(context, l.accountHaptics),
          for (final feature in [
            l.accountWatchVibration,
            l.accountWatchTouch,
            l.accountWatchEvent
          ])
            _value(feature, l.accountNotEstablished),
          _info(l.accountWatchHapticGuide),
          _heading(context, l.language),
          _picker(l.language, draft.language, AccountLanguage.values,
              (value) => _language(l, value), (value) {
            if (value != null) _edit(draft.change(language: value));
          }),
          _heading(context, l.accountWatchAlerts),
          _info(l.accountWatchCritical),
          _info(l.accountNotEstablished),
          Wrap(spacing: 8, children: [
            FilledButton(
                onPressed: _dirty ? _save : null,
                child: Text(l.accountWatchDraft)),
            TextButton(
                onPressed: _dirty ? _discard : null,
                child: Text(l.trainDiscard)),
          ]),
        ],
        if (AppScope.of(context).sync.inventory case final store?)
          ListenableBuilder(
              listenable: AppScope.of(context).sync,
              builder: (ctx, _) => Column(children: [
                    if (store.confirmed(draft)) _info(l.fmStored),
                    FilledButton(
                        onPressed: _dirty ||
                                _readFailed ||
                                store.peer.watchInstallationId != _device
                            ? null
                            : () async {
                                try {
                                  store.queue(draft);
                                  await _push<void>(context,
                                      TransferMonitor(preferences: draft));
                                  if (mounted) setState(() {});
                                } catch (_) {
                                  if (context.mounted) {
                                    _notice(context, l.accountSaveFailed);
                                  }
                                }
                              },
                        child: Text(l.accountWatchApply))
                  ]))
        else
          _value(l.accountWatchApply, l.accountUnavailable),
      ]),
    );
  }
}
