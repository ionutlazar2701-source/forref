import 'dart:convert';
import 'dart:io';

enum MobileAppearance { light, dark, system }

enum AccountLanguage { system, english, romanian }

enum MeasurementUnits { metric, imperial }

enum ProfileRole { referee, assistant, fourthOfficial, other }

enum ProfileLevel { grassroots, regional, national, international, other }

enum WatchTimeMode { elapsed, remaining }

enum WatchHalfMode { continuous, relative }

class RefereeProfile {
  const RefereeProfile({
    required this.firstName,
    required this.lastName,
    this.country,
    this.association,
    this.role,
    this.level,
    this.since,
  });

  final String firstName, lastName;
  final String? country, association;
  final ProfileRole? role;
  final ProfileLevel? level;
  final int? since;

  String get fullName => '${firstName.trim()} ${lastName.trim()}';

  bool isValid({required int year}) =>
      _textAllowed(firstName.trim(), 80) &&
      firstName.trim().isNotEmpty &&
      _textAllowed(lastName.trim(), 80) &&
      lastName.trim().isNotEmpty &&
      fullName.length <= 80 &&
      _textAllowed(country?.trim() ?? '', 80) &&
      _textAllowed(association?.trim() ?? '', 120) &&
      (since == null || since! > 0 && since! <= year);

  Map<String, Object?> toJson() => {
        'first': firstName.trim(),
        'last': lastName.trim(),
        'country': country?.trim(),
        'association': association?.trim(),
        'role': role?.name,
        'level': level?.name,
        'since': since,
      };

  factory RefereeProfile.fromJson(Map<String, Object?> map,
      {required int year}) {
    final first = map['first'];
    final last = map['last'];
    final since = map['since'];
    if (first is! String || last is! String || since != null && since is! int) {
      throw const FormatException('Invalid local profile');
    }
    final result = RefereeProfile(
      firstName: first,
      lastName: last,
      since: since as int?,
      country: _optionalText(map['country']),
      association: _optionalText(map['association']),
      role: _optionalEnum(ProfileRole.values, map['role']),
      level: _optionalEnum(ProfileLevel.values, map['level']),
    );
    if (!result.isValid(year: year)) {
      throw const FormatException('Invalid local profile');
    }
    return result;
  }
}

class MobilePresentation {
  const MobilePresentation({
    this.appearance = MobileAppearance.light,
    this.language = AccountLanguage.system,
    this.use24Hour = true,
    this.units = MeasurementUnits.metric,
  });

  final MobileAppearance appearance;
  final AccountLanguage language;
  final bool use24Hour;
  final MeasurementUnits units;

  MobilePresentation change({
    MobileAppearance? appearance,
    AccountLanguage? language,
    bool? use24Hour,
    MeasurementUnits? units,
  }) =>
      MobilePresentation(
        appearance: appearance ?? this.appearance,
        language: language ?? this.language,
        use24Hour: use24Hour ?? this.use24Hour,
        units: units ?? this.units,
      );

  Map<String, Object?> toJson() => {
        'appearance': appearance.name,
        'language': language.name,
        'use24Hour': use24Hour,
        'units': units.name,
      };

  factory MobilePresentation.fromJson(Map<String, Object?> map) {
    final use24Hour = map['use24Hour'];
    if (use24Hour != null && use24Hour is! bool) {
      throw const FormatException('Invalid time setting');
    }
    return MobilePresentation(
      appearance: _optionalEnum(MobileAppearance.values, map['appearance']) ??
          MobileAppearance.light,
      language: _optionalEnum(AccountLanguage.values, map['language']) ??
          AccountLanguage.system,
      use24Hour: use24Hour as bool? ?? true,
      units: _optionalEnum(MeasurementUnits.values, map['units']) ??
          MeasurementUnits.metric,
    );
  }
}

/// A Mobile planning draft. This file is never a Watch receipt.
class WatchPreferenceDraft {
  const WatchPreferenceDraft({
    this.time = WatchTimeMode.elapsed,
    this.half = WatchHalfMode.continuous,
    this.language = AccountLanguage.system,
  });

  final WatchTimeMode time;
  final WatchHalfMode half;
  final AccountLanguage language;

  WatchPreferenceDraft change(
          {WatchTimeMode? time,
          WatchHalfMode? half,
          AccountLanguage? language}) =>
      WatchPreferenceDraft(
          time: time ?? this.time,
          half: half ?? this.half,
          language: language ?? this.language);

  String secondHalfPreview({int halfSeconds = 2700, int elapsedSeconds = 758}) {
    final value = switch (time) {
      WatchTimeMode.elapsed => half == WatchHalfMode.relative
          ? elapsedSeconds
          : halfSeconds + elapsedSeconds,
      WatchTimeMode.remaining =>
        elapsedSeconds >= halfSeconds ? 0 : halfSeconds - elapsedSeconds,
    };
    return '${(value ~/ 60).toString().padLeft(2, '0')}:${(value % 60).toString().padLeft(2, '0')}';
  }

  Map<String, Object?> toJson() =>
      {'time': time.name, 'half': half.name, 'language': language.name};

  factory WatchPreferenceDraft.fromJson(Map<String, Object?> map) =>
      WatchPreferenceDraft(
        time: _optionalEnum(WatchTimeMode.values, map['time']) ??
            WatchTimeMode.elapsed,
        half: _optionalEnum(WatchHalfMode.values, map['half']) ??
            WatchHalfMode.continuous,
        language: _optionalEnum(AccountLanguage.values, map['language']) ??
            AccountLanguage.system,
      );
}

