import 'package:flutter/material.dart';
import '../app_scope.dart';
import '../features/performance/performance_projection.dart';
import '../features/performance/performance_source.dart';
import 'forms.dart';
import 'metrics.dart';
import 'notes.dart';
import 'session.dart';
import 'timeline.dart';

part 'evolution.dart';

String pct(num? value) => value == null ? '—' : '${fmt(value)}%';
String intervalLabel(Phase p) =>
    '${p.label} · ${clock(p.from)} – ${clock(p.to)}';
String summary(BuildContext c, Metrics m) {
  final tr = c.tr;
  return [
    '${tr("Durată", "Duration")} ${seconds(m.span > 0 ? m.span : null)} · ${fmt(m.distance)} m · ${fmt(m.perMinute)} m/min',
    'HR ${fmt(m.mean)} bpm · min ${m.low ?? "—"} · max ${m.high ?? "—"} · ${pct(m.relative)} FCmax',
    '${tr("Viteză medie", "Average speed")} ${fmt(m.avgSpeed)} km/h · max ${fmt(m.peak)} km/h',
    'HSR ${fmt(m.highDistance)} m · VHSR ${m.edges.isEmpty ? "—" : fmt(m.distances[5])} m · Sprint ${fmt(m.sprintDistance)} m',
    '${tr("Eforturi intense / sprinturi", "Fast efforts / sprints")} ${m.fast?.length ?? "—"} / ${m.sprints?.length ?? "—"}',
    '${tr("Acoperire", "Coverage")} HR ${pct(m.heart.percent)} · GPS ${pct(m.movement.percent)} · Δt GPS ${seconds(m.movement.validMs)}',
  ].join('\n');
}

Widget title(BuildContext c, String text) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(text,
        style: Theme.of(c)
            .textTheme
            .titleLarge
            ?.copyWith(fontWeight: FontWeight.w700)));

Future<void> edit(BuildContext c, Notebook notes, String key, String heading,
    List<Item> fields, String help,
    {int? span}) async {
  if (notes.failed || notes.root == null) {
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(
        content: Text(c.tr('Stocare indisponibilă', 'Storage unavailable'))));
    return;
  }
  final initial = notes.latest(key)?.fields ?? {};
  final value = await Navigator.of(c).push<Fields>(MaterialPageRoute(
      builder: (_) => PhysicalForm(heading, fields,
          key == 'profile' ? {'date': day(DateTime.now())} : initial, help,
          span: span)));
  if (value == null || !c.mounted) return;
  if (!notes.save(key, value)) {
    ScaffoldMessenger.of(c).showSnackBar(
        SnackBar(content: Text(c.tr('Nu s-a salvat', 'Save failed'))));
  }
}

Widget profiles(BuildContext c, Notebook notes, VoidCallback reload) {
  final heading = c.tr('Referințe individuale', 'Individual references');
  return ExpansionTile(
      title: Text(heading),
      tilePadding: EdgeInsets.zero,
      children: [
        Text(c.tr(
            'Se aplică ultima evaluare datată cel târziu în ziua sesiunii. Numai FCmax măsurată și compatibilă permite zone relative.',
            'Uses the latest assessment dated on or before the session day. Only a compatible measured HRmax enables relative zones.')),
        OutlinedButton(
            onPressed: () async {
              await edit(
                  c,
                  notes,
                  'profile',
                  heading,
                  profile,
                  c.tr(
                      'Înregistrează o evaluare completă. Câmp gol = necunoscut. Înregistrările vechi se păstrează.',
                      'Record a complete snapshot. Blank means unknown. Previous records are retained.'));
              reload();
            },
            child: Text(c.tr('Adaugă evaluare', 'Add assessment'))),
        for (final r in notes.refs)
          ListTile(
              title: Text(r.fields['date']!),
              subtitle: Text(describe(c, profile, r.fields, all: true)))
      ]);
}

class PhysicalSession extends StatefulWidget {
  const PhysicalSession(this.session, {super.key, this.history});
  final Session session;
  final History? history;
  @override
  State<PhysicalSession> createState() => _SessionState();
}

