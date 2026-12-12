import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app_scope.dart';
import '../l10n/app_localizations.dart';
import 'account_store.dart';

String formatMobileTime(BuildContext context, TimeOfDay value) {
  final mode = AppScope.of(context).presentation.use24Hour;
  final locale = AppLocalizations.of(context).localeName;
  final sample = DateTime(2000, 1, 1, value.hour, value.minute);
  return DateFormat(mode ? 'HH:mm' : 'h:mm a', locale).format(sample);
}

String formatMobileDistance(BuildContext context, num meters, {int? digits}) {
  final units = AppScope.of(context).presentation.units;
  final value = displayedDistance(meters, units);
  final places = digits ?? (value != 0 && value.abs() < .01 ? 4 : 2);
  return '${_number(context, value, places)} ${units == MeasurementUnits.metric ? 'km' : 'mi'}';
}

String formatMobileSpeed(BuildContext context, num kmh) {
  final units = AppScope.of(context).presentation.units;
  final value = displayedSpeed(kmh, units);
  return '${_number(context, value, 1)} ${units == MeasurementUnits.metric ? 'km/h' : 'mph'}';
}

String formatMobileHeartRate(BuildContext context, num bpm) =>
    '${_number(context, bpm, bpm % 1 == 0 ? 0 : 1)} bpm';

String formatMobilePace(BuildContext context, num meters, int activeMs) {
  final units = AppScope.of(context).presentation.units;
  final seconds = paceSeconds(meters, activeMs, units);
  if (seconds == null) return AppLocalizations.of(context).dataUnavailable;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')} ${units == MeasurementUnits.metric ? 'min/km' : 'min/mi'}';
}

String _number(BuildContext context, num value, int digits) =>
    NumberFormat.decimalPatternDigits(
      locale: AppLocalizations.of(context).localeName,
      decimalDigits: digits,
    ).format(value);

Future<TimeOfDay?> pickMobileTime(BuildContext context,
    {required TimeOfDay initial}) {
  if (AppScope.of(context).presentation.use24Hour) {
    return showTimePicker(context: context, initialTime: initial);
  }
  var hour = initial.hourOfPeriod == 0 ? 12 : initial.hourOfPeriod;
  var minute = initial.minute;
  var pm = initial.period == DayPeriod.pm;
  return showDialog<TimeOfDay>(
      context: context,
      builder: (context) {
        final local = MaterialLocalizations.of(context);
        final labels = AppLocalizations.of(context);
        return StatefulBuilder(
            builder: (context, update) => AlertDialog(
                  title: Text(labels.matchKickoffTime),
                  content: Wrap(spacing: 12, children: [
                    DropdownButton<int>(
                      value: hour,
                      items: [
                        for (var i = 1; i <= 12; i++)
                          DropdownMenuItem(value: i, child: Text('$i'))
                      ],
                      onChanged: (value) => update(() => hour = value!),
                    ),
                    DropdownButton<int>(
                      value: minute,
                      items: [
                        for (var i = 0; i < 60; i++)
                          DropdownMenuItem(
                              value: i,
                              child: Text(i.toString().padLeft(2, '0')))
                      ],
                      onChanged: (value) => update(() => minute = value!),
                    ),
                    DropdownButton<bool>(
                      value: pm,
                      items: [
                        DropdownMenuItem(
                            value: false,
                            child: Text(local.anteMeridiemAbbreviation)),
                        DropdownMenuItem(
                            value: true,
                            child: Text(local.postMeridiemAbbreviation)),
                      ],
                      onChanged: (value) => update(() => pm = value!),
                    ),
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(local.cancelButtonLabel)),
                    FilledButton(
                        onPressed: () => Navigator.pop(
                            context,
                            TimeOfDay(
                                hour: hour % 12 + (pm ? 12 : 0),
                                minute: minute)),
                        child: Text(local.okButtonLabel)),
                  ],
                ));
      });
}
