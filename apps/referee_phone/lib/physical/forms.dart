import 'package:flutter/material.dart';
import 'notes.dart';

extension PhysicalLabels on BuildContext {
  String tr(String ro, String en) =>
      Localizations.localeOf(this).languageCode == 'ro' ? ro : en;
}

class Item {
  const Item(this.key, this.ro, this.en,
      {this.range, this.options, this.required = false});
  final String key, ro, en;
  final (num, num)? range;
  final Map<String, (String, String)>? options;
  final bool required;
  String label(BuildContext c) => c.tr(ro, en);
  String show(BuildContext c, String? v) {
    final t = options?[v];
    return t == null ? v ?? '—' : c.tr(t.$1, t.$2);
  }
}

const origin = {
  'measured': ('Măsurat', 'Measured'),
  'estimated': ('Estimat', 'Estimated'),
  'unknown': ('Necunoscut', 'Unknown')
};
const role = Item('role', 'Rol', 'Role', options: {
  'main': ('Central', 'Main'),
  'assistant': ('Asistent', 'Assistant'),
  'other': ('Alt rol', 'Other')
});
const level = Item('level', 'Nivel competițional', 'Competition level');
const profile = [
  Item('date', 'Data evaluării · AAAA-LL-ZZ', 'Assessment date · YYYY-MM-DD',
      required: true),
  Item('age', 'Vârstă · ani', 'Age · years', range: (1, 120)),
  Item('kg', 'Masă · kg', 'Body mass · kg', range: (1, 500)),
  Item('kgSource', 'Origine masă', 'Mass source', options: origin),
  Item('cm', 'Înălțime · cm', 'Height · cm', range: (1, 300)),
  Item('cmSource', 'Origine înălțime', 'Height source', options: origin),
  Item('rest', 'Puls în repaus · bpm', 'Resting HR · bpm', range: (1, 230)),
  Item('restSource', 'Origine puls în repaus', 'Resting HR source',
      options: origin),
  Item('hrMax', 'FCmax individual · bpm', 'Individual HRmax · bpm',
      range: (1, 250)),
  Item('hrMaxSource', 'Origine FCmax', 'HRmax source', options: origin),
  Item('vMax', 'Viteză maximă individuală · km/h',
      'Individual maximum speed · km/h',
      range: (1, 60)),
  Item('vMaxSource', 'Origine viteză', 'Speed source', options: origin),
  role,
  level
];
const exertion = [
  Item('rpe', 'Efort global · RPE', 'Overall exertion · RPE', range: (0, 10)),
  Item('breathing', 'Efort respirator', 'Respiratory exertion', range: (0, 10)),
  Item('muscle', 'Efort muscular', 'Muscular exertion', range: (0, 10))
];
const conditions = [
  Item('objective', 'Obiectiv', 'Objective'),
  Item('type', 'Tip antrenament', 'Training type'),
  role,
  level,
  Item('temp', 'Temperatură · °C', 'Temperature · °C', range: (-100, 100)),
  Item('humidity', 'Umiditate · %', 'Relative humidity · %', range: (0, 100)),
  Item('surface', 'Suprafață', 'Surface'),
  Item('environment', 'Mediu', 'Environment', options: {
    'indoor': ('Interior', 'Indoor'),
    'outdoor': ('Exterior', 'Outdoor')
  }),
  Item('fatigue', 'Oboseală înainte · 0–10', 'Pre-session fatigue · 0–10',
      range: (0, 10)),
  Item('readiness', 'Recuperare înainte · 0–10', 'Pre-session recovery · 0–10',
      range: (0, 10)),
  Item('sleep', 'Calitatea somnului · 0–10', 'Sleep quality · 0–10',
      range: (0, 10)),
  Item('recovery', 'Recuperare în sesiune', 'Within-session recovery',
      options: {
        'passive': ('Pasivă', 'Passive'),
        'active': ('Activă', 'Active'),
        'interrupted': ('Întreruptă', 'Interrupted'),
        'unknown': ('Necunoscută', 'Unknown')
      })
];
const assessment = [
  Item('protocol', 'Identificator protocol', 'Protocol ID', required: true),
  Item('version', 'Versiune protocol', 'Protocol version', required: true),
  Item('intensity', 'Intensitate prescrisă și unitate',
      'Prescribed intensity and unit',
      required: true),
  Item('actual', 'Intensitate realizată și unitate',
      'Actual intensity and unit'),
  Item('from', 'Început evaluare · s', 'Evaluation start · s',
      range: (0, 86400), required: true),
  Item('to', 'Final evaluare · s', 'Evaluation end · s',
      range: (0, 86400), required: true),
  Item('status', 'Finalizare protocol', 'Protocol completion',
      options: {
        'complete': ('Complet', 'Complete'),
        'partial': ('Incomplet', 'Incomplete'),
        'unknown': ('Necunoscut', 'Unknown')
      },
      required: true),
  Item('outcome', 'Rezultat și unitate', 'Outcome and unit'),
  Item('validator', 'Validat de / referință', 'Validated by / reference')
];
String describe(BuildContext c, List<Item> items, Fields data,
        {bool all = false}) =>
    [
      for (final i in items)
        if (all || data.containsKey(i.key))
          '${i.label(c)} · ${i.show(c, data[i.key])}'
    ].join('\n');