class _SessionState extends State<PhysicalSession> {
  late Notebook notes;
  late Review review;
  History? history;
  Session get s => widget.session;
  int a = 0;
  late int b = !s.train && s.phases.length > 2 && s.phases[1].recovery ? 2 : 1;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    notes = Notebook(scope.storageRoot)..read();
    review = Review(s, notes);
    if (history == null) {
      history = widget.history;
      if (history == null) {
        readHistory(scope).then((h) {
          if (mounted) setState(() => history = h);
        });
      }
    }
  }

  void reload() {
    if (!mounted) return;
    notes.read();
    setState(() => review = Review(s, notes));
  }

  Widget editor(String key, String heading, List<Item> fields, String help) {
    final id = '$key/${s.key}';
    final row = notes.latest(id);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      OutlinedButton.icon(
          icon: const Icon(Icons.edit_outlined),
          label: Text(heading),
          onPressed: () async {
            await edit(context, notes, id, heading, fields, help, span: s.span);
            reload();
          }),
      if (row != null && row.fields.isNotEmpty) ...[
        Text(DateTime.fromMillisecondsSinceEpoch(row.at).toString()),
        Text(describe(context, fields, row.fields, all: true)),
      ]
    ]);
  }

  Widget quality(String label, Quality q) {
    final tr = context.tr;
    return ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text('$label · ${pct(q.percent)}'),
        subtitle: Text(
            'n = ${q.count} · Δt ${tr("median", "median")} ${seconds(q.median)}\n${tr("Valid", "Valid")} ${seconds(q.validMs)} · ${tr("Lipsă", "Missing")} ${seconds(q.span > 0 ? q.span - q.validMs : null)}'),
        children: [
          TextButton(
              onPressed: q.gaps.isEmpty
                  ? null
                  : () => openRows(context, [
                        for (final g in q.gaps)
                          (
                            at: g.from,
                            text:
                                '→ ${seconds(g.to)} · Δt ${seconds(g.to - g.from)}'
                          )
                      ]),
              child: Text('${tr("Goluri", "Gaps")} · ${q.gaps.length}'))
        ]);
  }

  Widget zones(Metrics m, bool hr) {
    final c = context;
    final limits = hr ? relativeLimits : speedLimits;
    final total = hr ? m.heart.validMs : m.movement.validMs;
    final names = c
        .tr('Staționar|Mers|Alergare ușoară|Moderată|Viteză mare|Foarte mare|Sprint',
            'Near stationary|Walking|Low running|Moderate|High speed|Very high speed|Sprint')
        .split('|');
    final times = hr ? m.hrTime : m.speedTime;
    return ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(hr
            ? c.tr('Zone puls · % FCmax', 'HR zones · % HRmax')
            : c.tr('Zone de viteză · km/h', 'Speed zones · km/h')),
        children: [
          if (hr && m.usableMax == null)
            Text(c.tr(
                'FCmax individuală necunoscută, estimată sau incompatibilă.',
                'Individual HRmax unknown, estimated or incompatible.')),
          for (var i = 0; i < limits.length; i++)
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                    '${hr ? "Z${i + 1}" : names[i]} · ${limits[i]} <= ${hr ? "% HRmax" : "v"} ${i + 1 < limits.length ? "< ${limits[i + 1]}" : ""}${hr && m.usableMax != null ? " · >=${fmt(limits[i] * m.usableMax! / 100)} bpm" : ""}'),
                subtitle: Text(total == 0 || hr && m.usableMax == null
                    ? '—'
                    : '${seconds(times[i])} · ${pct(100 * times[i] / total)}${hr ? "" : "\n${fmt(m.distances[i])} m · ${pct(ratio(100 * m.distances[i], m.distance ?? 0))}"}'))
        ]);
  }

  Widget effortList(String heading, List<Effort>? efforts) {
    return ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text('$heading · ${efforts?.length ?? "—"}'),
        children: [
          if (efforts != null && efforts.isNotEmpty)
            TextButton(
                onPressed: () => openRows(context, [
                      for (final e in efforts)
                        (
                          at: e.from,
                          text:
                              '→ ${seconds(e.to)} · ${seconds(e.to - e.from)} · ${fmt(e.meters)} m · max ${fmt(e.peak)} km/h · Δ ${seconds(e.interval)}'
                        )
                    ]),
                child: Text(
                    context.tr('Inspectează eforturile', 'Inspect efforts'))),
          if (efforts == null)
            Text(
                context.tr('Rezoluție insuficientă', 'Insufficient resolution'))
        ]);
  }

  Widget comparisons() {
    final all = review.stages.keys.toList();
    final tr = context.tr;
    if (all.length < 2) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      title(context, tr('Comparație segmente', 'Segment comparison')),
      for (final first in [true, false]) ...[
        DropdownButton<int>(
            value: first ? a : b,
            isExpanded: true,
            items: [
              for (var i = 0; i < all.length; i++)
                DropdownMenuItem(
                    value: i,
                    child: Text(
                        '${first ? "A" : "B"} · ${intervalLabel(all[i])}',
                        overflow: TextOverflow.ellipsis))
            ],
            onChanged: (v) => setState(() {
                  if (first) {
                    a = v!;
                  } else {
                    b = v!;
                  }
                })),
        Text(summary(context, review.stages[all[first ? a : b]]!)),
      ],
      Text(tr('Diferențele nu dovedesc oboseala.',
          'Differences do not establish fatigue.'))
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context, tr = c.tr, r = review, m = r.m;
    final warmup = history?.warmups[s.id];
    final previous = history?.previous(s);
    final ref = r.ref;
    final refInfo =
        ref == null ? '—' : describe(c, profile, ref.fields, all: true);
    return Scaffold(
        appBar: AppBar(title: Text(tr('Analiză fizică', 'Physical analysis'))),
        body: SafeArea(
            child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
                children: [
              Text(s.train ? 'TRAIN' : 'OFFICIATE',
                  style: Theme.of(c).textTheme.labelLarge),
              title(c, s.name),
              SelectableText(s.id),
              if (s.start == null && s.nominalDate != null)
                Text(day(s.nominalDate!)),
              Text(s.start == null
                  ? tr('Ora de start necunoscută', 'Start time unknown')
                  : s.date.toString()),
              if (notes.failed)
                Text(tr('Datele locale suplimentare sunt indisponibile',
                    'Additional local data unavailable')),
              if (s.span <= 0 ||
                  !s.complete ||
                  s.partial ||
                  m.heart.validMs < s.span ||
                  m.movement.validMs < s.span)
                Text(
                    tr('Date parțiale sau indisponibile',
                        'Partial or unavailable data'),
                    style: TextStyle(color: Theme.of(c).colorScheme.error)),
              Text(
                  '${tr("Durată fizică", "Physical elapsed")} ${s.span > 0 ? seconds(s.span) : "—"} · ${s.train ? tr("Activ", "Active") : tr("Oficial", "Official")} ${seconds(s.active)} · ${tr("Recuperare", "Recovery")} ${seconds(s.recoveryMs)}'),
              Text(
                  '${tr("De la sesiunea anterioară", "Since prior session")} · ${seconds(previous)}'),
              if (s.role != null || s.level != null)
                Text('${s.role ?? "—"} · ${s.level ?? "—"}'),
              Card(
                  child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(summary(c, m)))),
              Text(tr(
                  'Viteză medie și m/min pe timpul GPS admis. Media pulsului este ponderată temporal. Procentele folosesc numai acoperirea validă.',
                  'Mean speed and m/min use admitted GPS time. HR is time-weighted. Percentages use only valid coverage.')),
              if (s.aggregate != null || s.trainingSummary != null)
                Text(
                    '${tr("Rezumat ceas · distanță, puls mediu pe eșantioane, maxim", "Watch summary · distance, sample mean and maximum HR")}\n${fmt(s.aggregate?.meters ?? s.trainingSummary?.distanceMeters)} m · ${s.aggregate?.bpm ?? s.trainingSummary?.hrAvg ?? "—"} / ${s.aggregate?.high ?? s.trainingSummary?.hrMax ?? "—"} bpm'),
              Text(
                  'RPE ${fmt(r.rpe?.value("rpe"))} · ${tr("Încărcare", "Load")} ${fmt(r.rpe?.load(s))} AU'),
              editor(
                  'rpe',
                  tr('Efort perceput', 'Perceived exertion'),
                  exertion,
                  tr('0 = fără efort, 10 = efort maxim. Câmp gol = necunoscut. AU = RPE global × durata fizică totală în minute, inclusiv pauzele.',
                      '0 = no exertion, 10 = maximal effort. Blank means unknown. AU = overall RPE × elapsed minutes including breaks.')),
              editor(
                  'context',
                  tr('Contextul sesiunii', 'Session context'),
                  conditions,
                  tr('Opțional. 0 = minim, 10 = maxim. Raportează starea anterioară sesiunii.',
                      'Optional. 0 = lowest, 10 = highest. Report pre-session status.')),
              if (s.train) ...[
                Text(r.protocol ??
                    tr('Antrenament obișnuit', 'Regular training')),
                editor(
                    'test',
                    tr('Evaluare standardizată', 'Standardized assessment'),
                    assessment,
                    tr('Doar protocol extern cunoscut. Interval de evaluare în secunde de la start.',
                        'Known external protocols only. Evaluation interval in seconds from start.')),
                if (r.evaluation != null) Text(summary(c, r.evaluation!))
              ],
              ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(tr('Referință aplicată', 'Applied reference')),
                  children: [Text(refInfo)]),
              profiles(c, notes, reload),
              title(c, tr('Răspuns fiziologic', 'Physiological response')),
              Timeline(m),
              zones(m, true),
              zones(m, false),
              Text(tr(
                  'HSR 15–<19,8 · VHSR 19,8–<25,2 · Sprint >=25,2 km/h. Praguri descriptive, neindividualizate. Efort >=2 s, intervale GPS <=3 s.',
                  'HSR 15–<19.8 · VHSR 19.8–<25.2 · Sprint >=25.2 km/h. Descriptive, non-individual thresholds. Effort >=2 s, GPS intervals <=3 s.')),
              effortList('>=15 km/h', m.fast),
              effortList('>=25.2 km/h', m.sprints),
              Text(
                  '${tr("Pauză medie între eforturi >=15 km/h", "Mean interval between efforts >=15 km/h")} · ${seconds(m.interval)}'),
              title(c, tr('Faze și recuperare', 'Stages and recovery')),
              if (!s.train)
                ListTile(
                    title: Text(tr('Încălzire', 'Warm-up')),
                    subtitle: Text(warmup?.name ?? '—'),
                    onTap: warmup == null
                        ? null
                        : () => Navigator.of(c).push(MaterialPageRoute<void>(
                            builder: (_) =>
                                PhysicalSession(warmup, history: history)))),
              if (!s.train)
                Text(tr(
                    'AT = timp adițional. ET = prelungiri. Recuperare după meci · —',
                    'AT = added time. ET = extra time. Post-match recovery · —')),
              for (final p in review.stages.keys)
                ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(intervalLabel(p)),
                    children: [
                      Text(
                          '${s.train ? tr("Activ", "Active") : tr("Oficial", "Official")} · ${seconds(p.official)}'),
                      if (!p.complete)
                        Text(tr('Etapă incompletă', 'Incomplete stage')),
                      Text(summary(c, review.stages[p]!)),
                    ]),
              comparisons(),
              for (final h in r.recoveries)
                ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text('HRR · ${intervalLabel(h.phase)}'),
                    subtitle: Text(
                        '${!s.train ? tr("Meci · necontrolat", "Match · uncontrolled") : r.protocol ?? tr("Antrenament", "Training")} · ${h.interrupted ? tr("Întreruptă", "Interrupted") : conditions.last.show(c, r.recoveryContext(h.phase))}'),
                    children: [
                      Text(
                          '${seconds(h.phase.duration)} · ${fmt(r.stages[h.phase]?.avgSpeed)} km/h'),
                      for (final k in [0, 30, 60, 120])
                        Text(
                            '$k s · ${h.points[k]?.bpm ?? "—"} bpm · t ${seconds(h.points[k]?.ms)}${k == 0 ? "" : " · Δ ${h.reduction(k) ?? "—"} bpm"}'),
                      editor(
                          'recovery/${h.phase.from}-${h.phase.to}',
                          tr('Contextul recuperării', 'Recovery context'),
                          [conditions.last],
                          tr('Doar pentru acest interval. Are prioritate față de contextul sesiunii.',
                              'Overrides session context for this interval only.')),
                      Timeline(r.stages[h.phase]!),
                    ]),
              if (r.recoveries.isEmpty)
                Text(tr(
                    'Recuperare neidentificată', 'No identifiable recovery')),
              title(c, tr('Calitatea datelor', 'Data quality')),
              Text('$definition · Zepp OS · ${r.source}'),
              Text(
                  '${tr("Marcă / model sau cod Zepp", "Brand / model or Zepp code")} · ${s.brand ?? '—'} / ${s.device.isEmpty ? "—" : s.device}'),
              Text(tr(
                  'Observații la recepție. Valorile afișate sunt derivate din citiri disponibile. Pragul GPS de 4 m limitează măsurarea staționării și a mersului lent.',
                  'Receipt timestamps. Metrics derive from available readings. The 4 m GPS filter limits assessment of stationary periods and slow walking.')),
              Text(tr(
                  'Puls optic · FCmax de referință separată de maximul observat. GPS · distanță și viteză derivate. Precizie numerică necunoscută. Accelerație și decelerație nesuportate în toate segmentele.',
                  'Optical HR · reference HRmax separate from observed maximum. GPS · derived distance and speed. Numeric accuracy unknown. Acceleration and deceleration unsupported in every segment.')),
              if (s.legacy)
                Text(tr(
                    'Istoric · traseu compactat sau agregate pe minut. Nu combina cu măsurătorile noi.',
                    'Legacy · compacted track or minute aggregates. Do not pool with new recordings.')),
              Text(
                  '${tr("Sateliți folosiți", "Satellites used")} · ${s.satellites ?? "—"}'),
              quality('HR', m.heart),
              quality('GPS', m.movement),
              if (s.track?.hasFixes == true)
                TextButton(
                    onPressed: () => openRows(c, [
                          for (final segment in s.track!.segments)
                            for (final p in segment)
                              (
                                at: p.time,
                                text: '${p.latitude}°, ${p.longitude}°'
                              )
                        ]),
                    child: Text(tr('Coordonate GPS', 'GPS coordinates'))),
              Text(tr(
                  'Puls · intervale <=5 s. HRR · observație la final cu cel mult 2 s înainte, apoi cel mult 2 s după reper. Fără interpolare peste goluri.',
                  'HR · intervals <=5 s. HRR · up to 2 s before exercise ends, then at most 2 s after each target. No interpolation across gaps.'))
            ])));
  }
}