class AccountStore {
  AccountStore(this.root);
  final Directory root;

  static const profileName = 'forref_referee_profile_v1.json';
  static const preferencesName = 'forref_mobile_preferences_v1.json';
  static const watchDraftName = 'forref_watch_preference_drafts_v1.json';
  static const aliasesName = 'forref_watch_nicknames_v1.json';
  static const checksName = 'forref_account_checks_v1.json';
  static const legacyProfilePath = 'match-preparation-v1/profile.txt';

  RefereeProfile? readProfile({required int year}) {
    final map = _read(profileName);
    return map == null ? null : RefereeProfile.fromJson(map, year: year);
  }

  String? readLegacyName() {
    final file = File('${root.path}/$legacyProfilePath');
    if (!file.existsSync()) return null;
    final value = file.readAsStringSync().trim();
    if (!_textAllowed(value, 80)) {
      throw const FormatException('Invalid saved name');
    }
    return value.isEmpty ? null : value;
  }

  String? readDisplayName({required int year}) =>
      readProfile(year: year)?.fullName ?? readLegacyName();

  bool saveProfile(RefereeProfile profile, {required int year}) =>
      profile.isValid(year: year) && _write(profileName, profile.toJson());

  MobilePresentation readPresentation() {
    final settings = _read(preferencesName);
    if (settings != null) return MobilePresentation.fromJson(settings);
    // Previous versions exposed a Performance-only choice.
    final previous =
        _read('forref_performance_settings_v1.json', unversioned: true);
    return MobilePresentation(
        units: previous?['imperial'] == true
            ? MeasurementUnits.imperial
            : MeasurementUnits.metric);
  }

  bool savePresentation(MobilePresentation preferences) =>
      _write(preferencesName, preferences.toJson());

  WatchPreferenceDraft readWatchDraft(String? installation) {
    final value = _read(watchDraftName)?[installation ?? 'unassigned'];
    if (value == null) return const WatchPreferenceDraft();
    if (value is! Map<String, Object?>) {
      throw const FormatException('Invalid Watch draft');
    }
    return WatchPreferenceDraft.fromJson(value);
  }

  bool saveWatchDraft(String? installation, WatchPreferenceDraft draft) =>
      _write(watchDraftName, {
        ...?_read(watchDraftName),
        installation ?? 'unassigned': draft.toJson(),
      });

  String? nickname(String installation) =>
      _optionalText(_read(aliasesName)?[installation]);

  bool renameWatch(String installation, String name) {
    final trimmed = name.trim();
    if (!_textAllowed(trimmed, 40)) return false;
    final rows = {...?_read(aliasesName)};
    if (trimmed.isEmpty) {
      rows.remove(installation);
    } else {
      rows[installation] = trimmed;
    }
    return _write(aliasesName, rows);
  }

  DateTime? lastCheck() {
    final stamp = _read(checksName)?['completedAt'];
    if (stamp == null) return null;
    if (stamp is! String) throw const FormatException('Invalid check evidence');
    return DateTime.parse(stamp);
  }

  bool recordCheck(DateTime date) =>
      _write(checksName, {'completedAt': date.toUtc().toIso8601String()});

  Map<String, Object?>? _read(String name, {bool unversioned = false}) {
    final target = File('${root.path}/$name');
    if (!target.existsSync()) return null;
    final value = jsonDecode(target.readAsStringSync());
    if (value is! Map<String, Object?> ||
        !unversioned && value['version'] != 1) {
      throw const FormatException('Unreadable account file');
    }
    return value;
  }

  bool _write(String name, Map<String, Object?> data) {
    try {
      root.createSync(recursive: true);
      final file = File('${root.path}/$name');
      final pending = File('${file.path}.tmp');
      final text = jsonEncode({...data, 'version': 1});
      pending.writeAsStringSync(text, flush: true);
      if (pending.readAsStringSync() != text) return false;
      pending.renameSync(file.path);
      return file.readAsStringSync() == text;
    } on FileSystemException {
      return false;
    }
  }
}

bool _textAllowed(String value, int max) =>
    value.length <= max && !value.runes.any((rune) => rune < 32 || rune == 127);

String? _optionalText(Object? value) {
  if (value == null) return null;
  if (value is! String || !_textAllowed(value, 120)) {
    throw const FormatException('Invalid profile text');
  }
  return value.trim().isEmpty ? null : value.trim();
}

T? _optionalEnum<T extends Enum>(List<T> entries, Object? key) {
  if (key == null) return null;
  for (final entry in entries) {
    if (entry.name == key) return entry;
  }
  throw const FormatException('Unknown account option');
}

const metersPerMile = 1609.344;
double displayedDistance(num meters, MeasurementUnits units) =>
    meters / (units == MeasurementUnits.metric ? 1000 : metersPerMile);

double displayedSpeed(num kmh, MeasurementUnits units) =>
    units == MeasurementUnits.metric
        ? kmh.toDouble()
        : kmh / (metersPerMile / 1000);

int? paceSeconds(num meters, int activeMs, MeasurementUnits units) =>
    meters <= 0 || activeMs <= 0
        ? null
        : (activeMs / 1000 / displayedDistance(meters, units)).round();
