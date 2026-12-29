part of 'account_page.dart';

Future<T?> _sheet<T>(BuildContext context, WidgetBuilder builder,
        {bool guarded = false}) =>
    showModalBottomSheet<T>(
        context: context,
        backgroundColor: Colors.transparent,
        barrierColor: hub.scrim,
        shape: const RoundedRectangleBorder(),
        isScrollControlled: true,
        enableDrag: !guarded,
        isDismissible: !guarded,
        useSafeArea: true,
        showDragHandle: false,
        builder: builder);

class _AboutSummary extends StatefulWidget {
  @override
  State<_AboutSummary> createState() => _AboutSummaryState();
}

class _AboutSummaryState extends State<_AboutSummary> {
  late final _build = const AccountPlatform().inspect();
  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    return FutureBuilder(
        future: _build,
        builder: (c, s) {
          final version = _mobileVersion(l, s.data);
          return hub.information(
              c,
              l.hubBrand,
              version == l.accountNotEstablished
                  ? l.hubNoVersion
                  : '${l.hubBrand} · ${l.hubProduct}\n${l.accountVersion} $version');
        });
  }
}

/// Keep the two identity fields independent, even when either contains spaces.
class _QuickProfile extends StatefulWidget {
  const _QuickProfile({required this.initial});
  final RefereeProfile? initial;
  @override
  State<_QuickProfile> createState() => _QuickProfileState();
}

class _QuickProfileState extends State<_QuickProfile> {
  late final _first = TextEditingController(text: widget.initial?.firstName);
  late final _last = TextEditingController(text: widget.initial?.lastName);
  bool _saving = false, _failed = false, _allow = false;
  bool get _dirty =>
      _first.text != (widget.initial?.firstName ?? '') ||
      _last.text != (widget.initial?.lastName ?? '');
  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_saving || (_dirty && !await _confirmDiscard(context)) || !mounted) {
      return;
    }
    _allow = true;
    Navigator.pop(context);
  }

  Future<void> _save() async {
    if (_saving) return;
    final previous = widget.initial;
    final year = DateTime.now().year;
    final store = _store(context);
    final profile = RefereeProfile(
        firstName: _first.text,
        lastName: _last.text,
        association: previous?.association,
        country: previous?.country,
        role: previous?.role,
        level: previous?.level,
        since: previous?.since);
    setState(() {
      _saving = true;
      _failed = false;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final saved = _read(() {
      final current = store?.readProfile(year: year);
      if (!mapEquals(current?.toJson(), previous?.toJson())) return false;
      return store?.saveProfile(profile, year: year);
    });
    if (saved != true) {
      setState(() {
        _saving = false;
        _failed = true;
      });
      return;
    }
    _allow = true;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final missing = _first.text.trim().isEmpty || _last.text.trim().isEmpty;
    final error = missing
        ? l.hubNeedName
        : _first.text.trim().length + _last.text.trim().length >= 80
            ? l.accountNameLength
            : null;
    return PopScope<bool>(
        canPop: _allow || (!_dirty && !_saving),
        onPopInvokedWithResult: (popped, _) {
          if (!popped && !_allow) _close();
        },
        child: hub.profile(context,
            input: hub.names(context, _first, _last,
                changed: (_) => setState(() => _failed = false),
                readOnly: _saving),
            action: _saving
                ? l.trnSaving
                : _failed
                    ? l.trnRetry
                    : l.hubSave,
            close: _close,
            save: _saving || error != null ? null : _save,
            error: _failed ? '${l.accountSaveFailed} ${l.hubKept}' : error,
            disabled: _saving || error != null));
  }
}
