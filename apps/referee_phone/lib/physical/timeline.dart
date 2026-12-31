import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'forms.dart';
import 'metrics.dart';

String fmt(num? n, [int digits = 1]) =>
    n == null ? '—' : n.toStringAsFixed(digits);
String seconds(num? ms) => ms == null ? '—' : '${fmt(ms / 1000, 3)} s';
String clock(int ms) =>
    '${(ms ~/ 60000).toString().padLeft(2, '0')}:${(ms ~/ 1000 % 60).toString().padLeft(2, '0')}';
typedef Reading = ({int at, String text});

class Timeline extends StatefulWidget {
  const Timeline(this.m, {super.key});
  final Metrics m;
  @override
  State<Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<Timeline> {
  late List<Reading> data;
  int i = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(Timeline old) {
    super.didUpdateWidget(old);
    if (widget.m != old.m) load();
  }

  void load() {
    final m = widget.m;
    i = 0;
    data = [
      for (final b in m.session.beats)
        if (b.ms >= m.from && b.ms <= m.to) (at: b.ms, text: 'HR ${b.bpm} bpm')
    ];
    double cumulative = 0;
    for (final e in m.edges) {
      cumulative += e.cm / 100;
      data.add((
        at: e.to,
        text:
            '${fmt(speed(e), 2)} km/h · Total ${fmt(cumulative, 2)} m · Δt ${seconds(e.to - e.from)}'
      ));
    }
    data.sort((a, b) => a.at.compareTo(b.at));
  }

  void selectAt(double f) {
    final t = widget.m.from + f * widget.m.span;
    var l = 0, r = data.length - 1;
    while (l < r) {
      final mid = (l + r) ~/ 2;
      if (data[mid].at < t) {
        l = mid + 1;
      } else {
        r = mid;
      }
    }
    if (l > 0 && t - data[l - 1].at < data[l].at - t) l--;
    setState(() => i = l);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    if (data.isEmpty || m.span <= 0) {
      return Text(context.tr('Serii indisponibile', 'Series unavailable'));
    }
    final color = Theme.of(context).colorScheme;
    final cursor = (data[i].at - m.from) / m.span;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(context.tr(
          'Puls · bpm   /   Viteză · km/h   /   Total distanță observată · m',
          'HR · bpm   /   Speed · km/h   /   Total observed distance · m')),
      Text(context.tr(
          'Bare colorate · eforturi >=15 km/h. Linii verticale · faze. Atinge graficul pentru observația cea mai apropiată.',
          'Shading · efforts >=15 km/h. Vertical lines · stages. Tap for the nearest observation.')),
      const SizedBox(height: 8),
      LayoutBuilder(
          builder: (c, b) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => selectAt(d.localPosition.dx / b.maxWidth),
              onHorizontalDragUpdate: (d) =>
                  selectAt(d.localPosition.dx / b.maxWidth),
              child: Stack(children: [
                RepaintBoundary(
                    child: CustomPaint(
                        size: Size(b.maxWidth, 270), painter: _Plot(m, color))),
                Positioned(
                    left: (b.maxWidth - 1) * cursor,
                    top: 0,
                    bottom: 0,
                    child: Container(width: 1, color: color.onSurface))
              ]))),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(clock(m.from)),
        const Text('min:s'),
        Text(clock(m.to))
      ]),
      Text('${seconds(data[i].at)} · ${data[i].text}'),
      Row(children: [
        IconButton(
            onPressed: i == 0 ? null : () => setState(() => i--),
            icon: const Icon(Icons.chevron_left),
            tooltip: context.tr('Anterior', 'Previous')),
        Expanded(
            child: TextButton(
                onPressed: () => openRows(context, data),
                child: Text('${i + 1} / ${data.length}'))),
        IconButton(
            onPressed: i == data.length - 1 ? null : () => setState(() => i++),
            icon: const Icon(Icons.chevron_right),
            tooltip: context.tr('Următor', 'Next'))
      ])
    ]);
  }
}

void openRows(BuildContext c, List<Reading> data) {
  Navigator.of(c).push(MaterialPageRoute<void>(
      builder: (context) => Scaffold(
          appBar: AppBar(
              title: Text(context.tr(
                  'Observații · timp scurs', 'Observations · elapsed'))),
          body: ListView.builder(
              itemCount: data.length,
              itemBuilder: (_, i) => ListTile(
                  title: Text(seconds(data[i].at)),
                  subtitle: Text(data[i].text))))));
}

class _Plot extends CustomPainter {
  _Plot(this.m, this.colors);
  final Metrics m;
  final ColorScheme colors;
  @override
  bool shouldRepaint(_Plot old) => old.m != m || old.colors != colors;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..strokeWidth = 1.5;
    final w = size.width;
    double x(int t) => w * (t - m.from) / m.span;
    final limit = math.max(1, (m.distance ?? 0).ceil());
    for (final e in m.fast ?? <Effort>[]) {
      canvas.drawRect(Rect.fromLTRB(x(e.from), 0, x(e.to), 270),
          paint..color = colors.tertiary.withValues(alpha: .14));
    }
    for (final p in m.session.phases) {
      if (p.from <= m.from || p.from >= m.to) continue;
      canvas.drawLine(Offset(x(p.from), 0), Offset(x(p.from), 270),
          paint..color = colors.outlineVariant);
    }
    for (var k = 0; k < 3; k++) {
      final base = k * 90.0;
      final label = ['230 bpm', '44 km/h', '$limit m'][k];
      final t = TextPainter(
          text: TextSpan(
              text: label,
              style: TextStyle(
                  fontFamily: 'FORREFOverviewInter',
                  color: colors.onSurface,
                  fontSize: 11)),
          textDirection: TextDirection.ltr)
        ..layout();
      t.paint(canvas, Offset(0, base));
      t.dispose();
      canvas.drawLine(Offset(0, base + 86), Offset(w, base + 86),
          paint..color = colors.outlineVariant);
    }
    double y(double bpm) => 86 - 70 * bpm / 230;
    if (m.mean != null) {
      canvas.drawLine(Offset(0, y(m.mean!)), Offset(w, y(m.mean!)),
          paint..color = colors.outline);
    }
    Offset? prev;
    int? last;
    for (final b in m.session.beats) {
      if (b.ms < m.from || b.ms > m.to) continue;
      final point = Offset(x(b.ms), y(b.bpm.toDouble()));
      paint.color = colors.error;
      if (prev != null &&
          b.ms - last! <= heartGap &&
          !m.session.stopped(last, b.ms)) {
        canvas.drawLine(prev, Offset(point.dx, prev.dy), paint);
        canvas.drawLine(Offset(point.dx, prev.dy), point, paint);
      }
      canvas.drawCircle(point, 1, paint);
      prev = point;
      last = b.ms;
    }
    double meters = 0;
    for (final e in m.edges) {
      final level = 176 - 70 * speed(e) / 44;
      canvas.drawLine(Offset(x(e.from), level), Offset(x(e.to), level),
          paint..color = colors.primary);
      final next = meters + e.cm / 100;
      canvas.drawLine(
          Offset(x(e.from), 266 - 70 * meters / limit),
          Offset(x(e.to), 266 - 70 * next / limit),
          paint..color = colors.tertiary);
      meters = next;
    }
  }
}