class PhysicalForm extends StatefulWidget {
  const PhysicalForm(this.title, this.fields, this.initial, this.help,
      {this.span, super.key});
  final String title, help;
  final List<Item> fields;
  final Fields initial;
  final int? span;
  @override
  State<PhysicalForm> createState() => _PhysicalFormState();
}

class _PhysicalFormState extends State<PhysicalForm> {
  final form = GlobalKey<FormState>();
  late final values = Fields.of(widget.initial);
  void change(Item item, String? raw) {
    var v = raw?.trim() ?? '';
    if (item.range != null) v = v.replaceAll(',', '.');
    if (v.isEmpty) {
      values.remove(item.key);
    } else {
      values[item.key] = v;
    }
  }

  String? validate(Item item) {
    final v = values[item.key],
        bad = context.tr('Verifică valoarea', 'Check this value');
    if (v == null) return item.required ? bad : null;
    if (item.key == 'date') {
      final d = DateTime.tryParse(v);
      if (d == null || day(d) != v || d.isAfter(DateTime.now())) return bad;
    }
    if (item.range case (final min, final max)) {
      final number = double.tryParse(v);
      if (number == null || !number.isFinite || number < min || number > max) {
        return '$min – $max';
      }
      if (item.key == 'to' &&
          (number <= (double.tryParse(values['from'] ?? '') ?? 0) ||
              number * 1000 > widget.span!)) {
        return bad;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
          child: Form(
              key: form,
              child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(widget.help),
                        for (final i in widget.fields)
                          Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: i.options == null
                                  ? TextFormField(
                                      initialValue: values[i.key],
                                      maxLength: i.range == null ? 100 : 10,
                                      decoration: InputDecoration(
                                          labelText: i.label(context),
                                          counterText: '',
                                          border: const OutlineInputBorder()),
                                      keyboardType: i.range == null
                                          ? TextInputType.text
                                          : const TextInputType
                                              .numberWithOptions(
                                              decimal: true, signed: true),
                                      onChanged: (v) => change(i, v),
                                      validator: (_) => validate(i))
                                  : DropdownButtonFormField<String>(
                                      initialValue: values[i.key] ?? '',
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                          labelText: i.label(context)),
                                      items: [
                                        for (final k in [
                                          '',
                                          ...i.options!.keys
                                        ])
                                          DropdownMenuItem(
                                              value: k,
                                              child: Text(k == ''
                                                  ? '—'
                                                  : i.show(context, k)))
                                      ],
                                      validator: (_) => validate(i),
                                      onChanged: (v) => change(i, v))),
                        const SizedBox(height: 20),
                        FilledButton(
                            onPressed: () {
                              if (form.currentState!.validate()) {
                                Navigator.of(context).pop(values);
                              }
                            },
                            child: Text(
                                context.tr('Salvează local', 'Save locally'))),
                        if (widget.fields == assessment &&
                            widget.initial.isNotEmpty)
                          TextButton(
                              onPressed: () =>
                                  Navigator.of(context).pop(<String, String>{}),
                              child: Text(context.tr(
                                  'Antrenament obișnuit', 'Regular training')))
                      ])))));
}
