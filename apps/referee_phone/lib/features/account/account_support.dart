part of 'account_page.dart';

class FieldGuidePage extends StatefulWidget {
  const FieldGuidePage({super.key});

  @override
  State<FieldGuidePage> createState() => FieldGuidePageState();
}

class FieldGuidePageState extends State<FieldGuidePage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    final guide = [
      (l.accountGuideStart, l.accountGuideStartText, Icons.flag_outlined),
      (
        l.accountGuideOfficiating,
        l.accountGuideOfficiatingText,
        Icons.sports_soccer
      ),
      (
        l.accountGuideTraining,
        l.accountGuideTrainingText,
        Icons.fitness_center
      ),
      (
        l.accountGuidePerformance,
        l.accountGuidePerformanceText,
        Icons.insights_outlined
      ),
      (
        l.accountGuideReliability,
        l.accountGuideReliabilityText,
        Icons.health_and_safety_outlined
      ),
      (l.accountGuideData, l.accountGuideDataText, Icons.privacy_tip_outlined),
    ]
        .where((article) =>
            '${article.$1} ${article.$2}'.toLowerCase().contains(_query))
        .toList();
    return _page(context, l.accountGuide, [
      TextField(
        decoration: InputDecoration(
            labelText: l.trainSearch, prefixIcon: const Icon(Icons.search)),
        onChanged: (value) =>
            setState(() => _query = value.trim().toLowerCase()),
      ),
      if (guide.isEmpty) _info(l.trainNoResults),
      for (final (title, text, icon) in guide)
        _entry(
            icon,
            title,
            () => _push<void>(
                context,
                Builder(
                    builder: (context) => _page(context, title, [
                          _info(text),
                          if (title == _l(context).accountGuideReliability)
                            _entry(
                                Icons.health_and_safety_outlined,
                                _l(context).accountDiagnostics,
                                () => _push<void>(
                                    context, const DiagnosticsPage())),
                        ])))),
    ]);
  }
}

class _SupportPage extends StatelessWidget {
  const _SupportPage();

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    return _page(context, l.accountSupport, [
      _entry(Icons.menu_book_outlined, l.accountGuide,
          () => _push<void>(context, const FieldGuidePage())),
      _entry(
          Icons.help_outline,
          l.accountTroubleshoot,
          () => _push<void>(
              context,
              Builder(
                  builder: (context) => _page(context, l.accountTroubleshoot, [
                        _info(l.accountGuideReliabilityText),
                        _info(l.accountTrainingRetention),
                        _entry(
                            Icons.watch_outlined,
                            l.accountSync,
                            () =>
                                _push<void>(context, const DevicesSyncPage())),
                        _entry(
                            Icons.health_and_safety_outlined,
                            l.accountDiagnostics,
                            () =>
                                _push<void>(context, const DiagnosticsPage())),
                      ])))),
      _entry(Icons.health_and_safety_outlined, l.accountDiagnostics,
          () => _push<void>(context, const DiagnosticsPage())),
      _value(l.accountContact, l.accountNotEstablished),
    ]);
  }
}

class _AboutPage extends StatefulWidget {
  const _AboutPage();

  @override
  State<_AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<_AboutPage> {
  late final _build = const AccountPlatform().inspect();

  @override
  Widget build(BuildContext context) {
    final l = _l(context);
    return _page(context, l.accountAbout, [
      _heading(context, 'FORREF'),
      _info(l.accountMotto),
      _info(l.accountBuilt),
      _info(l.accountMission),
      FutureBuilder(
          future: _build,
          builder: (context, snapshot) =>
              _value(l.accountVersion, _mobileVersion(l, snapshot.data))),
      _value(l.accountWatchVersion, l.accountNotEstablished),
      _entry(Icons.privacy_tip_outlined, l.accountPrivacy,
          () => _push<void>(context, const _PrivacyPage())),
      _value(l.accountLegal, l.accountNotEstablished),
      _entry(Icons.article_outlined, l.accountLicences,
          () => showLicensePage(context: context, applicationName: 'FORREF')),
      _heading(context, l.accountTitle),
      _entry(Icons.badge_outlined, l.accountProfile,
          () => _push<void>(context, const RefereeProfilePage())),
      _entry(Icons.upload_file_outlined, l.accountExport,
          () => _push<void>(context, const _PrivacyPage())),
      _entry(Icons.backup_outlined, l.accountBackup,
          () => _push<void>(context, const _BackupPage())),
      _value(l.accountLeave, l.accountRemovalPolicy),
    ]);
  }
}

String _mobileVersion(AppLocalizations l, Map<String, Object?>? values) {
  final version = values?['version'];
  if (version is! String || version.isEmpty) return l.accountNotEstablished;
  final build = values?['build'];
  return build is int ? '$version ($build)' : version;
}
