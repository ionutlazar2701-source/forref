part of 'pages.dart';

class History {
  History(this.sessions, this.warmups, this.partial);
  final List<Session> sessions;
  final Map<String, Session> warmups;
  final bool partial;
  int? previous(Session s) {
    if (s.start == null || partial) return null;
    final ends = sessions
        .where((e) =>
            e.key != s.key &&
            e.start != null &&
            e.span > 0 &&
            e.start! + e.span <= s.start!)
        .map((e) => e.start! + e.span);
    if (ends.isEmpty) return null;
    return s.start! - ends.reduce((a, b) => a > b ? a : b);
  }
}

Future<History> readHistory(AppScope scope) async {
  try {
    final snapshot = await PerformanceSource(scope).load();
    final list = <String, Session>{}, warm = <String, Session>{};
    final links = snapshot.warmups?.values.toSet() ?? <String>{};
    var partial = snapshot.matches == null ||
        snapshot.training == null ||
        snapshot.matchesPartiallyRead ||
        snapshot.warmups == null;
    for (final record in snapshot.training ?? <TrainingEvidence>[]) {
      final r = record.recording;
      if (links.contains(r.id) || r.execution['warmup'] != null) continue;
      try {
        final s = Session.training(r);
        list[s.key] = s;
      } on Object {
        partial = true;
      }
    }
    for (final match in snapshot.matches ?? <MatchEvidence>[]) {
      try {
        final s = Session.match(match.id,
            '${match.homeName ?? "—"} – ${match.awayName ?? "—"}', match.report,
            date: match.date, level: match.competition, role: match.role.name);
        list[s.key] = s;
        final w = snapshot.warmupFor(match.id);
        if (w != null) warm[match.id] = Session.training(w.recording);
      } on Object {
        partial = true;
      }
    }
    return History(
        list.values.toList()
          ..sort((a, b) => (b.start ?? 0).compareTo(a.start ?? 0)),
        warm,
        partial);
  } on Object {
    return History([], {}, true);
  }
}

class EvolutionButton extends StatelessWidget {
  const EvolutionButton(this.season, {super.key});
  final PerformanceRange? season;
  @override
  Widget build(BuildContext context) => IconButton(
      icon: const Icon(Icons.monitor_heart_outlined),
      tooltip: context.tr('Evoluție fizică', 'Physical evolution'),
      onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => EvolutionPage(season))));
}

double? observed(Iterable<num?> values) {
  final known = values.whereType<num>();
  return known.isEmpty ? null : known.fold<double>(0, (sum, v) => sum + v);
}

class EvolutionPage extends StatefulWidget {
  const EvolutionPage(this.season, {super.key});
  final PerformanceRange? season;
  @override
  State<EvolutionPage> createState() => _EvolutionState();
}

class _EvolutionState extends State<EvolutionPage> {
  int days = 28;
  String mode = 'all';
  String? protocol;
  History? history;
  late Notebook notes;
  List<Review> rows = [];
  PerformanceRange? custom;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final scope = AppScope.of(context);
      notes = Notebook(scope.storageRoot);
      history = await readHistory(scope);
      reload();
    });
  }

  void reload() {
    if (!mounted) return;
    notes.read();
    setState(() {
      rows = [for (final s in history!.sessions) Review(s, notes)];
      if (!rows.any((r) => r.protocol == protocol)) protocol = null;
    });
  }

  Future<void> period(int? value) async {
    if (value == null) return;
    if (value == -1) {
      final range = await showDateRangePicker(
          context: context,
          firstDate: DateTime(1970),
          lastDate: DateTime.now());
      if (range == null || !mounted) return;
      custom = PerformanceRange(range.start, range.end);
    }
    setState(() => days = value);
  }

  Widget table(List<String> labels, List<List<String>> values) {
    return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(columnSpacing: 18, horizontalMargin: 8, columns: [
          for (final s in labels) DataColumn(label: Text(s))
        ], rows: [
          for (final row in values)
            DataRow(cells: [for (final value in row) DataCell(Text(value))])
        ]));
  }

  Widget weekly(String monday, List<Review> week) {
    final tr = context.tr;
    String sum(num? Function(Review) get, String unit) {
      final items = week.map(get).whereType<num>().toList();
      return '${fmt(observed(items))} $unit · n=${items.length}/${week.length}';
    }

    final times = week.map((r) => r.m.qualified
        ? r.m.edges
            .where((e) => e.to - e.from <= effortGap)
            .fold<int>(0, (a, e) => a + e.to - e.from)
        : null);
    final mins = observed(times);
    final efforts = observed(week.map((r) => r.m.fast?.length));
    final zoneRows = week.where((r) => r.m.relative != null);
    return ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(monday),
        subtitle: Text(
            'TRAIN ${week.where((r) => r.s.train).length} · OFFICIATE ${week.where((r) => !r.s.train).length}'),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              '${tr("Timp activ", "Active time")} · ${sum((r) => r.s.active == null ? null : r.s.active! / 60000, "min")}'),
          Text('GPS · ${sum((r) => r.m.distance, "m")}'),
          Text('HSR · ${sum((r) => r.m.highDistance, "m")}'),
          Text('Sprint · ${sum((r) => r.m.sprintDistance, "m")}'),
          Text(
              '>=15 km/h · ${sum((r) => r.m.fast?.length, "")} · ${fmt(ratio(efforts, (mins ?? 0) / 3600000))}/h GPS'),
          Text('RPE · ${sum((r) => r.rpe?.load(r.s), "AU")}'),
          Text('HR · n=${zoneRows.length} · ${[
            for (final i in relativeLimits.indexed)
              "Z${i.$1 + 1} ${fmt(observed(zoneRows.map((r) => r.m.hrTime[i.$1] / 1000)))} s"
          ].join(" · ")}'),
          for (final r in week)
            Text(
                '${day(r.s.date!)} · FCmax ${fmt(r.m.usableMax)} · HR ${pct(r.m.heart.percent)} · GPS ${pct(r.m.movement.percent)}')
        ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context, tr = c.tr;
    final today = calendarDay(DateTime.now());
    final range = days == -1
        ? custom
        : days == 0
            ? widget.season
            : PerformanceRange(today.subtract(Duration(days: days - 1)), today);
    final h = history;
    final selected = rows
        .where((r) =>
            (mode == 'all' || r.s.train == (mode == 'train')) &&
            (protocol == null || protocol == r.protocol) &&
            r.s.date != null &&
            range?.includes(r.s.date!) == true)
        .toList();
    final groups = <String, Map<String, List<Review>>>{};
    for (final r in selected) {
      final monday = day(PerformanceRange.currentWeek(r.s.date!).first);
      final source = r.s.device.isEmpty ? '${r.source} · ${r.s.id}' : r.source;
      final group = groups.putIfAbsent(source, () => {});
      group.putIfAbsent(monday, () => []).add(r);
    }
    final tests = selected.where((r) => r.protocol != null).toList();
    final refs = h == null
        ? <Observation>[]
        : notes.refs
            .where((v) =>
                range?.includes(DateTime.parse(v.fields['date']!)) == true)
            .toList()
      ..sort((a, b) => b.fields['date']!.compareTo(a.fields['date']!));
    return Scaffold(
        appBar:
            AppBar(title: Text(tr('Evoluție fizică', 'Physical evolution'))),
        body: h == null
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                    children: [
                    if (h.partial || notes.failed)
                      Text(tr('Istoric parțial sau indisponibil',
                          'History partial or unavailable')),
                    profiles(c, notes, reload),
                    DropdownButton<int>(
                        isExpanded: true,
                        value: days,
                        items: [
                          for (final d in [7, 28, 90])
                            DropdownMenuItem(
                                value: d,
                                child: Text('$d ${tr("zile", "days")}')),
                          DropdownMenuItem(
                              value: 0,
                              child:
                                  Text(tr('Sezon curent', 'Current season'))),
                          DropdownMenuItem(
                              value: -1,
                              child: Text(
                                  tr('Interval personalizat', 'Custom range')))
                        ],
                        onChanged: period),
                    Text(range == null
                        ? tr('Definește sezonul în Performance',
                            'Define your season in Performance')
                        : '${day(range.first)} – ${day(range.last)}'),
                    Wrap(spacing: 8, children: [
                      for (final code in ['all', 'train', 'officiate'])
                        ChoiceChip(
                            label: Text(code == 'all'
                                ? tr('Toate', 'All')
                                : code.toUpperCase()),
                            selected: mode == code,
                            onSelected: (_) => setState(() {
                                  mode = code;
                                  if (code == 'officiate') protocol = null;
                                }))
                    ]),
                    if (mode != 'officiate')
                      DropdownButton<String>(
                          isExpanded: true,
                          value: protocol ?? '',
                          items: [
                            DropdownMenuItem(
                                value: '',
                                child: Text(tr(
                                    'Toate protocoalele și activitățile',
                                    'All protocols and activities'))),
                            for (final id in rows
                                .map((r) => r.protocol)
                                .whereType<String>()
                                .toSet())
                              DropdownMenuItem(
                                  value: id,
                                  child:
                                      Text(id, overflow: TextOverflow.ellipsis))
                          ],
                          onChanged: (v) =>
                              setState(() => protocol = v == '' ? null : v)),
                    title(c, 'n = ${selected.length} · $definition'),
                    Text(selected.length < 2
                        ? tr('Date insuficiente pentru o tendință.',
                            'Insufficient observations for a trend.')
                        : tr(
                            'Comparații descriptive. Echivalența științifică nu este confirmată. Verifică dispozitivul, protocolul, referința, acoperirea și condițiile.',
                            'Descriptive comparisons. Scientific equivalence is unconfirmed. Check device, protocol, reference, coverage and conditions.')),
                    Text(
                        '${tr("Durată fizică totală", "Total physical duration")} · ${fmt(observed(selected.map((r) => r.s.span > 0 ? r.s.span / 60000 : null)))} min · n=${selected.where((r) => r.s.span > 0).length}'),
                    if (selected.isNotEmpty)
                      table([
                        tr('Dată', 'Date'),
                        tr('Sesiune', 'Session'),
                        tr('Sursă', 'Source'),
                        tr('Referință', 'Reference'),
                        'FCmax',
                        'HRR60 bpm',
                        'RPE',
                        'AU',
                        'max km/h',
                        'm/min',
                        'HSR m',
                        '>=15/h',
                        'HR bpm',
                        'H1 m/min',
                        'H2 m/min',
                        'HR %',
                        'GPS %'
                      ], [
                        for (final r in selected)
                          [
                            day(r.s.date!),
                            r.s.name,
                            r.source,
                            r.ref?.fields['date'] ?? '—',
                            fmt(r.m.usableMax),
                            r.recoveries.isEmpty
                                ? '—'
                                : r.recoveries
                                    .map((h) => h.reduction(60) ?? '—')
                                    .join(' / '),
                            fmt(r.rpe?.value('rpe')),
                            fmt(r.rpe?.load(r.s)),
                            fmt(r.m.peak),
                            fmt(r.m.perMinute),
                            fmt(r.m.highDistance),
                            fmt(ratio(
                                r.m.fast?.length, r.m.effortMs / 3600000)),
                            fmt(r.m.mean),
                            for (final label in ['H1', 'H2'])
                              fmt(r.s.train
                                  ? null
                                  : r.stages.entries
                                      .where((e) => e.key.label == label)
                                      .firstOrNull
                                      ?.value
                                      .perMinute),
                            pct(r.m.heart.percent),
                            pct(r.m.movement.percent)
                          ]
                      ]),
                    if (refs.isNotEmpty)
                      table([
                        tr('Dată', 'Date'),
                        tr('Repaus · bpm', 'Rest · bpm'),
                        tr('Origine', 'Origin')
                      ], [
                        for (final row in refs)
                          [
                            row.fields['date']!,
                            fmt(row.value('rest')),
                            row.fields['restSource'] ?? '—'
                          ]
                      ]),
                    if (tests.isNotEmpty) ...[
                      Text(tr(
                          'Aceeași versiune de protocol nu garantează condiții egale. Rezultatele sunt declarate de utilizator.',
                          'The same protocol version does not guarantee equivalent conditions. Outcomes are user-reported.')),
                      if (protocol != null)
                        Text(
                            '${tr("Prescripții distincte", "Distinct prescriptions")} · ${tests.map((r) => r.test["intensity"]).toSet().length} · '
                            '${tr("Contexte distincte, inclusiv date lipsă", "Distinct contexts, including missing data")} · ${tests.map((r) => r.conditionKey).toSet().length}'),
                      title(
                          c,
                          tr('Evaluări · interval definit',
                              'Tests · defined interval')),
                      table([
                        tr('Dată', 'Date'),
                        'Protocol',
                        tr('Prescris', 'Target'),
                        tr('Realizat', 'Actual'),
                        tr('Finalizare', 'Completion'),
                        tr('Interval · s', 'Interval · s'),
                        'Δt s',
                        'HR %',
                        'GPS %',
                        'HR bpm',
                        'km/h',
                        'HRR30/60/120 bpm',
                        tr('Rezultat declarat', 'Reported result'),
                        tr('Validare', 'Validation')
                      ], [
                        for (final r in tests)
                          [
                            day(r.s.date!),
                            r.protocol!,
                            r.test['intensity'] ?? '—',
                            r.test['actual'] ?? '—',
                            r.test['status'] ?? '—',
                            '${r.test["from"]} – ${r.test["to"]}',
                            seconds(r.evaluation?.span),
                            pct(r.evaluation?.heart.percent),
                            pct(r.evaluation?.movement.percent),
                            fmt(r.evaluation?.mean),
                            fmt(r.evaluation?.avgSpeed),
                            r.recoveries.isEmpty
                                ? '—'
                                : r.recoveries
                                    .map((h) => [30, 60, 120]
                                        .map((k) => h.reduction(k) ?? '—')
                                        .join('/'))
                                    .join(' · '),
                            r.test['outcome'] ?? '—',
                            r.test['validator'] ?? '—'
                          ]
                      ])
                    ],
                    title(
                        c,
                        tr('Săptămâni · luni–duminică',
                            'Weeks · Monday–Sunday')),
                    Text(tr(
                        'Sume observate, inclusiv săptămâni parțiale. Sursele necunoscute sunt separate.',
                        'Observed totals, including partial weeks. Unknown sources are kept separate.')),
                    for (final g in groups.entries) ...[
                      Text(g.key),
                      for (final w in g.value.entries) weekly(w.key, w.value)
                    ],
                    title(c,
                        tr('Sesiuni și condiții', 'Sessions and conditions')),
                    for (final r in selected)
                      ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${day(r.s.date!)} · ${r.s.name}'),
                          subtitle: Text([
                            r.source,
                            if (r.protocol != null) r.protocol!,
                            'FCmax ${fmt(r.m.usableMax)} · ${r.ref?.fields["date"] ?? "—"}',
                            describe(c, conditions, r.context, all: true),
                            for (final h in r.recoveries)
                              '${intervalLabel(h.phase)} · ${conditions.last.show(c, r.recoveryContext(h.phase))}',
                            if (r.s.role != null) r.s.role!,
                            if (r.s.level != null) r.s.level!,
                            if (r.recoveries.isNotEmpty)
                              'HRR60 · ${r.recoveries.map((v) => v.reduction(60) ?? "—").join(" / ")} bpm'
                          ].where((v) => v.isNotEmpty).join('\n')),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            await Navigator.of(c).push(MaterialPageRoute<void>(
                                builder: (_) =>
                                    PhysicalSession(r.s, history: h)));
                            reload();
                          }),
                  ])));
  }
}
